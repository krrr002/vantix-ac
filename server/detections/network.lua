local U = Vantix.Utils
local Settings = Vantix.Settings
local Players = Vantix.Players
local Detect = Vantix.Detect

local hits = U.counter()
local kinds = { [1] = 'ped', [2] = 'vehicle', [3] = 'object' }
local HEAD = 20
local kills

local cache = { version = -1 }

-- Damage that does not come from the weapon in the hand: falls, fire, cars, explosions
-- and anything thrown or launched that lands after the player has switched weapon.
local INDIRECT = {}
for _, name in ipairs({
    'weapon_unarmed', 'weapon_run_over_by_car', 'weapon_rammed_by_car', 'weapon_fall', 'weapon_drowning',
    'weapon_drowning_in_vehicle', 'weapon_explosion', 'weapon_fire', 'weapon_bleeding', 'weapon_heli_crash',
    'weapon_exhaustion', 'weapon_barbed_wire', 'weapon_electric_fence', 'weapon_hit_by_water_cannon',
    'weapon_animal', 'weapon_cougar', 'weapon_airstrike_rocket', 'weapon_vehicle_rocket', 'weapon_grenade',
    'weapon_stickybomb', 'weapon_molotov', 'weapon_proxmine', 'weapon_pipebomb', 'weapon_smokegrenade',
    'weapon_bzgas', 'weapon_flare', 'weapon_snowball', 'weapon_ball', 'weapon_rpg', 'weapon_hominglauncher',
    'weapon_grenadelauncher', 'weapon_grenadelauncher_smoke', 'weapon_compactlauncher', 'weapon_firework',
    'weapon_railgun', 'weapon_emplauncher', 'weapon_petrolcan', 'weapon_hazardcan', 'weapon_fertilizercan',
    'weapon_fireextinguisher', 'weapon_flaregun',
}) do
    INDIRECT[GetHashKey(name) & 0xffffffff] = true
end

-- Rifles with a scope: far headshots are their job.
local SCOPED = {}
for _, name in ipairs({
    'weapon_sniperrifle', 'weapon_heavysniper', 'weapon_heavysniper_mk2', 'weapon_marksmanrifle',
    'weapon_marksmanrifle_mk2', 'weapon_precisionrifle', 'weapon_musket',
}) do
    SCOPED[GetHashKey(name) & 0xffffffff] = true
end

-- Degrees between where the player's camera points and the line to the target.
-- The camera comes from the game's own sync, not from anything our client script says.
local function offCamera(src, from, to)
    if not GetPlayerCameraRotation then return nil end
    local ok, rot = pcall(GetPlayerCameraRotation, src)
    if not ok or not rot or (rot.x == 0 and rot.z == 0) then return nil end
    local pitch, yaw = rot.x, rot.z
    if math.abs(pitch) > 7 or math.abs(yaw) > 7 then
        pitch, yaw = math.rad(pitch), math.rad(yaw)
    end
    local dir = to - from
    local length = #dir
    if length < 1.0 then return nil end
    local dot = (-math.sin(yaw) * math.cos(pitch) * dir.x + math.cos(yaw) * math.cos(pitch) * dir.y + math.sin(pitch) * dir.z) / length
    return math.deg(math.acos(math.max(-1.0, math.min(1.0, dot))))
end

local function hashed(names, kind)
    local out = {}
    for _, name in ipairs(names or {}) do
        if not Vantix.Scan.uses(kind, name) then
            out[GetHashKey(name) & 0xffffffff] = name
        end
    end
    return out
end

local function lists()
    if cache.version ~= Settings.version then
        local l = Settings.get('lists')
        cache = {
            version = Settings.version,
            ped = hashed(l.peds, 'peds'),
            vehicle = hashed(l.vehicles, 'vehicles'),
            object = hashed(l.objects, 'objects'),
            weapons = hashed(l.weapons, 'weapons'),
            explosions = U.set(l.explosions),
        }
    end
    return cache
end

AddEventHandler('entityCreating', function(entity)
    if not Vantix.started or not DoesEntityExist(entity) then return end
    local src = NetworkGetEntityOwner(entity)
    if not src or not Players.get(src) then return end
    local kind = kinds[GetEntityType(entity)]
    if not kind then return end

    -- 6 and 7 are script-created entities. Anything lower is ambient population.
    local scripted = GetEntityPopulationType(entity) >= 6
    local banned = lists()[kind][GetEntityModel(entity) & 0xffffffff]

    if banned then
        if not scripted or Detect.flag(src, 'entity_blacklist', { kind = kind, model = banned }) then
            CancelEvent()
        end
        return
    end
    if not scripted then return end

    -- A prop or a cage stuck to someone else is a classic way of trolling other players.
    SetTimeout(1000, function()
        if not DoesEntityExist(entity) or not Players.get(src) then return end
        local parent = GetEntityAttachedTo(entity)
        if not parent or parent == 0 or not DoesEntityExist(parent) or not IsPedAPlayer(parent) then return end
        local victim = NetworkGetEntityOwner(parent)
        if victim == src or not Players.get(victim) then return end
        if Detect.flag(src, 'entity_attach', { kind = kind, model = GetEntityModel(entity) & 0xffffffff, target = victim }) then
            DeleteEntity(entity)
        end
    end)

    local limit = Detect.rule('entity_spam').limits[kind]
    if hits:hit(src, kind, limit[2]) > limit[1] then
        if Detect.flag(src, 'entity_spam', { kind = kind, limit = limit[1], seconds = limit[2] }) then
            CancelEvent()
        end
    end
end)

