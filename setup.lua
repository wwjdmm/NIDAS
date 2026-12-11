-- NIDAS installer for OpenOS / OpenComputers
--
-- In game, paste this into the OpenOS terminal (pick whichever line downloads):
--   wget -f https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua
--   wget -f https://gcore.jsdelivr.net/gh/wwjdmm/NIDAS@v1.73/setup.lua
--   wget -f https://cdn.jsdelivr.net/gh/wwjdmm/NIDAS@v1.73/setup.lua
-- then run: setup
--
-- Optional arguments:
--   setup dev    -> install the build published from the dev branch (prerelease)
--   setup test   -> install the build published from the test branch (prerelease)
--
-- OpenOS' wget does not check the HTTP status code: a redirect page, a blocked
-- page or a captive portal all end up on disk looking like a successful
-- download. Every file fetched here is therefore sanity checked (an HTML body
-- is rejected) and several mirrors are tried in order.

local REPO_OWNER = "wwjdmm"
local REPO_NAME = "NIDAS"
local REPO_BRANCH = "master"

-- jsDelivr resolves a branch name behind a ~12 hour cache, which means @master
-- can keep serving a weeks-old copy long after you pushed a fix. A release tag
-- that was never requested before is served immediately and can not go stale,
-- so jsDelivr is addressed by tag. Keep this value in sync with
-- nidas_version.lua (v + the version) when publishing.
local REPO_REF = "v1.73"

local RAW_GITHUB = "https://raw.githubusercontent.com/" .. REPO_OWNER .. "/" .. REPO_NAME .. "/" .. REPO_BRANCH .. "/"
local JSDELIVR = "https://cdn.jsdelivr.net/gh/" .. REPO_OWNER .. "/" .. REPO_NAME .. "@" .. REPO_REF .. "/"

-- Tried in order. GitHub raw first: it serves the plain file with a real HTTP
-- 200 and no CDN cache to go stale or stall. gcore.jsdelivr and ghfast are fast
-- fallbacks; the default jsDelivr edge goes last because it has been observed
-- to stall mid-transfer on a slow origin pull.
local JSDELIVR_GCORE = "https://gcore.jsdelivr.net/gh/" .. REPO_OWNER .. "/" .. REPO_NAME .. "@" .. REPO_REF .. "/"
local MIRRORS = {
    RAW_GITHUB,
    JSDELIVR_GCORE,
    "https://ghfast.top/" .. RAW_GITHUB,
    JSDELIVR
}

local RELEASE_GITHUB = "https://github.com/" .. REPO_OWNER .. "/" .. REPO_NAME .. "/releases/"

-- The archive lives in the repository as well, so it can be fetched from the
-- raw endpoints (plain 200, no redirect). GitHub's release download URLs answer
-- with a 302 to another host, which is one more thing that can go wrong.
local ARCHIVE_PATH = "dist/NIDAS.tar"

local function archiveMirrors(primary)
    local mirrors = {}
    if primary then
        table.insert(mirrors, primary)
        table.insert(mirrors, "https://ghfast.top/" .. primary)
    end
    table.insert(mirrors, RAW_GITHUB .. ARCHIVE_PATH)
    table.insert(mirrors, JSDELIVR_GCORE .. ARCHIVE_PATH)
    table.insert(mirrors, "https://ghfast.top/" .. RAW_GITHUB .. ARCHIVE_PATH)
    table.insert(mirrors, JSDELIVR .. ARCHIVE_PATH)
    return mirrors
end

local shell = require("shell")
local filesystem = require("filesystem")
local computer = require("computer")
local component = require("component")
local gpu = component.gpu
local width, height = gpu.getResolution()

local colorA = 0x00A6FF
local colorB = 0xFF00FF
local colorError = 0xFF0000
local colorDark = 0x181818
local colorText = 0xFFFFFF

