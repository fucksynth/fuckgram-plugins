-- Fireflies: soft glowing lights that wander over the window.
-- One overlay the size of the window, without on_click, so clicks go
-- through it. About 20 frames a second while the window is active,
-- nothing while it is in the background. Texts are in locales/*.json.

local FRAME_MS = 50
local IDLE_MS = 1000
local FULL_AREA = 1280 * 800

local COLORS = {
	{ "d8ff6a", "f4ff9a" }, -- summer night
	{ "ffc94a", "ffe28a" }, -- gold
	{ "6ad8ff", "a8ecff" }, -- ice
	{ "ff7ad9", "ffb3ec" }, -- pink
}

local overlay
local ow, oh
local flies = {}
local last = tg.now()
local clock = 0
local window_active = true

local function setting(key, default)
	return plugin.settings.get(key, default)
end

local function clamp(x, a, b)
	if x < a then return a elseif x > b then return b end
	return x
end

local function dark_theme()
	local color = tg.ui.color("windowBg") or "#ffffffff"
	local r = tonumber(color:sub(4, 5), 16) or 255
	local g = tonumber(color:sub(6, 7), 16) or 255
	local b = tonumber(color:sub(8, 9), 16) or 255
	return (r * 0.299 + g * 0.587 + b * 0.114) < 128
end

local function visible()
	if not setting("enabled", true) then
		return false
	end
	return not setting("dark_only", true) or dark_theme()
end

local function argb(rgb, alpha)
	return string.format("#%02x%s", math.floor(clamp(alpha, 0, 1) * 255 + 0.5), rgb)
end

local function spawn(f, w, h)
	f.x = math.random() * w
	f.y = h * 0.25 + math.random() * h * 0.75
	f.angle = math.random() * math.pi * 2
	f.turn = (math.random() - 0.5) * 1.2
	f.speed = 10 + math.random() * 18
	f.r = 1.6 + math.random() * 1.6
	f.freq = 0.6 + math.random() * 1.4
	f.phase = math.random() * math.pi * 2
	f.shade = math.random(1, 2)
end

local function fit(w, h)
	local amount = clamp((tonumber(setting("amount", 40)) or 40) / 100, 0.05, 1)
	local area = clamp(w * h / FULL_AREA, 0.3, 1.5)
	local target = math.max(3, math.floor(40 * amount * area + 0.5))
	while #flies < target do
		local f = {}
		spawn(f, w, h)
		flies[#flies + 1] = f
	end
	while #flies > target do
		flies[#flies] = nil
	end
end

local function step(dt, w, h)
	clock = clock + dt
	local speed_k = (tonumber(setting("speed", 4)) or 4) / 4
	local mx, my
	if setting("follow", false) then
		mx, my = tg.ui.cursor()
	end
	for _, f in ipairs(flies) do
		-- A slowly changing turn makes the path wander.
		f.turn = clamp(f.turn + (math.random() - 0.5) * 2.4 * dt, -1.2, 1.2)
		f.angle = f.angle + f.turn * dt
		if mx then
			-- Lean towards the mouse, but never all the way.
			local want = math.atan(my - f.y, mx - f.x)
			local diff = (want - f.angle + math.pi) % (math.pi * 2) - math.pi
			f.angle = f.angle + diff * 0.6 * dt
		end
		f.x = f.x + math.cos(f.angle) * f.speed * speed_k * dt
		f.y = f.y + math.sin(f.angle) * f.speed * speed_k * dt
		-- Soft walls: turn back near the edges.
		if f.x < 10 or f.x > w - 10 or f.y < 10 or f.y > h - 10 then
			local back = math.atan(h / 2 - f.y, w / 2 - f.x)
			local diff = (back - f.angle + math.pi) % (math.pi * 2) - math.pi
			f.angle = f.angle + diff * 2 * dt
			f.x = clamp(f.x, 0, w)
			f.y = clamp(f.y, 0, h)
		end
	end
end

local function paint(c)
	local palette = COLORS[tonumber(setting("color", 1)) or 1] or COLORS[1]
	local glow = clamp((tonumber(setting("glow", 70)) or 70) / 100, 0.2, 1)
	for _, f in ipairs(flies) do
		-- Each one breathes: bright, then almost out.
		local k = math.max(0, math.sin(clock * f.freq + f.phase))
		k = k * k
		if k > 0.02 then
			local rgb = palette[f.shade]
			c:circle(f.x, f.y, f.r * 7, argb(rgb, 0.06 * k * glow))
			c:circle(f.x, f.y, f.r * 4, argb(rgb, 0.14 * k * glow))
			c:circle(f.x, f.y, f.r * 2, argb(rgb, 0.35 * k * glow))
			c:circle(f.x, f.y, f.r, argb(rgb, 0.4 + 0.6 * k))
		end
	end
end

local function stop()
	if overlay then
		overlay:close()
		overlay = nil
	end
	flies = {}
	ow, oh = nil, nil
end

local function frame()
	local now = tg.now()
	local dt = clamp((now - last) / 1000, 0, 0.1)
	last = now
	if not visible() then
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
		return IDLE_MS / 2
	end
	fit(w, h)
	step(dt, w, h)
	overlay:update()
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

-- The theme changed: light themes may hide the fireflies.
plugin.on("theme", function()
	last = tg.now()
end)

loop()

-- Settings.

local function changed()
	stop()
	last = tg.now()
	frame()
	tg.timer.after(0, plugin.settings.refresh)
end

local function status_row()
	if visible() then
		return {
			type = "text",
			text = plugin.t("status.on"),
			subtext = plugin.t("status.on.about"),
			icon = "star",
		}
	elseif not setting("enabled", true) then
		return {
			type = "text",
			text = plugin.t("status.off"),
			subtext = plugin.t("status.off.about"),
			icon = "eye_off",
		}
	end
	return {
		type = "text",
		text = plugin.t("status.light"),
		subtext = plugin.t("status.light.about"),
		icon = "night",
	}
end

local function settings_page()
	return {
		status_row(),
		{ type = "header", text = plugin.t("settings.when") },
		{
			type = "switch",
			key = "enabled",
			text = plugin.t("settings.enabled"),
			icon = "power",
			default = true,
			on_change = changed,
		},
		{
			type = "switch",
			key = "dark_only",
			text = plugin.t("settings.dark_only"),
			subtext = plugin.t("settings.dark_only.about"),
			icon = "night",
			default = true,
			on_change = changed,
		},
		{ type = "header", text = plugin.t("settings.look") },
		{
			type = "selector",
			key = "color",
			text = plugin.t("settings.color"),
			items = {
				plugin.t("color.summer"),
				plugin.t("color.gold"),
				plugin.t("color.ice"),
				plugin.t("color.pink"),
			},
			default = 1,
			icon = "palette",
		},
		{
			type = "slider",
			key = "amount",
			text = plugin.t("settings.amount"),
			min = 5,
			max = 100,
			step = 5,
			default = 40,
		},
		{
			type = "slider",
			key = "speed",
			text = plugin.t("settings.speed"),
			min = 1,
			max = 10,
			step = 1,
			default = 4,
		},
		{
			type = "slider",
			key = "glow",
			text = plugin.t("settings.glow"),
			min = 20,
			max = 100,
			step = 5,
			default = 70,
		},
		{
			type = "switch",
			key = "follow",
			text = plugin.t("settings.follow"),
			subtext = plugin.t("settings.follow.about"),
			icon = "customize",
			default = false,
		},
		{ type = "divider", text = plugin.t("settings.about") },
	}
end

plugin.settings.page(settings_page)

plugin.menu{
	place = "main",
	text = plugin.t("menu"),
	icon = "night",
	page = settings_page,
}
