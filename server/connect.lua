local Settings = Vantix.Settings
local Players = Vantix.Players
local Bans = Vantix.Bans
local FP = Vantix.Fingerprint
local Discord = Vantix.Discord
local U = Vantix.Utils

local function showBan(deferrals, ban)
    local text = Bans.message(ban)
    deferrals.presentCard(json.encode(Bans.card(ban)))
    SetTimeout(45000, function()
        deferrals.done(text)
    end)
end

local function refuse(deferrals, text)
    local url = Settings.get('general').appealUrl
    if url ~= '' then
        text = text .. '\n' .. L('connect_appeal', url)
    end
    deferrals.done(text)
end

local Vpn = {}
Vantix.Vpn = Vpn

local allowed
local rejected = {}
local left

-- A refusal stays on a short list so a false alarm can be fixed from the panel.
local function reject(key, name, ip, kind)
    for i = #rejected, 1, -1 do
        if rejected[i].key == key then table.remove(rejected, i) end
    end
    local shown = tostring(ip):gsub('^ip:', ''):gsub('%.%d+%.%d+$', '.x.x')
    table.insert(rejected, 1, { key = key, name = name, ip = shown, kind = kind, t = os.time() })
    rejected[31] = nil
    Vantix.Admin.push('status', nil, 'system.manage')
end

