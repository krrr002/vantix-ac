local Detect = {}
Vantix.Detect = Detect

local Settings = Vantix.Settings
local Players = Vantix.Players
local Perms = Vantix.Perms
local Bans = Vantix.Bans
local Discord = Vantix.Discord
local detections, learned

function Detect.rule(id)
    return Settings.get('rules')[id]
end

function Detect.exempt(src, what, ms)
    local s = Players.get(src)
    if not s then return false end
    s.exempt[what] = GetGameTimer() + (ms or 5000)
    return true
end

function Detect.isExempt(s, ruleId)
    if s.duty and Perms.has(s.src, 'bypass.detections') then return true end
    local rule = Detect.rule(ruleId)
    local now = GetGameTimer()
    local function active(what)
        local untilTime = what and s.exempt[what]
        return untilTime ~= nil and untilTime > now
    end
    return active(ruleId) or active(rule and rule.group) or active('*')
end

local function learnKey(details)
    return details.model or details.weapon or details.type or details.event or details.kind
end

local function learn(ruleId, details)
    local entry = learned:get(ruleId) or { total = 0, fp = 0, keys = {} }
    entry.total = entry.total + 1
    local key = learnKey(details)
    if key ~= nil then
        key = tostring(key)
        entry.keys[key] = (entry.keys[key] or 0) + 1
    end
    learned:set(ruleId, entry)
end

function Detect.record(s, ruleId, details, action)
    local rule = Detect.rule(ruleId) or { severity = 'medium' }
    local det = detections:push({
        t = os.time(),
        rule = ruleId,
        severity = rule.severity,
        src = s.src,
        name = s.name,
        license = s.key,
        details = details or {},
        action = action,
        risk = math.floor(s.risk),
        snapshot = Players.snapshot(s),
    })

    local profile = Players.profile(s.key)
    if profile then
        profile.detections = (profile.detections or 0) + 1
        Players.saveProfile(s.key, profile)
    end

    Vantix.log(rule.severity == 'critical' and 'error' or 'warn', '%s [%d] -> %s (%s)', s.name, s.src, ruleId, action)
    Discord.detection(det)
    Vantix.notifyAdmins('detections.view', L('alert_detection', s.name, s.src, L('rule.' .. ruleId), L('act.' .. action)), rule.severity)
    TriggerEvent('vantix:detection', det)
    return det
end

local function punish(s, action, det, rule)
    if s.dropped then return end
    if action == 'warn' then
        Vantix.notify(s.src, L('warned'), 'warn')
    elseif action == 'kick' then
        s.dropped = true
        Discord.sanction('kick', s, Vantix.Brand.name, L('rule.' .. det.rule))
        if Players.get(s.src) == s then
            DropPlayer(s.src, L('kicked', Vantix.Brand.name))
        end
    elseif action == 'ban' then
        Bans.player(s, {
            reason = L('ban_auto_reason'),
            duration = rule and rule.banSeconds or nil,
            rule = det.rule,
            detection = det.id,
        })
    end
end

local GRAVE = { high = true, critical = true }

-- Rules with "again" kick the first time. Caught by any of them within that many days, it is a ban.
local function struck(s, rule)
    local profile = Players.profile(s.key)
    local last = profile and profile.strike
    return last and os.time() - last.t < rule.again * 86400 or false
end

local function strike(s, det)
    local profile = Players.profile(s.key)
    if not profile then return end
    profile.strike = { t = os.time(), det = det.id }
    Players.saveProfile(s.key, profile)
end

-- A kick or a ban waits a moment for a screenshot of what the player was doing.
-- Leaving in the meantime does not save anyone from the ban.
local function sentence(s, action, det, rule)
    if s.sentenced or s.dropped then return end
    s.sentenced = true
    local done = false
    local function finish()
        if done then return end
        done = true
        punish(s, action, det, rule)
    end
    if Vantix.Screens.evidence(s, det, finish) then
        SetTimeout(3000, finish)
    else
        finish()
    end
end

