local FP = {}
Vantix.Fingerprint = FP

local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Bans = Vantix.Bans

-- value -> set of account keys that have used it
local tokenOwners, markerOwners, softOwners = {}, {}, {}
local pending = {}

local function link(map, value, key)
    local owners = map[value]
    if not owners then
        owners = {}
        map[value] = owners
    end
    owners[key] = true
end

function FP.learn(key, tokens, markers)
    for _, token in ipairs(tokens or {}) do link(tokenOwners, token, key) end
    for _, marker in ipairs(markers or {}) do link(markerOwners, marker, key) end
end

-- Discord ids are snowflakes: the creation time is in the upper bits.
function FP.discordAgeDays(identifier)
    local digits = (identifier or ''):match('^discord:(%d+)$')
    local id = digits and math.tointeger(tonumber(digits))
    if not id then return nil end
    local created = ((id >> 22) + 1420070400000) // 1000
    return (os.time() - created) // 86400
end

local function bannedProfile(key)
    local profile = Players.profile(key)
    if not profile then return nil end
    local ids = {}
    for id in pairs(profile.ids) do ids[#ids + 1] = id end
    return (Bans.match(ids))
end

function FP.evaluate(key, ids, tokens)
    local cfg = Settings.get('general').connect
    local out = { score = 0, reasons = {}, linked = {} }

    local function add(points, reason)
        out.score = out.score + points
        out.reasons[#out.reasons + 1] = reason
    end

    if #tokens < cfg.minTokens then
        add(40, 'few_tokens')
    end

    local linked = 0
    for _, token in ipairs(tokens) do
        for other in pairs(tokenOwners[token] or {}) do
            if other ~= key and not out.linked[other] then
                out.linked[other] = true
                linked = linked + 1
            end
        end
    end
    if linked > 0 then
        add(math.min(70, 40 + 10 * linked), 'shared_hardware')
    end

    -- Same account, none of the hardware ids it had last time: classic spoofer signature.
    local profile = Players.profile(key)
    if profile and profile.lastTokens and #profile.lastTokens > 0 and #tokens > 0 then
        local previous = U.set(profile.lastTokens)
        local kept = 0
        for _, token in ipairs(tokens) do
            if previous[token] then kept = kept + 1 end
        end
        if kept == 0 then
            add(35, 'hardware_changed')
        end
    end

    if cfg.discordMinAgeDays > 0 then
        local age = FP.discordAgeDays(ids.discord)
        if not age then
            add(15, 'no_discord')
        elseif age < cfg.discordMinAgeDays then
            add(25, 'new_discord')
        end
    end

    for other in pairs(out.linked) do
        local ban = bannedProfile(other)
        if ban then
            out.evading = ban
            break
        end
    end

    out.score = math.min(100, out.score)
    return out
end

function FP.hold(key, result)
    pending[key] = result
end

function FP.take(key)
    local result = pending[key]
    pending[key] = nil
    return result
end

function FP.newMarker()
    return U.randomId(24)
end

-- Called once the client reports the marker it keeps on disk.
function FP.marker(s, marker)
    if type(marker) ~= 'string' or not marker:match('^[A-Z0-9]+$') or #marker ~= 24 then
        return FP.newMarker()
    end
    s.marker = marker

    local ban = Bans.match(nil, nil, { marker })
    if ban then
        Bans.extend(ban, Players.idList(s.ids), s.tokens)
        Vantix.Discord.evasion(ban, s.name, 'marker')
        Vantix.Detect.record(s, 'ban_evasion', { ban = ban.id, via = 'marker' }, 'ban')
        s.dropped = true
        DropPlayer(s.src, Bans.message(ban))
        return nil
    end

    local others = {}
    for other in pairs(markerOwners[marker] or {}) do
        if other ~= s.key then others[#others + 1] = other end
    end
    link(markerOwners, marker, s.key)

    local profile = Players.profile(s.key)
    if profile and not profile.markers[marker] then
        profile.markers[marker] = true
        Players.saveProfile(s.key, profile)
    end

    if #others > 0 then
        Vantix.Detect.flag(s.src, 'alt_account', { via = 'marker', accounts = #others })
    end
    return nil
end

-- A spoofer changes the hardware ids, not the graphics card, the fonts or the time zone.
-- Plenty of honest machines look alike though, so this only speaks up about accounts that have just appeared.
function FP.soft(s, hash)
    if s.soft or type(hash) ~= 'string' or #hash ~= 32 or not hash:match('^%x+$') then return end
    s.soft = hash

    local others = {}
    for other in pairs(softOwners[hash] or {}) do
        if other ~= s.key then others[#others + 1] = other end
    end
    link(softOwners, hash, s.key)

    local profile = Players.profile(s.key)
    if not profile then return end
    profile.soft = profile.soft or {}
    if not profile.soft[hash] then
        profile.soft[hash] = true
        Players.saveProfile(s.key, profile)
    end

    local rule = Vantix.Detect.rule('soft_match')
    if not rule or os.time() - (profile.first or 0) > rule.hours * 3600 then return end
    for _, other in ipairs(others) do
        local ban = bannedProfile(other)
        if ban then
            local banned = Players.profile(other)
            Vantix.Detect.flag(s.src, 'soft_match', { ban = ban.id, account = banned and banned.name or other })
            return
        end
    end
end

RegisterNetEvent('vantix:soft', function(hash)
    local s = Players.get(source)
    if s then FP.soft(s, hash) end
end)

Vantix.onStart(function()
    for key, profile in pairs(Players.profiles():all()) do
        for token in pairs(profile.tokens or {}) do link(tokenOwners, token, key) end
        for marker in pairs(profile.markers or {}) do link(markerOwners, marker, key) end
        for hash in pairs(profile.soft or {}) do link(softOwners, hash, key) end
    end
end)