AddEventHandler('explosionEvent', function(sender, ev)
    local src = tonumber(sender)
    local s = Players.get(src)
    if not s then return end
    Players.event(s, 'explosion', { type = ev.explosionType })

    local block = false
    local tamper = Detect.rule('explosion_tamper')
    if lists().explosions[ev.explosionType] then
        block = Detect.flag(src, 'explosion_blacklist', { type = ev.explosionType })
    elseif (ev.isInvisible and (ev.damageScale or 0) > 0) or (ev.damageScale or 0) > tamper.maxScale then
        block = Detect.flag(src, 'explosion_tamper', { type = ev.explosionType, scale = ev.damageScale, invisible = ev.isInvisible })
    end

    local ped = GetPlayerPed(src)
    if ev.posX and ped and ped ~= 0 and DoesEntityExist(ped) then
        local distance = #(GetEntityCoords(ped) - vector3(ev.posX, ev.posY, ev.posZ))
        if distance > Detect.rule('explosion_remote').max then
            block = Detect.flag(src, 'explosion_remote', { type = ev.explosionType, distance = math.floor(distance) }) or block
        end
    end

    local spam = Detect.rule('explosion_spam')
    if hits:hit(src, 'explosion', spam.seconds) > spam.limit then
        block = Detect.flag(src, 'explosion_spam', { type = ev.explosionType }) or block
    end

    if block then CancelEvent() end
end)

local function playerFromNetId(netId)
    if not netId or netId == 0 then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or not DoesEntityExist(entity) or not IsPedAPlayer(entity) then return nil end
    return NetworkGetEntityOwner(entity), entity
end

