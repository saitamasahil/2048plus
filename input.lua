-- Input handler for D-pad / keyboard controls
-- Modeled after Scrappy's helpers/input.lua

local input = {}

local joystick

-- Analog stick deadzone and release thresholds
local AXIS_DEADZONE = 0.5
local AXIS_RELEASE  = 0.3
local AXIS_DEADZONE_SQ = AXIS_DEADZONE * AXIS_DEADZONE
local AXIS_RELEASE_SQ  = AXIS_RELEASE * AXIS_RELEASE
local stick_states = setmetatable({}, { __mode = "k" })
local hat_states = setmetatable({}, { __mode = "k" })
local js_ids = setmetatable({}, { __mode = "k" })
local js_held_sources = setmetatable({}, { __mode = "k" })
local next_js_id = 0
local last_active_input = "none"
local last_active_js = nil

local function get_js_id(js)
    local id = js_ids[js]
    if not id then
        next_js_id = next_js_id + 1
        id = next_js_id
        js_ids[js] = id
    end
    return id
end

local function mark_input_source(src_type, js)
    last_active_input = src_type
    if src_type == "controller" then
        last_active_js = js
    end
end

local function notify_gamepad_mode()
    if _G.controls_help == "auto" then
        _G.input_mode = "gamepad"
        if renderer and renderer.checkControlModeChange then
            renderer.checkControlModeChange()
        end
    end
end

local function get_stick_state(js)
    local st = stick_states[js]
    if not st then
        st = { x = 0, y = 0, dir = nil }
        stick_states[js] = st
    end
    return st
end

-- Hold-to-repeat configuration
local repeat_delay = 0.24   -- initial delay before auto-repeat
local repeat_rate  = 0.12   -- repeat interval while holding
local holding = {
    dir = nil,
    start_time = 0,
    started = false,
    last_fire = 0
}

-- Event queue
local event_queue = {}

local is_pc = love.system.getOS() == "Windows" or love.system.getOS() == "Linux" or love.system.getOS() == "OS X"
local use_fallback = is_pc

input.events = {
    LEFT   = "left",
    RIGHT  = "right",
    UP     = "up",
    DOWN   = "down",
    CONFIRM = "return",               -- A button Enter key
    BACK   = "backspace",             -- B button
    SELECT = use_fallback and "tab" or "rshift",    -- Select button
    START  = use_fallback and "p" or "space",  -- Start button P or Space
    MENU   = "escape",                -- Physical Menu/Function button
    X      = "x", -- X button
    Y      = "y", -- Y button
    L1     = is_pc and "q" or "l1",    -- Left shoulder
    R1     = is_pc and "e" or "r1",    -- Right shoulder
}

input.state = {}

input.joystick_mapping = {
    ["dpleft"]    = input.events.LEFT,
    ["dpright"]   = input.events.RIGHT,
    ["dpup"]      = input.events.UP,
    ["dpdown"]    = input.events.DOWN,
    ["a"]         = input.events.CONFIRM,
    ["b"]         = input.events.BACK,
    ["x"]         = input.events.X,
    ["y"]         = input.events.Y,
    ["back"]      = input.events.SELECT,
    ["start"]     = input.events.START,
    ["guide"]     = input.events.MENU,
    ["leftshoulder"] = input.events.L1,
    ["rightshoulder"] = input.events.R1,
}

input.raw_joystick_mapping = {
    [1]  = input.events.CONFIRM,
    [2]  = input.events.BACK,
    [3]  = input.events.X,
    [4]  = input.events.Y,
    [5]  = input.events.L1,
    [6]  = input.events.R1,
    [7]  = input.events.SELECT,
    [8]  = input.events.START,
    [9]  = input.events.SELECT,
    [10] = input.events.START,
    [11] = input.events.MENU,
}

-- Per-source cooldown avoids switch bounce without dropping rapid overlapping keys
local cooldown_duration = 0.045
local last_trigger_times = {}

local function can_trigger(cooldown_key)
    local now = love.timer.getTime()
    local key = cooldown_key or "__default"
    local last = last_trigger_times[key] or -cooldown_duration
    if now - last >= cooldown_duration then
        last_trigger_times[key] = now
        return true
    end
    return false
end

local function emit(event, bypass, cooldown_key)
    if bypass or can_trigger(cooldown_key or event) then
        table.insert(event_queue, event)
        return true
    end
    return false
end

input.emit = emit

