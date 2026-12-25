-- Jukebox HTTP server and music manager

local jukebox_web_server = {}

local socket = nil
local ok_sock, sock_lib = pcall(require, "socket")
if ok_sock and sock_lib then
    socket = sock_lib
end

local qrencode = nil
local ok_qr, qr_lib = pcall(require, "scripts.qrencode")
if not ok_qr then
    ok_qr, qr_lib = pcall(function() return dofile("scripts/qrencode.lua") end)
end
if ok_qr and qr_lib then
    qrencode = qr_lib
end

local server = nil
local server_ip = "127.0.0.1"
local server_port = 8048
local requested_port = 8048
local qr_cached_url = nil
local qr_cached_image = nil
local active_clients = {}
local temp_seq = 0

local MAX_ACTIVE_CLIENTS = 16
local MAX_HEADER_BYTES = 16384
local MAX_JSON_BODY_BYTES = 65536
local MAX_UPLOAD_BYTES = 50 * 1024 * 1024
local IO_CHUNK_BYTES = 65536
local TICK_BYTE_BUDGET = 262144
local TICK_TIME_BUDGET = 0.004
local IDLE_HEADER_TIMEOUT = 15.0
local IDLE_TRANSFER_TIMEOUT = 45.0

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

local function now_sec()
    if socket and socket.gettime then
        return socket.gettime()
    end
    if love and love.timer and love.timer.getTime then
        return love.timer.getTime()
    end
    return os.clock()
end

local function next_temp_tag()
    temp_seq = (temp_seq + 1) % 1000000
    return string.format(".jws_tmp_%d_%d", os.time(), temp_seq)
end

local function clean_stem_part(s)
    s = tostring(s or "")
    s = s:gsub("[%z\1-\31<>:\"/\\|?*]", "")
    s = s:gsub("^%s+", ""):gsub("[%s%.]+$", "")
    s = s:gsub("^%.+", "")
    return s
end

local function sanitize_filename(fn, reject_empty)
    if not fn then return reject_empty and nil or "custom_track.mp3" end
    fn = fn:match("([^/\\]+)$") or fn
    local raw_stem, raw_ext = fn:match("^(.*)%.([^.]+)$")
    if raw_ext then
        local stem = clean_stem_part(raw_stem)
        local ext = raw_ext:gsub("[^%w]", ""):lower()
        if ext == "" then ext = "mp3" end
        if stem == "" then
            if reject_empty then return nil end
            stem = "custom_track"
        end
        return stem .. "." .. ext
    end
    local stem = clean_stem_part(fn)
    if stem == "" then
        if reject_empty then return nil end
        return "custom_track.mp3"
    end
    return stem
end

