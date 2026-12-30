local Admin = {}
Vantix.Admin = Admin

local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Perms = Vantix.Perms
local Bans = Vantix.Bans
local Detect = Vantix.Detect
local Audit = Vantix.Audit
local Discord = Vantix.Discord
local Panic = Vantix.Panic
local Staff = Vantix.Staff
local Scan = Vantix.Scan

local handlers = {}
local open = {}
local calls = U.counter()

local function on(name, perm, fn)
    handlers[name] = { perm = perm, fn = fn }
end

local function fail(code)
    return { error = code }
end

-- A handler returns this when it answers later through its third argument.
Admin.later = {}

local function onDuty(src)
    local s = Players.get(src)
    return s ~= nil and s.duty == true
end

function Admin.push(kind, payload, perm)
    for src in pairs(open) do
        if onDuty(src) and (not perm or Perms.has(src, perm)) then
            TriggerClientEvent('vantix:push', src, kind, payload)
        end
    end
end

function Admin.isOpen(src)
    return open[src] == true
end

local function slim(det)
    return {
        id = det.id, t = det.t, rule = det.rule, severity = det.severity, src = det.src,
        name = det.name, license = det.license, action = det.action, risk = det.risk, fp = det.fp and true or false,
    }
end

local function labels()
    local out = {}
    local lang = Vantix.Locales[Vantix.lang] or Vantix.Locales.en
    for key, text in pairs(lang) do
        if key:find('^rule%.') or key:find('^sev%.') or key:find('^act%.') then
            out[key] = text
        end
    end
    return out
end

local function me(src)
    local roleId, role = Perms.roleOf(src)
    local perms = {}
    for _, perm in ipairs(Vantix.Permissions) do
        perms[perm] = Perms.has(src, perm)
    end
    local s = Players.get(src)
    return {
        src = src, name = GetPlayerName(src), role = roleId, roleName = role.name, rank = role.rank,
        perms = perms, duty = s and s.duty or false,
    }
end

function Admin.boot(src)
    return {
        brand = Vantix.Brand,
        lang = Vantix.lang,
        me = me(src),
        labels = labels(),
        maxPlayers = GetConvarInt('sv_maxclients', 48),
    }
end

RegisterNetEvent('vantix:panel', function(state)
    local src = source
    if not Vantix.started then return end
    if state and Perms.has(src, 'panel.open') then
        open[src] = true
        TriggerClientEvent('vantix:panel:open', src, Admin.boot(src))
    else
        open[src] = nil
        Vantix.Screens.clear(src)
    end
end)

RegisterNetEvent('vantix:rpc', function(id, name, args)
    local src = source
    local handler = handlers[name]
    local result

    if not Vantix.started or not handler or calls:hit(src, 'rpc', 5) > 60 then
        result = fail('unavailable')
    elseif not Perms.has(src, handler.perm) then
        result = fail('forbidden')
    elseif name ~= 'duty.toggle' and not onDuty(src) then
        result = fail('duty')
    else
        local answered = false
        local function reply(value)
            if answered then return end
            answered = true
            TriggerClientEvent('vantix:rpc:result', src, id, value)
        end
        local ok, value = pcall(handler.fn, src, type(args) == 'table' and args or {}, reply)
        if ok and value == Admin.later then return end
        if ok then
            return reply(value == nil and { ok = true } or value)
        end
        Vantix.log('error', 'panel call "%s" failed: %s', name, value)
        result = fail('internal')
    end
    TriggerClientEvent('vantix:rpc:result', src, id, result)
end)

