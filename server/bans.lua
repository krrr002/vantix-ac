local Bans = {}
Vantix.Bans = Bans

local U = Vantix.Utils
local Settings = Vantix.Settings
local Discord = Vantix.Discord
local bans
local byId, byToken, byMarker = {}, {}, {}

local function index(ban)
    for _, id in ipairs(ban.ids) do byId[id] = ban.id end
    for _, token in ipairs(ban.tokens) do byToken[token] = ban.id end
    for _, marker in ipairs(ban.markers) do byMarker[marker] = ban.id end
end

local function unindex(ban)
    for _, id in ipairs(ban.ids) do byId[id] = nil end
    for _, token in ipairs(ban.tokens) do byToken[token] = nil end
    for _, marker in ipairs(ban.markers) do byMarker[marker] = nil end
end

local function alive(banId)
    local ban = banId and bans:get(banId)
    if not ban or not ban.active then return nil end
    if ban.expires and ban.expires <= os.time() then
        ban.active = false
        ban.expired = true
        bans:set(ban.id, ban)
        unindex(ban)
        return nil
    end
    return ban
end

function Bans.get(id)
    return bans:get(id)
end

function Bans.all()
    return bans:all()
end

function Bans.match(ids, tokens, markers)
    for _, id in ipairs(ids or {}) do
        local ban = alive(byId[id])
        if ban then return ban, 'identifier' end
    end
    for _, token in ipairs(tokens or {}) do
        local ban = alive(byToken[token])
        if ban then return ban, 'hardware' end
    end
    for _, marker in ipairs(markers or {}) do
        local ban = alive(byMarker[marker])
        if ban then return ban, 'marker' end
    end
end

local function addMissing(list, values)
    local have = U.set(list)
    for _, v in ipairs(values or {}) do
        if not have[v] then
            list[#list + 1] = v
            have[v] = true
        end
    end
end

-- A banned player came back with something new. Remember it so it is caught directly next time.
function Bans.extend(ban, ids, tokens, markers)
    addMissing(ban.ids, ids)
    addMissing(ban.tokens, tokens)
    addMissing(ban.markers, markers)
    ban.evasions = (ban.evasions or 0) + 1
    bans:set(ban.id, ban)
    index(ban)
end

function Bans.add(o)
    local id
    repeat
        id = 'VX-' .. U.randomId(6)
    until not bans:get(id)

    local ban = {
        id = id,
        name = o.name or 'unknown',
        reason = o.reason or L('ban_default_reason'),
        by = o.by or Vantix.Brand.name,
        at = os.time(),
        expires = o.duration and (os.time() + o.duration) or nil,
        ids = o.ids or {},
        tokens = o.tokens or {},
        markers = o.markers or {},
        ip = o.ip,
        rule = o.rule,
        detection = o.detection,
        active = true,
    }
    bans:set(id, ban)
    index(ban)
    Discord.ban(ban)
    return ban
end

function Bans.player(s, o)
    o = o or {}
    o.name = s.name
    o.ids = Vantix.Players.idList(s.ids)
    o.tokens = s.tokens
    o.markers = s.marker and { s.marker } or {}
    o.ip = s.ids.ip
    local ban = Bans.add(o)
    s.dropped = true
    if Vantix.Players.get(s.src) == s then
        DropPlayer(s.src, Bans.message(ban))
    end
    return ban
end

function Bans.revoke(id, by)
    local ban = bans:get(id)
    if not ban or not ban.active then return false end
    ban.active = false
    ban.revokedBy = by
    ban.revokedAt = os.time()
    bans:set(id, ban)
    unindex(ban)
    Discord.unban(ban, by)
    return true
end

function Bans.edit(id, patch)
    local ban = bans:get(id)
    if not ban then return false end
    if patch.reason then ban.reason = tostring(patch.reason):sub(1, 300) end
    if patch.duration ~= nil then
        ban.expires = patch.duration and (os.time() + patch.duration) or nil
    end
    bans:set(id, ban)
    return true
end

local function expiry(ban)
    return ban.expires and os.date('%d/%m/%Y %H:%M', ban.expires) or L('permanent')
end

function Bans.message(ban)
    local lines = {
        L('ban_title', Vantix.Brand.name),
        L('ban_reason', ban.reason),
        L('ban_expires', expiry(ban)),
        L('ban_id', ban.id),
    }
    local url = Settings.get('general').appealUrl
    if url ~= '' then
        lines[#lines + 1] = L('ban_appeal', url)
    end
    return '\n' .. table.concat(lines, '\n')
end

function Bans.card(ban)
    local url = Settings.get('general').appealUrl
    local card = {
        type = 'AdaptiveCard',
        ['$schema'] = 'http://adaptivecards.io/schemas/adaptive-card.json',
        version = '1.3',
        body = {
            { type = 'TextBlock', text = Vantix.Brand.name, weight = 'Bolder', size = 'Small', isSubtle = true },
            { type = 'TextBlock', text = L('ban_card_title'), weight = 'Bolder', size = 'ExtraLarge', wrap = true },
            { type = 'FactSet', facts = {
                { title = L('ban_card_reason'), value = ban.reason },
                { title = L('ban_card_expires'), value = expiry(ban) },
                { title = L('ban_card_id'), value = ban.id },
            } },
        },
        actions = {},
    }
    if url ~= '' then
        card.actions[1] = { type = 'Action.OpenUrl', title = L('ban_card_appeal'), url = url }
    end
    return card
end

Vantix.onStart(function()
    bans = Vantix.Store.open('bans')
    for _, ban in pairs(bans:all()) do
        if ban.active then
            index(ban)
        end
    end
end)
