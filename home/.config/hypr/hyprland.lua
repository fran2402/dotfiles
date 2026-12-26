-- ~/.config/hypr/hyprland.lua
--
-- Migrated from hyprland.conf (hyprlang) to the Lua config introduced in Hyprland 0.55.
-- Docs: https://wiki.hypr.land/Configuring/Start/
-- Hypr-DarkWindow: https://github.com/micha4w/Hypr-DarkWindow
--
-- NOTE: hyprland.lua takes priority over hyprland.conf. The check happens once at
-- startup, so restart Hyprland (not just `hyprctl reload`) the first time.

------------------
---- MONITORS ----
------------------
-- https://wiki.hypr.land/Configuring/Basics/Monitors/

hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })
hl.monitor({ output = "DP-2",  mode = "preferred", position = "auto", scale = 1 })

-- hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })

---------------------
---- MY PROGRAMS ----
---------------------
-- `$var = ...` becomes a plain local.

local terminal    = "kitty"
local fileManager = "shade-files"
local menu        = "rofi -show drun"
local runMenu     = "rofi -show run"
local windowMenu  = "rofi -show window"
local browser     = "zen-browser"
local vscode      = "code"
local notes       = "obsidian"

local mainMod = "SUPER"

-- `source = ~/.config/hypr/macchiato.conf` becomes `require`.
-- Rename the file to macchiato.lua, convert its contents to hl.config()/hl.curve()
-- calls, then uncomment. Paths are relative to this file, extension omitted.
-- require("macchiato")

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("QT_QPA_PLATFORMTHEME", "qt6ct") -- change to qt6ct if you have that
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ALACRITTY_SOCKET", "wayland")
-- The display manager starts Hyprland without a login shell, so ~/.profile's PATH never applies:
-- add ~/.local/bin here, or apps launched from shade/binds (shade-edit, shade-pdf, ...) aren't found.
if not (os.getenv("PATH") or ""):find(os.getenv("HOME") .. "/.local/bin", 1, true) then
    hl.env("PATH", os.getenv("HOME") .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/bin"))
end
-- Cursor: Bibata-Modern-Glass = Bibata-Modern-Classic with a translucent fill, made by
-- ~/.config/hypr/make-glass-cursor.py (re-run with --fill 0.3 etc. to change it;
-- set these back to Bibata-Modern-Classic to undo).
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Glass")
hl.env("XCURSOR_THEME", "Bibata-Modern-Glass")
hl.env("XCURSOR_SIZE", "19")

-------------------
---- AUTOSTART ----
-------------------
-- https://wiki.hypr.land/Configuring/Basics/Autostart/
-- There is no `exec-once` keyword any more; subscribe to the hyprland.start event.
-- (A bare hl.exec_cmd() at file scope is the equivalent of the old `exec`, since
-- the whole file re-runs on every reload.)

hl.on("hyprland.start", function()
    hl.exec_cmd("~/.mount_nextcloud.sh")

    hl.exec_cmd("qs -c wall") -- wallpaper: ~/.config/quickshell/wall (any image, frame follows the bars)
    -- (the bars are part of the shade below: quickshell/shade/Bar.qml)

    hl.exec_cmd("sudo systemctl start NetworkManager")
    -- hl.exec_cmd("sudo wpa_supplicant -B -i wlan0 -c /etc/wpa_supplicant/eduroam.config")

    -- hl.exec_cmd("hyprpaper --verbose")   -- replaced by the live framed wallpaper (qs -c wall, above)
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")

    hl.exec_cmd("hyprpm reload")
    hl.exec_cmd("hyprpm enable hyprtasking")

    hl.exec_cmd("clipse -listen") -- clipboard listener
    hl.exec_cmd("qs -c shade") -- the bars, the polkit agent (Auth.qml) + quick settings / today / notifications shade (design J)
    -- (the SUPER+L terminal is started hidden by shade itself: TermPopup prewarm)

    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Glass 19")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Glass") -- GTK apps
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------
-- https://wiki.hypr.land/Configuring/Basics/Variables/

hl.config({
    general = {
        gaps_in  = 5,
        -- css_gaps: the old `25, 27, 27, 20` is top/right/bottom/left
        gaps_out = { top = 22, right = 22, bottom = 24, left = 16 },

        border_size = 2,
        col = {
            active_border   = "rgba(959ba4aa)",
            inactive_border = "rgba(464c5477)",
        },

        layout        = "dwindle",
        allow_tearing = false,
    },

    decoration = {
        rounding = 5,

        blur = {
            enabled           = true,
            size              = 2,
            passes            = 6,
            new_optimizations = true,
            xray              = true,
            ignore_opacity    = true,
            brightness        = 0.72,  -- < 1 darkens everything behind blur (kitty, rofi, shade) for legibility
            contrast          = 0.97,
            noise             = 0.0117,
        },

        shadow = {
            enabled        = false,
            range          = 10,
            color          = "rgba(695BC833)",
            color_inactive = "rgba(00000000)",
            offset         = { 0, 0 }, -- vec2
            render_power   = 1,
        },
    },

    animations = {
        enabled = true,
    },
})

----------------------
---- ANIMATIONS ------
----------------------
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
-- `bezier = name, a, b, c, d` -> hl.curve(name, { type = "bezier", points = { {a,b}, {c,d} } })
-- `animation = leaf, on, speed, curve, style` -> hl.animation({ ... })

hl.curve("myBezier", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })

