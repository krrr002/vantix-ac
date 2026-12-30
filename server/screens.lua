local Screens = {}
Vantix.Screens = Screens

local U = Vantix.Utils
local Players = Vantix.Players
local Perms = Vantix.Perms
local Audit = Vantix.Audit
local Admin = Vantix.Admin
local Discord = Vantix.Discord

local MAX_FRAME = 260000
local MAX_SHOT = 900000
local PREFIX = 'data:image/jpeg;base64,'
local MAX_VIDEO = 9000000
local MAX_PART = 260000
local MAX_SECONDS = 60

-- target -> { [admin] = true }
local watchers = {}
local watching = {}
local streams = {}
local pendingShots = {}
local shots, shotSeq = {}, 0
local frames = U.counter()
local pendingRecs = {}
local recordings, recSeq = {}, 0
local lastEvidence = {}

local function count(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

local function sync(target)
    local viewers = count(watchers[target])
    if viewers == 0 then
        watchers[target] = nil
        if streams[target] then
            streams[target] = nil
            TriggerClientEvent('vantix:stream', target, false)
        end
        return
    end
    local cfg = streams[target]
    TriggerClientEvent('vantix:stream', target, true, cfg.fps, cfg.width)
end

function Screens.clear(admin)
    for target in pairs(watching[admin] or {}) do
        if watchers[target] then
            watchers[target][admin] = nil
            sync(target)
        end
    end
    watching[admin] = nil
end

Admin.on('screens.watch', 'players.live', function(src, args)
    local wanted = {}
    local fps = math.max(1, math.min(5, math.floor(tonumber(args.fps) or 2)))
    local width = math.max(240, math.min(960, math.floor(tonumber(args.width) or 480)))
    for _, id in ipairs(type(args.srcs) == 'table' and args.srcs or {}) do
        local target = tonumber(id)
        if target and Players.get(target) and count(wanted) < 9 then
            wanted[target] = true
        end
    end

    for target in pairs(watching[src] or {}) do
        if not wanted[target] and watchers[target] then
            watchers[target][src] = nil
            sync(target)
        end
    end
    for target in pairs(wanted) do
        watchers[target] = watchers[target] or {}
        watchers[target][src] = true
        streams[target] = { fps = fps, width = width }
        sync(target)
    end
    if count(wanted) > 0 and count(watching[src]) == 0 then
        Audit.log(src, 'screens.watch', nil, { players = count(wanted) })
    end
    watching[src] = wanted
    return { ok = true, watching = count(wanted) }
end)

RegisterNetEvent('vantix:frame', function(image)
    local src = source
    local viewers = watchers[src]
    if not viewers or type(image) ~= 'string' or #image > MAX_FRAME or image:sub(1, #PREFIX) ~= PREFIX then return end
    if frames:hit(src, 'frame', 1) > 8 then return end
    for admin in pairs(viewers) do
        TriggerLatentClientEvent('vantix:frame', admin, 400000, src, image)
    end
end)

Admin.on('screens.shot', 'players.screenshot', function(src, args)
    local s = Players.get(args.src)
    if not s then return { error = 'gone' } end
    local token = U.randomId(12)
    pendingShots[token] = { admin = src, target = s.src, name = s.name, key = s.key, at = GetGameTimer() }
    TriggerClientEvent('vantix:shot', s.src, token)
    Audit.log(src, 'screenshot', ('%s [%s]'):format(s.name, s.src))
    return { ok = true }
end)

RegisterNetEvent('vantix:shot:result', function(token, image)
    local src = source
    local pending = pendingShots[token]
    if not pending or pending.target ~= src then return end
    pendingShots[token] = nil
    if type(image) ~= 'string' or #image > MAX_SHOT or image:sub(1, #PREFIX) ~= PREFIX then return end

    shotSeq = shotSeq + 1
    local by = pending.admin and Audit.actor(pending.admin) or Vantix.Brand.name
    local shot = { id = shotSeq, t = os.time(), src = src, name = pending.name, key = pending.key, by = by, image = image }
    shots[#shots + 1] = shot
    if #shots > 24 then
        table.remove(shots, 1)
    end
    Admin.push('shot', { id = shot.id, t = shot.t, src = src, name = shot.name, by = shot.by }, 'players.screenshot')

    local det = pending.evidence
    local url = det and Discord.hook('detections', 'media')
    if det and det.id then
        Vantix.Detect.attach(det.id, shot.id)
    end
    if url then
        Discord.upload(url, {
            title = L('rule.' .. det.rule),
            description = L('d_evidence', pending.name, src, L('rule.' .. det.rule)),
            color = 0xffb547,
            image = { url = 'attachment://evidence.jpg' },
        }, { name = 'evidence.jpg', type = 'image/jpeg', base64 = image:sub(#PREFIX + 1) })
    end
    if pending.done then pending.done() end
end)

-- Proof of what the player was doing when a detection fired. With a callback the screenshot
-- is always asked for, because a sanction is waiting for it.
function Screens.evidence(s, det, done)
    local now = GetGameTimer()
    if Players.get(s.src) ~= s then return false end
    if not done and (lastEvidence[s.src] or -math.huge) + 60000 > now then return false end
    lastEvidence[s.src] = now
    local token = U.randomId(12)
    pendingShots[token] = { target = s.src, name = s.name, key = s.key, at = now, evidence = det, done = done }
    TriggerClientEvent('vantix:shot', s.src, token)
    return true
end

local function recordingView(rec)
    return { id = rec.id, t = rec.t, src = rec.src, name = rec.name, by = rec.by, seconds = rec.seconds, url = rec.url }
end

Admin.on('screens.record', 'players.record', function(src, args)
    local s = Players.get(args.src)
    if not s then return { error = 'gone' } end
    if not Discord.hook('media', 'detections') then return { error = 'discord' } end
    local seconds = math.max(5, math.min(MAX_SECONDS, math.floor(tonumber(args.seconds) or MAX_SECONDS)))

    for token, rec in pairs(pendingRecs) do
        if rec.admin == src or GetGameTimer() - rec.at > 300000 then pendingRecs[token] = nil end
    end
    local token = U.randomId(12)
    pendingRecs[token] = { admin = src, target = s.src, name = s.name, at = GetGameTimer(), parts = {}, got = 0, size = 0 }
    Audit.log(src, 'record.start', ('%s [%s]'):format(s.name, s.src))
    return { ok = true, token = token, maxSeconds = seconds, maxBytes = MAX_VIDEO }
end)

local function recordFailed(admin, token, why)
    pendingRecs[token] = nil
    TriggerClientEvent('vantix:push', admin, 'recording', { token = token, error = why })
end

RegisterNetEvent('vantix:rec:part', function(token, index, total, seconds, data)
    local src = source
    local rec = pendingRecs[token]
    if not rec or rec.admin ~= src or not Perms.has(src, 'players.record') then return end
    if type(index) ~= 'number' or type(total) ~= 'number' or type(data) ~= 'string' then return end
    if total < 1 or total > 60 or index < 1 or index > total or #data > MAX_PART or data:find('[^%w%+/=]') then
        return recordFailed(src, token, 'invalid')
    end

    if not rec.parts[index] then
        rec.parts[index] = data
        rec.got = rec.got + 1
        rec.size = rec.size + #data
    end
    if rec.size > MAX_VIDEO * 4 // 3 + 4 then return recordFailed(src, token, 'size') end
    if rec.got < total then return end

    pendingRecs[token] = nil
    local url = Discord.hook('media', 'detections')
    if not url then return recordFailed(src, token, 'discord') end

    seconds = math.max(1, math.min(MAX_SECONDS, math.floor(tonumber(seconds) or 0)))
    local by = Audit.actor(src)
    local name = ('vantix-%s-%s.webm'):format(rec.target, os.date('%Y%m%d-%H%M%S'))
    Discord.upload(url, {
        description = L('d_recording', rec.name, rec.target, by, seconds),
        color = 0x4fd8ff,
    }, { name = name, type = 'video/webm', base64 = table.concat(rec.parts) }, function(ok, link)
        if not ok then
            return TriggerClientEvent('vantix:push', src, 'recording', { token = token, error = 'upload' })
        end
        recSeq = recSeq + 1
        local item = { id = recSeq, t = os.time(), src = rec.target, name = rec.name, by = by, seconds = seconds, url = link }
        recordings[#recordings + 1] = item
        if #recordings > 30 then table.remove(recordings, 1) end
        Audit.log(src, 'record.sent', ('%s [%s]'):format(rec.name, rec.target), { seconds = seconds })
        Admin.push('recording', { token = token, item = recordingView(item) }, 'players.record')
    end)
end)

Admin.on('screens.recordings', 'players.record', function()
    local list = {}
    for i = #recordings, 1, -1 do
        list[#list + 1] = recordingView(recordings[i])
    end
    return { recordings = list, linked = Discord.hook('media', 'detections') ~= nil }
end)

Admin.on('screens.shots', 'players.screenshot', function()
    local list = {}
    for i = #shots, 1, -1 do
        local shot = shots[i]
        list[#list + 1] = { id = shot.id, t = shot.t, src = shot.src, name = shot.name, by = shot.by }
    end
    return { shots = list }
end)

RegisterNetEvent('vantix:shot:get', function(id)
    local src = source
    if not Perms.has(src, 'players.screenshot') then return end
    for _, shot in ipairs(shots) do
        if shot.id == id then
            TriggerLatentClientEvent('vantix:shot:image', src, 600000, id, shot.image)
            return
        end
    end
    TriggerClientEvent('vantix:shot:image', src, id, false)
end)

AddEventHandler('vantix:playerGone', function(src)
    Screens.clear(src)
    frames:forget(src)
    lastEvidence[src] = nil
    if watchers[src] then
        for admin in pairs(watchers[src]) do
            if watching[admin] then watching[admin][src] = nil end
        end
        watchers[src] = nil
        streams[src] = nil
    end
end)
