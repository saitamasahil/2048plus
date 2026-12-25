local sound = {}
local save = require("save")

local enabled = true
local achSource = nil
local splashSource = nil
local honkSource = nil
local victorySource = nil
local gameOverSource = nil
local menuMoveSource = nil
local menuSelectSource = nil
local menuBackSource = nil
local toastSource = nil
local countdown3Source = nil
local countdown2Source = nil
local countdown1Source = nil

local achSoundData = nil
local victorySoundData = nil
local gameOverSoundData = nil
local menuMoveSoundData = nil
local menuSelectSoundData = nil
local menuBackSoundData = nil
local toastSoundData = nil
local countdown3SoundData = nil
local countdown2SoundData = nil
local countdown1SoundData = nil

local bgmEnabled = true
local bgmPlaylist = {}
local currentBgmIdx = 0
local currentBgmSource = nil
local currentBgmVolume = 0.55
local mixWithSystemConfigured = false
local bgmStartDelay = 0
local duckTimer = 0
local bgmStoppedBySystem = false
local bgmPausedByUser = false
local bgmLoadRetryTimer = 0
local bgmPlayStartTime = 0
local bgmConsecutiveQuickStops = 0
local bgmQuickStopCooldown = 0
local bgmQuickStopPending = false

local activeJoystick = nil

local function getJoystick()
    if activeJoystick and activeJoystick:isConnected() then
        return activeJoystick
    end
    if love.joystick then
        local joysticks = love.joystick.getJoysticks()
        for _, j in ipairs(joysticks) do
            if j:isConnected() then
                activeJoystick = j
                return activeJoystick
            end
        end
    end
    activeJoystick = nil
    return nil
end

local function triangle(phase)
    local p = phase - math.floor(phase)
    if p < 0.25 then
        return 4 * p
    elseif p < 0.75 then
        return 2 - 4 * p
    else
        return 4 * p - 4
    end
end

local function configureMixWithSystem()
    if mixWithSystemConfigured then return end
    if love.audio and love.audio.setMixWithSystem then
        local ok = pcall(love.audio.setMixWithSystem, true)
        if ok then
            mixWithSystemConfigured = true
        end
    end
end

local function releaseSource(src)
    if not src then return end
    pcall(function() src:stop() end)
    pcall(function() src:release() end)
end

local function ensureSoundDataSource(src, data, vol)
    if not data then return src end
    if src then
        local ok = pcall(function() return src:isPlaying() end)
        if ok then return src end
        pcall(function() src:release() end)
    end
    local ok_new, created = pcall(love.audio.newSource, data)
    if ok_new and created then
        pcall(function() created:setVolume(vol) end)
        return created
    end
    return nil
end

