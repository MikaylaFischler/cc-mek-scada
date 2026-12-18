--[[
CC-MEK-SCADA Install Manager (CCMSIM) Utility

Copyright (c) 2024 - 2026 Mikayla Fischler

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
associated documentation files (the "Software"), to deal in the Software without restriction,
including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense,
and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT
LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
]]--

local IS_PKT = pocket ~= nil -- luacheck: ignore pocket

local OPTS = { ... }

local mode, app

local out_w, out_h = term.getSize()

local function tsc(c) term.setTextColor(c) end

local function red() tsc(colors.red) end
local function orange() tsc(colors.orange) end
local function yellow() tsc(colors.yellow) end
local function green() tsc(colors.green) end
local function blue() tsc(colors.blue) end
local function white() tsc(colors.white) end
local function lgray() tsc(colors.lightGray) end

local function pln(msg) print(tostring(msg)) end

-- stripped down & modified copy of log.dmesg
local function print(msg)
	msg = tostring(msg)

	local cur_x, cur_y = term.getCursorPos()

	if cur_x == out_w then
		-- jump to next line
		cur_x = 1
		if cur_y == out_h then
			term.scroll(1)
			term.setCursorPos(1, cur_y)
		else
			term.setCursorPos(1, cur_y + 1)
		end
	end

	local lines, remaining, s_start, s_end, ln = {}, true, 1, out_w + 1 - cur_x, 1
	while remaining do
		local line = string.sub(msg, s_start, s_end)

		if line == "" then
			remaining = false
		else
			lines[ln] = line
			s_start = s_end + 1
			s_end = s_end + out_w
			ln = ln + 1
		end
	end

	for i = 1, #lines do
		cur_x, cur_y = term.getCursorPos()
		if i > 1 and cur_x > 1 then
			if cur_y == out_h then
				term.scroll(1)
				term.setCursorPos(1, cur_y)
			else term.setCursorPos(1, cur_y + 1) end
		end
		term.write(lines[i])
	end
end

-- get command line option in list
local function get_opt(opt, options)
	for _, v in pairs(options) do if opt == v then return v end end
	return nil
end

-- wait for any key press
local function any_key() os.pullEvent("key_up") end

-- ask the user yes or no
local function ask_y_n(question, default)
	print(question)
	if default == true then print(" (Y/n)? ") else print(" (y/N)? ") end
	white()
	local r = read();any_key()
	if r == "" then return default
	elseif r == "Y" or r == "y" then return true
	elseif r == "N" or r == "n" then return false
	else return nil end
end

-- read the local manifest file
local function read_local_manifest()
	local ok, manifest, f = false, {}, fs.open("install_manifest.json", "r")
	if f ~= nil then
		ok, manifest = pcall(function () return textutils.unserializeJSON(f.readAll()) end)
		f.close()
	end
	return ok, manifest
end

