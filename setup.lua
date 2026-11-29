-- NIDAS installer for OpenOS / OpenComputers
--
-- In game, paste this into the OpenOS terminal:
--   wget -f https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/NIDAS/master/setup.lua && setup
--
-- Optional arguments:
--   setup dev    -> install the build published from the dev branch (prerelease)
--   setup test   -> install the build published from the test branch (prerelease)
--
-- The three constants below are the only place where the download location is
-- configured. tools/configure.sh rewrites them for you.

local REPO_OWNER = "YOUR_GITHUB_USERNAME"
local REPO_NAME = "NIDAS"
local REPO_BRANCH = "master"

local RAW_BASE = "https://raw.githubusercontent.com/" .. REPO_OWNER .. "/" .. REPO_NAME .. "/" .. REPO_BRANCH .. "/"
local RELEASE_BASE = "https://github.com/" .. REPO_OWNER .. "/" .. REPO_NAME .. "/releases/"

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

-- Draws text horizontally centred on the screen. OpenOS only renders ASCII, so
-- every message in this file is plain English on purpose.
local function center(y, text)
    gpu.set(math.max(1, math.floor(width / 2 - #text / 2)), y, text)
end

local function clearLine(y)
    gpu.set(1, y, string.rep(" ", width))
end

local function fail(title, detail)
    gpu.setForeground(colorError)
    center(height / 2, title)
    if detail then
        local text = tostring(detail):gsub("^.-:%d+: ", "")
        center(height / 2 + 1, text:sub(1, width - 2))
    end
    gpu.setForeground(colorText)
end

-- Downloads url into directory and returns the local file name, or nil when the
-- download did not produce a usable file.
local function download(url, directory)
    local name = url:match("([^/?]+)$")
    local target = directory .. "/" .. name
    if filesystem.exists(target) then
        filesystem.remove(target)
    end
    shell.setWorkingDirectory(directory)
    shell.execute("wget -fq " .. url)
    if not filesystem.exists(target) then
        return nil
    end
    local ok, size = pcall(filesystem.size, target)
    if ok and type(size) == "number" and size <= 0 then
        filesystem.remove(target)
        return nil
    end
    return name
end

gpu.fill(1, 1, width, height, " ")
gpu.setForeground(colorDark)
gpu.fill(width / 2 - 11, height / 2 - 3, 23, 6, "▄")
gpu.fill(width / 2 - 10, height / 2 - 2, 21, 4, " ")
gpu.setForeground(colorA)
gpu.set(width / 2 - 7, height / 2 - 2, "Updating NIDAS")
gpu.setForeground(colorText)

-- tar is not part of OpenOS, so it is shipped in this repository and pulled
-- from the raw file endpoint before the archive can be unpacked.
center(height / 2 - 1, "Fetching tools")
if not download(RAW_BASE .. "vendor/tar.man", "/usr/man") then
    fail("Cannot download tar.man", RAW_BASE .. "vendor/tar.man")
    return
end
if not download(RAW_BASE .. "vendor/tar.lua", "/bin") then
    fail("Cannot download tar.lua", RAW_BASE .. "vendor/tar.lua")
    return
end

local arg = {...}
local archive
if arg[1] == "dev" or arg[1] == "staging" then
    archive = RELEASE_BASE .. "download/auto-release-dev/NIDAS.tar"
elseif arg[1] == "test" then
    archive = RELEASE_BASE .. "download/auto-release-test/NIDAS.tar"
else
    -- "latest" always resolves to the newest non-prerelease release, so this URL
    -- keeps working no matter how often you rebuild.
    archive = RELEASE_BASE .. "latest/download/NIDAS.tar"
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

        filesystem.remove(workDir)
        filesystem.makeDirectory(workDir)

        center(height / 2 - 1, "Downloading . . .")
        if not download(archive, workDir) then
            error("cannot download NIDAS.tar")
        end
        clearLine(height / 2 - 1)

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
    clearLine(height / 2)
    fail("Update failed", failure)
end