function sound.init()
    configureMixWithSystem()
    enabled = save.loadSound()
    pcall(getJoystick)

    -- Pre-generate sound buffers
    if love.sound and love.audio then
        local sampleRate = 44100

        -- Achievement sound
        local achDuration = 0.6
        local achLength = math.floor(sampleRate * achDuration)
        achSoundData = love.sound.newSoundData(achLength, sampleRate, 16, 1)
        local phase = 0
        for i = 0, achLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.08 then
                freq = 523.25 -- C5
                env = math.exp(-15 * t)
            elseif t < 0.16 then
                freq = 659.25 -- E5
                env = math.exp(-15 * (t - 0.08))
            elseif t < 0.24 then
                freq = 783.99 -- G5
                env = math.exp(-15 * (t - 0.16))
            else
                freq = 1046.50 -- C6
                env = math.exp(-6 * (t - 0.24))
            end
            phase = phase + freq / sampleRate
            local val = triangle(phase) * env * 0.95
            achSoundData:setSample(i, val)
        end
        achSource = love.audio.newSource(achSoundData)
        achSource:setVolume(0.60)

        -- Splash sound
        local success, src = pcall(love.audio.newSource, "assets/sfx/logo_pop.wav", "static")
        if success then
            splashSource = src
            splashSource:setVolume(1.0)
        end

        -- Goose honk sound
        local ok_honk, honk_src = pcall(love.audio.newSource, "assets/sfx/honk.mp3", "static")
        if ok_honk then
            honkSource = honk_src
            honkSource:setVolume(1.0)
        end

        -- Victory sound
        local victoryDuration = 1.0
        local victoryLength = math.floor(sampleRate * victoryDuration)
        victorySoundData = love.sound.newSoundData(victoryLength, sampleRate, 16, 1)
        local vPhase = 0
        for i = 0, victoryLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.07 then
                freq = 523.25 -- C5
                env = math.exp(-15 * t)
            elseif t < 0.14 then
                freq = 659.25 -- E5
                env = math.exp(-15 * (t - 0.07))
            elseif t < 0.21 then
                freq = 783.99 -- G5
                env = math.exp(-15 * (t - 0.14))
            elseif t < 0.28 then
                freq = 1046.50 -- C6
                env = math.exp(-15 * (t - 0.21))
            elseif t < 0.35 then
                freq = 1318.51 -- E6
                env = math.exp(-15 * (t - 0.28))
            elseif t < 0.42 then
                freq = 1567.98 -- G6
                env = math.exp(-15 * (t - 0.35))
            else
                freq = 2093.00 -- C7
                env = math.exp(-5 * (t - 0.42))
            end
            vPhase = vPhase + freq / sampleRate
            local val = triangle(vPhase) * env * 0.95
            victorySoundData:setSample(i, val)
        end
        victorySource = love.audio.newSource(victorySoundData)
        victorySource:setVolume(0.60)

        -- Game over sound
        local gameOverDuration = 0.8
        local gameOverLength = math.floor(sampleRate * gameOverDuration)
        gameOverSoundData = love.sound.newSoundData(gameOverLength, sampleRate, 16, 1)
        local goPhase = 0
        for i = 0, gameOverLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.2 then
                freq = 130.81 -- C3
                env = math.exp(-8 * t)
            elseif t < 0.4 then
                freq = 103.83 -- Ab2
                env = math.exp(-8 * (t - 0.2))
            else
                freq = 87.31 -- F2
                env = math.exp(-4 * (t - 0.4))
            end
            goPhase = goPhase + freq / sampleRate
            local val = triangle(goPhase) * env * 0.95
            gameOverSoundData:setSample(i, val)
        end
        gameOverSource = love.audio.newSource(gameOverSoundData)
        gameOverSource:setVolume(0.60)

        -- Menu hover sound
        local menuMoveDuration = 0.04
        local menuMoveLength = math.floor(sampleRate * menuMoveDuration)
        menuMoveSoundData = love.sound.newSoundData(menuMoveLength, sampleRate, 16, 1)
        local mmPhase = 0
        for i = 0, menuMoveLength - 1 do
            local t = i / sampleRate
            local freq = 600
            local env = math.exp(-75 * t)
            mmPhase = mmPhase + freq / sampleRate
            local val = triangle(mmPhase) * env * 0.95
            menuMoveSoundData:setSample(i, val)
        end
        menuMoveSource = love.audio.newSource(menuMoveSoundData)
        menuMoveSource:setVolume(1.0)

        -- Menu select sound
        local menuSelectDuration = 0.13
        local menuSelectLength = math.floor(sampleRate * menuSelectDuration)
        menuSelectSoundData = love.sound.newSoundData(menuSelectLength, sampleRate, 16, 1)
        local msPhase = 0
        for i = 0, menuSelectLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.05 then
                freq = 1318.51 -- E6
                env = math.exp(-40 * t)
            else
                freq = 1760.00 -- A6
                env = math.exp(-25 * (t - 0.05))
            end
            msPhase = msPhase + freq / sampleRate
            local val = triangle(msPhase) * env * 0.95
            menuSelectSoundData:setSample(i, val)
        end
        menuSelectSource = love.audio.newSource(menuSelectSoundData)
        menuSelectSource:setVolume(0.40)

        -- Menu back sound
        local menuBackDuration = 0.13
        local menuBackLength = math.floor(sampleRate * menuBackDuration)
        menuBackSoundData = love.sound.newSoundData(menuBackLength, sampleRate, 16, 1)
        local mbPhase = 0
        for i = 0, menuBackLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.05 then
                freq = 1567.98 -- G6
                env = math.exp(-40 * t)
            else
                freq = 1174.66 -- D6
                env = math.exp(-25 * (t - 0.05))
            end
            mbPhase = mbPhase + freq / sampleRate
            local val = triangle(mbPhase) * env * 0.95
            menuBackSoundData:setSample(i, val)
        end
        menuBackSource = love.audio.newSource(menuBackSoundData)
        menuBackSource:setVolume(0.40)

        -- Toast chime sound
        local toastDuration = 0.15
        local toastLength = math.floor(sampleRate * toastDuration)
        toastSoundData = love.sound.newSoundData(toastLength, sampleRate, 16, 1)
        local toastPhase = 0
        for i = 0, toastLength - 1 do
            local t = i / sampleRate
            local freq, env
            if t < 0.05 then
                freq = 1760.00 -- A6
                env = math.exp(-40 * t)
            else
                freq = 2093.00 -- C7
                env = math.exp(-25 * (t - 0.05))
            end
            toastPhase = toastPhase + freq / sampleRate
            local val = triangle(toastPhase) * env * 0.95
            toastSoundData:setSample(i, val)
        end
        toastSource = love.audio.newSource(toastSoundData)
        toastSource:setVolume(0.40)

        -- Countdown warning beeps
        local cDuration = 0.08
        local cLength = math.floor(sampleRate * cDuration)
        countdown3SoundData = love.sound.newSoundData(cLength, sampleRate, 16, 1)
        local cPhase3 = 0
        for i = 0, cLength - 1 do
            local t = i / sampleRate
            cPhase3 = cPhase3 + 440.00 / sampleRate
            local env = math.exp(-35 * t)
            local val = triangle(cPhase3) * env * 0.90
            countdown3SoundData:setSample(i, val)
        end
        countdown3Source = love.audio.newSource(countdown3SoundData)
        countdown3Source:setVolume(0.55)

        countdown2SoundData = love.sound.newSoundData(cLength, sampleRate, 16, 1)
        local cPhase2 = 0
        for i = 0, cLength - 1 do
            local t = i / sampleRate
            cPhase2 = cPhase2 + 554.37 / sampleRate
            local env = math.exp(-35 * t)
            local val = triangle(cPhase2) * env * 0.90
            countdown2SoundData:setSample(i, val)
        end
        countdown2Source = love.audio.newSource(countdown2SoundData)
        countdown2Source:setVolume(0.55)

        countdown1SoundData = love.sound.newSoundData(cLength, sampleRate, 16, 1)
        local cPhase1 = 0
        for i = 0, cLength - 1 do
            local t = i / sampleRate
            cPhase1 = cPhase1 + 659.25 / sampleRate
            local env = math.exp(-35 * t)
            local val = triangle(cPhase1) * env * 0.90
            countdown1SoundData:setSample(i, val)
        end
        countdown1Source = love.audio.newSource(countdown1SoundData)
        countdown1Source:setVolume(0.60)
    end

    enabled = save.loadSound()
    bgmEnabled = save.loadMusic()

    sound.initPlaylist()
end

function sound.refreshSources()
    if not love.sound or not love.audio then return end
    pcall(function()
        achSource = ensureSoundDataSource(achSource, achSoundData, 0.60)
        if not splashSource then
            local success, src = pcall(love.audio.newSource, "assets/sfx/logo_pop.wav", "static")
            if success and src then
                splashSource = src
                pcall(function() splashSource:setVolume(1.0) end)
            end
        end
        if not honkSource then
            local ok_honk, honk_src = pcall(love.audio.newSource, "assets/sfx/honk.mp3", "static")
            if ok_honk and honk_src then
                honkSource = honk_src
                pcall(function() honkSource:setVolume(1.0) end)
            end
        end
        victorySource = ensureSoundDataSource(victorySource, victorySoundData, 0.60)
        gameOverSource = ensureSoundDataSource(gameOverSource, gameOverSoundData, 0.60)
        menuMoveSource = ensureSoundDataSource(menuMoveSource, menuMoveSoundData, 1.0)
        menuSelectSource = ensureSoundDataSource(menuSelectSource, menuSelectSoundData, 0.40)
        menuBackSource = ensureSoundDataSource(menuBackSource, menuBackSoundData, 0.40)
        toastSource = ensureSoundDataSource(toastSource, toastSoundData, 0.40)
        countdown3Source = ensureSoundDataSource(countdown3Source, countdown3SoundData, 0.55)
        countdown2Source = ensureSoundDataSource(countdown2Source, countdown2SoundData, 0.55)
        countdown1Source = ensureSoundDataSource(countdown1Source, countdown1SoundData, 0.60)
    end)
