--
-- Runtime Update Management
--

local log  = require("scada-common.log")
local tcd  = require("scada-common.tcd")
local util = require("scada-common.util")

-- include the installer, which conditionally returns library functions if require() is used
---@type ccmsi_lib|nil
local ccmsi = nil

---@alias update_cache { [string]: { installed: string, available: string, is_update: -1|0|1 } }

local update = {
    ccmsi_err = true,
    ccmsi_msg = "UPDATE: initialization time failure",

    cache = {}  ---@type update_cache
}

-- must have CCMSI 3.0 or later, otherwise inlcuding it won't give a library and would run unintended code
if fs.exists("/ccmsi.lua") then
    local f = fs.open("/ccmsi.lua", "r")

    if f ~= nil then
        local ok, result = pcall(function () return f.readAll():match('local CCMSI_VERSION = "v?(%d+)%.') end)
        f.close()

        if ok then
            ok = (tonumber(result) or 0) >= 3

            if ok then
                ccmsi = require("ccmsi")
                update.ccmsi_msg = util.c("UPDATE: found supported CCMSI ", result, ".x")
            else
                update.ccmsi_msg = util.c("UPDATE: found unsupported CCMSI ", result, ".x (too old)")
            end
        else
            update.ccmsi_msg = util.c("UPDATE: failed to check CCMSI version: ", result)
        end

        update.ccmsi_err = not ok
    else
        update.ccmsi_err = true
        update.ccmsi_msg = "UPDATE: failed to read CCMSI, update functionality unavilable"
    end
else
    update.ccmsi_err = false
    update.ccmsi_msg = "UPDATE: no CCMSI, update functionality unavilable"
end

update.HAS_CCMSI = ccmsi ~= nil

---@enum RELEASE_CHANNEL
local REL_CHAN = {
    MAIN = 1,
    DEVEL = 2
}

---@see RELEASE_CHANNEL
local REL_CHAN_NAMES = {
    "main",
    "devel"
}

update.RELEASE_CHANNEL = REL_CHAN
update.CHANNEL_NAMES = REL_CHAN_NAMES

-- initialize the update system
---@param opt RELEASE_CHANNEL
function update.init(opt)
    -- can't log at include time, so log deferred messages now
    if update.ccmsi_err then log.error(update.ccmsi_msg) else log.debug(update.ccmsi_msg) end

    if ccmsi then
        ccmsi.set_channel(REL_CHAN_NAMES[opt])
    end
end

-- check for updates and schedule the next check in 23-25 hours
---@details on fail, will retry in 0.5-1.5 hours instead
---@param on_check function? callback to share update cache with
---@return boolean has_update successfully checked for updates and found updates available
function update.check(on_check)
    if ccmsi then
        local ok, l_manifest, r_manifest

        ok, l_manifest = ccmsi.read_local_manifest()

        if ok then
            l_manifest.versions.installer = ccmsi.VERSION
            ok, r_manifest = ccmsi.read_remote_manifest()

            if not ok then
                log.warning("UPDATE: failed to fetch remote manifest")
            end
        else
            log.warning("UPDATE: failed to load local manifest")
        end

        local has_update = false

        -- automatically check for updates every 23-25 hours
        local auto_check_next = (23 * 3600) + (math.random(0, 120) * 60)

        -- check for updates of installed packages only
        if ok then
            for k, r_v in pairs(r_manifest.versions) do
                local l_v = l_manifest.versions[k]

                if l_v then
                    local is_up = ccmsi.is_update(l_v, r_v)

                    update.cache[k] = { installed = l_v, available = r_v, is_update = is_up }

                    if is_up > 0 then
                        has_update = true

                        log.info(util.c("UPDATE: newer version ", r_v, " of ", k, " available (", l_v, " installed)"))
                    end
                end
            end

            ---@todo if not used internally later, update.cache can be a local variable
            if on_check then on_check(update.cache) end

            if not has_update then
                log.debug("UPDATE: no updates available")
            end
        else
            -- failed, try again in 0.5-1.5 hours
            auto_check_next = (30 * 60) + (math.random(0, 30) * 60)
        end

        tcd.abort(update.check)
        tcd.dispatch_unique(auto_check_next, update.check)

        log.debug("UPDATE: scheduled next check in " .. auto_check_next .. "s")

        return ok and has_update
    else
        return false
    end
end

-- get the cached local and remote package versions
-- function update.get_cache()
--     return update.cache
-- end

return update