hl.animation({ leaf = "windows",     enabled = true, speed = 7,  bezier = "myBezier" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 7,  bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border",      enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8,  bezier = "default" })
hl.animation({ leaf = "fade",        enabled = true, speed = 7,  bezier = "default" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 6,  bezier = "default", style = "fade" })
hl.animation({ leaf = "layers",      enabled = true, speed = 2,  bezier = "default", style = "fade" })   -- quick fade for pop-ups (blur included)
hl.animation({ leaf = "layersOut",   enabled = true, speed = 2,  bezier = "default", style = "fade" })   -- set explicitly: unset, layers vanished on close (no fade-out)
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 2, bezier = "default" })

-----------------
---- LAYOUTS ----
-----------------

hl.config({
    dwindle = {
        -- pseudotile = true, -- bound to mainMod + P below
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    -- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
    scrolling = {
        fullscreen_on_one_column = true,
        column_width             = 0.5,
        focus_fit_method         = 1, -- 0 = center, 1 = fit
        follow_focus             = true,
        follow_min_visible       = 0.4,
        explicit_column_widths   = "0.333,0.5,0.667,1.0",
        wrap_focus               = true,
        wrap_swapcol             = true,
        direction                = "right",
    },
})

--------------
---- MISC ----
--------------

hl.config({
    misc = {
        force_default_wallpaper = 1,
    },
})

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",
        numlock_by_default = true,

        follow_mouse = 1,
        sensitivity  = 0, -- -1.0 to 1.0, 0 means no modification

        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Per-device config: https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- Gestures are their own call now (the old `gestures { workspace_swipe = on }`):
-- hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---------------------
---- KEYBINDINGS ----
---------------------
-- https://wiki.hypr.land/Configuring/Basics/Binds/

-- Applications
hl.bind(mainMod .. " + Return",  hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E",       hl.dsp.exec_cmd(fileManager .. " ~"))
hl.bind(mainMod .. " + F",       hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + N",       hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + C",       hl.dsp.exec_cmd(vscode))
hl.bind(mainMod .. " + O",       hl.dsp.exec_cmd(notes))
hl.bind(mainMod .. " + space",   hl.dsp.exec_cmd("qs -c shade ipc call search toggle")) -- search (quickshell/shade/Search.qml); rofi is still `menu`
-- workspace switcher: hold SUPER, Tab / Shift+Tab, let go to switch (quickshell/shade/WsSwitcher.qml)
hl.bind(mainMod .. " + Tab",         hl.dsp.exec_cmd("qs -c shade ipc call workspaces next"))
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.exec_cmd("qs -c shade ipc call workspaces prev"))
hl.bind(mainMod .. " + V",       hl.dsp.exec_cmd("qs -c shade ipc call clipboard toggle")) -- clipboard history with previews (quickshell/shade/Clipboard.qml; clipse -listen records)
hl.bind(mainMod .. " + A",       hl.dsp.exec_cmd("qs -c shade ipc call shade toggle"))
hl.bind(mainMod .. " + M",       hl.dsp.exec_cmd("qs -c shade ipc call pop toggle music"))   -- music popover (shade/PopMusic.qml); was: kitty --class matrix -e bash -c "neo --charset=ascii"
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("kitty --class btopfloat -e btop"))
hl.bind(mainMod .. " + SHIFT + slash", hl.dsp.exec_cmd("kitty --class qsearch -e qs g"))
hl.bind(mainMod .. " + I",       hl.dsp.exec_cmd("shade-settings"))   -- shade settings (~/Projects/shade-apps/settings)
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.exec_cmd("bash -c 'kitty --class herald -e /home/fran/go/bin/herald & kitty --class chroncal -e chroncal &'"))   -- mail and calendar (was SUPER+I)