end

local BUILTIN_TRACKS = {
    ["all night - roa .mp3"] = true,
    ["beloved - roa.mp3"] = true,
    ["carefree - luke bergs.mp3"] = true,
    ["chillout - audiocoffee.mp3"] = true,
    ["crescent moon - purrple cat.mp3"] = true,
    ["day off - tokyo music walker .mp3"] = true,
    ["downtown glow - ghostrifter official.mp3"] = true,
    ["embrace - roa.mp3"] = true,
    ["golden hour - purrple cat.mp3"] = true,
    ["green tea - purrple cat.mp3"] = true,
    ["heart of the ocean - purrple cat.mp3"] = true,
    ["hope - ghostrifter official.mp3"] = true,
    ["journey - roa.mp3"] = true,
    ["kokua - luke bergs.mp3"] = true,
    ["late at night - sakura girl.mp3"] = true,
    ["lights - sakura girl.mp3"] = true,
    ["missing you - purrple cat.mp3"] = true,
    ["pearl - kirara magic.mp3"] = true,
    ["purple dream - ghostrifter official.mp3"] = true,
    ["summer madness - roa.mp3"] = true,
    ["sunset drive - tokyo music walker.mp3"] = true,
    ["when i was a boy - tokyo music walker.mp3"] = true,
    ["winter magic - roa.mp3"] = true,
}

function sound.initPlaylist(keepSource)
    bgmPlaylist = {}
    if not keepSource then
        currentBgmIdx = 0
        currentBgmSource = nil
    end

    -- Ensure write/save directory path exists for dynamic downloaded tracks
    love.filesystem.createDirectory("assets/music")

    local files = love.filesystem.getDirectoryItems("assets/music")
    for _, file in ipairs(files) do
        local lower = file:lower()
        if lower:match("%.mp3$") or lower:match("%.ogg$") or lower:match("%.wav$") then
            local title, artist
            local stem = file:match("^(.+)%.[^.]+$") or file
            local t_part, a_part = stem:match("^([^-]+)%s*-%s*(.+)$")
            if t_part and a_part then
                title = t_part:gsub("^%s*(.-)%s*$", "%1")
                artist = a_part:gsub("^%s*(.-)%s*$", "%1")
            else
                title = stem
                artist = "Custom Track"
            end

            local is_builtin = BUILTIN_TRACKS[lower] or false

            table.insert(bgmPlaylist, {
                path = "assets/music/" .. file,
                filename = file,
                title = title,
                artist = artist,
                is_custom = not is_builtin
            })
        end
    end

    -- Sort A-Z by title
    table.sort(bgmPlaylist, function(a, b)
        return a.title:lower() < b.title:lower()
    end)

    if not keepSource then
        currentBgmIdx = 0
    end
end

function sound.reloadPlaylist()
    local old_idx = currentBgmIdx
    local old_path = (currentBgmIdx > 0 and bgmPlaylist[currentBgmIdx]) and bgmPlaylist[currentBgmIdx].path or nil
    sound.initPlaylist(true)
    bgmConsecutiveQuickStops = 0
    bgmQuickStopCooldown = 0
    bgmQuickStopPending = false
    bgmLoadRetryTimer = 0
    local found = false
    if old_path then
        for i, t in ipairs(bgmPlaylist) do
            if t.path == old_path then
                currentBgmIdx = i
                found = true
                break
            end
        end
    end
    if found then
        if _G.jukebox_eq_track_id ~= nil then
            _G.jukebox_eq_track_id = currentBgmIdx
        end
        if old_idx ~= currentBgmIdx and old_idx > 0 and _G.jukebox_eq_states then
            local prev_state = _G.jukebox_eq_states[old_idx]
            if prev_state then
                _G.jukebox_eq_states = { [currentBgmIdx] = prev_state }
            end
        end
    elseif old_path then
        if currentBgmSource then
            pcall(function() currentBgmSource:stop() end)
            currentBgmSource = nil
        end
        currentBgmIdx = 0
        bgmPausedByUser = false
        bgmStoppedBySystem = false
        bgmStartDelay = 0
        _G.jukebox_prev_track = nil
        _G.jukebox_eq_track_id = nil
        _G.jukebox_eq_states = {}
    end

    local count = #bgmPlaylist
    local max_sel = math.max(1, count)
    if _G.jukebox_selection then
        _G.jukebox_selection = math.max(1, math.min(max_sel, _G.jukebox_selection))
    end
    if _G.jukebox_anim_sel_idx then
        _G.jukebox_anim_sel_idx = math.max(1, math.min(max_sel, _G.jukebox_anim_sel_idx))
    end
    if _G.jukebox_target_scroll then
        _G.jukebox_target_scroll = math.max(0, math.min(math.max(0, count - 1), _G.jukebox_target_scroll))
    end
    if _G.jukebox_scroll_offset then
        _G.jukebox_scroll_offset = math.max(0, math.min(math.max(0, count - 1), _G.jukebox_scroll_offset))
    end
    return count
end

function sound.getPlaylist()
    return bgmPlaylist
end

local server_ip = nil
local server_port = 8048
local server_requested_port = 8048
local server_process_running = false
local server_active_ip = nil
local server_active_port = 8048
local last_server_start_time = 0
local qr_image = nil
local qr_image_url = nil
local last_qr_check = 0

local last_ip_check = 0
local cached_wifi_ip = nil
local cached_has_wifi = false
local wifi_fail_count = 0

local function is_valid_lan_ip(ip)
    if not ip or type(ip) ~= "string" or ip == "" then return false end
    local o1, o2, o3, o4 = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if not (o1 and o2 and o3 and o4) then return false end
    o1, o2, o3, o4 = tonumber(o1), tonumber(o2), tonumber(o3), tonumber(o4)
    if not (o1 and o2 and o3 and o4) then return false end
    if o1 > 255 or o2 > 255 or o3 > 255 or o4 > 255 then return false end
    if o1 == 0 and o2 == 0 and o3 == 0 and o4 == 0 then return false end
    if o1 == 127 then return false end
    if o1 == 169 and o2 == 254 then return false end
    if o1 == 192 and o2 == 168 and o3 == 7 and o4 == 1 then return false end -- ArkOS usb gadget
    return true
end

function sound.isValidLanIp(ip)
    return is_valid_lan_ip(ip)
