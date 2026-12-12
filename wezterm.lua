local wezterm = require("wezterm")

local config = wezterm.config_builder()
local act = wezterm.action

-- Re-evaluated on appearance changes. The mux server has no GUI to ask, so it falls back to dark.
local appearance = wezterm.gui and wezterm.gui.get_appearance() or "Dark"
local dark = appearance:find("Dark") ~= nil

local XCODE_DARK = {
	mantle = "#1f1f24",
	surface0 = "#292a30",
	surface1 = "#414453",
	text = "#dfdfe0",
	subtext = "#a6a8ad",
	overlay = "#7f8c98",
	accent = "#ffa14f",
	background = "#292a30",
	selection = "#414453",
	ansi = { "#414453", "#ff8170", "#78c2b3", "#d9c97c", "#4eb0cc", "#ff7ab2", "#b281eb", "#dfdfe0" },
	brights = { "#7f8c98", "#ff8170", "#acf2e4", "#ffa14f", "#6bdfff", "#ff7ab2", "#dabaff", "#dfdfe0" },
}

local XCODE_LIGHT = {
	mantle = "#f2f2f7",
	surface0 = "#e5e5ea",
	surface1 = "#d1d1d6",
	text = "#262626",
	subtext = "#636366",
	overlay = "#8a99a6",
	accent = "#0f68a0",
	background = "#ffffff",
	selection = "#b4d8fd",
	ansi = { "#b4d8fd", "#d12f1b", "#3e8087", "#78492a", "#0f68a0", "#ad3da4", "#804fb8", "#262626" },
	brights = { "#8a99a6", "#d12f1b", "#23575c", "#78492a", "#0b4f79", "#ad3da4", "#4b21b0", "#262626" },
}

local p = dark and XCODE_DARK or XCODE_LIGHT

-- Performance
-- WebGpu is Metal on macOS; the OpenGL default is deprecated by Apple.
config.front_end = "WebGpu"
config.webgpu_power_preference = "HighPerformance"
config.max_fps = 120
config.animation_fps = 1
-- Default 3ms batches PTY reads to reduce TUI tearing at the cost of input latency.
config.mux_output_parser_coalesce_delay_ms = 0
config.unicode_version = 15

-- Font
config.font = wezterm.font_with_fallback({ "Maple Mono NF CN", "PingFang SC" })
config.font_size = 13
config.line_height = 1.1
config.harfbuzz_features = { "calt=0", "clig=0", "liga=0" }

-- Theme
config.command_palette_bg_color = p.mantle
config.command_palette_fg_color = p.text
config.command_palette_font_size = config.font_size
config.char_select_bg_color = p.mantle
config.char_select_fg_color = p.text
config.char_select_font_size = config.font_size
config.colors = {
	foreground = p.text,
	background = p.background,
	selection_fg = p.text,
	selection_bg = p.selection,
	cursor_fg = p.background,
	cursor_bg = p.text,
	cursor_border = p.text,
	ansi = p.ansi,
	brights = p.brights,
	split = p.surface1,
	compose_cursor = p.accent,
	tab_bar = {
		background = p.mantle,
		active_tab = { bg_color = p.background, fg_color = p.text, intensity = "Bold" },
		inactive_tab = { bg_color = p.mantle, fg_color = p.overlay },
		inactive_tab_hover = { bg_color = p.surface0, fg_color = p.subtext },
	},
}
config.inactive_pane_hsb = { saturation = 0.9, brightness = dark and 0.75 or 0.95 }
config.default_cursor_style = "SteadyBlock"
config.cursor_blink_rate = 0 -- ignore app blink requests
-- Bar/underline cursors (vim insert) default to ~1px.
config.cursor_thickness = "1pt"

-- Window
config.initial_rows = 32
config.initial_cols = 108
config.window_padding = { left = 12, right = 12, top = 8, bottom = 8 }
-- Workaround for WezTerm #8153: opacity = 1.0 makes the native titlebar transparent on macOS 27.
-- Keeping blur disabled avoids the compositing latency hit.
config.window_background_opacity = 0.99
config.window_decorations = "TITLE|RESIZE|MACOS_FORCE_ENABLE_SHADOW"
config.adjust_window_size_when_changing_font_size = false

-- Tab bar
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = false
config.tab_max_width = 32
config.hide_tab_bar_if_only_one_tab = true
config.show_new_tab_button_in_tab_bar = false
config.switch_to_last_active_tab_when_closing_tab = true