-- hl.bind("ALT + space", hl.dsp.exec_cmd("rofi -show find -modi find:~/.local/share/rofi/finder.sh"))
-- hl.bind(mainMod .. " + tab", hl.dsp.exec_cmd(windowMenu))

-- Window management
hl.bind(mainMod .. " + Q",         hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + B",         hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo()) -- dwindle
-- hl.bind(mainMod .. " + SHIFT + J", hl.dsp.layout("togglesplit")) -- dwindle

-- Utilities / session
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("qs -c shade ipc call colorpicker pick"))     -- colour picker, screen pick first (quickshell/shade/ColorPicker.qml)
hl.bind(mainMod .. " + ALT + C",   hl.dsp.exec_cmd("qs -c shade ipc call colorpicker manual"))   -- colour picker with the last colour
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("qs -c shade ipc call shot region"))   -- screenshot overlay (Shot.qml); was trim_screenshot.sh
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("~/.config/hypr/cycle_monitors.sh"))
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd("qs -c shade ipc call confirm ask sleep"))     -- asks first (quickshell/shade/Confirm.qml)
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("qs -c shade ipc call confirm ask restart"))   -- asks first
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("qs -c shade ipc call confirm ask shutdown"))   -- asks first
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("qs -c shade ipc call quake toggle"))    -- quake terminal popup from the top edge; keeps its session when closed (shade/TermPopup.qml)
hl.bind(mainMod .. " + S",         hl.dsp.exec_cmd("qs -c shade ipc call claude toggle"))   -- Claude Code popup from the right edge; keeps its session when closed
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("qs -c shade ipc call idle enter"))   -- idle screen (quickshell/shade/Idle.qml); log out is in the shade footer

-- Focus (arrows + vim keys)
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "l" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "r" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "u" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "d" }))

hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "l" }))
-- SUPER+L is the quake terminal (below); focus right stays on SUPER+right
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "u" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "d" }))

-- Resize
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.resize({ x =  20, y =   0, relative = true }))
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.resize({ x = -20, y =   0, relative = true }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.resize({ x =   0, y = -20, relative = true }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.resize({ x =   0, y =  20, relative = true }))

-- Volume and media
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/shade/scripts/volume.sh up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/shade/scripts/volume.sh down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/shade/scripts/volume.sh mute"), { locked = true })
-- lid closed: the shade lock screen, if Settings → Lock & idle locks on the lid (shade/Lock.qml)
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("qs -c shade ipc call lock lid"), { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Brightness
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl s +5%"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 5%-"), { locked = true, repeating = true })

