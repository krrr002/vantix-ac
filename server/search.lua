local Players = Vantix.Players
local Bans = Vantix.Bans
local Detect = Vantix.Detect
local Admin = Vantix.Admin
local Perms = Vantix.Perms
local Audit = Vantix.Audit
local U = Vantix.Utils

local function onlineByKey()
    local out = {}
    for src, s in pairs(Players.all()) do
        out[s.key] = src
    end
    return out
end

local function matches(key, profile, needle)
    if key:lower():find(needle, 1, true) then return true end
    if profile.name and profile.name:lower():find(needle, 1, true) then return true end
    for _, name in ipairs(profile.names or {}) do
        if name:lower():find(needle, 1, true) then return true end
    end
    for id in pairs(profile.ids or {}) do
        if id:lower():find(needle, 1, true) then return true end
    end
    for _, item in ipairs(profile.info or {}) do
        if tostring(item.value):lower():find(needle, 1, true) then return true end
    end
    return false
end

local function playtime(profile, s)
    local total = profile.playtime or 0
    if s then
        total = total + math.max(0, os.time() - (s.clocked or s.joined))
    end
    return total
end

Admin.on('search.players', 'players.view', function(_, args)
    local needle = tostring(args.query or ''):lower():sub(1, 64)
    local online = onlineByKey()
    local list, total = {}, 0

    for key, profile in pairs(Players.profiles():all()) do
        total = total + 1
        if needle == '' or matches(key, profile, needle) then
            local src = online[key]
            list[#list + 1] = {
                key = key, name = profile.name or '?', last = profile.last, src = src,
                detections = profile.detections or 0, playtime = playtime(profile, src and Players.get(src)),
                watch = profile.watch ~= nil,
            }
        end
    end
    table.sort(list, function(a, b)
        if (a.src ~= nil) ~= (b.src ~= nil) then return a.src ~= nil end
        return (a.last or 0) > (b.last or 0)
    end)
    for i = #list, 61, -1 do
        list[i] = nil
    end
    return { players = list, total = total }
end)

Admin.on('search.get', 'players.view', function(_, args)
    local key = tostring(args.key or '')
    local profile = Players.profile(key)
    if not profile then return { error = 'gone' } end
    local src = onlineByKey()[key]

    local ids = {}
    for id in pairs(profile.ids or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    local tokens = 0
    for _ in pairs(profile.tokens or {}) do tokens = tokens + 1 end

    local bans = {}
    for _, ban in pairs(Bans.all()) do
        local mine = false
        for _, id in ipairs(ban.ids) do
            if profile.ids and profile.ids[id] then mine = true break end
        end
        if mine then
            bans[#bans + 1] = {
                id = ban.id, reason = ban.reason, by = ban.by, at = ban.at, expires = ban.expires,
                active = ban.active and not (ban.expires and ban.expires <= os.time()),
            }
        end
    end
    table.sort(bans, function(a, b) return a.at > b.at end)

    local history = {}
    for _, det in ipairs(Detect.latest(2000)) do
        if det.license == key then
            history[#history + 1] = { id = det.id, t = det.t, rule = det.rule, severity = det.severity, action = det.action }
            if #history >= 30 then break end
        end
    end

    return {
        key = key, name = profile.name or '?', names = profile.names or {}, src = src,
        ids = ids, tokens = tokens, first = profile.first, last = profile.last, joins = profile.joins or 0,
        playtime = playtime(profile, src and Players.get(src)), detections = profile.detections or 0,
        info = profile.info or {}, notes = profile.notes or {}, watch = profile.watch,
        bans = bans, history = history,
    }
end)

local function keys(map)
    local out = {}
    for value in pairs(map or {}) do
        out[#out + 1] = value
    end
    return out
end

-- Bans someone who is not connected, with everything the profile knows about them.
Admin.on('search.ban', 'sanction.tempban', function(src, args)
    local key = tostring(args.key or '')
    local profile = Players.profile(key)
    if not profile then return { error = 'gone' } end

    local duration = U.parseDuration(args.duration)
    if not duration and not Perms.has(src, 'sanction.permban') then return { error = 'forbidden' } end
    local ids = keys(profile.ids)
    if Perms.rankOfIds(ids) >= Perms.rank(src) then return { error = 'rank' } end

    local reason = tostring(args.reason or ''):sub(1, 300)
    local online = onlineByKey()[key]
    local s = online and Players.get(online)
    local ban
    if s then
        ban = Bans.player(s, { reason = reason ~= '' and reason or nil, duration = duration, by = Audit.actor(src) })
    else
        ban = Bans.add({
            name = profile.name, ids = ids, tokens = keys(profile.tokens), markers = keys(profile.markers),
            reason = reason ~= '' and reason or nil, duration = duration, by = Audit.actor(src),
        })
    end
    Audit.log(src, 'player.ban', profile.name, { ban = ban.id, duration = args.duration or 'perm', offline = s == nil })
    return { ok = true, ban = ban.id }
end)
