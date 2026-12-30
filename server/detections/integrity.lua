local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Perms = Vantix.Perms
local Detect = Vantix.Detect
local FP = Vantix.Fingerprint

local res = GetCurrentResourceName()
local hits = U.counter()
local registered = {}
local payload

local function startedResources()
    local out = {}
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        if name and GetResourceState(name) == 'started' then
            out[#out + 1] = name
        end
    end
    return out
end

local function clientRules()
    local out = {}
    for id, rule in pairs(Settings.get('rules')) do
        if id:sub(1, 2) == 'c_' and rule.on then
            out[id] = rule
        end
    end
    return out
end

local function clientWeapons()
    local out = {}
    for _, name in ipairs(Settings.get('lists').weapons) do
        if not Vantix.Scan.uses('weapons', name) then out[#out + 1] = name end
    end
    return out
end

RegisterNetEvent('vantix:ready', function(marker)
    local src = source
    local s = Players.get(src)
    if not s or s.ready or s.dropped then return end
    s.ready = true
    s.seed = U.randomId(16)
    s.beat = 0
    s.lastBeat = GetGameTimer()

    local newMarker = FP.marker(s, marker)
    if s.dropped then return end
    if newMarker then
        FP.marker(s, newMarker)
    end

    TriggerClientEvent('vantix:init', src, {
        seed = s.seed,
        code = payload,
        marker = newMarker,
        lang = Vantix.lang,
        interval = Settings.get('general').heartbeat.interval,
        rules = clientRules(),
        weapons = clientWeapons(),
        resources = startedResources(),
        traces = Vantix.Signatures.client(),
        staff = Perms.isStaff(src),
    })
end)

RegisterNetEvent('vantix:hb', function(n, token, ticks)
    local src = source
    local s = Players.get(src)
    if not s or not s.ready then return end
    if type(n) ~= 'number' or n <= s.beat or token ~= U.hash(('%s:%d'):format(s.seed, math.floor(n))) then
        Detect.flag(src, 'heartbeat_invalid', { got = tostring(n), last = s.beat })
        return
    end
    s.beat = n
    s.lastBeat = GetGameTimer()

    -- The heartbeat keeps coming but the checks no longer run: someone killed that thread.
    if type(ticks) == 'number' and ticks > (s.ticks or -1) then
        s.ticks, s.stalled = ticks, 0
        return
    end
    s.stalled = (s.stalled or 0) + 1
    if s.stalled >= Detect.rule('client_stalled').beats then
        s.stalled = 0
        Detect.flag(src, 'client_stalled', { beats = Detect.rule('client_stalled').beats })
    end
end)

local function clean(details)
    local out, n = {}, 0
    for k, v in pairs(details) do
        local t = type(v)
        if type(k) == 'string' and #k <= 24 and (t == 'number' or t == 'boolean' or (t == 'string' and #v <= 80)) then
            out[k] = v
            n = n + 1
            if n >= 8 then break end
        end
    end
    return out
end

RegisterNetEvent('vantix:report', function(ruleId, details)
    local src = source
    local s = Players.get(src)
    if not s or not s.ready then return end
    if hits:hit(src, 'report', 10) > 20 then
        Detect.flag(src, 'report_spam', {})
        return
    end
    if type(ruleId) ~= 'string' or not ruleId:match('^c_[%w_]+$') or not Detect.rule(ruleId) then return end
    Detect.flag(src, ruleId, clean(type(details) == 'table' and details or {}))
end)

local FRAMEWORKS = {
    { '^esx', { 'es_extended' } },
    { '^qb', { 'qb-core', 'qbx_core' } },
    { '^vrp', { 'vrp' } },
}

local function running(resource)
    local state = GetResourceState(resource)
    return state ~= 'missing' and state ~= 'unknown'
end

-- 'esx_billing:sendBill' belongs to esx_billing, and to anything else on a server that runs ESX.
local function owned(event)
    local prefix = event:match('^([^:]+):')
    if not prefix then return false end
    if running(prefix) then return true end
    for _, framework in ipairs(FRAMEWORKS) do
        if prefix:lower():find(framework[1]) then
            for _, resource in ipairs(framework[2]) do
                if running(resource) then return true end
            end
        end
    end
    return false
end

local function isTrap(name)
    -- Until the scripts have been read once there is no way to know who registers what.
    if not Vantix.Scan.result() or Vantix.Scan.registers(name) or owned(name) then return false end
    for _, trap in ipairs(Settings.get('lists').traps) do
        if trap == name then return true end
    end
    return false
end

local function register(name)
    if registered[name] or type(name) ~= 'string' or name:sub(1, 7) == 'vantix:' then return end
    registered[name] = true
    RegisterNetEvent(name, function()
        local src = tonumber(source)
        if not src or not Players.get(src) then return end
        if isTrap(name) then
            Detect.flag(src, 'trap_event', { event = name })
            return
        end
        local limit = Settings.get('lists').watched[name]
        if limit and hits:hit(src, name, limit[2]) > limit[1] then
            Detect.flag(src, 'event_spam', { event = name, limit = limit[1], seconds = limit[2] })
        end
    end)
end

local function registerAll()
    local l = Settings.get('lists')
    for _, name in ipairs(l.traps) do register(name) end
    for name in pairs(l.watched) do register(name) end
end

AddEventHandler('vantix:settingsChanged', function(section)
    if section == 'lists' and Vantix.started then
        registerAll()
    end
end)

AddStateBagChangeHandler(nil, nil, function(bag, key, _, source)
    local src = tonumber(source)
    if not src or src == 0 or not Vantix.started then return end
    if not Players.get(src) then return end

    for _, protected in ipairs(Settings.get('lists').protectedBags) do
        if protected == key then
            Detect.flag(src, 'statebag_tamper', { bag = bag, key = key })
            return
        end
    end
    local rule = Detect.rule('statebag_spam')
    if hits:hit(src, 'statebag', rule.seconds) > rule.limit then
        Detect.flag(src, 'statebag_spam', { bag = bag, key = key })
    end
end)

AddEventHandler('onResourceStart', function(name)
    if Vantix.started and name ~= res then
        TriggerClientEvent('vantix:resource', -1, name, true)
    end
end)

AddEventHandler('onResourceStop', function(name)
    if Vantix.started and name ~= res then
        TriggerClientEvent('vantix:resource', -1, name, false)
    end
end)

AddEventHandler('vantix:playerGone', function(src)
    hits:forget(src)
end)

Vantix.onStart(function()
    payload = LoadResourceFile(res, 'client/checks.lua')
    if not payload then
        Vantix.log('error', 'client/checks.lua is missing. Client checks are disabled.')
    end
    registerAll()

    CreateThread(function()
        while true do
            Wait(5000)
            local hb = Settings.get('general').heartbeat
            local now = GetGameTimer()
            for src, s in pairs(Players.all()) do
                if payload and not s.dropped then
                    if not s.ready then
                        -- The clock only starts once the player has a ped: downloads can take minutes.
                        if s.spawnedAt and now - s.spawnedAt > hb.loadTimeout * 1000 then
                            s.spawnedAt = now
                            Detect.flag(src, 'heartbeat_lost', { stage = 'load' })
                        end
                    elseif now - s.lastBeat > hb.timeout * 1000 then
                        s.lastBeat = now
                        Detect.flag(src, 'heartbeat_lost', { stage = 'running' })
                    end
                end
            end
        end
    end)
end)
