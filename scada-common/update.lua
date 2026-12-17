--
-- Live Update Management
--

local log  = require("scada-common.log")
local tcd  = require("scada-common.tcd")
local util = require("scada-common.util")

-- include the installer, which conditionally returns library functions if require() is used
---@class ccmsi_lib
local ccmsi = require("ccmsi.lua")

local update = {}

---@enum RELEASE_CHANNEL
local REL_CHAN = {
    MAIN = 1,
    DEVEL = 2
}

update.RELEASE_CHANNEL = REL_CHAN

---@see RELEASE_CHANNEL
local REL_CHAN_NAMES = {
    "main",
    "devel"
}

-- initialize the update system
---@param opt RELEASE_CHANNEL
function update.init(opt)
    ccmsi.set_channel(REL_CHAN_NAMES[opt])
end

-- check for updates and schedule the next check in 23-25 hours
---@details on fail, will retry in 0.5-1.5 hours instead
---@return boolean has_update successfully checked for updates and found updates available
function update.check()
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

            if l_v and ccmsi.is_update(l_v, r_v) > 0 then
                has_update = true

                log.info(util.c("update.check(): newer version ", r_v, " of ", k, " available (current ", l_v, ")"))
            end
        end
    else
        -- failed, try again in 0.5-1.5 hours
        auto_check_next = (30 * 60) + (math.random(0, 30) * 60)
    end

    tcd.abort(update.check)
    tcd.dispatch_unique(auto_check_next, update.check)

    log.debug("update.check(): scheduled next check in " .. auto_check_next .. "s")

    return ok and has_update
end

return update