local function is_ignored_joystick(js)
    if not js then return true end
    if js.isGamepad and js:isGamepad() then return false end
    local ok_name, name = pcall(function() return js.getName and js:getName() end)
    if ok_name and type(name) == "string" then
        local lower = name:lower()
        if lower:find("accelerometer", 1, true) or lower:find("gyroscope", 1, true) then
            return true
        end
    end
    local ok_btns, btns = pcall(function() return js.getButtonCount and js:getButtonCount() end)
    if ok_btns and type(btns) == "number" and btns == 0 then
        return true
    end
    return false
end

local function get_valid_joysticks()
    local list = {}
    if love.joystick then
        for _, js in ipairs(love.joystick.getJoysticks()) do
            if not is_ignored_joystick(js) then
                table.insert(list, js)
            end
        end
    end
    return list
end

function input.load()
    if love.joystick then
        local joysticks = get_valid_joysticks()
        if #joysticks > 0 then
            joystick = joysticks[1]
        else
            joystick = nil
        end
    end
end

function input.getJoystick()
    return joystick
end

function input.getJoysticks()
    return get_valid_joysticks()
end

function input.update(dt)
    -- Process hold-to-repeat for directional events
    if holding.dir then
        local now = love.timer.getTime()
        if not holding.started then
            if now - holding.start_time >= repeat_delay then
                holding.started = true
                holding.last_fire = now
                emit(holding.dir, true)
            end
        else
            if now - holding.last_fire >= repeat_rate then
                holding.last_fire = now
                emit(holding.dir, true)
            end
        end
    end
end

-- Process all queued events via callback
function input.processEvents(callback)
    for _, event in ipairs(event_queue) do
        callback(event)
    end
    event_queue = {}
end

-- Check if a direction is being held
local function is_directional(event)
    return event == input.events.LEFT or event == input.events.RIGHT
        or event == input.events.UP or event == input.events.DOWN
end

local wasd_map = {
    w = input.events.UP,
    a = input.events.LEFT,
    s = input.events.DOWN,
    d = input.events.RIGHT,
}

local fallback_key_map = {
    backspace = input.events.BACK,
    b         = input.events.BACK,
    tab       = input.events.SELECT,
    rshift    = input.events.SELECT,
    lshift    = input.events.SELECT,
    v         = input.events.SELECT,
    p         = input.events.START,
    space     = input.events.START,
}

local held_sources = {}
local held_dir_stack = {}

local function resolve_key_event(key)
    for _, k in pairs(input.events) do
        if key == k then
            return k
        end
    end
    if use_fallback then
        return wasd_map[key] or fallback_key_map[key]
    end
    return nil
end

local function sync_event_state(event)
    local sources = held_sources[event]
    local is_held = sources ~= nil and next(sources) ~= nil
    input.state[event] = is_held
    return is_held
end

local function set_holding_dir(dir)
    local now = love.timer.getTime()
    holding.dir = dir
    holding.start_time = now
    holding.started = false
    holding.last_fire = now
end

local function push_dir_source(source_id, dir)
    for i = #held_dir_stack, 1, -1 do
        if held_dir_stack[i].source == source_id then
            table.remove(held_dir_stack, i)
        end
    end
    table.insert(held_dir_stack, { source = source_id, dir = dir })
    if holding.dir ~= dir then
        set_holding_dir(dir)
    end
end

