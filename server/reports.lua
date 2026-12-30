local Reports = {}
Vantix.Reports = Reports

local U = Vantix.Utils
local Players = Vantix.Players
local Audit = Vantix.Audit
local Admin = Vantix.Admin
local Discord = Vantix.Discord
local Perms = Vantix.Perms
local Detect = Vantix.Detect

local CATEGORIES = { 'player', 'bug', 'help', 'other' }
local VALID = U.set(CATEGORIES)
local COLOURS = { player = 0xff8f85, bug = 0xffc061, help = 0x8fd3ff, other = 0xa8b8d0 }
local MAX_TEXT = 600
local MAX_OPEN = 3
local COOLDOWN = 60
local WAVE = { reporters = 3, seconds = 600 }

local store
local code
local sent = {}
local calls = U.counter()
local lastSent = {}

local function onlineByKey()
    local out = {}
    for src, s in pairs(Players.all()) do
        out[s.key] = src
    end
    return out
end

local function trim(text)
    return (tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function all()
    return store:latest(500)
end

local function mine(key)
    local out = {}
    for _, r in ipairs(all()) do
        if r.key == key then
            out[#out + 1] = {
                id = r.id, t = r.t, category = r.category, text = r.text:sub(1, 120),
                state = r.state == 'open' and 'open' or 'attended', by = r.by,
            }
            if #out >= 5 then break end
        end
    end
    return out
end

function Reports.open(src)
    local s = Players.get(src)
    if not s or not Vantix.started then return false end

    local ped = GetPlayerPed(src)
    local here = ped and ped ~= 0 and DoesEntityExist(ped) and GetEntityCoords(ped) or nil
    local players = {}
    for id, other in pairs(Players.all()) do
        if id ~= src then
            local otherPed = GetPlayerPed(id)
            local near = here ~= nil and otherPed ~= 0 and DoesEntityExist(otherPed) and #(GetEntityCoords(otherPed) - here) < 60.0
            -- Only whether they are close: exact distances would tell players where everyone is.
            players[#players + 1] = { src = id, name = other.name, near = near }
        end
    end
    table.sort(players, function(a, b)
        if a.near ~= b.near then return a.near end
        return a.src < b.src
    end)

    TriggerClientEvent('vantix:ticket:open', src, {
        lang = Vantix.lang, brand = Vantix.Brand, categories = CATEGORIES, players = players,
        mine = mine(s.key), max = MAX_TEXT,
    })
    return true
end

-- Several different players reporting the same one in a few minutes is worth a closer look.
local function wave(report)
    local target = report.target and Players.get(onlineByKey()[report.target.key])
    if not target or target.observed then return end
    local reporters, n = {}, 0
    for _, r in ipairs(all()) do
        if r.target and r.target.key == report.target.key and os.time() - r.t <= WAVE.seconds and not reporters[r.key] then
            reporters[r.key] = true
            n = n + 1
        end
    end
    if n < WAVE.reporters then return end
    target.observed = true
    Vantix.notifyAdmins('reports.view', L('alert_report_wave', target.name, target.src, n), 'warn')
    Admin.push('players')
end

local function create(s, data)
    local category = tostring(data.category or '')
    local text = trim(data.text):sub(1, MAX_TEXT)
    if not VALID[category] then return { error = 'invalid' } end
    if #text < 10 then return { error = 'short' } end
    if (lastSent[s.key] or 0) + COOLDOWN > os.time() then return { error = 'cooldown' } end

    local open = 0
    for _, r in ipairs(all()) do
        if r.key == s.key and r.state == 'open' then open = open + 1 end
    end
    if open >= MAX_OPEN then return { error = 'limit' } end

    local target = category == 'player' and Players.get(data.target) or nil
    if target and target.src == s.src then target = nil end

    local ped = GetPlayerPed(s.src)
    local pos = ped and ped ~= 0 and DoesEntityExist(ped) and GetEntityCoords(ped) or nil
    local report = store:push({
        t = os.time(), category = category, state = 'open', text = text,
        src = s.src, name = s.name, key = s.key,
        target = target and { src = target.src, name = target.name, key = target.key } or nil,
        pos = pos and { x = math.floor(pos.x), y = math.floor(pos.y), z = math.floor(pos.z) } or nil,
    })
    lastSent[s.key] = os.time()

    Vantix.notifyAdmins('reports.view', L('alert_report', L('ticket.' .. category), s.name, s.src), 'info', true)
    Admin.push('report', nil, 'reports.view')
    Discord.send('reports', {
        title = L('d_report', report.id, L('ticket.' .. category)),
        description = text,
        color = COLOURS[category],
        fields = {
            { name = L('d_report_from'), value = ('%s [%d]'):format(s.name, s.src), inline = true },
            { name = L('d_report_target'), value = target and ('%s [%d]'):format(target.name, target.src) or '-', inline = true },
            { name = L('d_report_where'), value = pos and ('%.0f, %.0f, %.0f'):format(pos.x, pos.y, pos.z) or '-', inline = true },
        },
    })
    if target then wave(report) end
    return { ok = true, id = report.id, mine = mine(s.key) }
end

RegisterNetEvent('vantix:ticket:call', function(id, action, data)
    local src = source
    local s = Players.get(src)
    local result
    if not s or not Vantix.started or calls:hit(src, 'ticket', 10) > 8 then
        result = { error = 'busy' }
    elseif action == 'mine' then
        result = { mine = mine(s.key) }
    elseif action == 'send' then
        local ok, value = pcall(create, s, type(data) == 'table' and data or {})
        result = ok and value or { error = 'internal' }
        if not ok then Vantix.log('error', 'report failed: %s', value) end
    else
        result = { error = 'invalid' }
    end
    TriggerClientEvent('vantix:rpc:result', src, id, result)
end)

local function summary(r, online)
    return {
        id = r.id, t = r.t, category = r.category, attended = r.state ~= 'open', text = r.text,
        name = r.name, src = online[r.key], target = r.target and r.target.name, by = r.by, help = r.help,
    }
end

local function pending()
    local n = 0
    for _, r in ipairs(all()) do
        if r.state == 'open' then n = n + 1 end
    end
    return n
end

Admin.on('reports.count', 'reports.view', function()
    return { open = pending() }
end)

Admin.on('reports.list', 'reports.view', function()
    local online, list = onlineByKey(), {}
    for _, r in ipairs(all()) do
        list[#list + 1] = summary(r, online)
    end
    return { reports = list, open = pending() }
end)

local function changed(r)
    store:set(r.id, r)
    Admin.push('report', nil, 'reports.view')
end

-- Attending takes the staff member straight to the player, in noclip so nobody sees them arrive.
Admin.on('reports.attend', 'reports.handle', function(src, args)
    local r = store:get(args.id)
    if not r or r.state ~= 'open' then return { error = 'gone' } end
    local actor = Audit.actor(src)
    r.state, r.by, r.at, r.help = 'attended', actor, os.time(), nil
    changed(r)
    Audit.log(src, 'report.attend', '#' .. r.id)

    local target = onlineByKey()[r.key]
    local ped = target and target ~= src and GetPlayerPed(target) or 0
    if not ped or ped == 0 or not DoesEntityExist(ped) or not code then return { ok = true, went = false } end

    local pos = GetEntityCoords(ped)
    local bucket = GetPlayerRoutingBucket(target)
    if bucket ~= GetPlayerRoutingBucket(src) then SetPlayerRoutingBucket(src, bucket) end
    Detect.exempt(src, 'movement', 10000)
    TriggerClientEvent('vantix:attend', src, { x = pos.x + 0.8, y = pos.y, z = pos.z }, not sent[src] and code or nil)
    sent[src] = true
    Vantix.notify(target, L('ticket_claimed', actor, r.id), 'info')
    return { ok = true, went = true }
end)

-- Back to the queue: either it was not solved, or whoever took it needs someone else.
Admin.on('reports.reopen', 'reports.handle', function(src, args)
    local r = store:get(args.id)
    if not r or r.state == 'open' then return { error = 'gone' } end
    local actor = Audit.actor(src)
    r.state, r.by, r.at = 'open', nil, nil
    r.help = args.help and actor or nil
    changed(r)
    if args.help then
        for _, id in ipairs(Perms.online('reports.handle')) do
            if id ~= src then Vantix.notify(id, L('alert_report_help', actor, r.id, r.name), 'warn') end
        end
    end
    Audit.log(src, args.help and 'report.help' or 'report.reopen', '#' .. r.id)
end)

AddEventHandler('vantix:playerGone', function(src)
    sent[src] = nil
    calls:forget(src)
end)

Vantix.onStart(function()
    store = Vantix.Store.open('reports', { cap = 500 })
    code = LoadResourceFile(GetCurrentResourceName(), 'client/noclip.lua')

    local command = Config.reportCommand
    if type(command) == 'string' and command ~= '' then
        RegisterCommand(command, function(src)
            if src > 0 then Reports.open(src) end
        end, false)
    end
end)