-- Screenshots
hl.bind("Print",         hl.dsp.exec_cmd("qs -c shade ipc call shot region"))   -- screenshot overlay (quickshell/shade/Shot.qml)
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("qs -c shade ipc call shot window"))
hl.bind("CTRL + Print",  hl.dsp.exec_cmd("qs -c shade ipc call shot full"))     -- focused output straight to the clipboard
hl.bind(mainMod .. " + ALT + R", hl.dsp.exec_cmd("qs -c shade ipc call shot record")) -- record a region (wf-recorder); again stops. SUPER+SHIFT+R stays restart
hl.bind(mainMod .. " + R",         hl.dsp.exec_cmd("qs -c shade ipc call widgets toggle"))   -- widget tray + desk edit mode (shade/DeskTray.qml)
hl.bind(mainMod .. " + ALT + K",   hl.dsp.exec_cmd("qs -c shade ipc call osk toggle"))       -- on-screen keyboard (shade/Osk.qml)
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("qs -c shade ipc call twofa toggle"))    -- 2FA codes (quickshell/shade/TwoFa.qml)
hl.bind(mainMod .. " + semicolon", hl.dsp.exec_cmd("qs -c shade ipc call picker emoji"))    -- emoji & Phosphor picker (Picker.qml); SUPER+. moves columns
hl.bind(mainMod .. " + SHIFT + semicolon", hl.dsp.exec_cmd("qs -c shade ipc call picker icons"))
-- hold a letter for accented variants (accent.lua → quickshell/shade/Accent.qml)
require("accent")

-- Workspaces 1-10 (the nine-copies block collapses into a loop)
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,           hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i }))
end

-- Scroll through workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize with mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Window gestures: double tap a window's top-right corner to close it, its
-- top-left corner to fullscreen it (gestures.lua). The edge swipes are the shell's.
dofile(os.getenv("HOME") .. "/.config/hypr/gestures.lua")

-- Scrolling layout: `layoutmsg` is now hl.dsp.layout(message)
hl.bind(mainMod .. " + period",         hl.dsp.layout("move +col"))
hl.bind(mainMod .. " + comma",          hl.dsp.layout("move -col"))
hl.bind(mainMod .. " + SHIFT + period", hl.dsp.layout("swapcol r"))
hl.bind(mainMod .. " + SHIFT + comma",  hl.dsp.layout("swapcol l"))
hl.bind(mainMod .. " + SHIFT + F",      hl.dsp.layout("fit active"))
hl.bind(mainMod .. " + SHIFT + E",      hl.dsp.layout("expel"))
hl.bind(mainMod .. " + SHIFT + X",      hl.dsp.layout("consume"))

-- NOTE: your old config bound SUPER + W twice. The rofi wifi menu came first and
-- `colresize +conf` came later, so the layout message is what actually won.
-- hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("rofi-wifi-menu.sh"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("qs -c shade ipc call pop toggle phone"))   -- phone popover (shade/PopPhone.qml); was layout colresize +conf

-- Special workspace (scratchpad)
-- hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
-- hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Hyprtasking
-- hl.bind(mainMod .. " + tab", hl.plugin.hyprtasking.dsp_toggle({ mode = "cursor" }))

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------
-- https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- Props live in `match`, effects are top-level fields. `on` -> true.

-- the phone popover's scrcpy window (shade/PopPhone.qml): it sits behind a hole in the popover,
-- which places it exactly with dispatches; here only what never changes
hl.window_rule({
    name  = "shade-phone",
    match = { title = "^shade-phone$" },

    float       = true,
    pin         = true,
    border_size = 0,
    rounding    = 12,
    no_shadow   = true,
    no_anim     = true,
    move        = "(monitor_w - 386) (monitor_h / 2 - window_h / 2)",
})

-- the quake terminal and Claude Code popups (shade/TermPopup.qml): real kitty windows behind a
-- hole in the popup, placed there by scripts/termpop.sh; born parked on a never-shown special
-- workspace (hidden = parked, so their sessions survive closing the popup)
hl.window_rule({
    name  = "shade-term",
    match = { class = "^shade-(quake|claude)$" },

    float       = true,
    workspace   = "special:shade-term silent",
    border_size = 0,
    rounding    = 5,      -- = Glass.rControl: the hole's corners
    no_shadow   = true,
    no_anim     = true,
})

-- shade-files as another app's open / save dialog (the file chooser portal)
hl.window_rule({
    name  = "shade-files-chooser",
    match = { class = "^shade-files-chooser$" },

    float = true,
    size  = "1240 780",
    move  = "(monitor_w / 2 - window_w / 2) (monitor_h / 2 - window_h / 2)",
})

