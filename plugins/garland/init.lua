-- Garland: a string of lights along the top edge of the window.
-- One overlay as wide as the window and a few dozen pixels tall, without
-- on_click, so clicks go through it. About 15 frames a second while the
-- window is active, nothing while it is in the background or the garland
-- is off. Texts are in locales/*.json (plugin.t).

local FRAME_MS = 66
local IDLE_MS = 1000
local HEIGHT = 64 -- of the overlay strip
local SPAN = 170 -- px between the points the wire hangs from
local SAG = 16 -- how low the wire hangs in the middle of a span
local TOP = 4 -- the wire's hanging points

local PALETTES = {
	{ "ff3b30", "ffcc00", "34c759", "0a84ff", "bf5af2" }, -- multicolor
	{ "ffb347", "ffd27f", "ff8c42", "ffe0a3" }, -- warm
	{ "7fd4ff", "b8e8ff", "ffffff", "6aa9ff" }, -- cold
	{ "ff3b30", "ffffff" }, -- candy cane
}
local SIZES = { 3.5, 5, 6.5 }

local overlay
local ow, oh
local bulbs = {}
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

local function season()
	local month = os.date("*t").month
	return month == 12 or month == 1
end

local function shining()
	if not setting("enabled", true) then
		return false
	end
	return not setting("season_only", true) or season()
end

-- "#aarrggbb" from "rrggbb" and an alpha 0..1.
local function argb(rgb, alpha)
	return string.format("#%02x%s", math.floor(clamp(alpha, 0, 1) * 255 + 0.5), rgb)
end

-- The wire: a parabola in every span.
local function wire_y(x)
	local t = (x % SPAN) / SPAN
	return TOP + SAG * 4 * t * (1 - t)
end

local function layout(w)
	bulbs = {}
	local palette = PALETTES[tonumber(setting("palette", 1)) or 1] or PALETTES[1]
	local step = 34
	local i = 0
	local x = step / 2
	while x < w do
		i = i + 1
		bulbs[#bulbs + 1] = {
			x = x,
			y = wire_y(x),
			color = palette[(i - 1) % #palette + 1],
			index = i,
			freq = 0.8 + math.random() * 1.6,
			phase = math.random() * math.pi * 2,
		}
		x = x + step
	end
end

-- How bright a bulb is now, 0..1, by the chosen mode.
local function brightness(b)
	local mode = tonumber(setting("mode", 2)) or 2
	if mode == 1 then -- steady
		return 1
	elseif mode == 2 then -- running lights
		return 0.3 + 0.7 * math.max(0, math.sin(clock * 3 - b.index * 0.55))
	elseif mode == 3 then -- twinkle
		return 0.35 + 0.65 * (0.5 + 0.5 * math.sin(clock * b.freq * 2 + b.phase))
	else -- odd and even in turn
		local on = math.floor(clock / 0.7) % 2
		return (b.index % 2 == on) and 1 or 0.25
	end
end

local function paint(c)
	local w = c:size()
	local master = clamp((tonumber(setting("brightness", 85)) or 85) / 100, 0.2, 1)
	local r = SIZES[tonumber(setting("size", 2)) or 2] or SIZES[2]
	-- The wire.
	local wire = "#c0303a2e"
	local prev_x, prev_y = 0, wire_y(0)
	local x = 6
	while x <= w + 6 do
		local y = wire_y(x)
		c:line(prev_x, prev_y, x, y, wire, 1.5)
		prev_x, prev_y = x, y
		x = x + 6
	end
	for _, b in ipairs(bulbs) do
		local k = brightness(b) * master
		local cy = b.y + r + 3
		-- The glow, then the glass, then a highlight.
		c:circle(b.x, cy, r * 3.2, argb(b.color, 0.10 * k))
		c:circle(b.x, cy, r * 2.0, argb(b.color, 0.22 * k))
		c:rect(b.x - r * 0.45, b.y, r * 0.9, r * 0.8, "#ff3d4a40", 1)
		c:circle(b.x, cy, r, argb(b.color, 0.35 + 0.65 * k))
		c:circle(b.x - r * 0.35, cy - r * 0.35, r * 0.3, argb("ffffff", 0.5 * k))
	end
end

local function stop()
	if overlay then
		overlay:close()
		overlay = nil
	end
	ow, oh = nil, nil
end

local function frame()
	local now = tg.now()
	local dt = clamp((now - last) / 1000, 0, 0.2)
	last = now
	if not shining() then
		stop()
		return IDLE_MS
	end
	local w = tg.ui.window_size()
	if not w or w <= 0 then
		return IDLE_MS
	end
	if not overlay then
		-- No on_click: the client lets clicks through.
		overlay = tg.ui.overlay{
			x = 0,
			y = 0,
			width = w,
			height = HEIGHT,
			paint = paint,
		}
		if not overlay then
			return IDLE_MS
		end
		ow, oh = w, HEIGHT
		layout(w)
	elseif w ~= ow then
		overlay:move{ x = 0, y = 0, width = w, height = HEIGHT }
		ow = w
		layout(w)
	end
	if not window_active then
		return IDLE_MS / 2
	end
	clock = clock + dt
	overlay:update()
	-- Steady lights do not need to move.
	if (tonumber(setting("mode", 2)) or 2) == 1 then
		return 400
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

local function rebuild()
	if ow then
		layout(ow)
	end
end

local function changed()
	stop()
	last = tg.now()
	frame()
	tg.timer.after(0, plugin.settings.refresh)
end

local function status_row()
	if shining() then
		return {
			type = "text",
			text = plugin.t("status.on"),
			subtext = setting("season_only", true)
				and plugin.t("status.on.season")
				or plugin.t("status.on.always"),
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
		text = plugin.t("status.waiting"),
		subtext = plugin.t("status.waiting.about"),
		icon = "schedule",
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
			key = "season_only",
			text = plugin.t("settings.season_only"),
			subtext = plugin.t("settings.season_only.about"),
			icon = "schedule",
			default = true,
			on_change = changed,
		},
		{ type = "header", text = plugin.t("settings.look") },
		{
			type = "selector",
			key = "mode",
			text = plugin.t("settings.mode"),
			items = {
				plugin.t("mode.steady"),
				plugin.t("mode.running"),
				plugin.t("mode.twinkle"),
				plugin.t("mode.alternate"),
			},
			default = 2,
			icon = "star",
		},
		{
			type = "selector",
			key = "palette",
			text = plugin.t("settings.palette"),
			items = {
				plugin.t("palette.multi"),
				plugin.t("palette.warm"),
				plugin.t("palette.cold"),
				plugin.t("palette.candy"),
			},
			default = 1,
			icon = "palette",
			on_change = rebuild,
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
			key = "brightness",
			text = plugin.t("settings.brightness"),
			min = 20,
			max = 100,
			step = 5,
			default = 85,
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