end

function sound.getWebServerPort()
    if server_process_running and server_active_port then
        return tonumber(server_active_port) or 8048
    end
    return tonumber(server_port) or 8048
end

function sound.getWebServerUrl()
    local port = sound.getWebServerPort()
    if server_ip and is_valid_lan_ip(server_ip) then
        return string.format("http://%s:%d", server_ip, port)
    end
    local ok_wifi, ip = sound.has_wifi()
    if ok_wifi and ip then
        return string.format("http://%s:%d", ip, port)
    end
    return nil
end

local function is_gadget_iface(iface)
    if not iface then return true end
    iface = iface:lower()
    return iface:match("^lo") or iface:match("^usb") or iface:match("^rndis") or iface:match("^dummy")
end

function sound.getQrImage(expected_url)
    local active_port = sound.getWebServerPort()
    if not expected_url then
        if server_ip and is_valid_lan_ip(server_ip) then
            expected_url = string.format("http://%s:%d", server_ip, active_port)
        else
            local ok_wifi, ip = sound.has_wifi()
            if ok_wifi and ip then
                expected_url = string.format("http://%s:%d", ip, active_port)
            end
        end
    end

    if not expected_url then
        return nil
    end

    local exp_ip, exp_port = expected_url:match("^https?://([^:/]+):?(%d*)/?")
    exp_port = (exp_port and exp_port ~= "") and (tonumber(exp_port) or active_port) or active_port

    -- Restart server if IP changed, modal needs server started, or an explicit new port differs from both bound and requested fallback port
    local now = love and love.timer and love.timer.getTime and love.timer.getTime() or os.clock()
    if exp_ip and is_valid_lan_ip(exp_ip) then
        local needs_restart = false
        if server_process_running then
            local port_mismatch = tonumber(server_active_port) ~= tonumber(exp_port) and tonumber(server_requested_port) ~= tonumber(exp_port)
            if server_active_ip ~= exp_ip or port_mismatch then
                needs_restart = true
            end
        elseif not server_process_running and _G.jukebox_web_modal then
            needs_restart = true
        end

        if needs_restart and (now - last_server_start_time > 1.2) then
            sound.startWebServer(exp_port)
            if qr_image then
                return qr_image
            end
        end
    end

    if qr_image and qr_image_url == expected_url then
        return qr_image
    end

    if qr_image and qr_image_url ~= expected_url then
        qr_image = nil
        qr_image_url = nil
    end

    -- In-memory QR code generator
    local ok_jws, jws = pcall(require, "scripts.jukebox_web_server")
    if ok_jws and jws and jws.getQrImage then
        local img = jws.getQrImage(expected_url)
        if img then
            qr_image = img
            qr_image_url = expected_url
            return img
        end
    end

    return qr_image
end

function sound.get_ip_address(force_refresh, allow_shell)
    if not force_refresh and server_ip and is_valid_lan_ip(server_ip) then
        return server_ip
    end

    -- Fast non-blocking kernel UDP route probe without DNS queries
    local ok_sock, socket = pcall(require, "socket")
    if ok_sock and socket and socket.udp then
        local u = socket.udp()
        if u then
            pcall(function() u:settimeout(0) end)
            local ok_peer = pcall(function() u:setpeername("8.8.8.8", 80) end)
            if ok_peer then
                local ip = u:getsockname()
                pcall(function() u:close() end)
                if is_valid_lan_ip(ip) then
                    server_ip = ip
                    return ip
                end
            else
                pcall(function() u:close() end)
            end
        end
    end

    -- Only spawn shell interface probes on explicit forced checks to avoid periodic offline stutters
    if allow_shell then
        local h_all = io.popen("ip -4 -o addr show 2>/dev/null")
        if h_all then
            local res = h_all:read("*a")
            h_all:close()
            if res then
                for line in res:gmatch("[^\r\n]+") do
                    local iface, ip = line:match("%d+:%s+([%w%-_]+)%s+inet%s+(%d+%.%d+%.%d+%.%d+)")
                    if iface and ip and not is_gadget_iface(iface) and is_valid_lan_ip(ip) then
                        server_ip = ip
                        return ip
                    end
                end
            end
        end

        local h2 = io.popen("hostname -I 2>/dev/null")
        if h2 then
            local res = h2:read("*a")
            h2:close()
            if res then
                for token in res:gmatch("%S+") do
                    if is_valid_lan_ip(token) and token ~= "192.168.7.1" then
                        server_ip = token
                        return token
                    end
                end
            end
        end
    end

    server_ip = "127.0.0.1"
    return "127.0.0.1"
end

function sound.has_wifi(force)
    local now = love and love.timer and love.timer.getTime and love.timer.getTime() or os.clock()
    if not force and (now - last_ip_check < 3.0) then
        return cached_has_wifi, cached_wifi_ip
    end
    last_ip_check = now
    local ip = sound.get_ip_address(true, force == true)
    if not is_valid_lan_ip(ip) then
        -- Allow one transient miss while running, then recheck in 1s before tearing down
        if not force and cached_has_wifi and cached_wifi_ip and server_process_running and wifi_fail_count < 1 then
            wifi_fail_count = wifi_fail_count + 1
            last_ip_check = now - 2.0
            return true, cached_wifi_ip
        end
        wifi_fail_count = 0
        cached_has_wifi = false
        cached_wifi_ip = nil
        server_ip = "127.0.0.1"
        qr_image = nil
        qr_image_url = nil
        if server_process_running then
            sound.stopWebServer()
        end
        return false, nil
    end
    wifi_fail_count = 0
    cached_has_wifi = true
    cached_wifi_ip = ip
    return true, ip
end

function sound.startWebServer(port)
    port = tonumber(port) or 8048
    server_requested_port = port
    last_server_start_time = love and love.timer and love.timer.getTime and love.timer.getTime() or os.clock()

    local ok_wifi, ip = sound.has_wifi(true)
    if not ok_wifi then
        server_ip = "127.0.0.1"
        server_port = port
        server_active_ip = nil
        server_active_port = port
        server_process_running = false
        qr_image = nil
        qr_image_url = nil
        return "127.0.0.1", port
    end

    local ok_jws, jws = pcall(require, "scripts.jukebox_web_server")
    if ok_jws and jws then
        local ok_start, act_ip, act_port = jws.start(ip, port)
        if ok_start then
            server_process_running = true
            server_ip = act_ip
            server_port = tonumber(act_port or port) or 8048
            server_active_ip = act_ip
            server_active_port = server_port
            local target_url = string.format("http://%s:%d", act_ip, server_active_port)
            if qr_image_url ~= target_url then
                qr_image = nil
                qr_image_url = nil
            end
            sound.getQrImage(target_url)
            return act_ip, server_active_port
        end
    end

    server_process_running = false
    return ip, port
