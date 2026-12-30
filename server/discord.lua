local Discord = {}
Vantix.Discord = Discord

local Settings = Vantix.Settings
local queue = {}
local pausedUntil = 0
local lastError = 0

local colors = {
    low = 0x8fd3ff, medium = 0xffb547, high = 0xff8a3d, critical = 0xff5c5c,
    info = 0x8ea6ff, ok = 0x7ee08a, muted = 0x8a8f98,
}

local hosts = { 'discord.com', 'ptb.discord.com', 'canary.discord.com', 'discordapp.com' }

function Discord.valid(url)
    if type(url) ~= 'string' then return false end
    local host, rest = url:match('^https://([%w%.%-]+)(/api/webhooks/%d+/[%w_%-]+)$')
    if not host or not rest then return false end
    for _, h in ipairs(hosts) do
        if host == h then return true end
    end
    return false
end

function Discord.mask(url)
    if not Discord.valid(url) then return '' end
    return url:gsub('(/webhooks/%d+/)[%w_%-]+$', '%1••••••••')
end

local function field(name, value, inline)
    value = tostring(value == nil and '-' or value)
    if value == '' then value = '-' end
    return { name = name, value = value:sub(1, 1000), inline = inline ~= false }
end

function Discord.send(category, embed, mention)
    local cfg = Settings.get('discord')
    local url = cfg.webhooks[category]
    if not Discord.valid(url) then return end
    embed.timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ')
    embed.footer = { text = ('%s v%s'):format(Vantix.Brand.name, Vantix.Brand.version) }
    local body = { username = cfg.username, embeds = { embed } }
    if mention and cfg.mention ~= '' then
        body.content = cfg.mention
    end
    queue[#queue + 1] = { url = url, body = json.encode(body), tries = 0 }
    if #queue > 200 then
        table.remove(queue, 1)
    end
end

-- First linked webhook among the given categories.
function Discord.hook(...)
    local hooks = Settings.get('discord').webhooks
    for _, category in ipairs({ ... }) do
        if Discord.valid(hooks[category]) then return hooks[category] end
    end
end

local uploads, uploadSeq = {}, 0

-- file = { name, type, base64 }. cb(ok, link) gets the link Discord gives to the file.
function Discord.upload(url, embed, file, cb)
    local cfg = Settings.get('discord')
    embed.timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ')
    embed.footer = { text = ('%s v%s'):format(Vantix.Brand.name, Vantix.Brand.version) }
    uploadSeq = uploadSeq + 1
    uploads[uploadSeq] = cb or false
    TriggerEvent('vantix:upload', uploadSeq, url, json.encode({ username = cfg.username, embeds = { embed } }), file.name, file.type, file.base64)
end

AddEventHandler('vantix:upload:done', function(id, status, link)
    local cb = uploads[id]
    uploads[id] = nil
    status = tonumber(status) or 0
    if cb then cb(status >= 200 and status < 300, link) end
end)

local function playerFields(name, src, key)
    return field(L('d_player'), ('%s [%s]'):format(name or '?', src or '-')), field(L('d_license'), key or '-', false)
end

function Discord.detection(det)
    local a, b = playerFields(det.name, det.src, det.license)
    Discord.send('detections', {
        title = L('rule.' .. det.rule),
        description = det.action == 'notify' and L('d_staff_detection') or nil,
        color = colors[det.severity] or colors.info,
        fields = {
            a, b,
            field(L('d_severity'), L('sev.' .. det.severity)),
            field(L('d_action'), L('act.' .. det.action)),
            field(L('d_risk'), det.risk),
            field(L('d_details'), '```json\n' .. json.encode(det.details) .. '\n```', false),
        },
    }, det.severity == 'critical' or det.severity == 'high')
end

function Discord.ban(ban)
    Discord.send('bans', {
        title = L('d_ban_title', ban.id),
        color = colors.critical,
        fields = {
            field(L('d_player'), ban.name),
            field(L('d_by'), ban.by),
            field(L('d_expires'), ban.expires and os.date('%Y-%m-%d %H:%M', ban.expires) or L('permanent')),
            field(L('d_reason'), ban.reason, false),
            field(L('d_license'), ban.ids[1] or '-', false),
        },
    })
end

function Discord.unban(ban, by)
    Discord.send('bans', {
        title = L('d_unban_title', ban.id),
        color = colors.ok,
        fields = { field(L('d_player'), ban.name), field(L('d_by'), by) },
    })
end

function Discord.evasion(ban, name, how)
    Discord.send('bans', {
        title = L('d_evasion_title', ban.id),
        color = colors.critical,
        fields = { field(L('d_player'), name), field(L('d_match'), how), field(L('d_original'), ban.name) },
    }, true)
end

function Discord.sanction(kind, s, by, reason)
    local a, b = playerFields(s.name, s.src, s.key)
    Discord.send('sanctions', {
        title = L('act.' .. kind),
        color = colors.high,
        fields = { a, b, field(L('d_by'), by), field(L('d_reason'), reason, false) },
    })
end

function Discord.admin(entry)
    Discord.send('admin', {
        title = entry.action,
        color = colors.info,
        fields = {
            field(L('d_by'), entry.actor),
            field(L('d_target'), entry.target or '-'),
            field(L('d_details'), entry.data and json.encode(entry.data) or '-', false),
        },
    })
end

function Discord.connection(s, kind, reason)
    local a, b = playerFields(s.name, s.src, s.key)
    local fields = { a, b }
    if reason then
        fields[#fields + 1] = field(L('d_reason'), reason, false)
    end
    Discord.send('connections', {
        title = L('d_' .. kind),
        color = kind == 'join' and colors.ok or colors.muted,
        fields = fields,
    })
end

function Discord.rejected(name, key, reason)
    Discord.send('connections', {
        title = L('d_rejected'),
        color = colors.high,
        fields = { field(L('d_player'), name), field(L('d_license'), key or '-', false), field(L('d_reason'), reason, false) },
    })
end

function Discord.system(text, level)
    Discord.send('system', { description = text, color = colors[level or 'info'] })
end

function Discord.config(actor, section)
    Discord.send('config', {
        title = L('d_config_changed'),
        color = colors.info,
        fields = { field(L('d_by'), actor), field(L('d_section'), section) },
    })
end

local function work()
    local now = GetGameTimer()
    if now < pausedUntil or #queue == 0 then return end
    local job = table.remove(queue, 1)
    PerformHttpRequest(job.url, function(status, body)
        status = tonumber(status) or 0
        if status == 429 then
            local wait = 5
            local ok, data = pcall(json.decode, body or '')
            if ok and type(data) == 'table' and tonumber(data.retry_after) then
                wait = tonumber(data.retry_after)
            end
            pausedUntil = GetGameTimer() + math.ceil(wait * 1000)
            job.tries = job.tries + 1
            if job.tries < 5 then
                table.insert(queue, 1, job)
            end
        elseif status < 200 or status >= 300 then
            if GetGameTimer() - lastError > 60000 then
                lastError = GetGameTimer()
                Vantix.log('warn', 'Discord webhook answered %s. Check the webhook in the panel.', status)
            end
        end
    end, 'POST', job.body, { ['Content-Type'] = 'application/json' })
end

Vantix.onStart(function()
    CreateThread(function()
        while true do
            Wait(1200)
            work()
        end
    end)
end)
