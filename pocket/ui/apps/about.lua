--
-- About Page
--

local comms      = require("scada-common.comms")
local update     = require("scada-common.update")
local util       = require("scada-common.util")

local lockbox    = require("lockbox")

local ioctl      = require("pocket.ioctl")
local pocket     = require("pocket.pocket")

local core       = require("graphics.core")

local Div        = require("graphics.elements.Div")
local ListBox    = require("graphics.elements.ListBox")
local MultiPane  = require("graphics.elements.MultiPane")
local TextBox    = require("graphics.elements.TextBox")

local PushButton = require("graphics.elements.controls.PushButton")

local ALIGN = core.ALIGN
local cpair = core.cpair

local APP_ID = pocket.APP_ID

-- create about page view
---@param root Container parent
local function new_view(root)
    local db = ioctl.get_db()
    local ps = db.ps

    local frame = Div{parent=root,y=1}

    local app = db.nav.register_app(APP_ID.ABOUT, frame)

    local about_page = app.new_page(nil, 1)
    local nt_page = app.new_page(about_page, 2)
    local fw_page = app.new_page(about_page, 3)
    local up_page = app.new_page(about_page, 4)
    local hw_page = app.new_page(about_page, 5)

    local about = Div{parent=frame,y=2}

    TextBox{parent=about,y=1,text="System Information",alignment=ALIGN.CENTER}

    local btn_fg_bg = cpair(colors.lightBlue, colors.black)
    local btn_active = cpair(colors.white, colors.black)
    local label = cpair(colors.lightGray, colors.black)

    local menu_body = Div{parent=about,x=2,y=3}

    PushButton{parent=menu_body,text="Network             >",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=nt_page.nav_to}
    PushButton{parent=menu_body,text="Firmware            >",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=fw_page.nav_to}
    PushButton{parent=menu_body,text="Updates             >",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=up_page.nav_to}
    PushButton{parent=menu_body,text="Host Details        >",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=hw_page.nav_to}

    --#region Network Details

    local config = pocket.config

    local nt_div = Div{parent=frame,y=2}
    TextBox{parent=nt_div,y=1,text="Network Details",alignment=ALIGN.CENTER}

    PushButton{parent=nt_div,x=2,y=1,text="<",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=about_page.nav_to}

    local nt_body = Div{parent=nt_div,x=2,y=3}

    TextBox{parent=nt_body,text="Pocket Address",fg_bg=label}
    TextBox{parent=nt_body,text=util.c(os.getComputerID(),":",config.PKT_Channel)}

    nt_body.line_break()
    TextBox{parent=nt_body,text="Supervisor Address",fg_bg=label}
    local sv = TextBox{parent=nt_body,text=""}

    nt_body.line_break()
    TextBox{parent=nt_body,text="Coordinator Address",fg_bg=label}
    local crd = TextBox{parent=nt_body,text=""}

    sv.register(db.ps, "sv_addr", sv.set_value)
    crd.register(db.ps, "api_addr", crd.set_value)

    nt_body.line_break()
    TextBox{parent=nt_body,text="Message Authentication",fg_bg=label}
    local auth = util.trinary(type(config.AuthKey) == "string" and string.len(config.AuthKey) > 0, "HMAC-MD5", "None")
    TextBox{parent=nt_body,text=auth}

    --#endregion

    --#region Firmware Versions

    local fw_div = Div{parent=frame,y=2}
    TextBox{parent=fw_div,y=1,text="Firmware Versions",alignment=ALIGN.CENTER}

    PushButton{parent=fw_div,x=2,y=1,text="<",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=about_page.nav_to}

    local fw_body = Div{parent=fw_div,x=2,y=3}

    local fw_list_box = ListBox{parent=fw_body,scroll_height=100,nav_fg_bg=cpair(colors.lightGray,colors.gray),nav_active=cpair(colors.white,colors.gray)}

    local fw_list = Div{parent=fw_list_box,height=18}

    TextBox{parent=fw_list,text="Pocket Version",fg_bg=label}
    TextBox{parent=fw_list,text=db.version}

    fw_list.line_break()
    TextBox{parent=fw_list,text="Comms Version",fg_bg=label}
    TextBox{parent=fw_list,text=comms.version}

    fw_list.line_break()
    TextBox{parent=fw_list,text="API Version",fg_bg=label}
    TextBox{parent=fw_list,text=comms.api_version}

    fw_list.line_break()
    TextBox{parent=fw_list,text="Common Lib Version",fg_bg=label}
    TextBox{parent=fw_list,text=util.version}

    fw_list.line_break()
    TextBox{parent=fw_list,text="Graphics Version",fg_bg=label}
    TextBox{parent=fw_list,text=core.version}

    fw_list.line_break()
    TextBox{parent=fw_list,text="Lockbox Version",fg_bg=label}
    TextBox{parent=fw_list,text=lockbox.version}

    --#endregion

    --#region Update Management (local pocket updates, not system-wide control)

    local up_div = Div{parent=frame,y=2}
    TextBox{parent=up_div,y=1,text="Pocket Updates",alignment=ALIGN.CENTER}

    PushButton{parent=up_div,x=2,y=1,text="<",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=about_page.nav_to}

    local up_body = Div{parent=up_div,x=2,y=3}

    if not update.HAS_CCMSI then
        TextBox{parent=up_body,text="CCMSI was not detected!"}
        up_body.line_break()
        TextBox{parent=up_body,text="To manage updates, CCMSI 3.0+ must be installed.",fg_bg=label}
    else
        local up_list_box = ListBox{parent=up_body,scroll_height=100,nav_fg_bg=cpair(colors.lightGray,colors.gray),nav_active=cpair(colors.white,colors.gray)}

        local up_list = Div{parent=up_list_box,y=2,height=38}

        TextBox{parent=up_list,text="Update Channel",fg_bg=label}
        TextBox{parent=up_list,text=update.CHANNEL_NAMES[1]}

        up_list.line_break()
        PushButton{parent=up_list,text="Check for Updates",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=function ()
            ioctl.report_has_update(update.check(ioctl.report_checked_versions))
        end}

        up_list.line_break()
        TextBox{parent=up_list,text="Last Checked",fg_bg=label}
        local last = TextBox{parent=up_list,text="not checked"}
        last.register(ps, "update_check_time", function (t) last.set_value(os.date("!%Y-%m-%d %H:%M:%S", t)) end)

        local function pkg_block(name, package)
            up_list.line_break()

            local block = Div{parent=up_list,height=4}
            TextBox{parent=block,text=name,fg_bg=cpair(colors.purple,colors._INHERIT)}

            TextBox{parent=block,text="Installed: ",fg_bg=label}
            local inst = TextBox{parent=block,x=12,y=2,text="unknown"}

            TextBox{parent=block,text="Available: ",fg_bg=label}
            local avail = TextBox{parent=block,x=12,y=3,text="unknown"}

            local msg = TextBox{parent=block,text="unknown status"}

            inst.register(ps, package .. "_installed", inst.set_value)
            avail.register(ps, package .. "_available", avail.set_value)
            msg.register(ps, package .. "_is_update", function(is_update)
                if is_update < 0 then
                    msg.set_value("downgrade available")
                    msg.recolor(colors.orange, colors._INHERIT)
                elseif is_update == 0 then
                    msg.set_value("up to date")
                    msg.recolor(colors.green, colors._INHERIT)
                else
                    msg.set_value("update available")
                    msg.recolor(colors.yellow, colors._INHERIT)
                end
            end)
        end

        pkg_block("Pocket Application", "pocket")
        pkg_block("Comms Protocol", "comms")
        pkg_block("Bootloader", "bootloader")
        pkg_block("Common Library", "common")
        pkg_block("Graphics Library", "graphics")
        pkg_block("Lockbox Library", "lockbox")
    end

    --#endregion

    --#region Host Details

    local hw_div = Div{parent=frame,y=2}
    TextBox{parent=hw_div,y=1,text="Host Details",alignment=ALIGN.CENTER}

    PushButton{parent=hw_div,x=2,y=1,text="<",fg_bg=btn_fg_bg,active_fg_bg=btn_active,callback=about_page.nav_to}

    local hw_body = Div{parent=hw_div,x=2,y=3}

    TextBox{parent=hw_body,text="Lua Version",fg_bg=label}
    TextBox{parent=hw_body,text=_VERSION}

    hw_body.line_break()
    TextBox{parent=hw_body,text="Environment",fg_bg=label}
    TextBox{parent=hw_body,text=_HOST,height=6}

    --#endregion

    local root_pane = MultiPane{parent=frame,y=1,panes={about,nt_div,fw_div,up_div,hw_div}}

    app.set_root_pane(root_pane)
end

return new_view
