-- Confetti: a burst of confetti over the window, on request or when
-- someone congratulates you in the chat you have open.
-- The overlay exists only while confetti is in the air (a few seconds),
-- has no on_click, so clicks go through it. Texts are in locales/*.json.

local FRAME_MS = 33
local GRAVITY = 520
local COLORS = {
	"ff3b30", "ff9500", "ffcc00", "34c759", "00c7be",
	"0a84ff", "5e5ce6", "bf5af2", "ff2d55",
}
-- Lower case; a message containing any of these starts a burst.
local TRIGGERS = {
	"🎉", "🎊", "🥳", "🎂", "🍾",
	"поздравля", "с днём рождения", "с днем рождения", "с др ", "с др!",
	"с новым годом", "ура!",
	"congrat", "happy birthday", "happy new year", "hooray",
}

local overlay
local pieces = {}
local last = tg.now()
local running = false
local last_burst = -100000

local function setting(key, default)
	return plugin.settings.get(key, default)
end

local function clamp(x, a, b)
	if x < a then return a elseif x > b then return b end
	return x
end

local function argb(rgb, alpha)
	return string.format("#%02x%s", math.floor(clamp(alpha, 0, 1) * 255 + 0.5), rgb)
end

-- A small rectangle turning in the air: its width follows cos(flip), so it
-- looks like a paper flake showing its edge.
local function piece_points(p)
	local hw = p.w * math.abs(math.cos(p.flip)) * 0.5 + 0.4
	local hh = p.h * 0.5
	local c, s = math.cos(p.angle), math.sin(p.angle)
	local function at(dx, dy)
		return p.x + dx * c - dy * s, p.y + dx * s + dy * c
	end
	local x1, y1 = at(-hw, -hh)
	local x2, y2 = at(hw, -hh)
	local x3, y3 = at(hw, hh)
	local x4, y4 = at(-hw, hh)
	return { x1, y1, x2, y2, x3, y3, x4, y4 }
end

local function paint(c)
	for _, p in ipairs(pieces) do
		local fade = clamp((p.ttl - p.life) / 0.6, 0, 1)
		if p.round then
			c:circle(p.x, p.y, p.h * 0.35, argb(p.color, fade))
		else
			-- The back of the paper is a bit darker.
			local back = math.cos(p.flip) < 0
			c:polygon(piece_points(p), argb(p.color, (back and 0.75 or 1) * fade))
		end
	end
end

local function stop()
	if overlay then
		overlay:close()
		overlay = nil
	end
	pieces = {}
	running = false
end

local function step(dt, h)
	local alive = {}
	for _, p in ipairs(pieces) do
		p.life = p.life + dt
		p.vy = p.vy + GRAVITY * dt * p.weight
		-- Air: fast pieces slow down, then they flutter down.
		local drag = 1 - clamp(2.2 * dt, 0, 0.5)
		p.vx = p.vx * drag + math.sin(p.life * p.sway_freq) * p.sway * dt
		p.vy = math.min(p.vy * drag, 220 * p.weight)
		p.x = p.x + p.vx * dt
		p.y = p.y + p.vy * dt
		p.angle = p.angle + p.spin * dt
		p.flip = p.flip + p.flip_speed * dt
		if p.life < p.ttl and p.y < h + 30 then
			alive[#alive + 1] = p
		end
	end
	pieces = alive
end

local function frame()
	local now = tg.now()
	local dt = clamp((now - last) / 1000, 0, 0.05)
	last = now
	if not overlay then
		running = false
		return
	end
	local _, h = tg.ui.window_size()
	step(dt, h or 800)
	overlay:update()
	if #pieces == 0 then
		stop()
		return
	end
	tg.timer.after(FRAME_MS, function()
		local ok, err = pcall(frame)
		if not ok then
			stop()
			error(err, 0)
		end
	end)
end

-- Shoots confetti from two cannons at the bottom corners, or lets it rain
-- from the top edge, as the settings say.
local function burst()
	local w, h = tg.ui.window_size()
	if not w or w <= 0 or h <= 0 then
		return
	end
	local amount = clamp((tonumber(setting("amount", 60)) or 60) / 100, 0.1, 1)
	local count = math.floor(260 * amount)
	local rain = (tonumber(setting("style", 1)) or 1) == 2
	for i = 1, count do
		local p = {
			w = 6 + math.random() * 6,
			h = 8 + math.random() * 8,
			angle = math.random() * math.pi * 2,
			spin = (math.random() - 0.5) * 10,
			flip = math.random() * math.pi * 2,
			flip_speed = 4 + math.random() * 8,
			sway = 40 + math.random() * 80,
			sway_freq = 2 + math.random() * 3,
			weight = 0.7 + math.random() * 0.6,
			color = COLORS[math.random(1, #COLORS)],
			round = math.random() < 0.15,
			life = 0,
			ttl = 3.5 + math.random() * 2.5,
		}
		if rain then
			p.x = math.random() * w
			p.y = -20 - math.random() * h * 0.6
			p.vx = (math.random() - 0.5) * 60
			p.vy = 40 + math.random() * 80
		else
			local left = (i % 2 == 0)
			local angle = math.rad(left and (-90 + 18 + math.random() * 32)
				or (-90 - 18 - math.random() * 32))
			local speed = h * (1.0 + math.random() * 0.9)
			p.x = left and -5 or w + 5
			p.y = h + 5
			p.vx = math.cos(angle) * speed
			p.vy = math.sin(angle) * speed
		end
		pieces[#pieces + 1] = p
	end
	if not overlay then
		overlay = tg.ui.overlay{
			x = 0,
			y = 0,
			width = w,
			height = h,
			paint = paint,
		}
		if not overlay then
			pieces = {}
			return
		end
	else
		overlay:move{ x = 0, y = 0, width = w, height = h }
	end
	last_burst = tg.now()
	if not running then
		running = true
		last = tg.now()
		frame()
	end
end

local function congratulation(text)
	if type(text) ~= "string" or text == "" then
		return false
	end
	local lower = string.lower(text) .. " "
	-- string.lower leaves Cyrillic as it is: check the capitalized forms too.
	for _, word in ipairs(TRIGGERS) do
		if string.find(lower, word, 1, true) then
			return true
		end
		local capital = word:gsub("^п", "П"):gsub("^с ", "С "):gsub("^у", "У")
		if capital ~= word and string.find(text, capital, 1, true) then
			return true
		end
	end
	return false
end

plugin.on("message.new", function(msg)
	if not setting("auto", true) or not msg or msg.service then
		return
	end
	-- Only in the chat that is open right now, and not too often.
	if msg.peer ~= tg.chats.current() then
		return
	end
	if tg.now() - last_burst < 8000 then
		return
	end
	if congratulation(msg.text) then
		burst()
	end
end)

-- Settings.

local function settings_page()
	return {
		{
			type = "text",
			text = plugin.t("settings.now"),
			icon = "gift",
			accent = true,
			on_click = burst,
		},
		{ type = "header", text = plugin.t("settings.when") },
		{
			type = "switch",
			key = "auto",
			text = plugin.t("settings.auto"),
			subtext = plugin.t("settings.auto.about"),
			icon = "chat",
			default = true,
		},
		{ type = "header", text = plugin.t("settings.look") },
		{
			type = "selector",
			key = "style",
			text = plugin.t("settings.style"),
			items = {
				plugin.t("style.cannons"),
				plugin.t("style.rain"),
			},
			default = 1,
			icon = "customize",
		},
		{
			type = "slider",
			key = "amount",
			text = plugin.t("settings.amount"),
			min = 10,
			max = 100,
			step = 5,
			default = 60,
		},
		{ type = "divider", text = plugin.t("settings.about") },
	}
end

plugin.settings.page(settings_page)

plugin.menu{
	place = "main",
	text = plugin.t("menu"),
	icon = "gift",
	on_click = burst,
}

plugin.menu{
	place = "chat",
	text = plugin.t("menu"),
	icon = "gift",
	on_click = burst,
}
