--
-- Flow Display Splash Screen
--

local ioctl   = require("coordinator.ioctl")

local style   = require("coordinator.ui.style")

local core    = require("graphics.core")

local Image   = require("graphics.elements.Image")
local TextBox = require("graphics.elements.TextBox")

local Waiting = require("graphics.elements.animations.Waiting")

local ALIGN = core.ALIGN

-- create new flow splash screen
---@param main DisplayBox flow displaybox
local function init(main)
    local mid_x, mid_y = math.floor(main.get_width() / 2), math.floor(main.get_height() / 2)

    local status

    -- if height is okay for a single unit, it can still be too small for logo
    if main.get_height() < 38 then
        Waiting{parent=main,x=mid_x-2,y=mid_y-4}

        status = TextBox{parent=main,x=mid_x-15,y=mid_y+2,width=30,text="Waiting...",alignment=ALIGN.CENTER}
    else
        local variant = (style.theme.text == colors.black) and "light.nfp" or "dark.nfp"

        Image{parent=main,x=mid_x-14,y=mid_y-18,nfp="/coordinator/ui/imgs/cc-mek-scada_"..variant}

        Waiting{parent=main,x=mid_x-2,y=mid_y+12}

        status = TextBox{parent=main,x=mid_x-15,y=mid_y+17,width=30,text="Waiting...",alignment=ALIGN.CENTER}
    end

    status.register(ioctl.get_db().os_ps, "splash_status_flow", status.set_value)
end

return init
