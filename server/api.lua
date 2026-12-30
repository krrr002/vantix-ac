local Players = Vantix.Players
local Perms = Vantix.Perms
local Bans = Vantix.Bans
local Detect = Vantix.Detect
local U = Vantix.Utils

-- Server-side only on purpose: an exemption a client could ask for would be a bypass.

-- exports['vantix-ac']:exempt(source, 'teleport', 5000)
-- `what` is a rule id, a group ('movement', 'entities', 'weapons'...) or '*'.
exports('exempt', function(src, what, ms)
    return Detect.exempt(tonumber(src), what, ms)
end)

exports('flag', function(src, ruleId, details)
    return Detect.flag(tonumber(src), ruleId, type(details) == 'table' and details or {})
end)

exports('ban', function(src, reason, duration)
    local s = Players.get(src)
    if not s then return nil end
    if type(duration) == 'string' then
        duration = U.parseDuration(duration)
    end
    local ban = Bans.player(s, { reason = reason, duration = duration, by = GetInvokingResource() or 'export' })
    return ban.id
end)

exports('unban', function(banId)
    return Bans.revoke(banId, GetInvokingResource() or 'export')
end)

exports('getRisk', function(src)
    local s = Players.get(src)
    return s and math.floor(s.risk) or 0
end)

exports('isObserved', function(src)
    local s = Players.get(src)
    return s ~= nil and s.observed == true
end)

exports('isStaff', function(src)
    return Perms.isStaff(tonumber(src))
end)

exports('hasPermission', function(src, perm)
    return Perms.has(tonumber(src), perm)
end)

-- For the admin menu of the server: its staff are treated like Vantix staff (never punished
-- automatically, not flagged for noclip, invisibility, invincibility or camera).
exports('setStaff', function(src, on)
    local s = Players.get(src)
    if not s then return false end
    s.external = on and true or nil
    return true
end)

exports('openReport', function(src)
    return Vantix.Reports.open(tonumber(src))
end)