-- OpenOS only renders ASCII, so every message in this file is plain English on
-- purpose. Long lines are clipped to the screen width.
local function center(y, text)
    local clipped = tostring(text):sub(1, width - 2)
    gpu.set(math.max(1, math.floor(width / 2 - #clipped / 2)), y, clipped)
end

local function clearLine(y)
    gpu.set(1, y, string.rep(" ", width))
end

local function fail(title, detail)
    gpu.setForeground(colorError)
    clearLine(height / 2)
    center(height / 2, title)
    if detail then
        clearLine(height / 2 + 1)
        center(height / 2 + 1, detail)
    end
    gpu.setForeground(colorText)
end

-- True when the file starts with "<", i.e. an HTML error or portal page got
-- saved instead of the real payload.
local function looksLikeHtml(path)
    local handle = io.open(path, "r")
    if not handle then
        return true
    end
    local head = handle:read(64) or ""
    handle:close()
    head = head:gsub("^%s+", "")
    return head:sub(1, 1) == "<"
end

-- A tar archive ends with 1024 zero bytes. Checking that tail catches a
-- truncated transfer (flaky CDN, proxy that cuts the body, captive portal) and
-- it is much cheaper than finding out after the old install was deleted.
local function isCompleteTar(path)
    local handle = io.open(path, "rb")
    if not handle then
        return false
    end
    local tail = ""
    local total = 0
    while true do
        local chunk = handle:read(4096)
        if not chunk then
            break
        end
        total = total + #chunk
        tail = tail .. chunk
        if #tail > 2048 then
            tail = tail:sub(-1024)
        end
    end
    handle:close()
    if total < 1024 then
        return false
    end
    for i = 1, #tail do
        if tail:byte(i) ~= 0 then
            return false
        end
    end
    return true
end

-- Downloads url to path. Replaces the stock `wget -fq` (which has no timeout
-- and blocks forever on a slow/hung CDN) with a direct internet.request that
-- polls finishConnect() under a timeout, streams to disk, and checks the HTTP
-- status so a slow mirror fails fast and the next one is tried.
local CONNECT_TIMEOUT = 15   -- seconds to wait for the response to start
local IDLE_TIMEOUT    = 20   -- seconds without any data before giving up

local function download(url, path)
    local tmp = path .. ".tmp"
    if filesystem.exists(tmp) then
        filesystem.remove(tmp)
    end

    local inet = component.internet
    if not inet then
        return false
    end

    -- component.internet.request returns an HTTP request handle (userdata) that
    -- exposes finishConnect() and read(). Wrap it in pcall so a bad URL or a
    -- missing network card never kills the installer.
    local ok, request = pcall(inet.request, url)
    if not ok or not request then
        return false
    end

    -- Wait for the response to arrive. finishConnect() returns nil while it is
    -- still connecting, which lets us poll under a time limit instead of
    -- blocking forever like wget does.
    local start = computer.uptime()
    local connected = false
    while not connected do
        local fok, ferr = pcall(request.finishConnect)
        if not fok then break end
        if ferr == true then
            connected = true
        elseif ferr == nil then
            if computer.uptime() - start > CONNECT_TIMEOUT then
                pcall(request.close)
                return false
            end
            os.sleep(0.1)
        else
            break
        end
    end
    if not connected then
        pcall(request.close)
        return false
    end

    -- Only accept a 2xx response; an error page (404/500) is not a download.
    local codeOk, code = pcall(request.response)
    if codeOk and code ~= 200 then
        pcall(request.close)
        return false
    end

    local out = io.open(tmp, "wb")
    if not out then
        pcall(request.close)
        return false
    end

    local total = 0
    local lastData = computer.uptime()
    while true do
        local chunk = request.read(4096)
        if chunk and #chunk > 0 then
            out:write(chunk)
            total = total + #chunk
            lastData = computer.uptime()
        elseif chunk == nil or #chunk == 0 then
            -- No data: if we already have bytes, the transfer ended; otherwise
            -- bail out if the server has gone silent for too long.
            if total > 0 then
                break
            elseif computer.uptime() - lastData > IDLE_TIMEOUT then
                break
            end
            os.sleep(0.05)
        end
    end
    out:close()
    pcall(request.close)

    if filesystem.exists(tmp) and total > 0 and not looksLikeHtml(tmp) then
        if filesystem.exists(path) then
            filesystem.remove(path)
        end
        pcall(filesystem.rename, tmp, path)
        if not filesystem.exists(path) then
            filesystem.copy(tmp, path)
            filesystem.remove(tmp)
        end
        if not filesystem.exists(path) or looksLikeHtml(path) then
            if filesystem.exists(path) then filesystem.remove(path) end
            return false
        end
        return true
    end
    if filesystem.exists(tmp) then
        filesystem.remove(tmp)
    end
    return false
end

-- Tries every mirror for the given relative path and returns the base that
-- worked, or nil when all of them failed.
local function fetch(relativePath, destination)
    for _, base in ipairs(MIRRORS) do
        if download(base .. relativePath, destination) then
            return base
        end
    end
    return nil
end

local function fetchArchive(url, destination)
    for _, mirror in ipairs(archiveMirrors(url)) do
        if download(mirror, destination) then
            return mirror
        end
    end
    return nil
end

gpu.fill(1, 1, width, height, " ")
gpu.setForeground(colorDark)
gpu.fill(width / 2 - 11, height / 2 - 3, 23, 6, "▄")
gpu.fill(width / 2 - 10, height / 2 - 2, 21, 4, " ")
gpu.setForeground(colorA)
gpu.set(width / 2 - 7, height / 2 - 2, "Updating NIDAS")
gpu.setForeground(colorText)

-- tar is not part of OpenOS, so it is shipped in this repository and pulled
-- before the archive can be unpacked.
center(height / 2 - 1, "Fetching tools")
if not fetch("vendor/tar.man", "/usr/man/tar.man") then
    fail("Cannot download tar.man", "all mirrors failed")
    return
end
if not fetch("vendor/tar.lua", "/bin/tar.lua") then
    fail("Cannot download tar.lua", "all mirrors failed")
    return
end

local arg = {...}
local archive
if arg[1] == "dev" or arg[1] == "staging" then
    archive = RELEASE_GITHUB .. "download/auto-release-dev/NIDAS.tar"
elseif arg[1] == "test" then
    archive = RELEASE_GITHUB .. "download/auto-release-test/NIDAS.tar"
else
    -- nil means "use dist/NIDAS.tar from the repository", which needs no
    -- redirect and no published release.
    archive = nil
end

local workDir = "/home/NIDAS/"
local persistent = {
    "tar-exclude.txt",
    ".gitignore",
    ".github",
    "README.md",
    "settings",
    ".git",
    ".vscode"
}

local successful, failure =
    pcall(
    function()
        filesystem.makeDirectory("/home/temp")
        for _, thing in ipairs(persistent) do
            if filesystem.exists(workDir .. thing) then
                shell.execute("cp -r " .. workDir .. thing .. " /home/temp/" .. thing)
            end
        end

        -- Download and verify first, replace the install afterwards: a bad
        -- download must not leave the computer without a working NIDAS.
        center(height / 2 - 1, "Downloading . . .")
        local staging = "/home/temp/NIDAS.tar"
        if not fetchArchive(archive, staging) then
            error("cannot download NIDAS.tar")
        end
        if not isCompleteTar(staging) then
            filesystem.remove(staging)
            error("download truncated, please retry")
        end
        clearLine(height / 2 - 1)

        filesystem.remove(workDir)
        filesystem.makeDirectory(workDir)
        filesystem.copy(staging, workDir .. "NIDAS.tar")

        center(height / 2, "Extracting . . .")
        shell.setWorkingDirectory(workDir)
        shell.execute("tar -xf NIDAS.tar")
        if not filesystem.exists(workDir .. "setup.lua") then
            error("NIDAS.tar looks broken")
        end
        filesystem.remove(workDir .. "NIDAS.tar")

        filesystem.copy(workDir .. ".shrc", "/home/.shrc")
        filesystem.copy(workDir .. "setup.lua", "/home/setup.lua")
        filesystem.makeDirectory(workDir .. "settings")

        for _, thing in ipairs(persistent) do
            if filesystem.exists("/home/temp/" .. thing) then
                shell.execute("cp -r /home/temp/" .. thing .. " " .. workDir)
            end
        end
        filesystem.remove("/home/temp/")

        filesystem.remove("/lib/core/boot.lua")
        filesystem.copy(workDir .. "nidas_boot.lua", "/lib/core/boot.lua")

        filesystem.remove("/etc/profile.lua")
        filesystem.copy(workDir .. "nidas_profile.lua", "/etc/profile.lua")

        clearLine(height / 2)
        center(height / 2, "Update complete.")
        gpu.setForeground(colorB)
        center(height / 2 + 1, "Rebooting")
        os.sleep(1)
        computer.shutdown(true)
    end
)

if not successful then
    clearLine(height / 2 - 1)
    fail("Update failed", failure)
end