local function remove_dir_source(source_id)
    local removed = false
    for i = #held_dir_stack, 1, -1 do
        if held_dir_stack[i].source == source_id then
            table.remove(held_dir_stack, i)
            removed = true
        end
    end
    if not removed then return end

    local top = held_dir_stack[#held_dir_stack]
    if top then
        if holding.dir ~= top.dir then
            set_holding_dir(top.dir)
        end
    else
        holding.dir = nil
        holding.started = false
    end
end

local function press_source(event, source_id)
    if not event then return end
    local sources = held_sources[event]
    if not sources then
        sources = {}
        held_sources[event] = sources
    end
    sources[source_id] = true
    input.state[event] = true
    emit(event, false, source_id)
    if is_directional(event) then
        push_dir_source(source_id, event)
    end
end

local function release_source(event, source_id)
    if not event then return false end
    local sources = held_sources[event]
    if sources then
        sources[source_id] = nil
    end
    if is_directional(event) then
        remove_dir_source(source_id)
    end
    return sync_event_state(event)
end

local function press_js_source(js, event, source_id, dino_gp_btn)
    if not event then return end
    local map = js_held_sources[js]
    if not map then
        map = {}
        js_held_sources[js] = map
    end
    map[source_id] = { event = event, dino_gp = dino_gp_btn }
    press_source(event, source_id)
end

local function release_js_source(js, event, source_id)
    local map = js_held_sources[js]
    if map then
        map[source_id] = nil
    end
    return release_source(event, source_id)
end

local function release_dino_inputs(event, gp_btn)
    if _G.appState ~= "DINO" then return end
    local dg = package.loaded["dino_game"]
    if not dg then return end
    if gp_btn and dg.gamepadreleased then
        dg.gamepadreleased(gp_btn)
    elseif dg.keyreleased then
        dg.keyreleased(event)
    end
end

function love.keypressed(key)
    mark_input_source("keyboard")
    local event = resolve_key_event(key)
    if event then
        press_source(event, "key:" .. tostring(key))
    end
end

function love.keyreleased(key)
    local event = resolve_key_event(key)
    local still_held = false
    if event then
        still_held = release_source(event, "key:" .. tostring(key))
    end
    local raw_sources = held_sources[key]
    if not (raw_sources and next(raw_sources)) then
        input.state[key] = false
    end

    if not still_held then
        release_dino_inputs(key, nil)
    end
end

function love.gamepadpressed(js, button)
    local event = input.joystick_mapping[button]
    if event then
        mark_input_source("controller", js)
        local src_id = "gpbtn:" .. get_js_id(js) .. ":" .. tostring(button)
        press_js_source(js, event, src_id, button)
    end
end

function love.gamepadreleased(js, button)
    local event = input.joystick_mapping[button]
    local still_held = false
    if event then
        local src_id = "gpbtn:" .. get_js_id(js) .. ":" .. tostring(button)
        still_held = release_js_source(js, event, src_id)
    end
    if not still_held then
        release_dino_inputs(event, button)
    end
end

-- Analog stick navigation shared by SDL gamepads and generic USB joysticks
local function handle_stick_axis(js, is_x, value)
    if not js then return end

    local st = get_stick_state(js)
    if is_x then
        st.x = value
    else
        st.y = value
    end

    local x = st.x
    local y = st.y
    local mag_sq = x * x + y * y
    local stick_src = "stick:" .. get_js_id(js)

    if mag_sq >= AXIS_DEADZONE_SQ then
        mark_input_source("controller", js)
        notify_gamepad_mode()

        local new_dir
        if math.abs(x) >= math.abs(y) then
            new_dir = (x > 0) and input.events.RIGHT or input.events.LEFT
        else
            new_dir = (y < 0) and input.events.UP or input.events.DOWN
        end

        if st.dir ~= new_dir then
            if st.dir then
                local old_dir = st.dir
                st.dir = nil
                local still_held = release_js_source(js, old_dir, stick_src)
                if not still_held then
                    release_dino_inputs(old_dir, nil)
                end
            end

            st.dir = new_dir
            press_js_source(js, new_dir, stick_src, nil)
        end
    elseif mag_sq <= AXIS_RELEASE_SQ then
        if st.dir then
            local old_dir = st.dir
            st.dir = nil
            local still_held = release_js_source(js, old_dir, stick_src)
            if not still_held then
                release_dino_inputs(old_dir, nil)
            end
        end
    end
end

function love.gamepadaxis(js, axis, value)
    if not js then return end
    if axis ~= "leftx" and axis ~= "lefty" then return end
    handle_stick_axis(js, axis == "leftx", value)
end

-- Generic non-gamepad USB joystick callbacks skipped for SDL-recognized gamepads and motion sensors
function love.joystickpressed(js, button)
    if not js or (js.isGamepad and js:isGamepad()) or is_ignored_joystick(js) then return end
    local event = input.raw_joystick_mapping[button]
    if event then
        mark_input_source("controller", js)
        notify_gamepad_mode()
        local src_id = "jsbtn:" .. get_js_id(js) .. ":" .. tostring(button)
        local dino_btn = (event == input.events.CONFIRM) and "a" or nil
        press_js_source(js, event, src_id, dino_btn)
    end
end

function love.joystickreleased(js, button)
    if not js or (js.isGamepad and js:isGamepad()) or is_ignored_joystick(js) then return end
    local event = input.raw_joystick_mapping[button]
    if event then
        local src_id = "jsbtn:" .. get_js_id(js) .. ":" .. tostring(button)
        local dino_btn = (event == input.events.CONFIRM) and "a" or nil
        local still_held = release_js_source(js, event, src_id)
        if not still_held then
            release_dino_inputs(event, dino_btn)
        end
    end
end

function love.joystickaxis(js, axis, value)
    if not js or (js.isGamepad and js:isGamepad()) or is_ignored_joystick(js) then return end
    if axis ~= 1 and axis ~= 2 then return end
    handle_stick_axis(js, axis == 1, value)
end

local hat_dir_order = {
    { ch = "u", event = input.events.UP },
    { ch = "d", event = input.events.DOWN },
    { ch = "l", event = input.events.LEFT },
    { ch = "r", event = input.events.RIGHT },
}

function love.joystickhat(js, hat, direction)
    if not js or (js.isGamepad and js:isGamepad()) or is_ignored_joystick(js) then return end
    local dir_str = (type(direction) == "string" and direction ~= "c") and direction or ""
    local hats = hat_states[js]
    if not hats then
        hats = {}
        hat_states[js] = hats
    end
    local old_str = hats[hat] or ""
    if old_str == dir_str then return end
    hats[hat] = dir_str

    if dir_str ~= "" then
        mark_input_source("controller", js)
        notify_gamepad_mode()
    end

    local id = get_js_id(js)
    for _, entry in ipairs(hat_dir_order) do
        local had = old_str:find(entry.ch, 1, true) ~= nil
        local has = dir_str:find(entry.ch, 1, true) ~= nil
        local src_id = "hat:" .. id .. ":" .. tostring(hat) .. ":" .. entry.ch
        if had and not has then
            local still_held = release_js_source(js, entry.event, src_id)
            if not still_held then
                release_dino_inputs(entry.event, nil)
            end
        elseif has and not had then
            press_js_source(js, entry.event, src_id, nil)
        end
    end
end

-- Controller connection and disconnection callbacks
function love.joystickadded(js)
    if is_ignored_joystick(js) then return end
    input.load()
    if js then
        stick_states[js] = { x = 0, y = 0, dir = nil }
        hat_states[js] = nil
    end

    notify_gamepad_mode()

    if renderer and renderer.showToast and love.timer and (love.timer.getTime() > 2.0) then
        local name = js and js.getName and js:getName()
        if name and #name > 0 then
            renderer.showToast("Controller Connected: " .. name)
        else
            renderer.showToast("Controller Connected")
        end
    end
end

function love.joystickremoved(js)
    local active_map = js and js_held_sources[js] or nil
    local was_tracked = (active_map ~= nil) or (js ~= nil and (stick_states[js] ~= nil or hat_states[js] ~= nil or js == last_active_js))
    -- Disconnected generic USB joysticks may report 0 buttons; still clean up tracked devices
    if not was_tracked and is_ignored_joystick(js) then return end
    if js and js.isVibrationSupported and js:isVibrationSupported() then
        pcall(function() js:setVibration(0, 0) end)
    end

    local had_active_js_inputs = active_map ~= nil and next(active_map) ~= nil
    if active_map then
        for source_id, info in pairs(active_map) do
            local still_held = release_source(info.event, source_id)
            if not still_held then
                release_dino_inputs(info.event, info.dino_gp)
            end
        end
        js_held_sources[js] = nil
    end
    if js then
        stick_states[js] = nil
        hat_states[js] = nil
    end

    local was_controller_active = (last_active_input == "controller")
    local active_js_was_removed = (js ~= nil and js == last_active_js)

    input.load()

    local joysticks = get_valid_joysticks()
    if #joysticks == 0 and _G.controls_help == "auto" then
        _G.input_mode = "keyboard"
        if renderer and renderer.checkControlModeChange then
            renderer.checkControlModeChange()
        end
    end

    if renderer and renderer.showToast and love.timer and (love.timer.getTime() > 2.0) then
        renderer.showToast("Controller Disconnected")
    end

    -- Pause only if the disconnected controller was actively in use
    if (had_active_js_inputs or (was_controller_active and active_js_was_removed)) and #joysticks == 0 and _G.appState == "GAME" and _G.game then
        local g = _G.game
        if g.state == 0 or g.state == 3 then
            if renderer and renderer.openPause then
                renderer.openPause()
            end
            g:togglePause()
        end
    end

    if #joysticks == 0 and was_controller_active then
        last_active_input = "none"
        last_active_js = nil
    elseif active_js_was_removed then
        last_active_js = nil
    end
end

-- Touch tracking
local active_touch_id = nil
local touch_start_x = 0
local touch_start_y = 0
local touch_start_time = 0

function love.touchpressed(id, x, y, dx, dy, pressure)
    mark_input_source("touch")
    if _G.is_console_active and _G.is_console_active() then
        _G.android_console.touchpressed(id, x, y, dx, dy, pressure)
        return
    end
    if _G.appState == "DINO" then return end
    -- Only track the first finger to avoid multi-touch confusion
    if not active_touch_id then
        local w, h = love.graphics.getDimensions()
        local nav_margin = math.max(math.floor(h * 0.075), 50)
        local status_margin = 0
        pcall(function()
            if love.window and love.window.getSafeArea then
                local _, sy = love.window.getSafeArea()
                if sy and sy > 0 then status_margin = sy end
            end
        end)
        status_margin = math.max(status_margin, math.max(math.floor(h * 0.05), math.floor(32 * (w / 390)), 28))
        if y > status_margin and y < h - nav_margin then
            active_touch_id = id
            touch_start_x = x
            touch_start_y = y
            touch_start_time = love.timer.getTime()
        end
    end
end

function love.touchreleased(id, x, y, dx, dy, pressure)
    if _G.is_console_active and _G.is_console_active() then
        _G.android_console.touchreleased(id, x, y, dx, dy, pressure)
        return
    end
    if _G.appState == "DINO" then return end
    if active_touch_id ~= id then return end
    active_touch_id = nil

    -- Calculate distance and duration
    local end_time = love.timer.getTime()
    local duration = end_time - touch_start_time
    local diff_x = x - touch_start_x
    local diff_y = y - touch_start_y
    local abs_x = math.abs(diff_x)
    local abs_y = math.abs(diff_y)

    local w, h = love.graphics.getDimensions()
    local min_dim = math.min(w, h)
    local scale = math.max(1.0, min_dim / 390)
    local swipe_threshold = math.max(48, math.floor(42 * scale))
    local tap_threshold = math.floor(swipe_threshold * 0.45)

    if abs_x > swipe_threshold or abs_y > swipe_threshold then
        -- D-Pad swipe gesture
        if abs_x > abs_y then
            if diff_x > 0 then emit(input.events.RIGHT, false)
            else emit(input.events.LEFT, false) end
        else
            if diff_y > 0 then emit(input.events.DOWN, false)
            else emit(input.events.UP, false) end
        end
    elseif abs_x < tap_threshold and abs_y < tap_threshold then
        -- It's a tap
        local rend = _G.renderer or package.loaded["renderer"]
        if _G.appState == "STORE" and rend and rend.tryHandleStoreSortClick and rend.tryHandleStoreSortClick(x, y, 10) then
            return
        end

        if _G.appState == "GAME" and duration <= 0.4 and rend and rend.tryTargetAtPoint and rend.tryTargetAtPoint(x, y) then
            emit(input.events.CONFIRM, false)
            return
        end

        local w, h = love.graphics.getDimensions()
        if y < h * 0.2 then
            -- Top 20% of screen
            if duration > 0.4 then
                -- Theme toggle shortcut
                emit(input.events.Y, false)
            else
                if x < w * 0.5 then
                    -- Back shortcut
                    emit(input.events.BACK, false)
                else
                    -- Pause shortcut
                    emit(input.events.START, false)
                end
            end
        else
            -- Bottom 80% of screen
            if duration > 0.4 then
                if x < w * 0.5 then
                    -- Swap powerup shortcut
                    emit(input.events.L1, false)
                else
                    -- Bomb powerup shortcut
                    emit(input.events.R1, false)
                end
            else
                -- Confirm shortcut
                emit(input.events.CONFIRM, false)
            end
        end
    end
end

function input.clearQueue()
    event_queue = {}
end

function input.resetTouch()
    active_touch_id = nil
end

function input.resetAll()
    event_queue = {}
    holding.dir = nil
    holding.started = false
    holding.start_time = 0
    holding.last_fire = 0
    active_touch_id = nil
    last_trigger_times = {}
    held_sources = {}
    held_dir_stack = {}
    for k in pairs(input.state) do
        input.state[k] = false
    end
    for _, st in pairs(stick_states) do
        st.x = 0
        st.y = 0
        st.dir = nil
    end
    for _, hats in pairs(hat_states) do
        for h in pairs(hats) do
            hats[h] = nil
        end
    end
    for js in pairs(js_held_sources) do
        js_held_sources[js] = nil
    end
end

function love.touchcancelled(id, x, y, dx, dy, pressure)
    if _G.android_console and _G.android_console.touchcancelled then
        _G.android_console.touchcancelled(id)
    end
    if active_touch_id == id then
        active_touch_id = nil
    end
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    if _G.is_console_active and _G.is_console_active() then
        _G.android_console.touchmoved(id, x, y, dx, dy, pressure)
        return
    end
    if _G.appState == "DINO" then return end
end

return input
