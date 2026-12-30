local Players = {}
Vantix.Players = Players

local U = Vantix.Utils
local Settings = Vantix.Settings
local Perms = Vantix.Perms
local sessions = {}
local profiles

function Players.ids(src)
    local ids = {}
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        local kind = id:match('^([%w_]+):')
        if kind then
            ids[kind] = id
        end
    end
    return ids
end

function Players.idList(ids)
    local out = {}
    for kind, id in pairs(ids) do
        -- IPs are shared and dynamic, they never identify a player on their own.
        if kind ~= 'ip' then
            out[#out + 1] = id
        end
    end
    return out
end

function Players.tokens(src)
    local out = {}
    for i = 0, GetNumPlayerTokens(src) - 1 do
        out[#out + 1] = GetPlayerToken(src, i)
    end
    return out
end

function Players.keyOf(ids)
    return ids.license or ids.license2 or ids.fivem or ids.steam or ids.discord
end

function Players.get(src)
    return sessions[tonumber(src)]
end

function Players.all()
    return sessions
end

function Players.profile(key)
    return key and profiles:get(key)
end

function Players.profiles()
    return profiles
end

function Players.saveProfile(key, profile)
    profiles:set(key, profile)
end

local function touchProfile(s)
    local p = profiles:get(s.key) or { first = os.time(), ids = {}, tokens = {}, markers = {}, detections = 0, joins = 0 }
    if p.name and p.name ~= s.name then
        p.names = p.names or {}
        table.insert(p.names, 1, p.name)
        p.names[9] = nil
    end
    p.name = s.name
    p.last = os.time()
    p.joins = p.joins + 1
    p.ip = s.ids.ip
    p.lastTokens = s.tokens
    for _, id in ipairs(Players.idList(s.ids)) do
        p.ids[id] = true
    end
    for _, token in ipairs(s.tokens) do
        p.tokens[token] = true
    end
    profiles:set(s.key, p)
    Vantix.Fingerprint.learn(s.key, s.tokens, {})
    return p
end

-- Adds the time played since the last save to the profile.
function Players.clock(s)
    local p = profiles:get(s.key)
    if not p then return end
    local now = os.time()
    p.playtime = (p.playtime or 0) + math.max(0, now - (s.clocked or s.joined))
    p.last = now
    s.clocked = now
    profiles:set(s.key, p)
end

function Players.addRisk(s, amount)
    s.risk = math.max(0, s.risk + amount)
end

function Players.event(s, kind, data)
    local list = s.events
    list[#list + 1] = { t = os.time(), kind = kind, data = data }
    if #list > 30 then
        table.remove(list, 1)
    end
end

function Players.snapshot(s)
    return { trail = U.clone(s.trail), events = U.clone(s.events) }
end

function Players.summary(s)
    local roleId = Perms.roleOf(s.src)
    return {
        src = s.src,
        name = s.name,
        key = s.key,
        risk = math.floor(s.risk),
        observed = s.observed or false,
        duty = s.duty or false,
        role = roleId,
        joined = s.joined,
        ping = GetPlayerPing(s.src),
    }
end

local function create(src, fresh)
    local ids = Players.ids(src)
    local s = {
        src = src,
        name = GetPlayerName(src) or 'unknown',
        ids = ids,
        key = Players.keyOf(ids) or ('src:' .. src),
        tokens = Players.tokens(src),
        joined = os.time(),
        joinedAt = GetGameTimer(),
        risk = 0,
        exempt = {},
        last = {},
        trail = {},
        events = {},
        aim = { hits = 0, head = 0 },
        graceUntil = GetGameTimer() + 30000,
    }
    sessions[src] = s
    local profile = touchProfile(s)

    if fresh then
        local fp = Vantix.Fingerprint.take(s.key)
        if fp then
            s.fp = fp
            s.observed = fp.observe
            SetTimeout(5000, function()
                if sessions[src] ~= s then return end
                Vantix.Detect.flag(src, fp.score >= 50 and 'alt_account' or 'spoof_signals', { score = fp.score, reasons = fp.reasons })
            end)
        end
        if profile.watch then
            Vantix.notifyAdmins('players.view', L('watch_joined', s.name, src, profile.watch.reason or '-'), 'warn')
        end
        Vantix.Discord.connection(s, 'join')
        TriggerEvent('vantix:playerJoined', src)
    end
    return s
end

function Vantix.notify(src, text, kind)
    TriggerClientEvent('vantix:notify', src, { text = text, kind = kind or 'info' })
end

-- Alerts are for staff on duty. `everyone` is for the few that staff off duty should hear too.
function Vantix.notifyAdmins(perm, text, kind, everyone)
    for _, src in ipairs(Perms.online(perm)) do
        local s = sessions[src]
        if everyone or (s and s.duty) then
            Vantix.notify(src, text, kind)
        end
    end
end

AddEventHandler('playerJoining', function()
    local src = tonumber(source)
    if not Vantix.started or not src then return end
    create(src, true)
end)

AddEventHandler('playerDropped', function(reason)
    local src = tonumber(source)
    local s = src and sessions[src]
    if not s then return end
    pcall(Vantix.Bridge.refresh, s)
    Players.clock(s)
    sessions[src] = nil
    TriggerEvent('vantix:playerGone', src)
    Vantix.Discord.connection(s, 'leave', reason)
end)

Vantix.onStart(function()
    profiles = Vantix.Store.open('players')
    for _, id in ipairs(GetPlayers()) do
        create(tonumber(id), false)
    end

    CreateThread(function()
        local ticks = 0
        while true do
            Wait(60000)
            local decay = Settings.get('general').risk.decay
            for _, s in pairs(sessions) do
                Players.addRisk(s, -decay)
            end
            ticks = ticks + 1
            if ticks % 5 == 0 then
                for _, s in pairs(sessions) do
                    Players.clock(s)
                end
            end
        end
    end)
end)