AddEventHandler('weaponDamageEvent', function(sender, data)
    local src = tonumber(sender)
    local s = Players.get(src)
    if not s then return end

    local weapon = (data.weaponType or 0) & 0xffffffff
    local victimSrc, victimPed = playerFromNetId(data.hitGlobalId or (data.hitGlobalIds and data.hitGlobalIds[1]))
    local block = false

    local banned = lists().weapons[weapon]
    if banned then
        block = Detect.flag(src, 'weapon_blacklist', { weapon = banned })
    end

    local dmg = Detect.rule('damage_modifier')
    if data.overrideDefaultDamage and (data.weaponDamage or 0) > dmg.max then
        block = Detect.flag(src, 'damage_modifier', { weapon = weapon, damage = data.weaponDamage }) or block
    end

    -- Bullets created out of thin air carry a weapon the player is not holding.
    local attacker = GetPlayerPed(src)
    local direct = not INDIRECT[weapon] and attacker ~= 0 and GetVehiclePedIsIn(attacker, false) == 0
    if direct then
        local held = GetSelectedPedWeapon(attacker) & 0xffffffff
        local rule = Detect.rule('weapon_mismatch')
        if held ~= 0 and held ~= weapon and hits:hit(src, 'mismatch', rule.seconds) >= rule.limit then
            block = Detect.flag(src, 'weapon_mismatch', { weapon = weapon, held = held }) or block
        end
    end

    if not victimSrc or victimSrc == src then
        if block then CancelEvent() end
        return
    end

    if direct then
        local rule = Detect.rule('multi_target')
        local now, count = GetGameTimer(), 0
        s.targets = s.targets or {}
        s.targets[victimSrc] = now
        for id, at in pairs(s.targets) do
            if now - at <= rule.seconds * 1000 then count = count + 1 else s.targets[id] = nil end
        end
        if count >= rule.targets then
            s.targets = {}
            block = Detect.flag(src, 'multi_target', { players = count, seconds = rule.seconds, weapon = weapon }) or block
        end
    end

    -- A shot that should have killed and took nothing away points at the victim.
    local victim = Players.get(victimSrc)
    if victim and data.willKill and not INDIRECT[weapon] and not block then
        local before = GetEntityHealth(victimPed) + GetPedArmour(victimPed)
        if GetEntityHealth(victimPed) > 0 then
            SetTimeout(1500, function()
                if Players.get(victimSrc) ~= victim or not DoesEntityExist(victimPed) then return end
                local health = GetEntityHealth(victimPed)
                if health <= 0 or health + GetPedArmour(victimPed) < before then return end
                local rule = Detect.rule('damage_ignored')
                if hits:hit(victimSrc, 'ignored', rule.seconds) >= rule.limit then
                    Detect.flag(victimSrc, 'damage_ignored', { shots = rule.limit, seconds = rule.seconds })
                end
            end)
        end
    end

    local from, to = GetEntityCoords(attacker), GetEntityCoords(victimPed)
    local distance = #(from - to)
    local head = data.hitComponent == HEAD
    Players.event(s, 'damage', { to = victimSrc, weapon = weapon, dist = math.floor(distance), head = head })

    if distance > Detect.rule('damage_distance').max then
        block = Detect.flag(src, 'damage_distance', { weapon = weapon, distance = math.floor(distance) }) or block
    end

    local aim = Detect.rule('aim_stats')
    s.aim.hits = s.aim.hits + 1
    if head then s.aim.head = s.aim.head + 1 end
    if s.aim.hits >= aim.minHits then
        local ratio = s.aim.head / s.aim.hits
        if ratio >= aim.ratio then
            Detect.flag(src, 'aim_stats', { hits = s.aim.hits, headshots = s.aim.head, ratio = math.floor(ratio * 100) })
        end
        s.aim.hits, s.aim.head = 0, 0
    end

    if direct then
        local far = Detect.rule('aim_long_head')
        if head and not SCOPED[weapon] and distance > far.distance and hits:hit(src, 'farhead', far.seconds) >= far.hits then
            hits:forget(src, 'farhead')
            Detect.flag(src, 'aim_long_head', { headshots = far.hits, seconds = far.seconds, distance = math.floor(distance), weapon = weapon })
        end

        local off = Detect.rule('aim_offcam')
        if distance > off.distance then
            local angle = offCamera(src, from, to)
            if angle and angle > off.angle and hits:hit(src, 'offcam', off.seconds) >= off.hits then
                hits:forget(src, 'offcam')
                Detect.flag(src, 'aim_offcam', { angle = math.floor(angle), distance = math.floor(distance), weapon = weapon })
            end
        end
    end

    if data.willKill then
        local victim = Players.get(victimSrc)
        kills:push({
            t = os.time(),
            killer = s.name, killerKey = s.key,
            victim = victim and victim.name or '?', victimKey = victim and victim.key,
            weapon = weapon, dist = math.floor(distance), head = head,
        })
        local mass = Detect.rule('mass_kill')
        if hits:hit(src, 'kill', mass.seconds) > mass.limit then
            block = Detect.flag(src, 'mass_kill', { kills = mass.limit, seconds = mass.seconds }) or block
        end
    end

    if block then CancelEvent() end
end)

-- These only fire when a client touches the weapons of a ped it does not own.
local function weaponEvent(event, ruleId)
    AddEventHandler(event, function(sender, data)
        local src = tonumber(sender)
        if not Players.get(src) then return end
        if Detect.flag(src, ruleId, { event = event, weapon = data and data.weaponType }) then
            CancelEvent()
        end
    end)
end

weaponEvent('giveWeaponEvent', 'weapon_give')
weaponEvent('removeWeaponEvent', 'weapon_remove')
weaponEvent('removeAllWeaponsEvent', 'weapon_remove')

AddEventHandler('clearPedTasksEvent', function(sender, data)
    local src = tonumber(sender)
    if not Players.get(src) or not data.immediately then return end
    local victimSrc = playerFromNetId(data.pedId)
    if not victimSrc or victimSrc == src then return end

    local rule = Detect.rule('clear_tasks')
    if hits:hit(src, 'cleartasks', rule.seconds) >= rule.limit then
        if Detect.flag(src, 'clear_tasks', { target = victimSrc }) then
            CancelEvent()
        end
    end
end)

local function spamEvent(event, ruleId)
    AddEventHandler(event, function(sender, data)
        local src = tonumber(sender)
        if not Players.get(src) then return end
        local rule = Detect.rule(ruleId)
        local block = false

        if event == 'startProjectileEvent' and data then
            local banned = lists().weapons[(data.weaponHash or 0) & 0xffffffff]
            if banned then
                block = Detect.flag(src, 'weapon_blacklist', { weapon = banned, projectile = true })
            end
        end
        if hits:hit(src, event, rule.seconds) > rule.limit then
            block = Detect.flag(src, ruleId, { event = event }) or block
        end
        if block then CancelEvent() end
    end)
end

spamEvent('ptFxEvent', 'ptfx_spam')
spamEvent('startProjectileEvent', 'projectile_spam')
spamEvent('fireEvent', 'fire_spam')

AddEventHandler('vantix:playerGone', function(src)
    hits:forget(src)
end)

Vantix.onStart(function()
    kills = Vantix.Store.open('kills', { cap = 1000 })
end)

function Vantix.kills(limit)
    return kills:latest(limit or 100)
end
