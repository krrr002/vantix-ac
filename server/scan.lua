local Scan = {}
Vantix.Scan = Scan

local Settings = Vantix.Settings
local store
local result
local known = {}
local pending = false

-- Which thing a server script must do for a rule to stop being proof on its own.
local FEATURE = {
    c_noclip = 'noclip', c_invisible = 'invisible', c_godmode = 'godmode', godmode = 'godmode',
    c_spectate = 'spectate', c_freecam = 'freecam', c_vision = 'vision',
    c_damage_modifier = 'damage', damage_modifier = 'damage', damage_ignored = 'godmode',
    weapon_mismatch = 'bullets', c_silent_aim = 'bullets', c_no_los = 'bullets',
    c_infinite_ammo = 'ammo', c_superjump = 'jump', aim_offcam = 'bullets',
    camera_far = 'focus', spectate_player = 'spectate', c_vehicle_god = 'godmode',
    c_vehicle_boost = 'boost', c_no_recoil = 'recoil',
    c_vehicle_speed = 'boost', c_weapon_stats = 'damage', c_no_ragdoll = 'ragdoll', c_stamina = 'stamina',
    c_player_blips = 'blips',
}

function Scan.result()
    return result
end

function Scan.source(ruleId)
    local feature = FEATURE[ruleId]
    local found = feature and result and result.features[feature]
    return found and found[1] and table.concat(found, ', ') or nil
end

-- A blacklisted name that a server script really uses is not blocked.
function Scan.uses(kind, name)
    local used = result and result.used[kind]
    return used ~= nil and used[name] ~= nil
end

function Scan.registers(event)
    return result ~= nil and result.traps[event] ~= nil
end

function Scan.run()
    if pending then return false end
    pending = true
    local lists = Settings.get('lists')
    local peds = {}
    for _, name in ipairs(lists.peds) do peds[#peds + 1] = name end
    for _, name in ipairs(Vantix.Signatures.models) do peds[#peds + 1] = name end
    TriggerEvent('vantix:scan:run', json.encode({
        vehicles = lists.vehicles, peds = peds, objects = lists.objects, weapons = lists.weapons, traps = lists.traps,
    }))
    SetTimeout(120000, function() pending = false end)
    return true
end

function Scan.busy()
    return pending
end

local function clean(data)
    data.features = type(data.features) == 'table' and data.features or {}
    data.traps = type(data.traps) == 'table' and data.traps or {}
    data.used = type(data.used) == 'table' and data.used or {}
    for _, kind in ipairs({ 'vehicles', 'peds', 'objects', 'weapons' }) do
        data.used[kind] = type(data.used[kind]) == 'table' and data.used[kind] or {}
    end
    data.unreadable = type(data.unreadable) == 'table' and data.unreadable or {}
    return data
end

AddEventHandler('vantix:scan:done', function(raw)
    pending = false
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' or data.error then
        Vantix.log('error', 'script scan failed: %s', ok and type(data) == 'table' and data.error or 'bad result')
        return
    end
    result = clean(data)
    store:set('last', result)
    Settings.version = Settings.version + 1

    local features = 0
    for _ in pairs(result.features) do features = features + 1 end
    Vantix.log('ok', 'scripts read: %d resources, %d files, %d known features (%d ms)', result.resources, result.files, features, result.ms or 0)
    TriggerEvent('vantix:scanned')
end)

local function later(ms)
    SetTimeout(ms, function()
        Scan.run()
    end)
end

AddEventHandler('onResourceStart', function(name)
    if not Vantix.started or known[name] or name == GetCurrentResourceName() then return end
    known[name] = true
    -- Resources start in bursts: one read after things settle is enough.
    if not Scan.queued then
        Scan.queued = true
        SetTimeout(15000, function()
            Scan.queued = false
            Scan.run()
        end)
    end
end)

Vantix.onStart(function()
    store = Vantix.Store.open('scan')
    local saved = store:get('last')
    if saved then result = clean(saved) end
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        if name and GetResourceState(name) == 'started' then known[name] = true end
    end
    -- First start: read everything once the rest of the server is up.
    later(saved and 60000 or 20000)
end)