-- recursively build a tree out of the file manifest
local function gen_tree(manifest, log)
	local function _tree_add(tree, split)
		if #split > 1 then
			local name = table.remove(split, 1)
			if tree[name] == nil then tree[name] = {} end
			table.insert(tree[name], _tree_add(tree[name], split))
		else return split[1] end
		return nil
	end

	local list, tree = { log }, {}

	for _, files in pairs(manifest.files) do for i = 1, #files do table.insert(list, files[i]) end end

	for i = 1, #list do
		local split = {}
		string.gsub(list[i], "([^/]+)", function(c) split[#split + 1] = c end)
		if #split == 1 then table.insert(tree, list[i])
		else table.insert(tree, _tree_add(tree, split)) end
	end

	return tree
end

local function _in_array(val, array)
	for _, v in pairs(array) do if v == val then return true end end
	return false
end

local function _clean_dir(dir, tree)
	if tree == nil then tree = {} end
	local ls = fs.list(dir)
	for _, l in pairs(ls) do
		local path = dir.."/"..l
		if fs.isDir(path) then
			_clean_dir(path, tree[l])
			if #fs.list(path) == 0 then fs.delete(path);pln("deleted "..path) end
		elseif (not _in_array(l, tree)) and l ~= "config.lua" then
			fs.delete(path);pln("deleted "..path)
		end
	end
end

-- go through app/common directories to delete unused files
local function clean(manifest)
	local log, cfg = nil, app..".settings"
	if fs.exists(cfg) and settings.load(cfg) then
		log = settings.get("LogPath")
		if log:sub(1, 1) == "/" then log = log:sub(2) end
	end

	local tree = gen_tree(manifest, log)

	table.insert(tree, "install_manifest.json")
	table.insert(tree, "ccmsim.lua")

	local ls = fs.list("/")
	for _, val in pairs(ls) do
		if fs.isDriveRoot(val) then
			yellow();pln("skipped mount '"..val.."'")
		elseif fs.isDir(val) then
			if tree[val] ~= nil then lgray();_clean_dir("/"..val, tree[val])
			else white(); if ask_y_n("delete the unused directory '"..val.."'") then lgray();_clean_dir("/"..val) end end
			if #fs.list(val) == 0 then fs.delete(val);lgray();pln("deleted empty directory '"..val.."'") end
		elseif not _in_array(val, tree) and (string.find(val, ".settings") == nil) then
			white();if ask_y_n("delete the unused file '"..val.."'") then fs.delete(val);lgray();pln("deleted "..val) end
		end
	end

	white()
end

-- startup header

tsc(colors.magenta)
if IS_PKT then pln("- SCADA Install Manager -")
else pln("-- CC Mekanism SCADA Install Manager (Off-Line) --") end
white()

-- handle command line options

if #OPTS == 0 or OPTS[1] == "help" then
	pln("usage: ccmsim <mode>")

	blue();pln("<mode>");lgray()
	if IS_PKT then
		pln(" check - check installed\n  versions")
		pln(" update-rm - delete\n  everything except the\n  config to make space for\n  an install bundle")
		pln(" uninstall - remove app,\n  config, and logs")
	else
		pln(" check     - check your installed versions")
		pln(" update-rm - delete everything except the config,\n             so that you have space to upload a\n             new off-line install bundle")
		pln(" uninstall - delete files INCLUDING config/logs")
	end

	return
else
	mode = get_opt(OPTS[1], { "check", "update-rm", "uninstall" })
	if mode == nil then
		red();pln("Invalid mode.");white()
		return
	end
end

-- main operation

local ok, manifest

if mode == "check" then
	ok, manifest = read_local_manifest()
	if not ok then
		yellow();pln("failed to load local installation information");white()
	end

	-- list all installed versions
	for key, value in pairs(manifest.versions) do
		term.setTextColor(colors.purple)
		print(string.format("%-14s", "["..key.."]"))
		blue();pln(value);white()
	end
elseif mode == "update-rm" or mode == "uninstall" then
	ok, manifest = read_local_manifest()
	if not ok then
		red();pln("Error parsing local installation manifest, cannot proceed.");white()
		return
	end

	app = manifest.depends[#manifest.depends]

	if mode == "uninstall" then
		orange();pln("Uninstalling all "..app.." files...")
	else
		orange();pln("Deleting all "..app.." files except for configuration...")
	end

	-- ask for confirmation
	if not ask_y_n("Continue", false) then return end

	-- delete unused files first
	clean(manifest)

	local file_list = manifest.files
	local deps = manifest.depends

	-- delete all installed files
	lgray()
	for _, dep in pairs(deps) do
		local files = file_list[dep]
		for _, file in pairs(files) do
			if fs.exists(file) then fs.delete(file);pln("deleted "..file) end
		end

		local folder = files[1]
		while true do
			local dir = fs.getDir(folder)
			if dir == "" or dir == ".." then break else folder = dir end
		end

		if fs.isDir(folder) then
			fs.delete(folder);pln("deleted directory "..folder)
		end
	end

	-- delete log file
	local log_deleted, cfg = false, app..".settings"
	if fs.exists(cfg) and settings.load(cfg) then
		local log = settings.get("LogPath")
		if log ~= nil then
			log_deleted = true
			if fs.exists(log) then
				fs.delete(log);pln("deleted log file "..log)
			end
		end
	end

	if not log_deleted then
		red();pln("Failed to delete log file (it may not exist).");lgray()
	end

	if mode == "uninstall" then
		if fs.exists(cfg) then
			fs.delete(cfg);pln("deleted "..cfg)
		end

		fs.delete("install_manifest.json")
		pln("deleted install_manifest.json")

		fs.delete("ccmsim.lua")
		pln("deleted ccmsim.lua")
	end

	green();pln("Done!")
end

white()
