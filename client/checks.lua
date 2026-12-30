return function(init)
    local hash = Vantix.Utils.hash
    local rules = init.rules
    local player = PlayerId()

    local expected = {}
    for _, name in ipairs(init.resources) do
        expected[name] = true
    end

    local bannedWeapons = {}
    for _, name in ipairs(init.weapons) do
        bannedWeapons[GetHashKey(name) & 0xffffffff] = name
    end

    local lastReport, streak, strikes, recent = {}, {}, {}, {}
    local ticks = 0

    local BULLET, ATTACK = 3, 24
    local BONES = { 31086, 39317, 24818, 11816 }
    local SPINNING = { [GetHashKey('weapon_minigun')] = true, [GetHashKey('weapon_rayminigun')] = true }
    local aim = { shots = 0, hits = 0, burst = 0, burstAt = 0, pressedAt = -100000 }
    local recoil = {}

    local function report(rule, details)
        if not rules[rule] then return end
        local now = GetGameTimer()
        if now - (lastReport[rule] or -100000) < 10000 then return end
        lastReport[rule] = now
        TriggerServerEvent('vantix:report', rule, details or {})
    end

    local function sustained(name, condition, needed)
        if not condition then
            streak[name] = 0
            return false
        end
        streak[name] = (streak[name] or 0) + 1
        if streak[name] < needed then return false end
        streak[name] = 0
        return true
    end

    -- True once per episode: a state that stays says nothing new the second time.
    local function lasting(name, condition, needed)
        if not condition then
            streak[name] = 0
            return false
        end
        streak[name] = (streak[name] or 0) + 1
        return streak[name] == needed
    end

    -- True once something has happened `needed` times within `seconds`.
    local function repeated(name, seconds, needed)
        local now = GetGameTimer()
        local list, kept = recent[name] or {}, {}
        for _, at in ipairs(list) do
            if now - at <= seconds * 1000 then kept[#kept + 1] = at end
        end
        kept[#kept + 1] = now
        if #kept >= needed then
            recent[name] = {}
            return true
        end
        recent[name] = kept
        return false
    end

    RegisterNetEvent('vantix:resource', function(name, on)
        expected[name] = on or nil
        strikes['in:' .. name], strikes['out:' .. name] = nil, nil
    end)

    CreateThread(function()
        local beat = 0
        while true do
            beat = beat + 1
            TriggerServerEvent('vantix:hb', beat, hash(('%s:%d'):format(init.seed, beat)), ticks)
            Wait(init.interval * 1000)
        end
    end)

    local function busy(ped)
        return not DoesEntityExist(ped) or IsEntityDead(ped) or IsPlayerSwitchInProgress()
            or IsScreenFadedOut() or IsCutsceneActive() or not IsPlayerControlOn(player)
    end

    local function airborne(ped, rule)
        if GetEntityHeightAboveGround(ped) < rule.height then return false end
        if IsPedFalling(ped) or IsPedRagdoll(ped) or IsPedClimbing(ped) or IsPedSwimming(ped) or IsPedJumping(ped) then return false end
        if IsPedInParachuteFreeFall(ped) or GetPedParachuteState(ped) > 0 or IsEntityAttached(ped) then return false end
        return GetEntityVelocity(ped).z > -1.0
    end

    local function tick()
        local ped = PlayerPedId()
        if busy(ped) then
            streak = {}
            return
        end
        local onFoot = GetVehiclePedIsIn(ped, false) == 0
        local r

        r = rules.c_noclip
        if r and sustained('noclip', onFoot and airborne(ped, r), r.samples) then
            report('c_noclip', { height = math.floor(GetEntityHeightAboveGround(ped)) })
        end

        r = rules.c_invisible
        if r and sustained('invisible', not IsEntityVisible(ped), r.samples) then
            report('c_invisible')
        end

        r = rules.c_godmode
        if r and sustained('godmode', GetPlayerInvincible_2(player), r.samples) then
            report('c_godmode')
        end

        if not Vantix.duty then
            if rules.c_spectate and NetworkIsInSpectatorMode() then
                report('c_spectate')
            end

            r = rules.c_freecam
            if r then
                local distance = #(GetFinalRenderedCamCoord() - GetEntityCoords(ped))
                if sustained('freecam', distance > r.distance, r.samples) then
                    report('c_freecam', { distance = math.floor(distance) })
                end
            end
        end

        if rules.c_vision and (GetUsingseethrough() or GetUsingnightvision()) then
            report('c_vision', { thermal = GetUsingseethrough() and true or false })
        end

        if not onFoot then
            local veh = GetVehiclePedIsIn(ped, false)
            local driving = GetPedInVehicleSeat(veh, -1) == ped

            r = rules.c_vehicle_god
            if r then
                local proof = not GetEntityCanBeDamaged(veh)
                if not proof and GetEntityProofs then
                    local _, bullet, _, _, collision = GetEntityProofs(veh)
                    proof = bullet == true and collision == true
                end
                if lasting('vehgod', driving and proof and GetEntitySpeed(veh) > 3.0, r.samples) then
                    report('c_vehicle_god', { model = GetEntityModel(veh) & 0xffffffff })
                end
            end

            r = rules.c_vehicle_boost
            if r and GetVehicleCheatPowerIncrease then
                local power = GetVehicleCheatPowerIncrease(veh)
                if lasting('boost', driving and power > r.max, 1) then
                    report('c_vehicle_boost', { power = math.floor(power * 10) / 10, model = GetEntityModel(veh) & 0xffffffff })
                end
            end
        else
            streak.vehgod, streak.boost = 0, 0
        end

        -- Recoil is a number per weapon. One that drops in the middle of a session was changed.
        r = rules.c_no_recoil
        if r and GetWeaponRecoilShakeAmplitude then
            local weapon = GetSelectedPedWeapon(ped)
            if GetWeaponDamageType(weapon) == BULLET then
                local now, first = GetWeaponRecoilShakeAmplitude(weapon), recoil[weapon]
                if not first then
                    recoil[weapon] = now
                elseif lasting('recoil:' .. weapon, first > 0.05 and now < first * 0.5, 1) then
                    report('c_no_recoil', { weapon = weapon & 0xffffffff, before = math.floor(first * 100) / 100, now = math.floor(now * 100) / 100 })
                end
            end
        end

        if rules.c_weapon_blacklist then
            local weapon = bannedWeapons[GetSelectedPedWeapon(ped) & 0xffffffff]
            if weapon then
                report('c_weapon_blacklist', { weapon = weapon })
            end
        end

        r = rules.c_damage_modifier
        if r then
            local modifier = GetPlayerWeaponDamageModifier(player)
            if GetPlayerMeleeWeaponDamageModifier then
                modifier = math.max(modifier, GetPlayerMeleeWeaponDamageModifier(player))
            end
            if modifier > r.max + 0.001 then
                report('c_damage_modifier', { modifier = math.floor(modifier * 100) / 100 })
            end
            -- Below 1 the player takes less damage than everyone else.
            local defense = GetPlayerWeaponDefenseModifier and GetPlayerWeaponDefenseModifier(player) or 1.0
            if defense < 0.99 then
                report('c_damage_modifier', { defense = math.floor(defense * 100) / 100 })
            end
        end
    end

    local function forward()
        local rot = GetFinalRenderedCamRot(2)
        local rx, rz = math.rad(rot.x), math.rad(rot.z)
        return vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
    end

    local function between(a, b, scale)
        local dot = (a.x * b.x + a.y * b.y + a.z * b.z) / (scale or 1.0)
        return math.deg(math.acos(math.max(-1.0, math.min(1.0, dot))))
    end

    -- How far the crosshair is from the nearest of the bones an aimbot goes for.
    local function aimError(cam, fwd, target)
        local best = 180.0
        for _, bone in ipairs(BONES) do
            local dir = GetPedBoneCoords(target, bone, 0.0, 0.0, 0.0) - cam
            local length = #dir
            if length > 0.01 then
                best = math.min(best, between(fwd, dir, length))
            end
        end
        return best
    end

    local function playerInSights()
        local found, entity = GetEntityPlayerIsFreeAimingAt(player)
        if not found or not entity or entity == 0 or not IsEntityAPed(entity) then return nil end
        if not IsPedAPlayer(entity) or IsEntityDead(entity) then return nil end
        return entity
    end

    -- Runs every frame while a gun is out. Three things a hand does not do:
    -- the camera jumping onto somebody in one frame, staying glued to a moving bone,
    -- and the crosshair reaching a player with the trigger still up.
    local function watchAim(now, pressed)
        local fwd = forward()
        local frame = now - (aim.t or now)
        local turned = aim.fwd and between(aim.fwd, fwd) or 0.0
        local mouse = IsInputDisabled(0)
        local target = playerInSights()

        local r = rules.c_aim_snap
        if r and mouse and target and frame > 0 and frame <= 40 and turned > r.angle and (aim.turned or 0.0) < 2.0 then
            aim.snapAt, aim.snapAngle = now, turned
        end

        r = rules.c_aim_lock
        local locked = false
        if r and mouse and target and turned > 0.02 and GetEntitySpeed(target) > 3.0 then
            local cam = GetFinalRenderedCamCoord()
            locked = #(GetEntityCoords(target) - cam) > r.distance and aimError(cam, fwd, target) < r.error
        end
        if locked then
            aim.lockAt = aim.lockAt or now
            if now - aim.lockAt >= r.ms then
                aim.lockAt = nil
                report('c_aim_lock', { ms = r.ms, error = r.error })
            end
        else
            aim.lockAt = nil
        end

        if target and not aim.target then
            aim.acquired = (mouse and not pressed and now - aim.pressedAt > 400) and now or nil
        elseif not target then
            aim.acquired = nil
        end

        aim.fwd, aim.turned, aim.target, aim.t = fwd, turned, target, now
    end

    local function shot(now, weapon, fired, shooting)
        local r = rules.c_triggerbot
        if r then
            if aim.acquired and now - aim.acquired <= r.ms then
                aim.acquired = nil
                if repeated('trigger', r.seconds, r.hits) then
                    report('c_triggerbot', { ms = r.ms, shots = r.hits })
                end
            elseif shooting and now - aim.pressedAt > 300 and repeated('untouched', r.seconds, r.hits) then
                report('c_triggerbot', { noInput = true, shots = r.hits })
            end
        end

        r = rules.c_accuracy
        if r then
            aim.shots, aim.open = aim.shots + fired, true
            if aim.shots >= r.shots then
                local ratio = aim.hits / aim.shots
                if ratio >= r.ratio then
                    report('c_accuracy', { shots = aim.shots, hits = aim.hits, ratio = math.floor(ratio * 100) })
                end
                aim.shots, aim.hits = 0, 0
            end
        end

        r = rules.c_rapid_fire
        if r and not SPINNING[weapon] then
            if now - aim.burstAt > 1000 then
                aim.burstAt, aim.burst = now, 0
            end
            aim.burst = aim.burst + fired
            if aim.burst > r.max then
                report('c_rapid_fire', { shots = aim.burst, weapon = weapon & 0xffffffff })
                aim.burst = 0
            end
        end
    end

    -- A hit on someone the camera is not even pointing at, or with a wall in between.
    AddEventHandler('gameEventTriggered', function(name, args)
        if name ~= 'CEventNetworkEntityDamage' then return end
        local victim, attacker = args[1], args[2]
        local ped = PlayerPedId()
        if attacker ~= ped or victim == ped or not DoesEntityExist(victim) or not IsEntityAPed(victim) or not IsPedAPlayer(victim) then return end
        if busy(ped) or GetVehiclePedIsIn(ped, false) ~= 0 or not IsGameplayCamRendering() then return end
        if GetWeaponDamageType(GetSelectedPedWeapon(ped)) ~= BULLET then return end

        local from, to = GetFinalRenderedCamCoord(), GetEntityCoords(victim)
        local distance = #(GetEntityCoords(ped) - to)
        local now = GetGameTimer()

        local r = rules.c_silent_aim
        if r and distance > r.distance then
            local angle = between(forward(), to - from, math.max(#(to - from), 0.001))
            if angle > r.angle and repeated('aim', r.seconds, r.hits) then
                report('c_silent_aim', { angle = math.floor(angle), distance = math.floor(distance) })
            end
        end

        r = rules.c_no_los
        if r and distance > r.distance and not HasEntityClearLosToEntity(ped, victim, 17) and repeated('los', r.seconds, r.hits) then
            report('c_no_los', { distance = math.floor(distance) })
        end

        r = rules.c_aim_snap
        if r and aim.snapAt and now - aim.snapAt <= 400 then
            local angle = aim.snapAngle
            aim.snapAt = nil
            if repeated('snap', r.seconds, r.hits) then
                report('c_aim_snap', { angle = math.floor(angle), hits = r.hits })
            end
        end

        r = rules.c_accuracy
        if r and aim.open and distance > r.distance then
            aim.open = false
            aim.hits = aim.hits + 1
        end
    end)

    -- Everything that needs every frame: aim, shots that never use up ammo, jumps nobody can make.
    local function fast()
        local ammo = { weapon = 0, shots = 0, left = -1 }
        local jump
        while true do
            local ped = PlayerPedId()
            local armed = IsPedArmed(ped, 4)
            Wait(armed and 0 or 100)

            if busy(ped) then
                ammo.shots, jump = 0, nil
                aim.fwd, aim.target, aim.acquired, aim.lockAt = nil, nil, nil, nil
            else
                local onFoot = GetVehiclePedIsIn(ped, false) == 0
                local now = GetGameTimer()
                local pressed = IsControlPressed(0, ATTACK) or IsDisabledControlPressed(0, ATTACK)
                if armed and onFoot and IsGameplayCamRendering() then
                    watchAim(now, pressed)
                else
                    aim.fwd, aim.target, aim.acquired, aim.lockAt = nil, nil, nil, nil
                end
                if pressed then aim.pressedAt = now end

                if armed then
                    local weapon = GetSelectedPedWeapon(ped)
                    local left = GetAmmoInPedWeapon(ped, weapon)
                    local same = weapon == ammo.weapon and GetWeaponDamageType(weapon) == BULLET
                    local shooting = IsPedShooting(ped)
                    local spent = same and ammo.left > left and math.min(ammo.left - left, 3) or 0

                    if same and onFoot and (spent > 0 or shooting) then
                        shot(now, weapon, spent > 0 and spent or 1, shooting)
                    end

                    local r = rules.c_infinite_ammo
                    if r and shooting then
                        if not same or left < ammo.left then
                            ammo.shots = 0
                        else
                            ammo.shots = ammo.shots + 1
                            if ammo.shots >= r.shots then
                                ammo.shots = 0
                                report('c_infinite_ammo', { weapon = weapon & 0xffffffff, ammo = left })
                            end
                        end
                    end
                    ammo.weapon, ammo.left = weapon, left
                end

                local r = rules.c_superjump
                if r and IsPedJumping(ped) and not IsPedClimbing(ped) and onFoot then
                    local z = GetEntityCoords(ped).z
                    jump = jump or z
                    local gained = z - jump
                    if gained > r.height then
                        jump = z
                        report('c_superjump', { height = math.floor(gained * 10) / 10 })
                    end
                else
                    jump = nil
                end
            end
        end
    end

    local function strike(key)
        strikes[key] = (strikes[key] or 0) + 1
        return strikes[key] == 2
    end

    local function resources()
        for i = 0, GetNumResources() - 1 do
            local name = GetResourceByFindIndex(i)
            if name and name:sub(1, 4) ~= '_cfx' then
                local state = GetResourceState(name)
                if state == 'started' and not expected[name] then
                    if strike('in:' .. name) then
                        report('c_resource_injected', { resource = name })
                    end
                elseif state == 'stopped' and expected[name] then
                    if strike('out:' .. name) then
                        report('c_resource_stopped', { resource = name })
                    end
                end
            end
        end
    end

    local traces = init.traces or {}
    local menuCommands, traced = {}, {}
    for _, name in ipairs(traces.commands or {}) do
        menuCommands[name] = true
    end

    -- Told on the second sighting and then never again: what stays loaded must not pile up risk by itself.
    local function trace(rule, key, details)
        local seen = traced[key] or 0
        if seen < 0 or not rules[rule] then return false end
        if seen == 0 then
            traced[key] = 1
            return false
        end
        traced[key] = -1
        report(rule, details)
        return true
    end

    local function menus()
        for _, command in ipairs(GetRegisteredCommands()) do
            local name = type(command.name) == 'string' and command.name:lower()
            if name and menuCommands[name] and trace('c_menu_command', 'cmd:' .. name, { command = name, resource = command.resource }) then
                break
            end
        end
        for _, dict in ipairs(traces.textures or {}) do
            if HasStreamedTextureDictLoaded(dict) and trace('c_menu_texture', 'txd:' .. dict, { texture = dict }) then
                break
            end
        end
    end

    local SHRUNK, EXPLOSIVE = 223, 5
    local WANDER = { 221, 222 }
    local FREEMODE = { GetHashKey('mp_m_freemode_01'), GetHashKey('mp_f_freemode_01') }
    local GUNS, ODD = {}, {}
    for _, group in ipairs({ 'GROUP_PISTOL', 'GROUP_SMG', 'GROUP_RIFLE', 'GROUP_MG', 'GROUP_SHOTGUN' }) do
        GUNS[GetHashKey(group) & 0xffffffff] = true
    end
    -- Guns that leave the factory doing something other than bullets.
    for _, name in ipairs({ 'weapon_raypistol', 'weapon_raycarbine', 'weapon_rayminigun', 'weapon_flaregun' }) do
        ODD[GetHashKey(name) & 0xffffffff] = true
    end
    local shape, stats, run = {}, {}, {}

    -- The box a player is hit in belongs to the model and has one size for the whole session.
    local function hitbox(r, model, key)
        local low, high = GetModelDimensions(model)
        local size = high - low
        if size.x < 0.05 or size.y < 0.05 or size.z < 0.05 then return end
        local first = shape[key]
        if not first then
            shape[key] = size
            return
        end
        local grown = math.max(size.x / first.x, size.y / first.y, size.z / first.z)
        if lasting('hitbox:' .. key, grown > 1.0 + r.change, 1) then
            report('c_hitbox', { model = key, grown = math.floor(grown * 100) / 100 })
        end
    end

    -- Things about the body, the gun and the car that only change when something rewrites them.
    local function tampered()
        local ped = PlayerPedId()
        if busy(ped) then
            run.at = nil
            return
        end
        local veh = GetVehiclePedIsIn(ped, false)
        local onFoot = veh == 0
        local now = GetGameTimer()
        local r

        r = rules.c_tiny_ped
        if r and lasting('tiny', GetPedConfigFlag(ped, SHRUNK, true), r.samples) then
            report('c_tiny_ped')
        end

        r = rules.c_hitbox
        if r then
            local done = {}
            for _, model in ipairs({ GetEntityModel(ped), FREEMODE[1], FREEMODE[2] }) do
                local key = model & 0xffffffff
                if not done[key] then
                    done[key] = true
                    hitbox(r, model, key)
                end
            end
        end

        local weapon = GetSelectedPedWeapon(ped)
        local id = weapon & 0xffffffff
        local kind = GetWeaponDamageType(weapon)

        r = rules.c_weapon_stats
        if r and kind == BULLET and GetWeaponDamage then
            local damage = GetWeaponDamage(weapon, 0)
            local delay = GetWeaponTimeBetweenShots and GetWeaponTimeBetweenShots(weapon) or 0.0
            local first = stats[id]
            if not first then
                stats[id] = { damage = damage, delay = delay }
            elseif lasting('damage:' .. id, first.damage > 0.0 and damage > first.damage * (1.0 + r.change), 1) then
                report('c_weapon_stats', { weapon = id, stat = 'damage', before = math.floor(first.damage), now = math.floor(damage) })
            elseif lasting('rate:' .. id, first.delay > 0.0 and delay < first.delay * (1.0 - r.change), 1) then
                report('c_weapon_stats', { weapon = id, stat = 'rate', before = math.floor(first.delay * 1000), now = math.floor(delay * 1000) })
            end
        end

        r = rules.c_explosive_ammo
        if r then
            local gun = GUNS[GetWeapontypeGroup(weapon) & 0xffffffff] and not ODD[id]
            if lasting('explosive', gun and kind == EXPLOSIVE, 2) then
                report('c_explosive_ammo', { weapon = id })
            end
        end

        r = rules.c_no_ragdoll
        if r and lasting('ragdoll', onFoot and not CanPedRagdoll(ped) and not IsPedSwimming(ped) and not IsEntityAttached(ped), r.samples) then
            report('c_no_ragdoll')
        end

        -- Whatever the number means, it moves while a normal player sprints.
        r = rules.c_stamina
        if r and GetPlayerSprintStaminaRemaining then
            local left = GetPlayerSprintStaminaRemaining(player)
            if not onFoot or not IsPedSprinting(ped) or IsPedSwimming(ped) then
                run.at = nil
            elseif not run.at or math.abs(left - run.left) > 0.5 then
                run.at, run.left = now, left
            elseif now - run.at > r.seconds * 1000 then
                run.at = math.huge
                report('c_stamina', { seconds = r.seconds })
            end
        end

        r = rules.c_ai_task
        if r then
            local wandering = false
            for _, task in ipairs(WANDER) do
                wandering = wandering or GetIsTaskActive(ped, task)
            end
            if lasting('wander', onFoot and wandering, r.samples) then
                report('c_ai_task')
            end
        end

        r = rules.c_player_blips
        if r and not Vantix.duty then
            local marked, others = 0, 0
            for _, other in ipairs(GetActivePlayers()) do
                if other ~= player then
                    others = others + 1
                    if DoesBlipExist(GetBlipFromEntity(GetPlayerPed(other))) then
                        marked = marked + 1
                    end
                end
            end
            if lasting('blips', marked >= r.players and marked >= others * 0.8, r.samples) then
                report('c_player_blips', { players = marked })
            end
        end

        r = rules.c_vehicle_speed
        if onFoot then
            streak.vehspeed = 0
        elseif r and GetPedInVehicleSeat(veh, -1) == ped then
            local class = GetVehicleClass(veh)
            local top, speed = GetVehicleEstimatedMaxSpeed(veh), GetEntitySpeed(veh)
            local road = class ~= 14 and class ~= 15 and class ~= 16 and class ~= 21 and IsVehicleOnAllWheels(veh)
            if lasting('vehspeed', road and top > 5.0 and speed > top * r.factor + r.margin, r.samples) then
                report('c_vehicle_speed', { speed = math.floor(speed * 3.6), top = math.floor(top * 3.6), model = GetEntityModel(veh) & 0xffffffff })
            end
        end
    end

    -- An error in one check must never stop the rest: the server counts these ticks.
    CreateThread(function()
        while true do
            Wait(1000)
            pcall(tick)
            pcall(tampered)
            ticks = ticks + 1
            if ticks % 15 == 0 then
                pcall(resources)
                pcall(menus)
            end
        end
    end)

    CreateThread(function()
        while true do
            pcall(fast)
            Wait(1000)
        end
    end)
end
