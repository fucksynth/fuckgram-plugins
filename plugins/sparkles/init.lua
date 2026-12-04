-- Sparkles: little stars trail behind the mouse.
-- One overlay the size of the window, without on_click, so clicks go
-- through it. The mouse is checked about 30 times a second while the
-- window is active; the overlay repaints only while there are stars.
-- Texts are in locales/*.json (plugin.t).

local FRAME_MS = 33
local IDLE_MS = 1000
local MAX_STARS = 240

local overlay
local ow, oh
local stars = {}
local last = tg.now()
local clock = 0
local window_active = true
local mouse_x, mouse_y
local painted_empty = true

local function setting(key, default)
	return plugin.settings.get(key, default)
end

local function clamp(x, a, b)
	if x < a then return a elseif x > b then return b end
	return x
end

local function hsl(h, s, l)
	h = (h % 360) / 360
	local function hue(p, q, t)
		if t < 0 then t = t + 1 end
		if t > 1 then t = t - 1 end
		if t < 1 / 6 then return p + (q - p) * 6 * t end
		if t < 1 / 2 then return q end
		if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
		return p
	end
	local q = l < 0.5 and l * (1 + s) or l + s - l * s
	local p = 2 * l - q
	return string.format("%02x%02x%02x",
		math.floor(hue(p, q, h + 1 / 3) * 255 + 0.5),
		math.floor(hue(p, q, h) * 255 + 0.5),
		math.floor(hue(p, q, h - 1 / 3) * 255 + 0.5))
end

local function argb(rgb, alpha)
	return string.format("#%02x%s", math.floor(clamp(alpha, 0, 1) * 255 + 0.5), rgb)
end

local function theme_rgb()
	local color = tg.ui.color("windowActiveTextFg") or "#ff3390ec"
	return color:sub(4, 9)
end

local GOLD = { "ffd54a", "ffe98a", "fff4c2", "ffb300" }
local ICE = { "ffffff", "cfefff", "8fd8ff" }

local function star_color()
	local style = tonumber(setting("style", 1)) or 1
	if style == 1 then
		return hsl(clock * 120 + math.random() * 40, 0.9, 0.65)
	elseif style == 2 then
		return GOLD[math.random(1, #GOLD)]
	elseif style == 3 then
		return ICE[math.random(1, #ICE)]
	end
	return theme_rgb()
end

local function add_star(x, y, vx, vy)
	if #stars >= MAX_STARS then
		table.remove(stars, 1)
	end
	local size = (tonumber(setting("size", 2)) or 2)
	local r = (1.6 + math.random() * 2.4) * (0.6 + size * 0.3)
	stars[#stars + 1] = {
		x = x + (math.random() - 0.5) * 6,
		y = y + (math.random() - 0.5) * 6,
		vx = vx * 0.08 + (math.random() - 0.5) * 50,
		vy = vy * 0.08 + (math.random() - 0.5) * 50 - 10,
		r = r,
		spin = (math.random() - 0.5) * 6,
		angle = math.random() * math.pi,
		life = 0,
		ttl = 0.5 + math.random() * 0.6,
		color = star_color(),
	}
end

-- A four-pointed star as a polygon.
local function star_points(x, y, r, angle)
	local points = {}
	for i = 0, 7 do
		local a = angle + i * math.pi / 4
		local len = (i % 2 == 0) and r or r * 0.38
		points[#points + 1] = x + math.cos(a) * len
		points[#points + 1] = y + math.sin(a) * len
	end
	return points
end

local function paint(c)
	for _, s in ipairs(stars) do
		local k = 1 - s.life / s.ttl
		local r = s.r * (0.4 + 0.6 * k)
		c:circle(s.x, s.y, r * 1.8, argb(s.color, 0.15 * k))
		c:polygon(star_points(s.x, s.y, r, s.angle), argb(s.color, 0.95 * k))
	end
end

local function step(dt)
	local alive = {}
	for _, s in ipairs(stars) do
		s.life = s.life + dt
		if s.life < s.ttl then
			s.vy = s.vy + 60 * dt -- a little gravity
			s.vx = s.vx * (1 - 2 * dt)
			s.x = s.x + s.vx * dt
			s.y = s.y + s.vy * dt
			s.angle = s.angle + s.spin * dt
			alive[#alive + 1] = s
		end
	end
	stars = alive
end

local function emit(dt)
	local x, y = tg.ui.cursor()
	if not x then
		mouse_x, mouse_y = nil, nil
		return
	end
	if mouse_x then
		local dx, dy = x - mouse_x, y - mouse_y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist > 2 then
			local density = (tonumber(setting("amount", 50)) or 50) / 100
			local count = math.min(12, math.floor(dist * 0.12 * density + math.random()))
			local vx, vy = dx / math.max(dt, 0.001), dy / math.max(dt, 0.001)
			for i = 1, count do
				-- Spread along the path, so fast moves leave a line.
				local t = i / count
				add_star(mouse_x + dx * t, mouse_y + dy * t, vx, vy)
			end
		end
	end
	mouse_x, mouse_y = x, y
end

local function stop()
	if overlay then
		overlay:close()
		overlay = nil
	end
	stars = {}
	ow, oh = nil, nil
	mouse_x, mouse_y = nil, nil
end

local function frame()
	local now = tg.now()
	local dt = clamp((now - last) / 1000, 0, 0.1)
	last = now
	if not setting("enabled", true) then
		stop()
		return IDLE_MS
	end
	local w, h = tg.ui.window_size()
	if not w or w <= 0 or h <= 0 then
		return IDLE_MS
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
			return IDLE_MS
		end
		ow, oh = w, h
	elseif w ~= ow or h ~= oh then
		overlay:move{ x = 0, y = 0, width = w, height = h }
		ow, oh = w, h
	end
	if not window_active then
		mouse_x, mouse_y = nil, nil
		return IDLE_MS / 2
	end
	clock = clock + dt
	emit(dt)
	step(dt)
	if #stars > 0 then
		overlay:update()
		painted_empty = false
	elseif not painted_empty then
		-- One more paint to clear the last stars.
		overlay:update()
		painted_empty = true
	end
	return FRAME_MS
end

local function loop()
	local ok, delay = pcall(frame)
	tg.timer.after(ok and delay or IDLE_MS, loop)
	if not ok then
		error(delay, 0)
	end
end

plugin.on("app.state", function(state)
	if state == "active" then
		window_active = true
		last = tg.now()
	elseif state == "inactive" then
		window_active = false
	end
end)

loop()

-- Settings.

local function changed()
	stop()
	last = tg.now()
	frame()
end

local function settings_page()
	return {
		{
			type = "switch",
			key = "enabled",
			text = plugin.t("settings.enabled"),
			subtext = plugin.t("settings.enabled.about"),
			icon = "power",
			default = true,
			on_change = changed,
		},
		{ type = "header", text = plugin.t("settings.look") },
		{
			type = "selector",
			key = "style",
			text = plugin.t("settings.style"),
			items = {
				plugin.t("style.rainbow"),
				plugin.t("style.gold"),
				plugin.t("style.ice"),
				plugin.t("style.theme"),
			},
			default = 1,
			icon = "palette",
		},
		{
			type = "selector",
			key = "size",
			text = plugin.t("settings.size"),
			items = {
				plugin.t("size.small"),
				plugin.t("size.medium"),
				plugin.t("size.large"),
			},
			default = 2,
			icon = "customize",
		},
		{
			type = "slider",
			key = "amount",
			text = plugin.t("settings.amount"),
			min = 10,
			max = 100,
			step = 5,
			default = 50,
		},
		{ type = "divider", text = plugin.t("settings.about") },
	}
end

plugin.settings.page(settings_page)

plugin.menu{
	place = "main",
	text = plugin.t("menu"),
	icon = "star",
	page = settings_page,
}