hl.window_rule({
    name  = "btopfloat",
    match = { class = "btopfloat" },

    float        = true,
    size         = "1100 700",
    stay_focused = true,
    move         = "(monitor_w - window_w - 17) (57 - window_h)",
})

hl.window_rule({
    name  = "wttr",
    match = { class = "wttr" },

    float        = true,
    size         = "670 780",
    stay_focused = true,
    move         = "(monitor_w - window_w - 17) (57 - window_h)",
})

hl.window_rule({
    name  = "stest",
    match = { class = "stest" },

    float = true,
    size  = "600 250",
    move  = "(monitor_w - window_w - 17) (57 - window_h)",
})

hl.window_rule({
    name  = "cava",
    match = { class = "cava" },

    float = true,
    size  = "400 200",
    move  = "(monitor_w - window_w - 17) (monitor_h - window_h - 17)",
})

hl.window_rule({
    name  = "matrix",
    match = { class = "matrix" },

    fullscreen   = true,
    opacity      = "1 override",
    stay_focused = true,
})

hl.window_rule({
    name  = "clipse",
    match = { class = "clipse" },

    float        = true,
    size         = "500 600",
    stay_focused = true,
    move         = "(monitor_w)/1.37 (monitor_h)/2.20",
})

hl.window_rule({
    name  = "qsearch",
    match = { class = "qsearch" },

    float  = true,
    center = true,
    size   = "900 220",
})

hl.window_rule({
    name  = "openwhip-noblur",
    match = { class = "openwhip" },

    no_blur   = true,
    no_shadow = true,
})

-- TV launcher (~/Projects/tv-launcher/hypr/tv-launcher.lua): the launcher, its Firefox apps and Stremio open full screen.
hl.window_rule({
    name  = "tv-launcher-fullscreen",
    match = { class = "^(tvlauncher|tvapp|com\\.stremio\\.Stremio)$" },

    fullscreen = true,
})

-- Apps (kitty among them) request xdg-toplevel maximize on startup; Hyprland honours
-- it and the fresh window covers the whole workspace until you touch it. Hyprland's
-- own default config ships this rule for exactly that reason.
hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })

-- Layer rules are hl.layer_rule now:
-- hl.layer_rule({ name = "waybar-blur", match = { namespace = "^waybar$" }, blur = true })
-- hl.layer_rule({ name = "no-anim-hyprpicker", match = { namespace = "^hyprpicker$" }, no_anim = true })

-- Blur behind the rofi launcher, same as kitty. ignore_alpha keeps the blur from
-- bleeding past rofi's rounded corners / fully transparent pixels.
hl.layer_rule({ name = "rofi-blur", match = { namespace = "^rofi$" }, blur = true, ignore_alpha = 0 })