function Vpn.list()
    local list = {}
    for key, row in pairs(allowed:all()) do
        list[#list + 1] = { key = key, name = row.name, by = row.by, t = row.at }
    end
    table.sort(list, function(a, b) return a.t > b.t end)
    return { rejected = rejected, allowed = list, ready = Vpn.ready(), left = left }
end

function Vpn.allow(key, by)
    for i, row in ipairs(rejected) do
        if row.key == key then
            allowed:set(key, { name = row.name, by = by, at = os.time() })
            table.remove(rejected, i)
            return row.name
        end
    end
end

function Vpn.remove(key)
    local row = allowed:get(key)
    if not row then return nil end
    allowed:delete(key)
    return row.name
end

local PRIVATE = { '^127%.', '^10%.', '^192%.168%.', '^172%.1[6-9]%.', '^172%.2%d%.', '^172%.3[01]%.', '^169%.254%.' }
local PROXY = { VPN = 'VPN', TOR = 'Tor', PUB = 'Proxy', WEB = 'Proxy', RES = 'Proxy' }
local vpnCache = {}
local warned

local function account()
    local user, key = GetConvar('vantix_scamalytics_user', ''), GetConvar('vantix_scamalytics_key', '')
    local host = GetConvar('vantix_scamalytics_host', 'api11.scamalytics.com')
    if user == '' or key == '' or not host:match('^[%w%.%-]+$') then return nil end
    return user, key, host
end

function Vpn.ready()
    return account() ~= nil
end

-- What Scamalytics says an address is, or nil when it looks like a home connection.
local function verdict(data)
    local s = data.scamalytics
    local flags = type(s.scamalytics_proxy) == 'table' and s.scamalytics_proxy or {}
    local ext = type(data.external_datasources) == 'table' and data.external_datasources or {}
    local function from(name)
        return type(ext[name]) == 'table' and ext[name] or {}
    end

    if from('x4bnet').is_tor == true then return 'Tor' end
    if flags.is_vpn == true or from('x4bnet').is_vpn == true then return 'VPN' end
    if from('firehol').is_proxy == true then return 'Proxy' end
    local kind = PROXY[from('ip2proxy').proxy_type] or PROXY[from('ip2proxy_lite').proxy_type]
    if kind then return kind end
    -- Cloud gaming also comes from datacenters, so that alone is not enough.
    local risk = s.scamalytics_risk
    if flags.is_datacenter == true and (risk == 'high' or risk == 'very high') then return 'Datacenter' end
    return nil
end

-- Asks Scamalytics whether an address belongs to a VPN or a proxy. Any failure lets the player in.
local function vpn(ip, cb)
    ip = ip and ip:match('^ip:(%d+%.%d+%.%d+%.%d+)$')
    if not ip then return cb(false) end
    for _, pattern in ipairs(PRIVATE) do
        if ip:find(pattern) then return cb(false) end
    end
    local known = vpnCache[ip]
    if known and known.untilTime > os.time() then return cb(known.kind ~= nil, known.kind) end

    local user, key, host = account()
    if not user then
        if not warned then
            warned = true
            Vantix.log('warn', 'VPN blocking is on but vantix_scamalytics_user and vantix_scamalytics_key are not set: nobody is checked.')
        end
        return cb(false)
    end

    local answered = false
    local function answer(kind)
        if answered then return end
        answered = true
        cb(kind ~= nil, kind)
    end
    local url = ('https://%s/v3/%s?key=%s&ip=%s'):format(host, U.urlencode(user), U.urlencode(key), ip)
    PerformHttpRequest(url, function(status, body)
        local ok, data = pcall(json.decode, body or '')
        local s = ok and type(data) == 'table' and data.scamalytics
        if status ~= 200 or type(s) ~= 'table' or s.status ~= 'ok' then return answer(nil) end
        if type(s.credits) == 'table' and tonumber(s.credits.remaining) then
            left = math.floor(tonumber(s.credits.remaining))
        end
        local kind = verdict(data)
        vpnCache[ip] = { kind = kind, untilTime = os.time() + 86400 }
        answer(kind)
    end, 'GET')
    SetTimeout(5000, function() answer(nil) end)
end

local function check(src, name, deferrals)
    local cfg = Settings.get('general').connect
    local ids = Players.ids(src)
    local idList = Players.idList(ids)
    local tokens = Players.tokens(src)
    local key = Players.keyOf(ids)

    for _, kind in ipairs(cfg.require) do
        if not ids[kind] then
            Discord.rejected(name, key, 'missing ' .. kind)
            return refuse(deferrals, L('connect_missing_id', kind))
        end
    end

    local ban, how = Bans.match(idList, tokens)
    if ban then
        if how ~= 'identifier' then
            Bans.extend(ban, idList, tokens)
            Discord.evasion(ban, name, how)
        end
        return showBan(deferrals, ban)
    end

    if cfg.lock and not Players.profile(key) then
        Discord.rejected(name, key, 'lockdown')
        return refuse(deferrals, L('connect_locked'))
    end

    local fp = FP.evaluate(key, ids, tokens)
    if fp.evading then
        Bans.extend(fp.evading, idList, tokens)
        Discord.evasion(fp.evading, name, 'linked account')
        return showBan(deferrals, fp.evading)
    end

    if fp.score >= 50 and cfg.altAction == 'block' then
        Discord.rejected(name, key, 'alt account: ' .. table.concat(fp.reasons, ', '))
        return refuse(deferrals, L('connect_alt'))
    end

    if fp.score >= 20 and key then
        fp.observe = fp.score >= 50 and cfg.altAction == 'observe'
        FP.hold(key, fp)
    end

    -- Staff connect from wherever they are, and so does whoever was cleared by hand.
    if not cfg.vpn or Vantix.Perms.rankOfIds(idList) > 0 or (key and allowed:get(key)) then
        return deferrals.done()
    end
    vpn(ids.ip, function(bad, kind)
        if bad then
            if key then reject(key, name, ids.ip, kind) end
            Discord.rejected(name, key, 'vpn: ' .. tostring(kind or '?'))
            return refuse(deferrals, L('connect_vpn'))
        end
        deferrals.done()
    end)
end

Vantix.onStart(function()
    allowed = Vantix.Store.open('vpn')
end)

AddEventHandler('playerConnecting', function(name, _, deferrals)
    local src = source
    if not Vantix.started then return end
    deferrals.defer()
    Wait(0)
    deferrals.update(L('connect_checking', Vantix.Brand.name))

    -- A bug in here must never lock everyone out of the server.
    local ok, err = pcall(check, src, name, deferrals)
    if not ok then
        Vantix.log('error', 'connection check failed: %s', err)
        deferrals.done()
    end
end)