end

function sound.stopWebServer()
    local ok_jws, jws = pcall(require, "scripts.jukebox_web_server")
    if ok_jws and jws then
        jws.stop()
    end
    server_process_running = false
    server_active_ip = nil
    server_active_port = 8048
    server_requested_port = 8048
    server_port = 8048
    return sound.reloadPlaylist()
end

function sound.isWebServerRunning()
    local ok_jws, jws = pcall(require, "scripts.jukebox_web_server")
    if ok_jws and jws and jws.is_running and jws.is_running() then
        return true
    end
    return server_process_running
end


function sound.stopBgm()
    if currentBgmSource then
        releaseSource(currentBgmSource)
        currentBgmSource = nil
    end
    currentBgmVolume = 0.55
    currentBgmIdx = 0
    bgmStartDelay = 0
    bgmStoppedBySystem = false
    bgmPausedByUser = false
    bgmLoadRetryTimer = 0
    bgmPlayStartTime = 0
    bgmConsecutiveQuickStops = 0
    bgmQuickStopCooldown = 0
    bgmQuickStopPending = false
end

function sound.enterJukebox()
    sound.stopBgm()
    _G.jukebox_prev_track = nil
    _G.jukebox_eq_states = {}
    _G.jukebox_energies = {}
    _G.jukebox_peaks = {}
    _G.jukebox_disc_angle = 0
    _G.jukebox_viz_level = 0
    _G.jukebox_viz_stop_time = love.timer.getTime() - 10
    _G.jukebox_card_change_time = 0
    _G.jukebox_selection = 1
    _G.jukebox_scroll_offset = 0
    _G.jukebox_anim_sel_idx = 1
    _G.jukebox_target_scroll = 0
    _G.jukebox_just_opened = true
end

function sound.exitJukebox()
    if server_process_running then
        sound.stopWebServer()
    end
    _G.jukebox_web_modal = false
    local rend = _G.renderer or package.loaded["renderer"]
    if rend and rend.resetJukeboxModalAnim then
        rend.resetJukeboxModalAnim()
    end
    sound.stopBgm()
    _G.jukebox_prev_track = nil
    _G.jukebox_eq_states = {}
    _G.jukebox_energies = {}
    _G.jukebox_peaks = {}
    _G.jukebox_disc_angle = 0
    _G.jukebox_viz_level = 0
    _G.jukebox_card_change_time = 0
end

local function recordJukeboxTrackPlay(track)
    if _G.appState == "JUKEBOX" and _G.stats and track then
        _G.stats.played_bgm_ids = _G.stats.played_bgm_ids or {}
        local key = track.title or track.path or tostring(currentBgmIdx)
        if not _G.stats.played_bgm_ids[key] then
            _G.stats.played_bgm_ids[key] = true
            local count = 0
            for _ in pairs(_G.stats.played_bgm_ids) do count = count + 1 end
            if count >= 5 and _G.unlockAchievement then
                _G.unlockAchievement("ach_melody_maker")
            end
            local save_mod = require("save")
            if save_mod and save_mod.saveStats then save_mod.saveStats(_G.stats) end
        end
    end
end

local function tryLoadAndPlayBgm(start_idx, step_dir, start_delay)
    if not bgmEnabled and _G.appState ~= "JUKEBOX" then return false end
    local count = #bgmPlaylist
    if count == 0 then return false end

    bgmStoppedBySystem = false
    bgmPausedByUser = false

    if currentBgmSource then
        releaseSource(currentBgmSource)
        currentBgmSource = nil
    end

    local dir = (step_dir == -1) and -1 or 1
    local delay = start_delay or 0
    local now = love and love.timer and love.timer.getTime and love.timer.getTime() or 0

    for attempt = 1, count do
        local idx = ((start_idx - 1 + (attempt - 1) * dir) % count) + 1
        local track = bgmPlaylist[idx]
        if track and track.path then
            local success, source = pcall(love.audio.newSource, track.path, "stream")
            if success and source then
                pcall(function() source:setVolume(0.55) end)
                if delay > 0 then
                    currentBgmIdx = idx
                    currentBgmSource = source
                    currentBgmVolume = 0.55
                    bgmStartDelay = delay
                    bgmLoadRetryTimer = 0
                    return true
                else
                    local ok_play, play_res = pcall(function() return source:play() end)
                    local ok_playing, is_playing = pcall(function() return source:isPlaying() end)
                    if ok_play and play_res ~= false and (not ok_playing or is_playing ~= false) then
                        currentBgmIdx = idx
                        currentBgmSource = source
                        currentBgmVolume = 0.55
                        bgmStartDelay = 0
                        bgmLoadRetryTimer = 0
                        bgmPlayStartTime = now
                        _G.jukebox_card_change_time = now
                        recordJukeboxTrackPlay(track)
                        return true
                    end
                    releaseSource(source)
                end
            end
            print("Failed to load music track: " .. tostring(track.path))
        end
    end

    currentBgmIdx = 0
    currentBgmSource = nil
    bgmStartDelay = 0
    bgmLoadRetryTimer = 1.5
    bgmConsecutiveQuickStops = 0
    return false
end