local function tab_title(tab)
	local title = tab.tab_title
	if title and #title > 0 then
		return title
	end
	return tab.active_pane.title
end

wezterm.on("format-tab-title", function(tab, _, _, _, hover, max_width)
	local index = tostring(tab.tab_index + 1)
	local zoomed = tab.active_pane.is_zoomed and " [Z]" or ""
	local title = wezterm.truncate_right(tab_title(tab), math.max(1, max_width - #index - #zoomed - 5))

	if tab.is_active then
		return {
			{ Background = { Color = p.background } },
			{ Foreground = { Color = p.accent } },
			{ Text = "▎" },
			{ Foreground = { Color = p.text } },
			{ Attribute = { Intensity = "Bold" } },
			{ Text = " " .. index .. " " .. title .. zoomed .. "  " },
		}
	end

	local bg = hover and p.surface0 or p.mantle
	local fg = hover and p.subtext or p.overlay
	return {
		{ Background = { Color = bg } },
		{ Foreground = { Color = fg } },
		{ Text = "  " .. index .. " " .. title .. zoomed .. "  " },
	}
end)

-- General
config.quit_when_all_windows_are_closed = false
config.audible_bell = "Disabled"
config.scrollback_lines = 10000
config.quick_select_remove_styling = true
config.use_dead_keys = false
config.check_for_updates = false

-- Key bindings
-- Keys stay lowercase with SHIFT spelled out: "K" implies SHIFT, and colliding entries
-- silently let the later one win.
config.keys = {
	-- Panes
	{ key = "d", mods = "SUPER", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
	{ key = "d", mods = "SUPER|SHIFT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
	{ key = "w", mods = "SUPER|SHIFT", action = act.CloseCurrentPane({ confirm = true }) },
	{ key = "z", mods = "SUPER", action = act.TogglePaneZoomState },
	{ key = "h", mods = "SUPER|ALT", action = act.ActivatePaneDirection("Left") },
	{ key = "j", mods = "SUPER|ALT", action = act.ActivatePaneDirection("Down") },
	{ key = "k", mods = "SUPER|ALT", action = act.ActivatePaneDirection("Up") },
	{ key = "l", mods = "SUPER|ALT", action = act.ActivatePaneDirection("Right") },
	{ key = "h", mods = "SUPER|SHIFT", action = act.AdjustPaneSize({ "Left", 3 }) },
	{ key = "j", mods = "SUPER|SHIFT", action = act.AdjustPaneSize({ "Down", 2 }) },
	{ key = "k", mods = "SUPER|SHIFT", action = act.AdjustPaneSize({ "Up", 2 }) },
	{ key = "l", mods = "SUPER|SHIFT", action = act.AdjustPaneSize({ "Right", 3 }) },

	-- Tabs and windows
	{ key = "[", mods = "SUPER", action = act.ActivateTabRelative(-1) },
	{ key = "]", mods = "SUPER", action = act.ActivateTabRelative(1) },
	{ key = "Enter", mods = "SUPER", action = act.ToggleFullScreen },

	-- Scrollback, palette, copy mode. QuickSelect keeps CTRL|SHIFT+Space (SUPER+Space is Spotlight).
	-- CTRL+L makes the shell redraw the prompt the clear wiped.
	{
		key = "k",
		mods = "SUPER",
		action = act.Multiple({
			act.ClearScrollback("ScrollbackAndViewport"),
			act.SendKey({ key = "l", mods = "CTRL" }),
		}),
	},
	{ key = "p", mods = "SUPER|SHIFT", action = act.ActivateCommandPalette },
	{ key = "c", mods = "SUPER|SHIFT", action = act.ActivateCopyMode },
}

-- Mouse: links open on SUPER+click only. Unlisted defaults still apply.
config.mouse_bindings = {
	{
		event = { Up = { streak = 1, button = "Left" } },
		mods = "NONE",
		action = act.CompleteSelection("ClipboardAndPrimarySelection"),
	},
	{
		event = { Up = { streak = 1, button = "Left" } },
		mods = "SUPER",
		action = act.OpenLinkAtMouseCursor,
	},
	-- Keep the press from reaching apps with mouse reporting.
	{ event = { Down = { streak = 1, button = "Left" } }, mods = "SUPER", action = act.Nop },
}

return config