on('dashboard', 'panel.open', function()
    local dayAgo = os.time() - 86400
    local detections, critical, feed = 0, 0, {}
    for _, det in ipairs(Detect.latest(2000)) do
        if det.t >= dayAgo then
            detections = detections + 1
            if det.severity == 'critical' then critical = critical + 1 end
        end
        if #feed < 30 then feed[#feed + 1] = slim(det) end
    end

    local bans, evasions = 0, 0
    for _, ban in pairs(Bans.all()) do
        if ban.at >= dayAgo then
            bans = bans + 1
            if ban.rule == 'ban_evasion' or (ban.evasions or 0) > 0 then evasions = evasions + 1 end
        end
    end

    local players, observed, alive, list = 0, 0, 0, {}
    for _, s in pairs(Players.all()) do
        players = players + 1
        if s.observed then observed = observed + 1 end
        if s.ready then alive = alive + 1 end
        list[#list + 1] = Players.summary(s)
    end
    table.sort(list, function(a, b) return a.risk > b.risk end)

    local discord = false
    for _, url in pairs(Settings.get('discord').webhooks) do
        if Discord.valid(url) then discord = true end
    end

    return {
        stats = { players = players, detections = detections, critical = critical, bans = bans, evasions = evasions, observed = observed },
        feed = feed,
        players = list,
        status = { lock = Settings.get('general').connect.lock, discord = discord, heartbeat = alive, staff = Staff.ready() },
    }
end)

on('players.list', 'players.view', function()
    local list = {}
    for _, s in pairs(Players.all()) do
        list[#list + 1] = Players.summary(s)
    end
    table.sort(list, function(a, b) return a.src < b.src end)
    return { players = list }
end)

on('players.get', 'players.view', function(_, args)
    local s = Players.get(args.src)
    if not s then return fail('gone') end
    local profile = Players.profile(s.key) or {}

    local history = {}
    for _, det in ipairs(Detect.latest(2000)) do
        if det.license == s.key then
            history[#history + 1] = slim(det)
            if #history >= 40 then break end
        end
    end

    local exempt, now = {}, GetGameTimer()
    for what, untilTime in pairs(s.exempt) do
        if untilTime > now then
            exempt[#exempt + 1] = { what = what, seconds = (untilTime - now) // 1000 }
        end
    end

    local summary = Players.summary(s)
    summary.ids = Players.idList(s.ids)
    summary.tokens = #s.tokens
    summary.first = profile.first
    summary.joins = profile.joins
    summary.playtime = (profile.playtime or 0) + math.max(0, os.time() - (s.clocked or s.joined))
    summary.info = profile.info or {}
    summary.staff = Staff.has(s.src)
    summary.totalDetections = profile.detections or 0
    summary.notes = profile.notes or {}
    summary.watch = profile.watch
    summary.fp = s.fp and { score = s.fp.score, reasons = s.fp.reasons } or nil
    summary.history = history
    summary.exempt = exempt
    summary.trail = s.trail
    summary.frozen = s.frozen or false
    summary.back = s.back ~= nil
    return summary
end)

local actions = {}

actions.warn = { perm = 'sanction.warn', ranked = true, run = function(src, s, args)
    local text = tostring(args.text or ''):sub(1, 200)
    if text == '' then text = L('warned') end
    Vantix.notify(s.src, text, 'warn')
    Discord.sanction('warn', s, Audit.actor(src), text)
    return { text = text }
end }

actions.kick = { perm = 'sanction.kick', ranked = true, run = function(src, s, args)
    local reason = tostring(args.reason or ''):sub(1, 200)
    if reason == '' then reason = L('kick_default_reason') end
    s.dropped = true
    Discord.sanction('kick', s, Audit.actor(src), reason)
    DropPlayer(s.src, L('kicked_by', Vantix.Brand.name, reason))
    return { reason = reason }
end }

actions.ban = { perm = 'sanction.tempban', ranked = true, run = function(src, s, args)
    local duration = U.parseDuration(args.duration)
    if not duration and not Perms.has(src, 'sanction.permban') then return nil, 'forbidden' end
    local reason = tostring(args.reason or ''):sub(1, 300)
    local ban = Bans.player(s, { reason = reason ~= '' and reason or nil, duration = duration, by = Audit.actor(src) })
    return { ban = ban.id, duration = args.duration or 'perm', reason = ban.reason }
end }

actions.exempt = { perm = 'players.exempt', run = function(_, s, args)
    local what = tostring(args.what or '')
    local minutes = math.max(1, math.min(720, tonumber(args.minutes) or 10))
    if what == '' then return nil, 'invalid' end
    Detect.exempt(s.src, what, minutes * 60000)
    return { what = what, minutes = minutes }
end }

actions.note = { perm = 'players.notes', run = function(src, s, args)
    local text = tostring(args.text or ''):sub(1, 400)
    if text == '' then return nil, 'invalid' end
    local profile = Players.profile(s.key)
    profile.notes = profile.notes or {}
    table.insert(profile.notes, { t = os.time(), by = Audit.actor(src), text = text })
    Players.saveProfile(s.key, profile)
    return { text = text }
end }

actions.watch = { perm = 'players.watch', run = function(src, s, args)
    local profile = Players.profile(s.key)
    if args.on then
        profile.watch = { by = Audit.actor(src), t = os.time(), reason = tostring(args.reason or ''):sub(1, 200) }
    else
        profile.watch = nil
    end
    Players.saveProfile(s.key, profile)
    return { on = args.on and true or false }
end }

actions.calm = { perm = 'detections.falsepositive', run = function(_, s)
    s.risk = 0
    s.observed = false
    return {}
end }

local function pedOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    return ped
end

local function move(s, pos)
    local ped = pedOf(s.src)
    if not ped then return false end
    Detect.exempt(s.src, 'movement', 10000)
    SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
    return true
end

actions.freeze = { perm = 'players.freeze', ranked = true, run = function(_, s)
    local ped = pedOf(s.src)
    if not ped then return nil, 'gone' end
    s.frozen = not s.frozen
    FreezeEntityPosition(ped, s.frozen)
    return { on = s.frozen }
end }

actions['goto'] = { perm = 'players.teleport', run = function(src, s)
    local me, ped = Players.get(src), pedOf(s.src)
    if not me or not ped or src == s.src then return nil, 'invalid' end
    local pos = GetEntityCoords(ped)
    if not move(me, vector3(pos.x + 0.6, pos.y, pos.z)) then return nil, 'gone' end
    return {}
end }

actions.bring = { perm = 'players.teleport', ranked = true, run = function(src, s)
    local mine, ped = pedOf(src), pedOf(s.src)
    if not mine or not ped then return nil, 'gone' end
    local pos = GetEntityCoords(mine)
    s.back = s.back or GetEntityCoords(ped)
    move(s, vector3(pos.x + 0.6, pos.y, pos.z))
    return {}
end }

actions['return'] = { perm = 'players.teleport', ranked = true, run = function(_, s)
    if not s.back then return nil, 'invalid' end
    if not move(s, s.back) then return nil, 'gone' end
    s.back = nil
    return {}
end }

on('players.action', 'players.view', function(src, args)
    local action = actions[args.action]
    local s = Players.get(args.src)
    if not action then return fail('unknown') end
    if not s then return fail('gone') end
    if not Perms.has(src, action.perm) then return fail('forbidden') end
    if action.ranked and not Perms.canActOn(src, s.src) then return fail('rank') end

    local data, err = action.run(src, s, args)
    if not data then return fail(err or 'failed') end
    Audit.log(src, 'player.' .. args.action, ('%s [%s]'):format(s.name, s.src), data)
    Admin.push('players')
    return { ok = true, data = data }
end)

on('detections.list', 'detections.view', function()
    local list = {}
    for _, det in ipairs(Detect.latest(400)) do
        list[#list + 1] = slim(det)
    end
    return { detections = list }
end)

on('detections.get', 'detections.view', function(_, args)
    return Detect.get(args.id) or fail('gone')
end)

on('detections.fp', 'detections.falsepositive', function(src, args)
    if not Detect.falsePositive(args.id, Audit.actor(src)) then return fail('gone') end
    Audit.log(src, 'detection.falsepositive', tostring(args.id))
end)

on('bans.list', 'bans.view', function()
    local list = {}
    for _, ban in pairs(Bans.all()) do
        list[#list + 1] = {
            id = ban.id, name = ban.name, reason = ban.reason, by = ban.by, at = ban.at, expires = ban.expires,
            active = ban.active and not (ban.expires and ban.expires <= os.time()),
            revokedBy = ban.revokedBy, evasions = ban.evasions or 0, rule = ban.rule,
            ids = ban.ids, tokens = #ban.tokens,
        }
    end
    table.sort(list, function(a, b) return a.at > b.at end)
    return { bans = list }
end)

on('bans.revoke', 'sanction.unban', function(src, args)
    if not Bans.revoke(args.id, Audit.actor(src)) then return fail('gone') end
    Audit.log(src, 'unban', args.id)
end)

on('bans.edit', 'bans.edit', function(src, args)
    local patch = { reason = args.reason }
    if args.duration ~= nil then
        patch.duration = U.parseDuration(args.duration) or false
    end
    if not Bans.edit(args.id, patch) then return fail('gone') end
    Audit.log(src, 'ban.edit', args.id, { reason = args.reason, duration = args.duration })
end)

on('audit.list', 'logs.view', function()
    return { entries = Audit.latest(300), kills = Vantix.kills(200) }
end)

on('rules.get', 'rules.edit', function()
    return { rules = Settings.get('rules'), lists = Settings.get('lists'), learned = Detect.learned() }
end)

-- Severity and action are fixed: a rule can only be switched on or off.
on('rules.set', 'rules.edit', function(src, args)
    local rule = Settings.get('rules')[args.id]
    if not rule or type(args.on) ~= 'boolean' then return fail('invalid') end
    Settings.update('rules', { [args.id] = { on = args.on } })
    Audit.log(src, 'rule.edit', args.id, { on = args.on })
end)

on('lists.set', 'rules.edit', function(src, args)
    local lists = Settings.get('lists')
    local current = lists[args.name]
    if type(current) ~= 'table' or args.name == 'watched' or type(args.values) ~= 'table' then return fail('invalid') end
    local numeric = args.name == 'explosions'
    local clean, seen = {}, {}
    for _, value in ipairs(args.values) do
        if numeric then value = math.tointeger(tonumber(value)) else value = tostring(value):sub(1, 64) end
        if value and value ~= '' and not seen[value] and #clean < 500 then
            seen[value] = true
            clean[#clean + 1] = value
        end
    end
    Settings.replace('lists', args.name, clean)
    Audit.log(src, 'list.edit', args.name, { count = #clean })
end)

on('lists.watch', 'rules.edit', function(src, args)
    local event = tostring(args.event or ''):sub(1, 96)
    if event == '' or event:sub(1, 7) == 'vantix:' then return fail('invalid') end
    local watched = Settings.get('lists').watched
    if args.remove then
        watched[event] = nil
    else
        local limit = math.max(1, math.min(1000, math.floor(tonumber(args.limit) or 10)))
        local seconds = math.max(1, math.min(600, math.floor(tonumber(args.seconds) or 10)))
        watched[event] = { limit, seconds }
    end
    Settings.replace('lists', 'watched', watched)
    Audit.log(src, 'list.watch', event, { remove = args.remove and true or false })
end)

on('discord.get', 'discord.edit', function()
    local cfg = Settings.get('discord')
    local hooks = {}
    for category, url in pairs(cfg.webhooks) do
        hooks[category] = Discord.mask(url)
    end
    return { username = cfg.username, mention = cfg.mention, webhooks = hooks }
end)

on('discord.set', 'discord.edit', function(src, args)
    local cfg = Settings.get('discord')
    if args.category then
        if cfg.webhooks[args.category] == nil then return fail('invalid') end
        local url = tostring(args.url or '')
        if url ~= '' and not Discord.valid(url) then return fail('webhook') end
        Settings.update('discord', { webhooks = { [args.category] = url } })
        Audit.log(src, 'discord.webhook', args.category, { set = url ~= '' })
        if url ~= '' then
            Discord.send(args.category, { description = L('d_webhook_test', args.category), color = 0x7ee08a })
        end
        return
    end
    Settings.update('discord', {
        username = tostring(args.username or cfg.username):sub(1, 32),
        mention = tostring(args.mention or cfg.mention):sub(1, 64),
    })
    Audit.log(src, 'discord.identity')
end)

local function roleList()
    local out = {}
    for id, role in pairs(Settings.get('roles')) do
        out[#out + 1] = { id = id, name = role.name, rank = role.rank }
    end
    table.sort(out, function(x, y) return x.rank > y.rank end)
    return out
end

on('team.get', 'roles.manage', function(src)
    local admins = {}
    for identifier, entry in pairs(Perms.admins()) do
        local profile = Players.profile(identifier)
        admins[#admins + 1] = { identifier = identifier, role = entry.role, by = entry.by, at = entry.at, name = profile and profile.name }
    end
    return { roles = roleList(), admins = admins, rank = Perms.rank(src) }
end)

on('admins.set', 'roles.manage', function(src, args)
    local identifier = tostring(args.identifier or '')
    if not identifier:match('^[%w_]+:[%w]+$') then return fail('invalid') end
    local ok, why
    if args.role then
        ok, why = Perms.setAdmin(identifier, args.role, src)
    else
        ok, why = Perms.removeAdmin(identifier, src)
    end
    if not ok then return fail(why) end
    Audit.log(src, 'admin.set', identifier, { role = args.role or 'none' })
end)

local function number(value, min, max)
    value = tonumber(value)
    if not value then return nil end
    return math.max(min, math.min(max, value))
end

local NEW_DISCORD_DAYS = 7

local function connectView()
    local c = Settings.get('general').connect
    local needed = U.set(c.require)
    return {
        discord = needed.discord == true, steam = needed.steam == true,
        blockAlts = c.altAction == 'block', hardware = c.minTokens > 0,
        newDiscord = c.discordMinAgeDays > 0, lock = c.lock == true, vpn = c.vpn == true,
    }
end

on('settings.get', 'system.manage', function()
    local general = Settings.get('general')
    return {
        locale = Vantix.lang, cooldown = general.cooldown, appealUrl = general.appealUrl,
        risk = general.risk, connect = connectView(),
    }
end)

on('settings.set', 'system.manage', function(src, args)
    local p, patch = args.patch, {}
    if type(p) ~= 'table' then return fail('invalid') end

    if p.cooldown then patch.cooldown = number(p.cooldown, 1, 120) end
    if p.locale == 'es' or p.locale == 'en' then patch.locale = p.locale end
    if type(p.appealUrl) == 'string' then
        if p.appealUrl ~= '' and not p.appealUrl:match('^https://[%w%.%-]+[%w%p]*$') then return fail('url') end
        patch.appealUrl = p.appealUrl:sub(1, 200)
    end
    if type(p.risk) == 'table' then
        local risk = {
            observe = number(p.risk.observe, 1, 10000), kick = number(p.risk.kick, 1, 10000), ban = number(p.risk.ban, 1, 10000),
        }
        if next(risk) then patch.risk = risk end
    end

    local c = type(p.connect) == 'table' and p.connect or {}
    local connect = {}
    if type(c.lock) == 'boolean' then connect.lock = c.lock end
    if type(c.vpn) == 'boolean' then connect.vpn = c.vpn end
    if type(c.blockAlts) == 'boolean' then connect.altAction = c.blockAlts and 'block' or 'observe' end
    if type(c.hardware) == 'boolean' then connect.minTokens = c.hardware and 1 or 0 end
    if type(c.newDiscord) == 'boolean' then connect.discordMinAgeDays = c.newDiscord and NEW_DISCORD_DAYS or 0 end
    if next(connect) then patch.connect = connect end
    if next(patch) then Settings.update('general', patch) end

    if type(c.discord) == 'boolean' or type(c.steam) == 'boolean' then
        local current = Settings.get('general').connect
        local needed = U.set(current.require)
        if type(c.discord) == 'boolean' then needed.discord = c.discord or nil end
        if type(c.steam) == 'boolean' then needed.steam = c.steam or nil end
        local list = {}
        for kind in pairs(needed) do list[#list + 1] = kind end
        table.sort(list)
        current.require = list
        Settings.replace('general', 'connect', current)
        patch.require = list
    end

    if patch.locale then Vantix.lang = patch.locale end
    Audit.log(src, 'settings.edit', nil, patch)
    Admin.push('status')
end)

local function staffView()
    local staff = Settings.get('general').staff
    local members = 0
    for id in pairs(Players.all()) do
        if Staff.has(id) then members = members + 1 end
    end
    return {
        guild = staff.guild, role = staff.role, roleName = staff.roleName, panelRole = staff.panelRole,
        token = Staff.hasToken(), ready = Staff.ready(), online = members, roles = roleList(),
    }
end

on('staff.get', 'system.manage', staffView)

on('staff.roles', 'system.manage', function(_, args, reply)
    Staff.roles(args.guild, function(roles, why)
        reply(roles and { roles = roles } or fail(why))
    end)
    return Admin.later
end)

on('staff.set', 'system.manage', function(src, args)
    local guild, role = tostring(args.guild or ''), tostring(args.role or '')
    if guild ~= '' and not guild:match('^%d+$') then return fail('guild') end
    if role ~= '' and not role:match('^%d+$') then return fail('invalid') end

    local panelRole = tostring(args.panelRole or '')
    local granted = Settings.get('roles')[panelRole]
    -- Handing out the dev role through Discord would give the configuration to whoever manages that server.
    if panelRole ~= '' and (not granted or granted.rank >= Perms.rank(src) or granted.perms['system.manage']) then
        return fail('rank')
    end

    Settings.update('general', { staff = {
        guild = guild, role = role, roleName = tostring(args.roleName or ''):sub(1, 64), panelRole = panelRole,
    } })
    Audit.log(src, 'staff.role', args.roleName, { guild = guild, role = role, panelRole = panelRole })
    return { ok = true, staff = staffView() }
end)

on('scan.get', 'system.manage', function()
    return { scan = Scan.result(), busy = Scan.busy() }
end)

on('harden.get', 'system.manage', function()
    return { checks = Vantix.Harden.report() }
end)

on('scan.run', 'system.manage', function(src)
    if not Scan.run() then return fail('busy') end
    Audit.log(src, 'scan.run')
end)

on('panic.lock', 'panic.use', function(src, args)
    Panic.lock(args.on and true or false)
    Audit.log(src, 'lock', nil, { on = args.on and true or false })
    Admin.push('status')
end)

on('vpn.list', 'system.manage', function()
    return Vantix.Vpn.list()
end)

on('vpn.allow', 'system.manage', function(src, args)
    local name = Vantix.Vpn.allow(tostring(args.key), Audit.actor(src))
    if not name then return fail('gone') end
    Audit.log(src, 'vpn.allow', name)
    Admin.push('status')
end)

on('vpn.remove', 'system.manage', function(src, args)
    local name = Vantix.Vpn.remove(tostring(args.key))
    if not name then return fail('gone') end
    Audit.log(src, 'vpn.remove', name)
    Admin.push('status')
end)

-- Off duty the panel shows nothing, and everything that was running for this person stops.
function Admin.setDuty(src, on)
    local s = Players.get(src)
    if not s then return nil end
    s.duty = on and true or false
    TriggerClientEvent('vantix:duty', src, s.duty)
    Audit.log(src, s.duty and 'duty.on' or 'duty.off')
    if not s.duty then
        Vantix.Screens.clear(src)
        TriggerEvent('vantix:dutyOff', src)
    end
    return s.duty
end

on('duty.toggle', 'panel.open', function(src)
    local s = Players.get(src)
    if not s then return fail('gone') end
    return { ok = true, duty = Admin.setDuty(src, not s.duty) }
end)

function Admin.on(name, perm, fn)
    on(name, perm, fn)
end

AddEventHandler('vantix:detection', function(det)
    Admin.push('detection', slim(det), 'detections.view')
end)

AddEventHandler('vantix:playerJoined', function()
    Admin.push('players')
end)

AddEventHandler('vantix:scanned', function()
    Admin.push('scan')
end)

AddEventHandler('vantix:playerGone', function(src)
    open[src] = nil
    calls:forget(src)
    Admin.push('players')
end)
