---@diagnostic disable: undefined-global
-- luacheck: push ignore install_manifest ccmsi_offline app_files app_data LibDeflate lgray green white

-- decompress one entry and write it to a file
local function write_file(path, data, entry)
    local text = LibDeflate:DecompressZlib(data:sub(entry[1], entry[2]))
    assert(text, "corrupt install data: " .. path)

    local handle = fs.open(path, "wb")
    handle.write(text)
    handle.close()
end

-- write files recursively from a table of data entries
---@param files table
---@param path string
---@param data string
local function write_files(files, path, data)
    fs.makeDir(path)

    for k, v in pairs(files) do
        if v[1] then
            local t_start = os.epoch("local")
            write_file(path .. k, data, v)
            print("decompressed '" .. k .. "' in " .. (os.epoch("local") - t_start) .. "ms")

            -- yield to avoid "too long without yielding"
            os.queueEvent("_inflate");os.pullEvent("_inflate")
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

-- extract combined app and dependency files
write_files(app_files, "/", app_data)

-- write an install manifest and the offline installer
write_file("install_manifest.json", app_data, install_manifest)
write_file("ccmsim.lua", app_data, ccmsi_offline)

green()
print("Done!")
white()
print("All files have been installed. The app can be started with 'startup' and configured with 'configure'.")
lgray()
print("Hint: You can use 'ccmsim' to manage your off-line installation.")
white()

--luacheck: pop