-- Same glass for the Quickshell shade, its notification pop-ups and the bar popovers
-- (namespaces shade, shade-toast, shade-pop). The match is a full-string regex, hence the .*
hl.layer_rule({ name = "shade-blur", match = { namespace = "^shade.*$" }, blur = true, ignore_alpha = 0 })
-- the desk widgets draw their own, baked glass (shade/DeskGlass.qml): with blur here, the full-screen fade
-- of SUPER+R made the whole screen snap blurred and back
hl.layer_rule({ name = "shade-desk-noblur", match = { namespace = "^shade-desk$" }, blur = false })
-- the bar band blurs the wallpaper only (xray), never the windows beside it: without this a white
-- window bled into the band (a light bar next to a light window, a dark one elsewhere)
hl.layer_rule({ name = "shade-band-xray", match = { namespace = "^shade-band$" }, xray = true })
-- The idle screen's background (quickshell/shade/Idle.qml, neo in a kitty panel on the top
-- layer) frosts the wallpaper, not the windows under it, like the desk widgets.
hl.layer_rule({ name = "shade-idle-xray", match = { namespace = "^shade-idle-neo$" }, xray = true })
-- Pop-ups (shade-search, -switcher, -clip, -osd) are faded in/out by the `layers`
-- animation above, blur and all; the desktop widgets, toasts and the keyboard (Osk.qml fades
-- itself, and re-maps to stay on top) don't animate.
hl.layer_rule({ name = "shade-noanim", match = { namespace = "^shade-(toast|desk|osk)$" }, no_anim = true })
-- the volume / brightness pop-up, the power and password dialogs and the workspace switcher also pop: from 88 % up, and
-- back down, on top of that fade (what's inside them moves by itself: shade/Timeline.qml)
hl.layer_rule({ name = "shade-pop-anim", match = { namespace = "^shade-(osd|confirm|auth|switcher)$" }, animation = "popin 88%" })
-- Frame pop-ups (shade/EdgePopup.qml: the shade, bar popovers, tools, desk tray, terminals) grow
-- out of the frame line and fold back into it themselves; a fade on top left a ghost of their
-- last frame (and a doubled outline) on close. Keep in step with the EdgePopup namespaces.
hl.layer_rule({ name = "shade-edge-noanim", match = { namespace = "^shade-edge.*$" }, no_anim = true })
-- their glass is the bar band's (FrameBand draws it in the popup's shape): no blur of their own,
-- or their translucent cards would get a second, lighter blur
hl.layer_rule({ name = "shade-edge-noblur", match = { namespace = "^shade-edge.*$" }, blur = false })
-- the capture overlay draws its own frozen frame: no blur, no fade
hl.layer_rule({ name = "hypr-shot-noanim", match = { namespace = "^hypr-shot$" }, no_anim = true })

---------------------------
---- HYPR-DARKWINDOW ------
---------------------------
-- https://github.com/micha4w/Hypr-DarkWindow