function sound.startFreshGameBgm()
    if #bgmPlaylist == 0 then return end
    sound.stopBgm()

    local new_idx = love.math.random(1, #bgmPlaylist)
    if #bgmPlaylist > 1 and new_idx == currentBgmIdx then
        new_idx = (new_idx % #bgmPlaylist) + 1
    end

    tryLoadAndPlayBgm(new_idx, 1, 2.0)
end

function sound.playNextBgm()
    if #bgmPlaylist == 0 then return end

    if currentBgmIdx > 0 and currentBgmIdx <= #bgmPlaylist then
        _G.jukebox_prev_track = bgmPlaylist[currentBgmIdx]
    end

    local next_idx = (currentBgmIdx % #bgmPlaylist) + 1
    tryLoadAndPlayBgm(next_idx, 1, 0)
end

function sound.playPrevBgm()
    if #bgmPlaylist == 0 then return end

    if currentBgmIdx > 0 and currentBgmIdx <= #bgmPlaylist then
        _G.jukebox_prev_track = bgmPlaylist[currentBgmIdx]
    end

    local prev_idx = currentBgmIdx - 1
    if prev_idx < 1 then
        prev_idx = #bgmPlaylist
    end
    tryLoadAndPlayBgm(prev_idx, -1, 0)
end

function sound.recoverBgmStream()
    if #bgmPlaylist == 0 or currentBgmIdx < 1 or currentBgmIdx > #bgmPlaylist then
        if _G.appState == "GAME" then
            sound.startFreshGameBgm()
        end
        return
    end

    local track = bgmPlaylist[currentBgmIdx]
    local savedPos = 0
    if currentBgmSource then
        pcall(function()
            savedPos = currentBgmSource:tell("seconds") or 0
        end)
        releaseSource(currentBgmSource)
        currentBgmSource = nil
    end

    local success, source = pcall(love.audio.newSource, track.path, "stream")
    if success and source then
        currentBgmSource = source
        currentBgmVolume = 0.55
        pcall(function() currentBgmSource:setVolume(0.55) end)
        if savedPos and savedPos > 0 then
            pcall(function() currentBgmSource:seek(savedPos, "seconds") end)
        end
        local ok_play, play_res = pcall(function() return currentBgmSource:play() end)
        if not ok_play or play_res == false then
            pcall(function()
                currentBgmSource:seek(0, "seconds")
                currentBgmSource:play()
            end)
        end
        bgmStartDelay = 0
        bgmStoppedBySystem = false
        bgmPlayStartTime = love and love.timer and love.timer.getTime and love.timer.getTime() or 0
    else
        sound.playNextBgm()
    end
end

function sound.stopVibration()
    pcall(function()
        if love.system and love.system.vibrate then
            love.system.vibrate(0)
        end
    end)
    if love.joystick then
        pcall(function()
            local joysticks = love.joystick.getJoysticks()
            for _, j in ipairs(joysticks) do
                if j:isConnected() and j:isVibrationSupported() then
                    j:setVibration(0, 0)
                end
            end
        end)
    end
end

function sound.onPause()
    if currentBgmSource then
        local ok, playing = pcall(function() return currentBgmSource:isPlaying() end)
        if ok and playing then
            bgmStoppedBySystem = true
            pcall(function() currentBgmSource:pause() end)
        end
    end
    if love.audio and love.audio.pause then
        pcall(love.audio.pause)
    end
    sound.stopVibration()
end

function sound.onResume()
    configureMixWithSystem()

    sound.refreshSources()

    local in_game = _G.appState == "GAME"
    local in_jukebox = _G.appState == "JUKEBOX"
    local allowed = (sound.isBgmEnabled() and in_game) or in_jukebox

    if allowed and not bgmPausedByUser then
        if bgmStoppedBySystem then
            bgmStoppedBySystem = false
            if currentBgmSource then
                local ok_playing, is_playing = pcall(function() return currentBgmSource:isPlaying() end)
                if not (ok_playing and is_playing) then
                    -- Source:isPaused was removed in LOVE 11.x so resume paused memory stream directly first
                    local play_ok, play_res = pcall(function() return currentBgmSource:play() end)
                    local ok_after, is_playing_after = false, false
                    if play_ok and play_res ~= false then
                        ok_after, is_playing_after = pcall(function() return currentBgmSource:isPlaying() end)
                    end
                    if not (play_ok and play_res ~= false and ok_after and is_playing_after) then
                        sound.recoverBgmStream()
                    end
                end
            elseif in_game then
                sound.startFreshGameBgm()
            end
        else
            if currentBgmSource then
                if bgmStartDelay == 0 then
                    local ok, playing = pcall(function() return currentBgmSource:isPlaying() end)
                    if not ok or not playing then
                        sound.playNextBgm()
                    end
                end
            elseif in_game and bgmStartDelay == 0 and bgmLoadRetryTimer == 0 then
                sound.startFreshGameBgm()
            end
        end
    end
end

function sound.update(dt)
    if server_process_running then
        local jws = package.loaded["scripts.jukebox_web_server"]
        if jws and jws.is_running and jws.is_running() then
            jws.update(sound)
        end
    end

    local in_game    = _G.appState == "GAME"
    local in_jukebox = _G.appState == "JUKEBOX"
    local allowed    = (sound.isBgmEnabled() and in_game) or in_jukebox

    -- Stop music on screen transition
    if not allowed then
        if currentBgmSource then
            releaseSource(currentBgmSource)
            currentBgmSource = nil
            currentBgmIdx = 0
            currentBgmVolume = 0.55
            bgmPausedByUser = false
        end
        return
    end

    -- If paused by system or user do not process playback logic
    if bgmStoppedBySystem or bgmPausedByUser then
        return
    end

    if bgmLoadRetryTimer > 0 then
        bgmLoadRetryTimer = math.max(0, bgmLoadRetryTimer - dt)
    end
    if bgmQuickStopCooldown > 0 then
        bgmQuickStopCooldown = math.max(0, bgmQuickStopCooldown - dt)
        if bgmQuickStopCooldown == 0 and bgmQuickStopPending then
            bgmQuickStopPending = false
            sound.playNextBgm()
            if in_jukebox and currentBgmIdx > 0 then
                _G.jukebox_selection = currentBgmIdx
            end
            return
        end
    end

    -- Handle start delay
    if bgmStartDelay > 0 then
        bgmStartDelay = math.max(0, bgmStartDelay - dt)
        if bgmStartDelay == 0 and currentBgmSource and not bgmPausedByUser and not bgmStoppedBySystem then
            local ok_play, play_res = pcall(function() return currentBgmSource:play() end)
            local ok_ip, ip = pcall(function() return currentBgmSource:isPlaying() end)
            local now = love.timer.getTime()
            if ok_play and play_res ~= false and (not ok_ip or ip ~= false) then
                bgmPlayStartTime = now
                _G.jukebox_card_change_time = now
            else
                pcall(function() currentBgmSource:stop() end)
                currentBgmSource = nil
                bgmConsecutiveQuickStops = bgmConsecutiveQuickStops + 1
                if bgmConsecutiveQuickStops < #bgmPlaylist then
                    sound.playNextBgm()
                else
                    currentBgmIdx = 0
                    bgmLoadRetryTimer = 1.5
                    bgmConsecutiveQuickStops = 0
                end
            end
        end
    end

    -- Update ducking timer
    if duckTimer > 0 then
        duckTimer = math.max(0, duckTimer - dt)
    end

    -- Update BGM volume only when ducking or fading to avoid per-frame OpenAL lock contention
    local ok_playing, is_playing = false, false
    if currentBgmSource then
        ok_playing, is_playing = pcall(function() return currentBgmSource:isPlaying() end)
        if ok_playing and is_playing then
            local targetVol = (duckTimer > 0) and 0.12 or 0.55
            if math.abs(currentBgmVolume - targetVol) > 0.001 then
                local newVol
                if math.abs(currentBgmVolume - targetVol) > 0.01 then
                    local speed = (targetVol < currentBgmVolume) and 4 or 2
                    newVol = currentBgmVolume + (targetVol - currentBgmVolume) * math.min(1.0, speed * dt)
                else
                    newVol = targetVol
                end
                local ok_set = pcall(function() currentBgmSource:setVolume(newVol) end)
                if ok_set then
                    currentBgmVolume = newVol
                end
            end
        end
    end

    if #bgmPlaylist == 0 then return end

    if bgmQuickStopPending then return end

    if currentBgmSource then
        if (not ok_playing or not is_playing) and bgmStartDelay == 0 and not bgmPausedByUser and not bgmStoppedBySystem then
            local now = love.timer.getTime()
            local elapsed = now - (bgmPlayStartTime or now)
            if elapsed < 0.25 then
                bgmConsecutiveQuickStops = bgmConsecutiveQuickStops + 1
            else
                bgmConsecutiveQuickStops = 0
            end

            if bgmConsecutiveQuickStops >= #bgmPlaylist then
                releaseSource(currentBgmSource)
                currentBgmSource = nil
                currentBgmIdx = 0
                currentBgmVolume = 0.55
                bgmLoadRetryTimer = 1.5
                bgmConsecutiveQuickStops = 0
                bgmQuickStopPending = false
                if in_jukebox then
                    local rend = _G.renderer or package.loaded["renderer"]
                    if rend and rend.showToast then
                        rend.showToast("No playable music tracks")
                    end
                end
            elseif bgmConsecutiveQuickStops >= 2 then
                -- Pause briefly before trying another track when multiple tracks stop right away
                releaseSource(currentBgmSource)
                currentBgmSource = nil
                currentBgmVolume = 0.55
                bgmQuickStopCooldown = 0.25
                bgmQuickStopPending = true
            else
                sound.playNextBgm()
                if in_jukebox and currentBgmIdx > 0 then
                    _G.jukebox_selection = currentBgmIdx
                end
            end
        end
    elseif in_game and bgmStartDelay == 0 and bgmLoadRetryTimer == 0 and not bgmPausedByUser and not bgmStoppedBySystem then
        sound.startFreshGameBgm()
    end
end

function sound.isBgmEnabled()
    return bgmEnabled
end

function sound.toggleBgm()
    bgmEnabled = not bgmEnabled
    save.saveMusic(bgmEnabled)
    if not bgmEnabled then
        if currentBgmSource then
            pcall(function() currentBgmSource:pause() end)
        end
    else
        -- Only start playing immediately if we are currently in the gameplay screen
        if _G.appState == "GAME" then
            local ok_ip, is_playing = false, false
            if currentBgmSource then
                ok_ip, is_playing = pcall(function() return currentBgmSource:isPlaying() end)
            end
            if not currentBgmSource or not (ok_ip and is_playing) then
                sound.playNextBgm()
            end
        end
    end
end

function sound.getCurrentTrack()
    if (not bgmEnabled and _G.appState ~= "JUKEBOX") or #bgmPlaylist == 0 or currentBgmIdx == 0 or bgmStartDelay > 0 then
        return nil
    end
    return bgmPlaylist[currentBgmIdx]
end

function sound.getBgmPlaylist()
    return bgmPlaylist
end

function sound.getCurrentBgmIndex()
    return currentBgmIdx
end

function sound.playBgmIndex(idx)
    if #bgmPlaylist == 0 then return end
    idx = math.max(1, math.min(#bgmPlaylist, idx))
    local actual_prev = (currentBgmIdx > 0 and currentBgmIdx <= #bgmPlaylist) and bgmPlaylist[currentBgmIdx] or _G.jukebox_prev_track
    bgmConsecutiveQuickStops = 0
    bgmQuickStopCooldown = 0
    bgmQuickStopPending = false
    if tryLoadAndPlayBgm(idx, 1, 0) then
        _G.jukebox_prev_track = actual_prev
        if _G.appState == "JUKEBOX" and currentBgmIdx > 0 then
            _G.jukebox_selection = currentBgmIdx
        end
    else
        local rend = _G.renderer or package.loaded["renderer"]
        if rend and rend.showToast then
            rend.showToast("Failed to play track")
        end
    end
end

function sound.getBgmProgress()
    if not currentBgmSource then return 0, 0 end
    local ok_pos, pos = pcall(function() return currentBgmSource:tell("seconds") end)
    local ok_dur, dur = pcall(function() return currentBgmSource:getDuration("seconds") end)
    pos = (ok_pos and type(pos) == "number") and pos or 0
    dur = (ok_dur and type(dur) == "number" and dur > 0) and dur or 0
    return pos, dur
end

function sound.isBgmPlaying()
    if not currentBgmSource then return false end
    local ok, playing = pcall(function() return currentBgmSource:isPlaying() end)
    return ok and playing == true
end

function sound.seekBgm(offsetSeconds)
    if not currentBgmSource then return false end
    local ok_pos, pos = pcall(function() return currentBgmSource:tell("seconds") end)
    local ok_dur, dur = pcall(function() return currentBgmSource:getDuration("seconds") end)
    if ok_pos and ok_dur and type(pos) == "number" and type(dur) == "number" and dur > 0 then
        local new_pos = math.max(0, math.min(dur - 0.5, pos + offsetSeconds))
        local ok_seek = pcall(function() currentBgmSource:seek(new_pos, "seconds") end)
        return ok_seek
    end
    return false
end

function sound.toggleBgmPause()
    if not currentBgmSource then return end
    local ok_ip, is_playing = pcall(function() return currentBgmSource:isPlaying() end)
    if ok_ip and is_playing then
        pcall(function() currentBgmSource:pause() end)
        bgmPausedByUser = true
    else
        local ok_play, play_res = pcall(function() return currentBgmSource:play() end)
        local ok_after, is_playing_after = false, false
        if ok_play and play_res ~= false then
            ok_after, is_playing_after = pcall(function() return currentBgmSource:isPlaying() end)
        end
        if ok_play and play_res ~= false and ok_after and is_playing_after then
            bgmPausedByUser = false
            bgmPlayStartTime = love and love.timer and love.timer.getTime and love.timer.getTime() or 0
        else
            bgmPausedByUser = false
            sound.recoverBgmStream()
        end
    end
end

function sound.isEnabled()
    return enabled
end

function sound.toggle()
    enabled = not enabled
    save.saveSound(enabled)
end

function sound.playAchievement()
    if enabled then
        local ok = false
        if achSource then
            ok = pcall(function()
                achSource:seek(0)
                achSource:play()
            end)
        end
        if not ok and achSoundData and love.audio then
            pcall(function()
                achSource = love.audio.newSource(achSoundData)
                achSource:setVolume(0.60)
                achSource:play()
            end)
        end
        duckTimer = 1.5 -- Duck BGM for achievement sound
    end
    sound.vibrate(0.15)
end

local function playAudioFileSfx(cached, path)
    if cached then
        local ok = pcall(function()
            cached:seek(0)
            cached:play()
        end)
        if ok then return cached end
    end
    if love.audio then
        local loaded = nil
        pcall(function()
            local s, src = pcall(love.audio.newSource, path, "static")
            if s and src then
                src:setVolume(1.0)
                src:play()
                loaded = src
            end
        end)
        return loaded or cached
    end
    return cached
end

function sound.playSplash()
    if enabled then
        splashSource = playAudioFileSfx(splashSource, "assets/sfx/logo_pop.wav")
    end
end

function sound.stopSplash()
    if splashSource then
        pcall(function() splashSource:stop() end)
    end
end

function sound.playGooseHonk()
    if enabled then
        honkSource = playAudioFileSfx(honkSource, "assets/sfx/honk.mp3")
        duckTimer = 1.0
    end
end

function sound.playVictory()
    if enabled then
        local ok = false
        if victorySource then
            ok = pcall(function()
                victorySource:seek(0)
                victorySource:play()
            end)
        end
        if not ok and victorySoundData and love.audio then
            pcall(function()
                victorySource = love.audio.newSource(victorySoundData)
                victorySource:setVolume(0.60)
                victorySource:play()
            end)
        end
        duckTimer = 2.0 -- Duck BGM for victory sound
    end
    sound.vibrate(0.4)
end

function sound.playGameOver()
    if enabled then
        local ok = false
        if gameOverSource then
            ok = pcall(function()
                gameOverSource:seek(0)
                gameOverSource:play()
            end)
        end
        if not ok and gameOverSoundData and love.audio then
            pcall(function()
                gameOverSource = love.audio.newSource(gameOverSoundData)
                gameOverSource:setVolume(0.60)
                gameOverSource:play()
            end)
        end
        duckTimer = 2.5 -- Duck BGM for game over sound
    end
    sound.vibrate(0.5)
end

function sound.playMenuMove()
    if enabled then
        local ok = false
        if menuMoveSource then
            ok = pcall(function()
                menuMoveSource:seek(0)
                menuMoveSource:play()
            end)
        end
        if not ok and menuMoveSoundData and love.audio then
            pcall(function()
                menuMoveSource = love.audio.newSource(menuMoveSoundData)
                menuMoveSource:setVolume(1.0)
                menuMoveSource:play()
            end)
        end
    end
end

function sound.playMenuSelect()
    if enabled then
        local ok = false
        if menuSelectSource then
            ok = pcall(function()
                menuSelectSource:seek(0)
                menuSelectSource:play()
            end)
        end
        if not ok and menuSelectSoundData and love.audio then
            pcall(function()
                menuSelectSource = love.audio.newSource(menuSelectSoundData)
                menuSelectSource:setVolume(0.40)
                menuSelectSource:play()
            end)
        end
    end
end

function sound.playMenuBack()
    if enabled then
        local ok = false
        if menuBackSource then
            ok = pcall(function()
                menuBackSource:seek(0)
                menuBackSource:play()
            end)
        end
        if not ok and menuBackSoundData and love.audio then
            pcall(function()
                menuBackSource = love.audio.newSource(menuBackSoundData)
                menuBackSource:setVolume(0.40)
                menuBackSource:play()
            end)
        end
    end
end

function sound.playToast()
    if enabled then
        local ok = false
        if toastSource then
            ok = pcall(function()
                toastSource:seek(0)
                toastSource:play()
            end)
        end
        if not ok and toastSoundData and love.audio then
            pcall(function()
                toastSource = love.audio.newSource(toastSoundData)
                toastSource:setVolume(0.40)
                toastSource:play()
            end)
        end
    end
end

function sound.playCountdown(secondsLeft)
    local src = nil
    local dur = 0.045
    local rumble = 0.40
    if secondsLeft == 3 then
        src = countdown3Source
        dur = 0.045
        rumble = 0.40
    elseif secondsLeft == 2 then
        src = countdown2Source
        dur = 0.075
        rumble = 0.65
    elseif secondsLeft == 1 then
        src = countdown1Source
        dur = 0.120
        rumble = 0.90
    end

    if enabled and src then
        pcall(function()
            src:seek(0)
            src:play()
        end)
        duckTimer = 0.25
    end

    if _G.vibration then
        pcall(function()
            if love.system and love.system.vibrate then
                love.system.vibrate(math.max(0.035, dur))
            end
        end)
        if love.joystick then
            local joysticks = love.joystick.getJoysticks()
            for _, j in ipairs(joysticks) do
                if j:isConnected() and j:isVibrationSupported() then
                    j:setVibration(rumble, rumble, dur)
                end
            end
        end
    end
end

function sound.vibrate(duration)
    if not _G.vibration then return end
    local dur = math.max(0.035, duration or 0.1)
    pcall(function()
        if love.system and love.system.vibrate then
            love.system.vibrate(dur)
        end
    end)
    if love.joystick then
        local joysticks = love.joystick.getJoysticks()
        for _, j in ipairs(joysticks) do
            if j:isConnected() and j:isVibrationSupported() then
                j:setVibration(0.6, 0.6, dur)
            end
        end
    end
end
return sound
