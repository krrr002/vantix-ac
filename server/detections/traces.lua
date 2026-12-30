local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Detect = Vantix.Detect
local Sig = Vantix.Signatures

local hits = U.counter()
local models, version

local STUN = {}
for _, name in ipairs({ 'weapon_stungun', 'weapon_stungun_mp' }) do
    STUN[GetHashKey(name) & 0xffffffff] = true
end

local function banned()
    if version ~= Settings.version then
        version, models = Settings.version, {}
        for _, name in ipairs(Sig.models) do
            if not Vantix.Scan.uses('peds', name) then
                models[GetHashKey(name) & 0xffffffff] = name
            end
        end
    end
    return models
end

-- Both are told once per change: a skin or a car that stays must not pile up risk by itself.
local function look(s, ped)
    local model = GetEntityModel(ped) & 0xffffffff
    if model ~= s.model then
        s.model = model
        local name = banned()[model]
        if name then
            Detect.flag(s.src, 'ped_model', { model = name })
        end
    end

    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return end
    local plate = GetVehicleNumberPlateText(veh) or ''
    if s.plate == plate then return end
    s.plate = plate
    local menu = Sig.plate(plate)
    if menu then
        Detect.flag(s.src, 'vehicle_plate', { plate = plate, menu = menu })
    end
end

AddEventHandler('weaponDamageEvent', function(sender, data)
    local src = tonumber(sender)
    if not src or not data or not Players.get(src) then return end
    if not STUN[(data.weaponType or 0) & 0xffffffff] then return end
    local rule = Detect.rule('taser_spam')
    if hits:hit(src, 'stun', rule.seconds) > rule.limit
        and Detect.flag(src, 'taser_spam', { hits = rule.limit, seconds = rule.seconds }) then
        CancelEvent()
    end
end)

local function weight(value, depth)
    local kind = type(value)
    if kind == 'string' then return #value end
    if kind ~= 'table' or depth > 4 then return 8 end
    local total = 0
    for k, v in pairs(value) do
        total = total + weight(k, depth + 1) + weight(v, depth + 1)
        if total > 1000000 then break end
    end
    return total
end

-- A huge key or value has one use: choking everyone who receives it.
AddStateBagChangeHandler(nil, nil, function(bag, key, value, source)
    local src = tonumber(source)
    if not src or src == 0 or not Vantix.started or not Players.get(src) then return end
    local rule = Detect.rule('statebag_size')
    local size = weight(value, 0)
    key = tostring(key)
    if #key > rule.key or size > rule.value then
        Detect.flag(src, 'statebag_size', { bag = bag, key = key:sub(1, 40), size = size })
    end
end)

AddEventHandler('vantix:playerJoined', function(src)
    SetTimeout(5000, function()
        local s = Players.get(src)
        local why = s and Sig.name(s.name)
        if why then
            Detect.flag(src, 'name_suspect', { name = s.name:sub(1, 60), reason = why })
        end
    end)
end)

AddEventHandler('vantix:playerGone', function(src)
    hits:forget(src)
end)

Vantix.onStart(function()
    CreateThread(function()
        while true do
            Wait(5000)
            for src, s in pairs(Players.all()) do
                if not s.dropped then
                    local ped = GetPlayerPed(src)
                    if ped and ped ~= 0 and DoesEntityExist(ped) then
                        pcall(look, s, ped)
                    end
                end
            end
        end
    end)
end)