-- Guard the block so the config still loads if the plugin isn't available.
-- (plugin.darkwindow.* config keys only exist once the plugin has loaded,
-- so this hl.config() call must live inside the guard too.)
if hl.plugin.darkwindow ~= nil then
    hl.config({
        plugin = {
            darkwindow = {
                load_shaders = "chromakey, invert",
            },
        },
    })

    -- `shader[transparent] { ... }` becomes load_shader()
    hl.plugin.darkwindow.load_shader("transparent", {
        from = "chromakey",
        args = "bkg=[0.08627450980392157 0.09803921568627451 0.11372549019607843] "
            .. "similarity=0.002 amount=2 targetOpacity=0",
        -- these shaders change alpha, so tell Hyprland to enable blur behind them
        introduces_transparency = true,
    })

    -- chromakey that also keys the anti-aliased fringe around text (no dark halo);
    -- see shaders/chromakey-aa.glsl. bkg = One Dark Pro Night Flat #16191d.
    hl.plugin.darkwindow.load_shader("codekey", {
        path = os.getenv("HOME") .. "/.config/hypr/shaders/chromakey-aa.glsl",
        args = "bkg=[0.08627450980392157 0.09803921568627451 0.11372549019607843] "
            .. "similarity=0.002 tolerance=0.04 targetOpacity=0",
        introduces_transparency = true,
    })

    -- same anti-aliased chromakey, keyed on the pure black of sioyek's inverted pages
    hl.plugin.darkwindow.load_shader("pdfkey", {
        path = os.getenv("HOME") .. "/.config/hypr/shaders/chromakey-aa.glsl",
        args = "bkg=[0 0 0] similarity=0.01 tolerance=0.04 targetOpacity=0",
        introduces_transparency = true,
    })

    -- `windowrule = darkwindow:shade ..., match:class code` becomes a normal
    -- window rule with a bracketed key (the name has a colon in it).
    -- opacity 0.999: GTK/Electron apps declare their whole surface opaque, and at alpha 1
    -- Hyprland then skips blur entirely, so keyed-out pixels show unblurred. Just under 1
    -- makes Hyprland ignore that opaque region and draw the blur behind the chromakey.
    hl.window_rule({
        name  = "darkwindow-code",
        match = { class = "^(code|com\\.microsoft\\.VSCode)$" },
        ["darkwindow:shade"] = "codekey",
        opacity = "0.999 override",
    })

    hl.window_rule({
        name  = "darkwindow-qview",
        match = { class = "com.interversehq.qView" },
        ["darkwindow:shade"] = "chromakey "
            .. "bkg=[0.12941176470588237 0.12941176470588237 0.12941176470588236] "
            .. "similarity=0.0002 amount=0 targetOpacity=0",
    })

    hl.window_rule({
        name  = "darkwindow-claude",
        match = { title = "Claude" },
        ["darkwindow:shade"] = "chromakey "
            .. "bkg=[0.098 0.098 0.098] "
            .. "similarity=0.0002 amount=0 targetOpacity=0",
    })

    hl.window_rule({
        name  = "darkwindow-kitty",
        match = { class = "kitty" },
        ["darkwindow:shade"] = "chromakey "
            .. "bkg=[0.08627450980392157 0.08627450980392157 0.10196078431372549] "
            .. "similarity=0.0002 amount=0 targetOpacity=0",
    })

    -- zathura's title is just "zathura", so the title-based pdf rule below never catches it.
    hl.window_rule({
        name  = "darkwindow-zathura",
        match = { class = "org.pwmt.zathura" },
        ["darkwindow:shade"] = "chromakey bkg=[0 0 0] similarity=0.02 amount=0 targetOpacity=0",
        opacity = "0.999 override",
    })
    -- sioyek dark mode with dark_mode_contrast 1.0 (prefs_user.config) inverts paper to pure
    -- black and text to white; pdfkey keys the black and its text fringe like codekey does.
    hl.window_rule({
        name  = "darkwindow-sioyek",
        match = { class = "sioyek" },
        ["darkwindow:shade"] = "pdfkey",
        opacity = "0.999 override",
    })

    hl.window_rule({
        name  = "darkwindow-pdf",
        match = { title = "(.*pdf.*|.*PDF Viewer.*)" },
        ["darkwindow:shade"] = "chromakey bkg=[0.01 0.01 0.01] similarity=0.02 amount=0 targetOpacity=0",
        --opacity = "0.999 override",
    })

    hl.window_rule({
        name  = "darkwindow-pdf",
        match = { title = "(.*Obsidian.*)" },
        ["darkwindow:shade"] = "chromakey bkg=[0.01 0.01 0.01] similarity=0.02 amount=0 targetOpacity=0",
        --opacity = "0.999 override",
    })

    -- Use the named shader defined above instead of inline uniforms:
    -- hl.window_rule({ name = "darkwindow-code-transparent", match = { class = "code" }, ["darkwindow:shade"] = "transparent" })

    -- hl.window_rule({
    --     name  = "darkwindow-zen",
    --     match = { class = "zen" },
    --     ["darkwindow:shade"] = "chromakey "
    --         .. "bkg=[0.09803921568627451 0.10588235294117647 0.10980392156862745] "
    --         .. "similarity=0.0002 amount=0 targetOpacity=0",
    -- })

    -- Dispatcher form, if you'd rather toggle a shader by hand:
    -- hl.bind(mainMod .. " + I", hl.plugin.darkwindow.dsp_shade({ shader = "invert" }))
end


-- settings from the shade Settings app; keep this last so its values win
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/shade-settings.lua")


-- >>> shade-print
-- every app's print dialog is shade-print (Printers -> Apps writes this block)
hl.env("GTK_USE_PORTAL", "1")      -- GTK 3 asks the portal for its print dialog (and its file dialogs)
hl.window_rule({
    name  = "shade-print-dialog",
    match = { class = "^shade-print-dialog$" },

    float = true,
    size  = "1040 720",
    move  = "(monitor_w / 2 - window_w / 2) (monitor_h / 2 - window_h / 2)",
})
-- <<< shade-print

-- Added by hyprmoncfg: its generated monitor rules load last, so nothing before this can override the applied layout.
do local path = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/hypr/hyprmoncfg-monitors.lua"; local file = io.open(path, "r"); if file then file:close(); dofile(path) end end
