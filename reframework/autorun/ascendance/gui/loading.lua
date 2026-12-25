local core = require("ascendance.core")

local loading = {}

local API = core.api {
    open = { "app.GUI010000", "onOpen()" },
    find = { "via.gui.GUI", "findParameterVariable(System.String)" },
    is_valid = { "via.gui.ParameterVariable", "IsValid()" },
    set_uint = { "via.gui.ParameterVariable", "set_ValueUnsignedInt(System.UInt32)" },
}

function loading.install()
    if not (API.open and API.find and API.is_valid and API.set_uint) then
        return
    end

    sdk.hook(sdk.find_type_definition("app.GUI010000"):get_method(API.open), function(args)
        core.guard("loading screen", function()
            local gui = sdk.to_managed_object(args[2]):get_field("_GUI")
            local layout = gui and gui:call(API.find, "MR_Layout")
            if layout and layout:call(API.is_valid) then
                layout:call(API.set_uint, 1)
            end
        end)
    end)
end

return loading
