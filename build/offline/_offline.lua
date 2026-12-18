---@diagnostic disable: undefined-global
-- luacheck: push ignore install_manifest ccmsi_offline app_files app_data LibDeflate

local function green() term.setTextColor(colors.green) end
local function white() term.setTextColor(colors.white) end
local function lgray() term.setTextColor(colors.lightGray) end

-- decompress one entry and write it to a file
---@param path string
---@param data string
---@param entry integer[]
local function write_file(path, data, entry)
    local text = LibDeflate:DecompressZlib(data:sub(entry[1], entry[2]))
    assert(text, "corrupt install data: " .. path)

    local f = fs.open(path, "wb")
    f.write(text);f.close()
end

-- write files recursively from a table of compressed data entries
---@param files table
---@param path string
---@param data string
local function write_files(files, path, data)
    fs.makeDir(path)

    for k, v in pairs(files) do
        if v[1] then
            local t_start = os.epoch("local")
            write_file(path .. k, data, v)
            print("extracted '" .. k .. "' in " .. (os.epoch("local") - t_start) .. "ms")

            -- fast yield
            os.queueEvent("ccmsim_inflate");os.pullEvent("ccmsim_inflate")
        elseif k == "system" then
            -- write system files to root
            write_files(v, "/", data)
        else
            -- descend into directories
            write_files(v, path .. "/" .. k .. "/", data)
        end
    end
end

lgray()

-- extract compressed files
write_file("ccmsim.lua", app_data, ccmsi_offline)
write_file("install_manifest.json", app_data, install_manifest)
write_files(app_files, "/", app_data)

green();print("Done!")
white();print("All files have been installed. The app can be started with 'startup' and configured with 'configure'.")
lgray();print("Hint: You should use 'ccmsim' to manage your off-line installation.")
white()

--luacheck: pop
