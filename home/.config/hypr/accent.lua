-- Accent picker hook (design brief 2) — the popup itself is ~/.config/quickshell/shade/Accent.qml.
--
-- Hold a letter that has accented variants for HOLD_MS and the picker opens near the pointer:
--   1. every letter key passes straight through to the app (non-consuming binds), so typing,
--      fast double letters and shortcuts behave exactly as before;
--   2. a oneshot timer checks the key is still down (and nothing else was typed meanwhile);
--   3. the app is sent a key-up for the held key so its auto-repeat stops (no focus change),
--      Hyprland enters the "accent" submap (arrows / numbers / Enter / Esc drive the picker
--      while the app keeps focus), and the popup opens.
-- Nothing runs outside Hyprland while you type: no process per keystroke, no input-group
-- access. Trigger letters come from Accent.qml's defaults plus ~/.config/accent/sets.toml;
-- windows listed in ~/.config/accent/exclude.toml (or any fullscreen window) never trigger.

local HOLD_MS = 350
local HOME = os.getenv("HOME")
local QS = "qs -c shade ipc call accent "

local function read(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

-- letters with variants: defaults + keys of sets.toml (`x = ["x", "ẋ"]`)
local triggers = {}
for c in ("sczdeaouinrlytg"):gmatch(".") do triggers[c] = true end
local sets = read(HOME .. "/.config/accent/sets.toml")
if sets then
    for line in sets:gmatch("[^\n]+") do
        local k = line:match("^%s*([a-z])%s*=")
        if k then triggers[k] = not line:match("=%s*%[%s*%]") end
    end
end

local function excluded()
    local w = hl.get_active_window()
    if not w then return true end
    if w.fullscreen and w.fullscreen ~= 0 and w.fullscreen ~= false then return true end   -- games, video
    local cls = w.class or ""
    local ex = read(HOME .. "/.config/accent/exclude.toml") or ""
    for pat in ex:gmatch('"([^"]+)"') do
        if cls:match(pat) then return true end
    end
    return false
end

local function down(...)
    for _, k in ipairs({ ... }) do if hl.is_key_down(k) then return true end end
    return false
end

local function upper()
    if down("Shift_L", "Shift_R") then return true end
    for _, d in ipairs(hl.get_devices()) do
        if d.type == "keyboard" and d.main and d.caps_lock then return true end
    end
    return false
end

local gen = 0           -- bumps on every letter: a newer key cancels the pending hold
local open = false

for c in ("abcdefghijklmnopqrstuvwxyz"):gmatch(".") do
    hl.bind(c, function()
        gen = gen + 1
        if open or not triggers[c] then return end
        local mine = gen
        hl.timer(function()
            if mine ~= gen or open then return end
            if not hl.is_key_down(c) then return end
            if down("Super_L", "Super_R", "Control_L", "Control_R", "Alt_L", "Alt_R") then return end
            if excluded() then return end
            open = true
            hl.dispatch(hl.dsp.send_key_state({ mods = "", key = c, state = "up", window = "activewindow" }))
            hl.dispatch(hl.dsp.submap("accent"))
            local p = hl.get_cursor_pos() or { x = 0, y = 0 }
            hl.exec_cmd(QS .. "open " .. c .. " " .. (upper() and "upper" or "lower") .. " "
                        .. math.floor(p.x) .. " " .. math.floor(p.y))
            -- never leave the keyboard stuck in the submap (e.g. if Quickshell isn't running)
            local opened = gen
            hl.timer(function()
                if open and opened == gen then open = false; hl.dispatch(hl.dsp.submap("reset")); hl.exec_cmd(QS .. "cancel") end
            end, { timeout = 30000, type = "oneshot" })
        end, { timeout = HOLD_MS, type = "oneshot" })
    end, { non_consuming = true, ignore_mods = true })
end

-- leave the submap and tell the popup what happened
local function finish(cmd)
    return function()
        open = false
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd(QS .. cmd)
    end
end
local function send(cmd) return function() hl.exec_cmd(QS .. cmd) end end

hl.define_submap("accent", function()
    -- (no negative numbers on the qs command line: `-1` reads as a flag, so prev / next)
    hl.bind("left",        send("prev"), { repeating = true })
    hl.bind("up",          send("prev"), { repeating = true })
    hl.bind("right",       send("next"), { repeating = true })
    hl.bind("down",        send("next"), { repeating = true })
    hl.bind("Tab",         send("next"))
    hl.bind("SHIFT + Tab", send("prev"))
    for n = 1, 9 do hl.bind(tostring(n), finish("pick " .. n)) end
    hl.bind("Return",      finish("commit"))
    hl.bind("KP_Enter",    finish("commit"))
    hl.bind("space",       finish("commit"))
    hl.bind("Escape",      finish("cancel"))
    hl.bind("BackSpace",   finish("erase"))
    -- any other letter: keep the base letter, close, then type that letter
    for c in ("abcdefghijklmnopqrstuvwxyz"):gmatch(".") do
        hl.bind(c, function()
            open = false
            hl.dispatch(hl.dsp.submap("reset"))
            hl.exec_cmd(QS .. "other " .. (upper() and c:upper() or c))
        end, { ignore_mods = true })
    end
end)

-- the popup closes the submap itself after a mouse pick, a timeout or a window change
function AccentReset()
    open = false
    hl.dispatch(hl.dsp.submap("reset"))
end
