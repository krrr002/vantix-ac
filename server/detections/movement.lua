local Players = Vantix.Players
local Detect = Vantix.Detect
local Settings = Vantix.Settings

local function reset(s, ped, pos, bucket, now, grace)
    s.move = { ped = ped, pos = pos, bucket = bucket, t = now, fast = 0, vfast = 0, god = 0, rise = 0 }
    s.graceUntil = math.max(s.graceUntil, now + grace)
end

local function sample(s, pos, veh, now)
    local trail = s.trail
    trail[#trail + 1] = {
        t = os.time(),
        x = math.floor(pos.x * 10) / 10,
        y = math.floor(pos.y * 10) / 10,
        z = math.floor(pos.z * 10) / 10,
        v = veh ~= 0,
    }
    if #trail > 30 then
        table.remove(trail, 1)
    end
    s.trailAt = now
end

local function nearest(src, pos, bucket, radius)
    local best, bestDistance
    for _, other in pairs(Players.all()) do
        if other.src ~= src and not other.dropped and GetPlayerRoutingBucket(other.src) == bucket then
            local ped = GetPlayerPed(other.src)
            if ped and ped ~= 0 and DoesEntityExist(ped) then
                local distance = #(GetEntityCoords(ped) - pos)
                if distance <= radius and (not bestDistance or distance < bestDistance) then
                    best, bestDistance = other, distance
                end
            end
        end
    end
    return best
end

-- Where the game is loading the world for this player. Far from the body means the camera is somewhere else:
-- a free camera, or watching another player. Comes from the game's sync, not from our client script.
-- Each time it happens counts once, however long it lasts.
local function camera(s, m, pos, bucket)
    if not GetPlayerFocusPos then return end
    local ok, focus = pcall(GetPlayerFocusPos, s.src)
    if not ok or not focus or (focus.x == 0 and focus.y == 0 and focus.z == 0) then
        m.cam, m.watch = 0, 0
        return
    end
    local away = #(focus - pos)

    local spec = Detect.rule('spectate_player')
    local watched = away > spec.distance and nearest(s.src, focus, bucket, spec.near)
    if watched then
        m.watch = (m.watch or 0) + 1
        if m.watch == spec.samples and m.watching ~= watched.src then
            m.watching = watched.src
            Detect.flag(s.src, 'spectate_player', { player = watched.name, id = watched.src, distance = math.floor(away) })
        end
    else
        m.watch, m.watching = 0, nil
    end

    local far = Detect.rule('camera_far')
    if away > far.distance and not watched then
        m.cam = (m.cam or 0) + 1
        if m.cam == far.samples then
            Detect.flag(s.src, 'camera_far', { distance = math.floor(away) })
        end
    else
        m.cam = 0
    end
end

-- A connection that stalls and then catches up looks like speed or a teleport for a moment.
-- Lag can be faked too, so it clears nobody: it asks for more proof and counts for less.
local function lagging(s, now)
    local lag = Settings.get('general').lag
    local ping = GetPlayerPing(s.src)
    if ping >= lag.ping then
        s.lagUntil, s.lagPing = now + lag.seconds * 1000, ping
    end
    if (s.lagUntil or 0) > now then return s.lagPing end
end

local function check(s, now)
    local src = s.src
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return end
    s.spawnedAt = s.spawnedAt or now

    local pos = GetEntityCoords(ped)
    local bucket = GetPlayerRoutingBucket(src)
    local health = GetEntityHealth(ped)
    local veh = GetVehiclePedIsIn(ped, false)
    local m = s.move

    -- New ped, another routing bucket or a respawn all look like a teleport. Start over.
    if not m or m.ped ~= ped or m.bucket ~= bucket or health <= 0 then
        return reset(s, ped, pos, bucket, now, 6000)
    end

    local dt = (now - m.t) / 1000
    if dt <= 0 then return end
    local dx, dy = pos.x - m.pos.x, pos.y - m.pos.y
    local flat = math.sqrt(dx * dx + dy * dy)
    local speed = flat / dt
    local dz = pos.z - m.pos.z

    if now > s.graceUntil then
        local ping = lagging(s, now)
        local need, weight = ping and 2 or 1, ping and 0.5 or 1
        local tp = Detect.rule('teleport')
        local foot = Detect.rule('speed_foot')
        local car = Detect.rule('speed_vehicle')

        if speed > tp.speed then
            local jump = #(pos - m.pos)
            local toPlayer = Detect.rule('teleport_player')
            local landed = jump > toPlayer.distance and nearest(src, pos, bucket, toPlayer.near)
            Detect.flag(src, landed and 'teleport_player' or 'teleport', {
                distance = math.floor(jump),
                from = { math.floor(m.pos.x), math.floor(m.pos.y), math.floor(m.pos.z) },
                to = { math.floor(pos.x), math.floor(pos.y), math.floor(pos.z) },
                player = landed and landed.name or nil,
                ping = ping,
            }, weight)
            s.graceUntil = now + 3000
            m.rise = 0
        elseif veh == 0 then
            -- Nothing on foot keeps going up: stairs and ladders are far slower than this.
            local fly = Detect.rule('fly')
            if dz / dt > fly.rise then
                m.rise = m.rise + 1
                if m.rise >= fly.samples * need then
                    m.rise = 0
                    Detect.flag(src, 'fly', { rise = math.floor(dz / dt * 10) / 10, ping = ping }, weight)
                end
            else
                m.rise = 0
            end

            -- Falling and parachuting are fast but always lose height.
            if speed > foot.max and dz > -2.0 then
                m.fast = m.fast + 1
                if m.fast >= foot.samples * need then
                    m.fast = 0
                    Detect.flag(src, 'speed_foot', { speed = math.floor(speed * 3.6), ping = ping }, weight)
                end
            else
                m.fast = 0
            end
            m.vfast = 0
        else
            if speed > car.max then
                m.vfast = m.vfast + 1
                if m.vfast >= car.samples * need then
                    m.vfast = 0
                    Detect.flag(src, 'speed_vehicle', { speed = math.floor(speed * 3.6), model = GetEntityModel(veh), ping = ping }, weight)
                end
            else
                m.vfast = 0
            end
            m.fast, m.rise = 0, 0
        end

        local god = Detect.rule('godmode')
        if GetPlayerInvincible(src) then
            m.god = m.god + 1
            if m.god >= god.samples then
                m.god = 0
                Detect.flag(src, 'godmode', {})
            end
        else
            m.god = 0
        end

        camera(s, m, pos, bucket)

        local over = Detect.rule('health_overflow')
        local armour = GetPedArmour(ped)
        if health > over.maxHealth or armour > over.maxArmour then
            Detect.flag(src, 'health_overflow', { health = health, armour = armour })
        end
    end

    m.pos, m.t = pos, now
    if now - (s.trailAt or 0) >= 2000 then
        sample(s, pos, veh, now)
    end
end

Vantix.onStart(function()
    CreateThread(function()
        while true do
            Wait(1000)
            local now = GetGameTimer()
            for _, s in pairs(Players.all()) do
                if not s.dropped then
                    check(s, now)
                end
            end
        end
    end)
end)