local function thresholds(s)
    local risk = Settings.get('general').risk
    if s.dropped or s.sentenced then return end
    if s.risk >= risk.ban then
        local det = Detect.record(s, 'risk_threshold', { risk = math.floor(s.risk) }, 'ban')
        sentence(s, 'ban', det)
    elseif s.risk >= risk.kick and not s.riskKicked then
        s.riskKicked = true
        local det = Detect.record(s, 'risk_threshold', { risk = math.floor(s.risk) }, 'kick')
        sentence(s, 'kick', det)
    elseif s.risk >= risk.observe and not s.observed then
        s.observed = true
        Vantix.notifyAdmins('detections.view', L('alert_observed', s.name, s.src), 'medium')
    end
end

-- Three different rules in a few minutes are rarely a coincidence.
local function signal(s, ruleId, rule)
    local combo = Detect.rule('multi_signal')
    if not combo or not combo.on or ruleId == 'multi_signal' or rule.group == 'identity' then return end
    local now = GetGameTimer()
    s.signals = s.signals or {}
    s.signals[ruleId] = now

    local seen = {}
    for id, at in pairs(s.signals) do
        if now - at <= combo.seconds * 1000 then
            seen[#seen + 1] = id
        else
            s.signals[id] = nil
        end
    end
    if #seen < combo.rules then return end
    s.signals = {}
    table.sort(seen)
    Detect.flag(s.src, 'multi_signal', { rules = table.concat(seen, ', ') })
end

-- Staff are not flagged for these groups at all: their own admin tools do exactly this.
local SOFT = { movement = true, visibility = true, health = true, camera = true }

-- Returns true when the caller should block whatever triggered the detection.
-- weight scales the risk this one adds: below 1 when the proof is weaker than usual.
function Detect.flag(src, ruleId, details, weight)
    local rule = Detect.rule(ruleId)
    local s = Players.get(src)
    if not rule or not rule.on or not s or s.dropped then return false end
    if s.sentenced then return true end
    if Detect.isExempt(s, ruleId) then return false end

    local staff = Perms.isProtected(src)
    if staff and SOFT[rule.group] then return false end

    local now = GetGameTimer()
    if (s.last[ruleId] or -math.huge) + Settings.get('general').cooldown * 1000 > now then
        return not staff
    end
    s.last[ruleId] = now

    details = details or {}
    learn(ruleId, details)

    -- A script of this server does the same thing, so on its own this is never proof.
    local script = Vantix.Scan.source(ruleId)
    local action = rule.action
    if staff then
        action = 'notify'
    elseif script then
        details.script = script
        if action == 'kick' or action == 'ban' then action = 'log' end
    end

    local first = action == 'kick' and rule.again ~= nil
    if first and struck(s, rule) then
        action, first = 'ban', false
        details.repeated = true
    end

    if staff then
        local det = Detect.record(s, ruleId, details, action)
        Vantix.Screens.evidence(s, det)
        return false
    end

    Players.addRisk(s, rule.score * (weight or 1) * (script and 0.5 or 1) * (s.observed and 1.5 or 1))
    local det = Detect.record(s, ruleId, details, action)
    if first then strike(s, det) end
    if not script then signal(s, ruleId, rule) end

    if action == 'kick' or action == 'ban' then
        sentence(s, action, det, rule)
    else
        punish(s, action, det, rule)
        if GRAVE[rule.severity] and not s.sentenced then
            Vantix.Screens.evidence(s, det)
        end
        thresholds(s)
    end
    return true
end

function Detect.attach(id, shot)
    local det = detections:get(id)
    if not det then return end
    det.shot = shot
    detections:set(id, det)
end

function Detect.falsePositive(id, actor)
    local det = detections:get(id)
    if not det or det.fp then return false end
    det.fp = actor
    detections:set(id, det)

    local entry = learned:get(det.rule)
    if entry then
        entry.fp = (entry.fp or 0) + 1
        learned:set(det.rule, entry)
    end

    local profile = Players.profile(det.license)
    if profile and profile.strike and profile.strike.det == det.id then
        profile.strike = nil
        Players.saveProfile(det.license, profile)
    end

    local s = Players.get(det.src)
    local rule = Detect.rule(det.rule)
    if s and s.key == det.license and rule then
        Players.addRisk(s, -rule.score)
    end
    return true
end

function Detect.get(id)
    return detections:get(id)
end

function Detect.latest(limit)
    return detections:latest(limit or 100)
end

function Detect.learned()
    return learned:all()
end

Vantix.onStart(function()
    detections = Vantix.Store.open('detections', { cap = 2000 })
    learned = Vantix.Store.open('learned')
end)
