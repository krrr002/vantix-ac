local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Perms = Vantix.Perms
local Bans = Vantix.Bans
local Detect = Vantix.Detect
local Audit = Vantix.Audit
local Discord = Vantix.Discord
local Panic = Vantix.Panic

local function reply(src, text)
    if src == 0 then
        Vantix.log('info', text)
    else
        Vantix.notify(src, text, 'info')
    end
end

local function target(src, arg)
    local s = Players.get(tonumber(arg))
    if not s then
        reply(src, L('cmd_no_player'))
        return nil
    end
    if not Perms.canActOn(src, s.src) then
        reply(src, L('cmd_rank'))
        return nil
    end
    return s
end

local function rest(args, from)
    local text = table.concat(args, ' ', from)
    return text ~= '' and text or nil
end

local commands = {}

commands.status = { perm = 'panel.open', run = function(src)
    local count = 0
    for _ in pairs(Players.all()) do count = count + 1 end
    reply(src, L('cmd_status', Vantix.Brand.version, count, Panic.locked() and 'ON' or 'OFF'))
end }

commands.duty = { perm = 'panel.open', run = function(src)
    local s = Players.get(src)
    if not s then return end
    local on = Vantix.Admin.setDuty(src, not s.duty)
    reply(src, L(on and 'cmd_duty_on' or 'cmd_duty_off'))
end }

commands.ban = { perm = 'sanction.tempban', run = function(src, args)
    local s = target(src, args[2])
    if not s then return end
    local duration = U.parseDuration(args[3])
    if not duration and not Perms.has(src, 'sanction.permban') then
        return reply(src, L('cmd_no_perm'))
    end
    local ban = Bans.player(s, { reason = rest(args, 4), duration = duration, by = Audit.actor(src) })
    Audit.log(src, 'ban', s.name, { ban = ban.id, duration = args[3], reason = ban.reason })
    reply(src, L('cmd_banned', s.name, ban.id))
end }

commands.unban = { perm = 'sanction.unban', run = function(src, args)
    local id = (args[2] or ''):upper()
    if Bans.revoke(id, Audit.actor(src)) then
        Audit.log(src, 'unban', id)
        reply(src, L('cmd_unbanned', id))
    else
        reply(src, L('cmd_no_ban'))
    end
end }

commands.kick = { perm = 'sanction.kick', run = function(src, args)
    local s = target(src, args[2])
    if not s then return end
    local reason = rest(args, 3) or L('kick_default_reason')
    s.dropped = true
    Discord.sanction('kick', s, Audit.actor(src), reason)
    Audit.log(src, 'kick', s.name, { reason = reason })
    DropPlayer(s.src, L('kicked_by', Vantix.Brand.name, reason))
    reply(src, L('cmd_kicked', s.name))
end }

commands.warn = { perm = 'sanction.warn', run = function(src, args)
    local s = target(src, args[2])
    if not s then return end
    local text = rest(args, 3) or L('warned')
    Vantix.notify(s.src, text, 'warn')
    Discord.sanction('warn', s, Audit.actor(src), text)
    Audit.log(src, 'warn', s.name, { text = text })
    reply(src, L('cmd_warned', s.name))
end }

commands.role = { perm = 'roles.manage', run = function(src, args)
    local s = Players.get(tonumber(args[2]))
    if not s or not args[3] then return reply(src, L('cmd_no_player')) end
    local ok, why
    if args[3] == 'none' then
        ok, why = Perms.removeAdmin(s.key, src)
    else
        ok, why = Perms.setAdmin(s.key, args[3], src)
    end
    if not ok then return reply(src, L('cmd_role_failed', why)) end
    Audit.log(src, 'role', s.name, { role = args[3] })
    reply(src, L('cmd_role_set', s.name, args[3]))
end }

commands.wipe = { perm = 'panic.use', run = function(src, args)
    local s = Players.get(tonumber(args[2]))
    if not s then return reply(src, L('cmd_no_player')) end
    local removed = Panic.wipe(s.src)
    Audit.log(src, 'wipe', s.name, { removed = removed })
    reply(src, L('cmd_wiped', removed, s.name))
end }

commands.lock = { perm = 'panic.use', run = function(src, args)
    local on = args[2] == 'on'
    Panic.lock(on)
    Audit.log(src, 'lock', nil, { on = on })
    reply(src, L(on and 'cmd_lock_on' or 'cmd_lock_off'))
end }

commands.exempt = { perm = 'players.exempt', run = function(src, args)
    local s = Players.get(tonumber(args[2]))
    if not s or not args[3] then return reply(src, L('cmd_no_player')) end
    local minutes = tonumber(args[4]) or 10
    Detect.exempt(s.src, args[3], minutes * 60000)
    Audit.log(src, 'exempt', s.name, { what = args[3], minutes = minutes })
    reply(src, L('cmd_exempt', s.name, args[3], minutes))
end }

commands.harden = { perm = 'system.manage', run = function(src)
    for _, row in ipairs(Vantix.Harden.report()) do
        local state = row.ok and 'ok' or (row.level == 'careful' and L('harden_optional') or L('harden_missing'))
        reply(src, ('%s = %s  [%s]%s'):format(row.id, row.value, state, row.ok and '' or ('  ->  ' .. row.fix)))
    end
end }

commands.webhook = { perm = 'discord.edit', run = function(src, args)
    local category, url = args[2], args[3]
    local hooks = Settings.get('discord').webhooks
    if not category or hooks[category] == nil then
        return reply(src, L('cmd_webhook_categories'))
    end
    if url ~= 'off' and not Discord.valid(url) then
        return reply(src, L('cmd_webhook_invalid'))
    end
    Settings.update('discord', { webhooks = { [category] = url == 'off' and '' or url } })
    Audit.log(src, 'webhook', category)
    Discord.system(L('d_webhook_test', category), 'ok')
    reply(src, L('cmd_webhook_set', category))
end }

RegisterCommand(Config.command, function(src, args)
    if not Vantix.started then return end
    local cmd = commands[args[1] or '']
    if not cmd then
        return reply(src, L('cmd_usage'))
    end
    if not Perms.has(src, cmd.perm) then
        return reply(src, L('cmd_no_perm'))
    end
    cmd.run(src, args)
end, false)
