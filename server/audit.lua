local Audit = {}
Vantix.Audit = Audit

local log

function Audit.actor(src)
    if src == 0 then return 'console' end
    return GetPlayerName(src) or ('#' .. src)
end

function Audit.log(src, action, target, data)
    local entry = {
        t = os.time(),
        actor = Audit.actor(src),
        actorKey = src ~= 0 and Vantix.Players.keyOf(Vantix.Players.ids(src)) or nil,
        action = action,
        target = target,
        data = data,
    }
    log:push(entry)
    Vantix.Discord.admin(entry)
    return entry
end

function Audit.latest(limit)
    return log:latest(limit or 100)
end

Vantix.onStart(function()
    log = Vantix.Store.open('audit', { cap = 3000 })
end)

AddEventHandler('vantix:settingsChanged', function(section)
    if Vantix.started then
        Vantix.Discord.config('-', section)
    end
end)