local function utf8_from_codepoint(cp)
    if not cp or cp < 0 then return "" end
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 64), 0x80 + (cp % 64))
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
    elseif cp <= 0x10FFFF then
        return string.char(0xF0 + math.floor(cp / 262144), 0x80 + (math.floor(cp / 4096) % 64), 0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
    end
    return ""
end

local function url_decode(str, decode_plus)
    if not str then return "" end
    if decode_plus then
        str = str:gsub("+", " ")
    end
    return (str:gsub("%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end))
end

local function json_escape_str(str)
    local s = tostring(str or "")
    s = s:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\b', '\\b'):gsub('\f', '\\f'):gsub('\n', '\\n'):gsub('\r', '\\r'):gsub('\t', '\\t')
    s = s:gsub("[%z\1-\31]", function(c)
        return string.format("\\u%04x", string.byte(c))
    end)
    return '"' .. s .. '"'
end

local function json_encode(val)
    local t = type(val)
    if t == "table" then
        local count = 0
        for _ in pairs(val) do count = count + 1 end
        local is_array = (count == #val and count > 0) or (count == 0)

        if is_array then
            local parts = {}
            for i = 1, #val do
                table.insert(parts, json_encode(val[i]))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            local parts = {}
            for k, v in pairs(val) do
                table.insert(parts, json_escape_str(k) .. ":" .. json_encode(v))
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    elseif t == "string" then
        return json_escape_str(val)
    elseif t == "number" or t == "boolean" then
        return tostring(val)
    else
        return "null"
    end
end

local function json_decode_simple(str)
    local obj = {}
    if not str or str == "" then return obj end
    local i = 1
    local len = #str

    local function skip_ws()
        local _, e = str:find("^[ \t\r\n]+", i)
        if e then i = e + 1 end
    end

    local function parse_str()
        if str:sub(i, i) ~= '"' then return nil end
        i = i + 1
        local out = {}
        while i <= len do
            local ch = str:sub(i, i)
            if ch == '"' then
                i = i + 1
                return table.concat(out)
            elseif ch == "\\" then
                local nxt = str:sub(i + 1, i + 1)
                if nxt == '"' or nxt == "\\" or nxt == "/" then
                    table.insert(out, nxt); i = i + 2
                elseif nxt == "n" then
                    table.insert(out, "\n"); i = i + 2
                elseif nxt == "r" then
                    table.insert(out, "\r"); i = i + 2
                elseif nxt == "t" then
                    table.insert(out, "\t"); i = i + 2
                elseif nxt == "b" then
                    table.insert(out, "\b"); i = i + 2
                elseif nxt == "f" then
                    table.insert(out, "\f"); i = i + 2
                elseif nxt == "u" then
                    local hex = str:sub(i + 2, i + 5)
                    local code = tonumber(hex, 16)
                    i = i + 6
                    if code then
                        if code >= 0xD800 and code <= 0xDBFF and str:sub(i, i + 1) == "\\u" then
                            local low = tonumber(str:sub(i + 2, i + 5), 16)
                            if low and low >= 0xDC00 and low <= 0xDFFF then
                                code = 0x10000 + (code - 0xD800) * 1024 + (low - 0xDC00)
                                i = i + 6
                            end
                        end
                        table.insert(out, utf8_from_codepoint(code))
                    end
                else
                    table.insert(out, nxt); i = i + 2
                end
            else
                table.insert(out, ch)
                i = i + 1
            end
        end
        return table.concat(out)
    end

    skip_ws()
    if str:sub(i, i) ~= "{" then return obj end
    i = i + 1
    while i <= len do
        skip_ws()
        if str:sub(i, i) == "}" then break end
        if str:sub(i, i) == "," then i = i + 1; skip_ws() end
        local key = parse_str()
        if not key then break end
        skip_ws()
        if str:sub(i, i) ~= ":" then break end
        i = i + 1
        skip_ws()
        local ch = str:sub(i, i)
        if ch == '"' then
            obj[key] = parse_str()
        elseif str:sub(i, i + 3) == "true" then
            obj[key] = true; i = i + 4
        elseif str:sub(i, i + 4) == "false" then
            obj[key] = false; i = i + 5
        elseif str:sub(i, i + 3) == "null" then
            obj[key] = nil; i = i + 4
        else
            local num_s = str:match("^%-?%d+%.?%d*", i)
            if num_s then
                obj[key] = tonumber(num_s)
                i = i + #num_s
            else
                break
            end
        end
    end
    return obj
end

-- Generate QR image from URL
function jukebox_web_server.getQrImage(url)
    if not url or url == "" then return nil end
    if qr_cached_image and qr_cached_url == url then
        return qr_cached_image
    end

    if not qrencode then
        local ok, lib = pcall(require, "scripts.qrencode")
        if not ok then ok, lib = pcall(function() return dofile("scripts/qrencode.lua") end) end
        if ok and lib then qrencode = lib end
    end

    if not qrencode or not qrencode.qrcode then
        return nil
    end

    local ok, success, matrix = pcall(qrencode.qrcode, url)
    if not ok or not success or type(matrix) ~= "table" or #matrix == 0 then
        return nil
    end

    local size = #matrix
    local scale = 6
    local border = 4
    local dim = (size + border * 2) * scale

    local ok_img, imgData = pcall(love.image.newImageData, dim, dim)
    if not ok_img or not imgData then return nil end

    imgData:mapPixel(function() return 1, 1, 1, 1 end)

    for r = 1, size do
        for c = 1, size do
            if matrix[r][c] > 0 then
                local px = (c - 1 + border) * scale
                local py = (r - 1 + border) * scale
                for y = 0, scale - 1 do
                    for x = 0, scale - 1 do
                        imgData:setPixel(px + x, py + y, 0, 0, 0, 1)
                    end
                end
            end
        end
    end

    local ok_tex, tex = pcall(love.graphics.newImage, imgData)
    if ok_tex and tex then
        qr_cached_url = url
        qr_cached_image = tex
        return tex
    end
    return nil
end

function jukebox_web_server.is_running()
    return server ~= nil
end

function jukebox_web_server.get_port()
    return server_port
end

function jukebox_web_server.get_requested_port()
    return requested_port
end

function jukebox_web_server.start(ip, port)
    port = tonumber(port) or 8048
    if server then
        if server_port == port or requested_port == port then
            if ip and ip ~= "" then
                server_ip = ip
            end
            return true, server_ip, server_port
        end
        jukebox_web_server.stop()
    end

    if not socket then
        local ok, s = pcall(require, "socket")
        if ok and s then socket = s else return false, "LuaSocket not available" end
    end

    requested_port = tonumber(port) or 8048
    local s = socket.bind("*", requested_port)
    if not s then
        s = socket.bind("*", 0) -- fallback to any available port
    end

    if not s then
        return false, "Failed to bind socket"
    end

    s:settimeout(0)
    server = s
    local _, bound_port = s:getsockname()
    server_port = tonumber(bound_port or requested_port) or 8048
    server_ip = ip or "127.0.0.1"

    return true, server_ip, server_port
end

local disk_ffi_init = false
local disk_ffi = nil

local function query_disk_space_ffi(save_dir)
    local ok_ffi, ffi_mod = pcall(require, "ffi")
    if not ok_ffi or not ffi_mod then return nil end
    if not disk_ffi_init then
        disk_ffi_init = true
        pcall(function()
            if ffi_mod.os == "Windows" then
                ffi_mod.cdef[[
                    int GetDiskFreeSpaceExA(const char* lpDirectoryName, unsigned long long* lpFreeBytesAvailable, unsigned long long* lpTotalNumberOfBytes, unsigned long long* lpTotalNumberOfFreeBytes);
                ]]
            else
                ffi_mod.cdef[[
                    struct statvfs {
                        unsigned long f_bsize;
                        unsigned long f_frsize;
                        unsigned long f_blocks;
                        unsigned long f_bfree;
                        unsigned long f_bavail;
                        unsigned long f_files;
                        unsigned long f_ffree;
                        unsigned long f_favail;
                        unsigned long f_fsid;
                        unsigned long f_flag;
                        unsigned long f_namemax;
                        unsigned int __f_spare[6];
                    };
                    int statvfs(const char *path, struct statvfs *buf);
                ]]
            end
            disk_ffi = ffi_mod
        end)
    end
    if not disk_ffi then return nil end
    local info = { total_mb = 0, free_mb = 0 }
    pcall(function()
        if disk_ffi.os == "Windows" then
            local free_avail = disk_ffi.new("unsigned long long[1]")
            local total_bytes = disk_ffi.new("unsigned long long[1]")
            local total_free = disk_ffi.new("unsigned long long[1]")
            if disk_ffi.C.GetDiskFreeSpaceExA(save_dir, free_avail, total_bytes, total_free) ~= 0 then
                info.total_mb = math.floor(tonumber(total_bytes[0]) / 1048576)
                info.free_mb = math.floor(tonumber(free_avail[0]) / 1048576)
            end
        else
            local buf = disk_ffi.new("struct statvfs")
            local res = disk_ffi.C.statvfs(save_dir, buf)
            if res ~= 0 then
                res = disk_ffi.C.statvfs(".", buf)
            end
            if res == 0 then
                local fr = tonumber(buf.f_frsize > 0 and buf.f_frsize or buf.f_bsize)
                info.free_mb = math.floor(tonumber(buf.f_bavail) * fr / 1048576)
                info.total_mb = math.floor(tonumber(buf.f_blocks) * fr / 1048576)
            end
        end
    end)
    return info
end

-- File and storage abstractions supporting streaming I/O across Love and standard Lua
local function get_save_dir()
    if love and love.filesystem and love.filesystem.getSaveDirectory then
        local d = love.filesystem.getSaveDirectory()
        if d and d ~= "" then return d end
    end
    return nil
end

local function ensure_music_dir()
    if love and love.filesystem and love.filesystem.createDirectory then
        pcall(love.filesystem.createDirectory, "assets/music")
    end
end

local function music_exists(rel_name)
    local rel = "assets/music/" .. rel_name
    if love and love.filesystem and love.filesystem.getInfo then
        local ok, info = pcall(love.filesystem.getInfo, rel)
        if ok and info then return true end
    end
    local f = io.open(rel, "rb")
    if f then
        f:close()
        return true
    end
    return false
end

local function music_is_writable_custom(rel_name)
    local rel = "assets/music/" .. rel_name
    if love and love.filesystem then
        local save_dir = get_save_dir()
        if save_dir and love.filesystem.getRealDirectory then
            local ok_rd, rd = pcall(love.filesystem.getRealDirectory, rel)
            if ok_rd and rd then
                return rd == save_dir
            end
        end
        if love.filesystem.getInfo then
            local ok_i, info = pcall(love.filesystem.getInfo, rel)
            return ok_i and info ~= nil
        end
    end
    local f = io.open(rel, "rb")
    if f then
        f:close()
        return true
    end
    return false
end

local function music_remove(rel_name)
    local rel = "assets/music/" .. rel_name
    local removed = false
    if love and love.filesystem and love.filesystem.remove then
        local ok_r, res = pcall(love.filesystem.remove, rel)
        if ok_r and res then
            removed = true
        end
    end
    if not removed then
        local save_dir = get_save_dir()
        if save_dir then
            local ok_os = os.remove(save_dir .. "/" .. rel)
            if ok_os then removed = true end
        end
    end
    if not removed then
        local ok_os = os.remove(rel)
        if ok_os then removed = true end
    end
    return removed
end

local function wrap_love_read_file(lf)
    local sz = lf:getSize() or 0
    return {
        size = sz,
        seek = function(_, pos) return lf:seek(pos) end,
        read = function(_, n) return lf:read(n) end,
        close = function() pcall(function() lf:close() end) end
    }
end

local function wrap_io_read_file(fh)
    local sz = fh:seek("end") or 0
    fh:seek("set", 0)
    return {
        size = sz,
        seek = function(_, pos) return fh:seek("set", pos) end,
        read = function(_, n) return fh:read(n) end,
        close = function() pcall(function() fh:close() end) end
    }
end

local function open_asset_read_stream(candidates)
    if love and love.filesystem and love.filesystem.newFile then
        for _, rel in ipairs(candidates) do
            local ok_nf, lf = pcall(love.filesystem.newFile, rel, "r")
            if ok_nf and lf then
                local opened = false
                pcall(function() opened = lf:isOpen() end)
                if not opened then
                    local ok_o, res = pcall(function() return lf:open("r") end)
                    opened = ok_o and res == true
                end
                if opened then
                    return wrap_love_read_file(lf)
                end
            end
        end
    end
    for _, rel in ipairs(candidates) do
        local f = io.open(rel, "rb")
        if f then
            return wrap_io_read_file(f)
        end
    end
    return nil
end

local function music_open_write(rel_name)
    ensure_music_dir()
    local rel = "assets/music/" .. rel_name
    if love and love.filesystem and love.filesystem.newFile then
        local ok_nf, lf = pcall(love.filesystem.newFile, rel, "w")
        if ok_nf and lf then
            local opened = false
            pcall(function() opened = lf:isOpen() end)
            if not opened then
                local ok_o, res = pcall(function() return lf:open("w") end)
                opened = ok_o and res == true
            end
            if opened then
                return {
                    write = function(_, data) return lf:write(data) end,
                    close = function() pcall(function() lf:close() end) end
                }
            end
        end
    end
    local save_dir = get_save_dir()
    local target = save_dir and (save_dir .. "/" .. rel) or rel
    local f = io.open(target, "wb")
    if not f and save_dir then
        f = io.open(rel, "wb")
    end
    if f then
        return {
            write = function(_, data) return f:write(data) ~= nil end,
            close = function() pcall(function() f:close() end) end
        }
    end
    return nil
end

local function stream_copy_file(src_name, dst_name)
    local reader = open_asset_read_stream({ "assets/music/" .. src_name })
    if not reader then return false end
    local writer = music_open_write(dst_name)
    if not writer then
        reader:close()
        return false
    end
    local ok_all = true
    local remaining = reader.size or 0
    if remaining == 0 then
        -- Empty file copy
        writer:close()
        reader:close()
        return true
    end
    while remaining > 0 do
        local chunk = reader:read(math.min(remaining, IO_CHUNK_BYTES))
        if not chunk or #chunk == 0 then
            ok_all = false
            break
        end
        if not writer:write(chunk) then
            ok_all = false
            break
        end
        remaining = remaining - #chunk
    end
    writer:close()
    reader:close()
    if not ok_all then
        music_remove(dst_name)
    end
    return ok_all
end

local function music_commit_temp(tmp_name, final_name)
    if tmp_name == final_name then return true end
    local save_dir = get_save_dir()
    local src_rel = "assets/music/" .. tmp_name
    local dst_rel = "assets/music/" .. final_name
    local src_full = save_dir and (save_dir .. "/" .. src_rel) or src_rel
    local dst_full = save_dir and (save_dir .. "/" .. dst_rel) or dst_rel
    os.remove(dst_full)
    local ok_ren = os.rename(src_full, dst_full)
    if ok_ren then
        return true
    end
    local copied = stream_copy_file(tmp_name, final_name)
    music_remove(tmp_name)
    return copied
end

local function music_rename(old_name, new_name)
    if old_name == new_name then return true end
    local save_dir = get_save_dir()
    local tmp_name = next_temp_tag() .. "_" .. old_name
    local old_full = save_dir and (save_dir .. "/assets/music/" .. old_name) or ("assets/music/" .. old_name)
    local tmp_full = save_dir and (save_dir .. "/assets/music/" .. tmp_name) or ("assets/music/" .. tmp_name)
    local new_full = save_dir and (save_dir .. "/assets/music/" .. new_name) or ("assets/music/" .. new_name)

    -- Two-step rename handles case-only renames identically on both case-sensitive Linux/Android and FAT32/Windows
    if os.rename(old_full, tmp_full) then
        if os.rename(tmp_full, new_full) then
            return true
        end
        os.rename(tmp_full, old_full)
    end

    if stream_copy_file(old_name, tmp_name) then
        music_remove(old_name)
        if stream_copy_file(tmp_name, new_name) then
            music_remove(tmp_name)
            return true
        end
        stream_copy_file(tmp_name, old_name)
        music_remove(tmp_name)
    end
    return false
end

local function resolve_upload_filename(fn, pending_set)
    local low = fn:lower()
    local stem, ext = fn:match("^(.+)%.([^.]+)$")
    if not stem then
        stem = fn
        ext = "mp3"
    end
    local function is_taken(name)
        local nl = name:lower()
        if BUILTIN_TRACKS[nl] then return true end
        if pending_set and pending_set[nl] then return true end
        if music_exists(name) then return true end
        return false
    end
    if not is_taken(fn) then
        return fn
    end
    if BUILTIN_TRACKS[low] then
        local candidate = string.format("%s (Custom).%s", stem, ext)
        local n = 2
        while is_taken(candidate) do
            candidate = string.format("%s (Custom %d).%s", stem, n, ext)
            n = n + 1
        end
        return candidate
    end
    local n = 2
    local candidate = string.format("%s (%d).%s", stem, n, ext)
    while is_taken(candidate) do
        n = n + 1
        candidate = string.format("%s (%d).%s", stem, n, ext)
    end
    return candidate
end

local function build_http_headers(status_code, content_type, content_len, extra_headers)
    local status_text = "OK"
    if status_code == 206 then status_text = "Partial Content"
    elseif status_code == 400 then status_text = "Bad Request"
    elseif status_code == 403 then status_text = "Forbidden"
    elseif status_code == 404 then status_text = "Not Found"
    elseif status_code == 409 then status_text = "Conflict"
    elseif status_code == 413 then status_text = "Payload Too Large"
    elseif status_code == 416 then status_text = "Range Not Satisfiable"
    elseif status_code == 500 then status_text = "Internal Server Error"
    end

    local headers = {
        string.format("HTTP/1.1 %d %s", status_code, status_text),
        "Access-Control-Allow-Origin: *",
        "Access-Control-Allow-Methods: GET, HEAD, POST, OPTIONS",
        "Access-Control-Allow-Headers: Content-Type, Range",
        string.format("Content-Type: %s", content_type or "text/plain"),
        string.format("Content-Length: %d", content_len or 0),
        "Connection: close"
    }

    if extra_headers then
        for _, h in ipairs(extra_headers) do
            table.insert(headers, h)
        end
    end

    table.insert(headers, "\r\n")
    return table.concat(headers, "\r\n")
end

local function queue_response(c, status_code, content_type, body, extra_headers, skip_body)
    local hdr_str = build_http_headers(status_code, content_type, body and #body or 0, extra_headers)
    if skip_body or not body or #body == 0 then
        c.send_buf = hdr_str
    else
        c.send_buf = hdr_str .. body
    end
    c.send_pos = 0
    c.state = "send_buf"
end

local function queue_stream_response(c, status_code, mime, fh, start_b, len_b, extra_headers, skip_body)
    local hdr_str = build_http_headers(status_code, mime, len_b, extra_headers)
    if skip_body or len_b <= 0 then
        if fh then fh:close() end
        c.send_buf = hdr_str
        c.send_pos = 0
        c.state = "send_buf"
        return
    end
    fh:seek(start_b)
    c.read_file = fh
    c.stream_hdr = hdr_str
    c.stream_hdr_pos = 0
    c.stream_remaining = len_b
    c.stream_chunk = nil
    c.stream_chunk_pos = 0
    c.state = "send_stream"
end

local function cleanup_client_uploads(c)
    if c.mp_file then
        pcall(function() c.mp_file:close() end)
        c.mp_file = nil
    end
    if c.mp_tmp_name then
        pcall(music_remove, c.mp_tmp_name)
        c.mp_tmp_name = nil
    end
end

local function close_client(c)
    if c.closed then return end
    c.closed = true
    cleanup_client_uploads(c)
    if c.read_file then
        pcall(function() c.read_file:close() end)
        c.read_file = nil
    end
    if c.client then
        pcall(function() c.client:close() end)
        c.client = nil
    end
end

function jukebox_web_server.stop()
    for i = #active_clients, 1, -1 do
        close_client(active_clients[i])
        active_clients[i] = nil
    end
    if server then
        pcall(function() server:close() end)
        server = nil
    end
    qr_cached_url = nil
    qr_cached_image = nil
end

local function dispatch_request(c, sound_module)
    local method = c.method
    local path = c.path
    local headers = c.headers

    if method == "OPTIONS" then
        queue_response(c, 200, "text/plain", "")
        return
    end

    -- 1. Dashboard: GET / or /index.html
    if path == "/" or path == "/index.html" then
        local html = nil
        if love and love.filesystem then
            local ok, data = pcall(love.filesystem.read, "scripts/jukebox_web.html")
            if ok and data then html = data end
        end
        if not html then
            local f = io.open("scripts/jukebox_web.html", "r")
            if f then html = f:read("*a"); f:close() end
        end

        if html then
            local t_theme = _G.theme or "light"
            local payload = (renderer and renderer.getWebThemePayload) and renderer.getWebThemePayload(t_theme) or {
                theme = t_theme,
                name = (renderer and renderer.getThemeDisplayName) and renderer.getThemeDisplayName(t_theme, false) or t_theme,
            }
            payload.timestamp = os.time()
            local t_name = payload.name or t_theme
            local payload_json = json_encode(payload)
            html = html:gsub("__DEVICE_IP__", function() return string.format("%s:%d", server_ip, server_port) end)
            html = html:gsub("__INITIAL_THEME__", function() return t_theme end)
            html = html:gsub("__INITIAL_THEME_NAME__", function() return t_name end)
            html = html:gsub("__INITIAL_THEME_DATA__", function() return payload_json end)
            queue_response(c, 200, "text/html; charset=utf-8", html)
        else
            queue_response(c, 404, "text/plain", "Jukebox dashboard HTML not found")
        end
        return
    end

    -- 2. Theme info: GET /api/theme
    if path == "/api/theme" then
        local t_theme = _G.theme or "light"
        local payload = (renderer and renderer.getWebThemePayload) and renderer.getWebThemePayload(t_theme) or {
            theme = t_theme,
            name = (renderer and renderer.getThemeDisplayName) and renderer.getThemeDisplayName(t_theme, false) or t_theme,
        }
        payload.timestamp = os.time()
        queue_response(c, 200, "application/json; charset=utf-8", json_encode(payload))
        return
    end

    -- 3. Status info: GET /api/status
    if path == "/api/status" then
        local playlist = sound_module and sound_module.getPlaylist and sound_module.getPlaylist() or {}
        local save_dir = get_save_dir() or "."
        local storage_info = query_disk_space_ffi(save_dir) or { total_mb = 0, free_mb = 0 }
        if storage_info.free_mb <= 0 then
            pcall(function()
                local h = io.popen and (io.popen("df -m '" .. save_dir .. "' 2>/dev/null") or io.popen("df -m . 2>/dev/null"))
                if h then
                    local res = h:read("*a")
                    h:close()
                    if res then
                        local lines = {}
                        for l in res:gmatch("[^\r\n]+") do table.insert(lines, l) end
                        if #lines >= 2 then
                            local t, _, f = lines[2]:match("%S+%s+(%d+)%s+(%d+)%s+(%d+)")
                            if f then
                                storage_info.total_mb = tonumber(t) or 0
                                storage_info.free_mb = tonumber(f) or 0
                            end
                        end
                    end
                end
            end)
        end
        queue_response(c, 200, "application/json; charset=utf-8", json_encode({
            success = true,
            status = "online",
            device_ip = server_ip,
            port = server_port,
            tracks_count = #playlist,
            storage = storage_info
        }))
        return
    end

    -- 4. Tracks listing: GET /api/tracks
    if path == "/api/tracks" then
        local tracks = {}
        if sound_module and sound_module.getPlaylist then
            local pl = sound_module.getPlaylist()
            for _, t in ipairs(pl) do
                local lower = t.filename:lower()
                local is_builtin = BUILTIN_TRACKS[lower] or false
                local is_custom = not is_builtin
                local size = 0
                if love and love.filesystem and love.filesystem.getInfo then
                    local info = love.filesystem.getInfo(t.path)
                    if info and info.size then size = info.size end
                end
                if size == 0 and io and io.open then
                    local f = io.open(t.path, "rb")
                    if not f then f = io.open("assets/music/" .. t.filename, "rb") end
                    if f then
                        size = f:seek("end") or 0
                        f:close()
                    end
                end
                local size_formatted = ""
                if size and size > 0 then
                    if size >= 1048576 then
                        size_formatted = string.format("%.1f MB", size / 1048576)
                    elseif size >= 1024 then
                        size_formatted = string.format("%.0f KB", size / 1024)
                    else
                        size_formatted = string.format("%d B", size)
                    end
                end
                table.insert(tracks, {
                    filename = t.filename,
                    title = t.title or t.filename,
                    artist = t.artist or "Unknown",
                    is_builtin = is_builtin,
                    is_custom = is_custom,
                    size = size,
                    size_formatted = size_formatted
                })
            end
        end
        queue_response(c, 200, "application/json; charset=utf-8", json_encode({
            success = true,
            tracks = tracks
        }))
        return
    end

    -- 5. Audio stream and download endpoints using zero-copy range streaming
    local stream_fn = path:match("^/api/stream/(.+)$") or path:match("^/api/download/(.+)$")
    if stream_fn then
        local is_dl = path:find("^/api/download/") ~= nil
        local safe_name = sanitize_filename(stream_fn)
        local fh = open_asset_read_stream({
            "assets/music/" .. safe_name,
            "gamedata/assets/music/" .. safe_name,
            safe_name
        })
        if not fh then
            queue_response(c, 404, "text/plain", "Audio file not found")
            return
        end

        local total_size = fh.size or 0
        local ext = (safe_name:match("%.([^.]+)$") or "mp3"):lower()
        local mime = "audio/mpeg"
        if ext == "ogg" then mime = "audio/ogg"
        elseif ext == "wav" then mime = "audio/wav" end

        local range_hdr = headers["range"]
        local extra = { "Accept-Ranges: bytes" }
        if is_dl then
            table.insert(extra, string.format('Content-Disposition: attachment; filename="%s"', safe_name))
        end

        local is_head = (method == "HEAD")
        if range_hdr and not is_dl then
            if total_size == 0 then
                fh:close()
                queue_response(c, 416, "text/plain", "", { "Content-Range: bytes */0" }, is_head)
                return
            end
            local start_b, end_b
            local suffix_len = range_hdr:match("bytes=%-(%d+)")
            if suffix_len then
                local n = tonumber(suffix_len) or 0
                if n <= 0 then
                    fh:close()
                    queue_response(c, 416, "text/plain", "", { string.format("Content-Range: bytes */%d", total_size) }, is_head)
                    return
                end
                start_b = math.max(0, total_size - n)
                end_b = total_size - 1
            else
                local s_start, s_end = range_hdr:match("bytes=(%d+)%-(%d*)")
                start_b = tonumber(s_start)
                end_b = tonumber(s_end) or (total_size - 1)
            end
            if not start_b or start_b >= total_size or end_b < start_b then
                fh:close()
                queue_response(c, 416, "text/plain", "", { string.format("Content-Range: bytes */%d", total_size) }, is_head)
                return
            end
            if end_b >= total_size then end_b = total_size - 1 end
            local slice_len = end_b - start_b + 1
            table.insert(extra, string.format("Content-Range: bytes %d-%d/%d", start_b, end_b, total_size))
            queue_stream_response(c, 206, mime, fh, start_b, slice_len, extra, is_head)
        else
            queue_stream_response(c, 200, mime, fh, 0, total_size, extra, is_head)
        end
        return
    end

    -- 6. Font: GET /font/ClearSans-Bold.ttf or /assets/font/ClearSans-Bold.ttf
    if path == "/font/ClearSans-Bold.ttf" or path == "/assets/font/ClearSans-Bold.ttf" then
        local fh = open_asset_read_stream({ "assets/font/ClearSans-Bold.ttf" })
        if fh then
            queue_stream_response(c, 200, "font/ttf", fh, 0, fh.size or 0, { "Cache-Control: public, max-age=31536000, immutable" }, method == "HEAD")
        else
            queue_response(c, 404, "text/plain", "Font not found")
        end
        return
    end

    -- 7. Logo & Favicon
    if path == "/assets/logo/logo_2048.png" or path == "/logo.png" or path == "/favicon.ico" or path == "/favicon.png" then
        local fh = open_asset_read_stream({ "assets/logo/logo_2048.png" })
        if fh then
            queue_stream_response(c, 200, "image/png", fh, 0, fh.size or 0, { "Cache-Control: public, max-age=86400" }, method == "HEAD")
        else
            queue_response(c, 404, "text/plain", "Logo not found")
        end
        return
    end

    -- 8. Streaming File Upload: POST /api/upload
    if method == "POST" and path == "/api/upload" then
        local ct = headers["content-type"] or ""
        local boundary = ct:match('boundary="([^"]+)"') or ct:match("boundary=([^;%s]+)")
        local cl = tonumber(headers["content-length"]) or 0

        if not boundary or cl <= 0 or cl > MAX_UPLOAD_BYTES then
            local status = (cl > MAX_UPLOAD_BYTES) and 413 or 400
            local msg = (cl > MAX_UPLOAD_BYTES) and "Upload exceeds 50 MB limit" or "Invalid upload request"
            queue_response(c, status, "application/json; charset=utf-8", json_encode({ success = false, error = msg }))
            return
        end

        c.mp_remaining = cl
        c.mp_delim = "--" .. boundary
        c.mp_sep = "\r\n--" .. boundary
        c.mp_phase = "find_boundary"
        c.mp_buf = ""
        c.mp_saved = {}
        c.mp_pending_names = {}
        c.mp_bytes_written = 0
        c.mp_expect_done = false
        c.state = "mp_stream"
        return
    end

    -- 9. JSON body POST endpoints: /api/delete and /api/edit_track
    if method == "POST" and (path == "/api/delete" or path == "/api/edit_track") then
        local cl = tonumber(headers["content-length"]) or 0
        if cl <= 0 or cl > MAX_JSON_BODY_BYTES then
            queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Invalid request body" }))
            return
        end
        c.body_remaining = cl
        c.body_chunks = {}
        c.state = "read_json_body"
        return
    end

    -- Fallback 404
    queue_response(c, 404, "text/plain", "Not Found")
end

local function handle_json_post(c, body, sound_module)
    local path = c.path
    local data = json_decode_simple(body)

    if path == "/api/delete" then
        local fn = data.filename
        if not fn or fn == "" then
            queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Filename required" }))
            return
        end

        local safe_name = sanitize_filename(fn)
        if BUILTIN_TRACKS[safe_name:lower()] then
            queue_response(c, 403, "application/json; charset=utf-8", json_encode({ success = false, error = "Built-in tracks cannot be deleted" }))
            return
        end

        if sound_module and sound_module.getCurrentTrack then
            local cur = sound_module.getCurrentTrack()
            if cur and cur.filename == safe_name and sound_module.stopBgm then
                sound_module.stopBgm()
            end
        end

        local removed = music_remove(safe_name)
        if not removed then
            queue_response(c, 404, "application/json; charset=utf-8", json_encode({ success = false, error = string.format("Track '%s' not found", safe_name) }))
            return
        end

        if sound_module and sound_module.reloadPlaylist then
            sound_module.reloadPlaylist()
        end

        queue_response(c, 200, "application/json; charset=utf-8", json_encode({
            success = true,
            message = string.format("Deleted track '%s'", safe_name)
        }))
        return
    end

    if path == "/api/edit_track" then
        local old_fn = data.old_filename
        local title = data.title or ""
        local artist = data.artist or ""
        local explicit_new = data.new_filename or ""

        if not old_fn or old_fn == "" then
            queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Original filename required" }))
            return
        end

        local safe_old = sanitize_filename(old_fn)
        if BUILTIN_TRACKS[safe_old:lower()] then
            queue_response(c, 403, "application/json; charset=utf-8", json_encode({ success = false, error = "Built-in tracks cannot be edited" }))
            return
        end

        if not music_is_writable_custom(safe_old) then
            queue_response(c, 404, "application/json; charset=utf-8", json_encode({ success = false, error = "Original track not found" }))
            return
        end

        local ext = (safe_old:match("%.([^.]+)$") or "mp3"):lower()
        local safe_new
        if explicit_new ~= "" then
            local clean_explicit = sanitize_filename(explicit_new, true)
            if not clean_explicit then
                queue_response(c, 400, "application/json; charset=utf-8", json_encode({
                    success = false,
                    error = "Filename must contain at least one valid character"
                }))
                return
            end
            local exp_ext = clean_explicit:match("%.([^.]+)$")
            if exp_ext then
                local low_ext = exp_ext:lower()
                if low_ext ~= ext and (low_ext == "mp3" or low_ext == "ogg" or low_ext == "wav") then
                    queue_response(c, 400, "application/json; charset=utf-8", json_encode({
                        success = false,
                        error = string.format("Cannot change audio format from .%s to .%s", ext, low_ext)
                    }))
                    return
                elseif low_ext ~= ext then
                    clean_explicit = clean_explicit .. "." .. ext
                end
            else
                clean_explicit = clean_explicit .. "." .. ext
            end
            safe_new = sanitize_filename(clean_explicit, true)
        elseif artist ~= "" then
            local t_clean = clean_stem_part(title)
            local a_clean = clean_stem_part(artist)
            if t_clean == "" and a_clean == "" then
                safe_new = nil
            elseif t_clean == "" then
                safe_new = sanitize_filename(string.format("%s.%s", a_clean, ext), true)
            elseif a_clean == "" then
                safe_new = sanitize_filename(string.format("%s.%s", t_clean, ext), true)
            else
                safe_new = sanitize_filename(string.format("%s - %s.%s", t_clean, a_clean, ext), true)
            end
        else
            local t_clean = clean_stem_part(title)
            safe_new = (t_clean ~= "") and sanitize_filename(string.format("%s.%s", t_clean, ext), true) or nil
        end

        if not safe_new then
            queue_response(c, 400, "application/json; charset=utf-8", json_encode({
                success = false,
                error = "Track title and filename cannot be empty or invalid characters only"
            }))
            return
        end

        if safe_new == safe_old then
            queue_response(c, 200, "application/json; charset=utf-8", json_encode({
                success = true,
                old_filename = safe_old,
                new_filename = safe_new,
                message = string.format("Track '%s' unchanged", safe_new)
            }))
            return
        end

        if BUILTIN_TRACKS[safe_new:lower()] then
            queue_response(c, 403, "application/json; charset=utf-8", json_encode({ success = false, error = "Cannot overwrite a built-in track" }))
            return
        end

        if safe_new:lower() ~= safe_old:lower() and music_exists(safe_new) then
            queue_response(c, 409, "application/json; charset=utf-8", json_encode({ success = false, error = "A track with that filename already exists" }))
            return
        end

        if sound_module and sound_module.getCurrentTrack then
            local cur = sound_module.getCurrentTrack()
            if cur and cur.filename == safe_old and sound_module.stopBgm then
                sound_module.stopBgm()
            end
        end

        if not music_rename(safe_old, safe_new) then
            queue_response(c, 500, "application/json; charset=utf-8", json_encode({ success = false, error = "Failed to rename track" }))
            return
        end

        if sound_module and sound_module.reloadPlaylist then
            sound_module.reloadPlaylist()
        end

        queue_response(c, 200, "application/json; charset=utf-8", json_encode({
            success = true,
            old_filename = safe_old,
            new_filename = safe_new,
            message = string.format("Renamed track to '%s'", safe_new)
        }))
        return
    end
end

local function step_multipart_buffer(c, sound_module)
    local progressed = true
    while progressed do
        progressed = false

        if c.mp_phase == "find_boundary" then
            local s_pos, e_pos = c.mp_buf:find(c.mp_delim, 1, true)
            if s_pos then
                local after_pos = e_pos + 1
                if #c.mp_buf >= after_pos + 1 then
                    local tail2 = c.mp_buf:sub(after_pos, after_pos + 1)
                    if tail2 == "--" then
                        c.mp_expect_done = true
                        c.mp_buf = ""
                        c.mp_remaining = 0
                        progressed = true
                        break
                    elseif tail2 == "\r\n" then
                        c.mp_buf = c.mp_buf:sub(after_pos + 2)
                        c.mp_phase = "part_headers"
                        progressed = true
                    elseif tail2:sub(1, 1) == "\n" then
                        c.mp_buf = c.mp_buf:sub(after_pos + 1)
                        c.mp_phase = "part_headers"
                        progressed = true
                    else
                        -- Spurious boundary prefix match inside noise, skip ahead
                        c.mp_buf = c.mp_buf:sub(e_pos + 1)
                        progressed = true
                    end
                elseif c.mp_remaining == 0 and c.mp_buf:sub(after_pos) == "--" then
                    c.mp_expect_done = true
                    c.mp_buf = ""
                    break
                end
            else
                -- Keep tail bytes long enough to detect a split boundary
                local keep = #c.mp_delim + 2
                if #c.mp_buf > keep then
                    c.mp_buf = c.mp_buf:sub(-keep)
                end
            end

        elseif c.mp_phase == "part_headers" then
            local hdr_end = c.mp_buf:find("\r\n\r\n", 1, true)
            local sep_len = 4
            if not hdr_end then
                hdr_end = c.mp_buf:find("\n\n", 1, true)
                sep_len = 2
            end
            if hdr_end then
                local part_hdr = c.mp_buf:sub(1, hdr_end - 1)
                c.mp_buf = c.mp_buf:sub(hdr_end + sep_len)
                local fn = part_hdr:match('filename="([^"]+)"')
                c.mp_target_name = nil
                c.mp_bytes_written = 0
                if fn and fn ~= "" then
                    fn = sanitize_filename(fn)
                    local ext = (fn:match("%.([^.]+)$") or ""):lower()
                    if ext == "mp3" or ext == "ogg" or ext == "wav" then
                        local final_name = resolve_upload_filename(fn, c.mp_pending_names)
                        local tmp_name = next_temp_tag() .. "_" .. final_name
                        local wf = music_open_write(tmp_name)
                        if wf then
                            c.mp_pending_names = c.mp_pending_names or {}
                            c.mp_pending_names[final_name:lower()] = true
                            c.mp_target_name = final_name
                            c.mp_tmp_name = tmp_name
                            c.mp_file = wf
                        end
                    end
                end
                c.mp_phase = "part_body"
                progressed = true
            elseif #c.mp_buf > MAX_HEADER_BYTES then
                cleanup_client_uploads(c)
                queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Malformed multipart header" }))
                return
            end

        elseif c.mp_phase == "part_body" then
            local s_pos = c.mp_buf:find(c.mp_sep, 1, true)
            local sep_prefix = 2
            if not s_pos then
                local lf_sep = "\n" .. c.mp_delim
                s_pos = c.mp_buf:find(lf_sep, 1, true)
                sep_prefix = 1
            end
            if s_pos then
                if s_pos > 1 and c.mp_file then
                    local tail_data = c.mp_buf:sub(1, s_pos - 1)
                    if #tail_data > 0 then
                        if not c.mp_file:write(tail_data) then
                            cleanup_client_uploads(c)
                            queue_response(c, 500, "application/json; charset=utf-8", json_encode({ success = false, error = "Failed writing uploaded track" }))
                            return
                        end
                        c.mp_bytes_written = c.mp_bytes_written + #tail_data
                    end
                end
                if c.mp_file then
                    c.mp_file:close()
                    c.mp_file = nil
                    if c.mp_bytes_written > 0 and c.mp_target_name and c.mp_tmp_name then
                        if music_commit_temp(c.mp_tmp_name, c.mp_target_name) then
                            table.insert(c.mp_saved, c.mp_target_name)
                        else
                            music_remove(c.mp_tmp_name)
                        end
                    elseif c.mp_tmp_name then
                        music_remove(c.mp_tmp_name)
                    end
                    c.mp_tmp_name = nil
                    c.mp_target_name = nil
                end
                c.mp_buf = c.mp_buf:sub(s_pos + sep_prefix)
                c.mp_phase = "find_boundary"
                progressed = true
            else
                local keep = #c.mp_sep + 2
                if #c.mp_buf > keep then
                    local safe_len = #c.mp_buf - keep
                    if c.mp_file and safe_len > 0 then
                        local chunk = c.mp_buf:sub(1, safe_len)
                        if not c.mp_file:write(chunk) then
                            cleanup_client_uploads(c)
                            queue_response(c, 500, "application/json; charset=utf-8", json_encode({ success = false, error = "Failed writing uploaded track" }))
                            return
                        end
                        c.mp_bytes_written = c.mp_bytes_written + safe_len
                    end
                    c.mp_buf = c.mp_buf:sub(safe_len + 1)
                    progressed = true
                end
            end
        end
    end

    if c.mp_expect_done or c.mp_remaining <= 0 then
        cleanup_client_uploads(c)
        if #c.mp_saved > 0 then
            if sound_module and sound_module.reloadPlaylist then
                sound_module.reloadPlaylist()
            end
            queue_response(c, 200, "application/json; charset=utf-8", json_encode({
                success = true,
                uploaded = c.mp_saved,
                message = string.format("Successfully added %d track(s) to Jukebox!", #c.mp_saved)
            }))
        else
            queue_response(c, 400, "application/json; charset=utf-8", json_encode({
                success = false,
                error = "No valid MP3, OGG, or WAV files found in upload."
            }))
        end
    end
end

local function step_client(c, sound_module, now, budget)
    if c.closed or not c.client then return false, 0 end
    local bytes_done = 0

    if c.state == "read_headers" then
        for _ = 1, 64 do
            local line, err, partial = c.client:receive("*l")
            if line then
                c.last_active = now
                if partial and #partial > 0 then
                    line = (c.line_partial or "") .. line
                    c.line_partial = nil
                elseif c.line_partial then
                    line = c.line_partial .. line
                    c.line_partial = nil
                end
                c.header_bytes = (c.header_bytes or 0) + #line + 2
                if c.header_bytes > MAX_HEADER_BYTES then
                    queue_response(c, 400, "text/plain", "Headers too large")
                    return true, bytes_done
                end

                if not c.method then
                    local method, raw_path = line:match("^(%u+)%s+(%S+)")
                    if not method or not raw_path then
                        close_client(c)
                        return false, bytes_done
                    end
                    local path = raw_path:match("^([^?]+)") or raw_path
                    c.method = method
                    c.path = url_decode(path)
                    c.headers = {}
                elseif line == "" or line == "\r" then
                    if c.headers["expect"] and c.headers["expect"]:lower():find("100%-continue") and c.method == "POST" then
                        pcall(function() c.client:send("HTTP/1.1 100 Continue\r\n\r\n") end)
                    end
                    dispatch_request(c, sound_module)
                    return true, bytes_done
                else
                    local k, v = line:match("^([^:]+):%s*(.*)$")
                    if k and v then
                        c.headers[k:lower()] = v:gsub("\r$", "")
                    end
                end
            elseif err == "timeout" then
                if partial and #partial > 0 then
                    c.last_active = now
                    c.line_partial = (c.line_partial or "") .. partial
                    if #c.line_partial > MAX_HEADER_BYTES then
                        queue_response(c, 400, "text/plain", "Header line too large")
                        return true, bytes_done
                    end
                elseif (now - c.last_active) > IDLE_HEADER_TIMEOUT then
                    close_client(c)
                    return false, bytes_done
                end
                return false, bytes_done
            else
                close_client(c)
                return false, bytes_done
            end
        end
        return true, bytes_done

    elseif c.state == "read_json_body" then
        while c.body_remaining > 0 and bytes_done < budget do
            local to_read = math.min(c.body_remaining, IO_CHUNK_BYTES)
            local data, err, partial = c.client:receive(to_read)
            local got = (data and #data > 0 and data) or (partial and #partial > 0 and partial) or nil
            if got then
                c.last_active = now
                table.insert(c.body_chunks, got)
                c.body_remaining = c.body_remaining - #got
                bytes_done = bytes_done + #got
            elseif err == "timeout" then
                if (now - c.last_active) > IDLE_TRANSFER_TIMEOUT then
                    close_client(c)
                end
                return false, bytes_done
            else
                queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Invalid request body" }))
                return true, bytes_done
            end
        end
        if c.body_remaining <= 0 then
            handle_json_post(c, table.concat(c.body_chunks), sound_module)
            c.body_chunks = nil
            return true, bytes_done
        end
        return false, bytes_done

    elseif c.state == "mp_stream" then
        while c.mp_remaining > 0 and not c.mp_expect_done and bytes_done < budget do
            local room = math.max(1024, IO_CHUNK_BYTES - #c.mp_buf)
            local to_read = math.min(c.mp_remaining, room)
            local data, err, partial = c.client:receive(to_read)
            local got = (data and #data > 0 and data) or (partial and #partial > 0 and partial) or nil
            if got then
                c.last_active = now
                c.mp_buf = c.mp_buf .. got
                c.mp_remaining = c.mp_remaining - #got
                bytes_done = bytes_done + #got
                step_multipart_buffer(c, sound_module)
                if c.state ~= "mp_stream" then
                    return true, bytes_done
                end
            elseif err == "timeout" then
                if (now - c.last_active) > IDLE_TRANSFER_TIMEOUT then
                    cleanup_client_uploads(c)
                    close_client(c)
                end
                return false, bytes_done
            else
                cleanup_client_uploads(c)
                queue_response(c, 400, "application/json; charset=utf-8", json_encode({ success = false, error = "Upload connection interrupted: " .. tostring(err) }))
                return true, bytes_done
            end
        end
        if c.state == "mp_stream" and (c.mp_remaining <= 0 or c.mp_expect_done) then
            step_multipart_buffer(c, sound_module)
            return true, bytes_done
        end
        return false, bytes_done

    elseif c.state == "send_buf" then
        local total = #c.send_buf
        while c.send_pos < total and bytes_done < budget do
            local end_pos = math.min(total, c.send_pos + IO_CHUNK_BYTES)
            local ok_i, err, partial_i = c.client:send(c.send_buf, c.send_pos + 1, end_pos)
            local next_pos = ok_i or partial_i
            if next_pos and next_pos > c.send_pos then
                bytes_done = bytes_done + (next_pos - c.send_pos)
                c.send_pos = next_pos
                c.last_active = now
            elseif err == "timeout" then
                if (now - c.last_active) > IDLE_TRANSFER_TIMEOUT then
                    close_client(c)
                end
                return false, bytes_done
            else
                close_client(c)
                return false, bytes_done
            end
        end
        if c.send_pos >= total then
            close_client(c)
        end
        return false, bytes_done

    elseif c.state == "send_stream" then
        local hdr_total = #c.stream_hdr
        while c.stream_hdr_pos < hdr_total and bytes_done < budget do
            local ok_i, err, partial_i = c.client:send(c.stream_hdr, c.stream_hdr_pos + 1, hdr_total)
            local next_pos = ok_i or partial_i
            if next_pos and next_pos > c.stream_hdr_pos then
                bytes_done = bytes_done + (next_pos - c.stream_hdr_pos)
                c.stream_hdr_pos = next_pos
                c.last_active = now
            elseif err == "timeout" then
                if (now - c.last_active) > IDLE_TRANSFER_TIMEOUT then
                    close_client(c)
                end
                return false, bytes_done
            else
                close_client(c)
                return false, bytes_done
            end
        end
        if c.stream_hdr_pos < hdr_total then
            return false, bytes_done
        end

        while (c.stream_remaining > 0 or (c.stream_chunk and c.stream_chunk_pos < #c.stream_chunk)) and bytes_done < budget do
            if not c.stream_chunk or c.stream_chunk_pos >= #c.stream_chunk then
                local to_read = math.min(c.stream_remaining, IO_CHUNK_BYTES)
                local chunk = c.read_file:read(to_read)
                if not chunk or #chunk == 0 then
                    close_client(c)
                    return false, bytes_done
                end
                c.stream_chunk = chunk
                c.stream_chunk_pos = 0
                c.stream_remaining = c.stream_remaining - #chunk
            end
            local ok_i, err, partial_i = c.client:send(c.stream_chunk, c.stream_chunk_pos + 1, #c.stream_chunk)
            local next_pos = ok_i or partial_i
            if next_pos and next_pos > c.stream_chunk_pos then
                bytes_done = bytes_done + (next_pos - c.stream_chunk_pos)
                c.stream_chunk_pos = next_pos
                c.last_active = now
            elseif err == "timeout" then
                if (now - c.last_active) > IDLE_TRANSFER_TIMEOUT then
                    close_client(c)
                end
                return false, bytes_done
            else
                close_client(c)
                return false, bytes_done
            end
        end
        if c.stream_remaining <= 0 and (not c.stream_chunk or c.stream_chunk_pos >= #c.stream_chunk) then
            close_client(c)
        end
        return false, bytes_done
    end

    close_client(c)
    return false, bytes_done
end

-- Non-blocking client accept and incremental request/transfer loop
function jukebox_web_server.update(sound_module)
    if not server then return end

    local start_t = now_sec()

    -- Accept pending connections non-blockingly
    for _ = 1, 4 do
        local client = server:accept()
        if client then
            if #active_clients >= MAX_ACTIVE_CLIENTS then
                pcall(function() client:close() end)
            else
                pcall(function() client:settimeout(0) end)
                table.insert(active_clients, {
                    client = client,
                    state = "read_headers",
                    last_active = start_t,
                })
            end
        else
            break
        end
    end

    if #active_clients == 0 then return end

    local remaining_budget = TICK_BYTE_BUDGET
    local i = 1
    while i <= #active_clients do
        local c = active_clients[i]
        local loop_again = true
        local safety_steps = 0
        while loop_again and not c.closed and safety_steps < 8 do
            safety_steps = safety_steps + 1
            local ok_step, cont_or_err, used = pcall(step_client, c, sound_module, now_sec(), math.max(1024, remaining_budget))
            if not ok_step then
                close_client(c)
                break
            end
            remaining_budget = remaining_budget - (used or 0)
            loop_again = (cont_or_err == true) and (remaining_budget > 0) and ((now_sec() - start_t) < TICK_TIME_BUDGET)
        end

        if c.closed then
            table.remove(active_clients, i)
        else
            i = i + 1
        end

        if remaining_budget <= 0 or (now_sec() - start_t) >= TICK_TIME_BUDGET then
            break
        end
    end
end

return jukebox_web_server
