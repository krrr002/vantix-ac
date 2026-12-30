local queue = {}
local colors = { info = '^7', ok = '^2', warn = '^3', error = '^1' }

Vantix.started = false
Vantix.lang = Config.locale

function Vantix.onStart(fn)
    queue[#queue + 1] = fn
end

function Vantix.log(level, msg, ...)
    if select('#', ...) > 0 then
        msg = msg:format(...)
    end
    print(('^5[%s]^7 %s%s^7'):format(Vantix.Brand.name, colors[level] or '', msg))
end

local function intact()
    local brand = Vantix.Brand
    local res = GetCurrentResourceName()
    if res ~= brand.resource or GetResourceMetadata(res, 'name', 0) ~= brand.resource then
        Vantix.log('error', 'This resource must keep its original name "%s". Rename the folder back and restart.', brand.resource)
        return false
    end
    return true
end

function Vantix.boot()
    if not intact() then return end
    CreateThread(function()
        Vantix.Store.init()
        for _, fn in ipairs(queue) do
            fn()
        end
        Vantix.started = true
        Vantix.log('ok', 'v%s ready (%s storage)', Vantix.Brand.version, Vantix.Store.backend)
    end)
end
