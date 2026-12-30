local cfg = { on = false }
local info = {}
local blips = {}
local running = false

local function colour(dead)
    if dead then return 150, 160, 175 end
    return 79, 216, 255
end

local function text(x, y, str, scale, r, g, b)
    SetTextFont(4)
    SetTextScale(0.0, scale)
    SetTextColour(r, g, b, 235)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(str)
    EndTextCommandDisplayText(x, y)
end

local function frame(x, y, w, h, r, g, b)
    local t = 0.0012
    local tx = t / GetAspectRatio(false)
    DrawRect(x, y - h / 2, w, t, r, g, b, 230)
    DrawRect(x, y + h / 2, w, t, r, g, b, 230)
    DrawRect(x - w / 2, y, tx, h, r, g, b, 230)
    DrawRect(x + w / 2, y, tx, h, r, g, b, 230)
end

local function meter(x, y, h, value, r, g, b)
    local w = 0.0022
    DrawRect(x, y, w, h, 10, 16, 28, 200)
    local filled = h * math.max(0.0, math.min(1.0, value))
    DrawRect(x, y + (h - filled) / 2, w, filled, r, g, b, 235)
end

local function drawPlayer(player, me, myPos)
    local ped = GetPlayerPed(player)
    if ped == 0 or ped == me then return end
    local pos = GetEntityCoords(ped)
    local dist = #(pos - myPos)
    if dist > cfg.maxDistance then return end

    local id = GetPlayerServerId(player)
    local data = info[id]
    local dead = IsPedDeadOrDying(ped, true)
    local hidden = not IsEntityVisible(ped)
    if hidden and not cfg.invisible then return end
    local r, g, b = colour(dead)

    if cfg.lines then
        DrawLine(myPos.x, myPos.y, myPos.z, pos.x, pos.y, pos.z, r, g, b, 160)
    end

    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local okTop, tx, ty = GetScreenCoordFromWorldCoord(head.x, head.y, head.z + 0.28)
    local okBottom, _, by = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z - 0.98)
    if not okTop or not okBottom then return end

    local h = by - ty
    local w = h * 0.5 / GetAspectRatio(false)
    local cy = ty + h / 2

    if cfg.boxes then
        frame(tx, cy, w, h, r, g, b)
    end
    if cfg.health and not dead then
        local max = GetEntityMaxHealth(ped) - 100
        meter(tx - w / 2 - 0.004, cy, h, max > 0 and (GetEntityHealth(ped) - 100) / max or 0.0, 126, 224, 138)
        local armour = GetPedArmour(ped)
        if armour > 0 then
            meter(tx - w / 2 - 0.0075, cy, h, armour / 100, 143, 211, 255)
        end
    end

    local scale = math.max(0.22, 0.34 - dist * 0.0004)
    if cfg.names then
        local label = ('%s [%d]'):format(data and data.name or GetPlayerName(player), id)
        if hidden then label = label .. ' ~r~INV' end
        text(tx, ty - scale * 0.062, label, scale, r, g, b)
    end

    if cfg.distance then
        text(tx, by + 0.002, ('%d m'):format(math.floor(dist)), scale * 0.9, 230, 238, 252)
    end
end

local function clearBlips()
    for id, blip in pairs(blips) do
        RemoveBlip(blip)
        blips[id] = nil
    end
end

local function updateBlips(list)
    local mine = GetPlayerServerId(PlayerId())
    local seen = {}
    for _, p in ipairs(list) do
        if p.id ~= mine then
            seen[p.id] = true
            local blip = blips[p.id]
            if not blip then
                blip = AddBlipForCoord(p.x, p.y, p.z)
                SetBlipSprite(blip, 1)
                SetBlipScale(blip, 0.75)
                SetBlipCategory(blip, 7)
                blips[p.id] = blip
            end
            SetBlipCoords(blip, p.x, p.y, p.z)
            SetBlipColour(blip, 3)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(('%s [%d]'):format(p.name, p.id))
            EndTextCommandSetBlipName(blip)
        end
    end
    for id, blip in pairs(blips) do
        if not seen[id] then
            RemoveBlip(blip)
            blips[id] = nil
        end
    end
end

local function loop()
    if running then return end
    running = true
    CreateThread(function()
        while cfg.on do
            local me = PlayerPedId()
            -- With the free camera the distances and lines start at the camera, not at the body left behind.
            local myPos = cfg.freecam and GetFinalRenderedCamCoord() or GetEntityCoords(me)
            for _, player in ipairs(GetActivePlayers()) do
                drawPlayer(player, me, myPos)
            end
            Wait(0)
        end
        running = false
    end)
end

local inspecting = false
local picked, extra
local TYPES = { 'insp_ped', 'insp_vehicle', 'insp_object' }

local function lookedAt()
    local cam = GetFinalRenderedCamCoord()
    local rot = GetFinalRenderedCamRot(2)
    local rx, rz = math.rad(rot.x), math.rad(rot.z)
    local reach = cfg.freecam and 200.0 or 80.0
    local flat = math.abs(math.cos(rx)) * reach
    local ray = StartExpensiveSynchronousShapeTestLosProbe(
        cam.x, cam.y, cam.z,
        cam.x - math.sin(rz) * flat, cam.y + math.cos(rz) * flat, cam.z + math.sin(rx) * reach,
        31, PlayerPedId(), 4)
    local _, hit, _, _, entity = GetShapeTestResult(ray)
    if hit == 1 and entity ~= 0 and DoesEntityExist(entity) and GetEntityType(entity) ~= 0 then
        return entity
    end
end

local function row(y, label, value, r, g, b)
    SetTextFont(4)
    SetTextScale(0.0, 0.3)
    SetTextColour(168, 184, 208, 235)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandDisplayText(0.018, y)

    SetTextFont(4)
    SetTextScale(0.0, 0.3)
    SetTextColour(r or 230, g or 238, b or 252, 235)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(tostring(value))
    EndTextCommandDisplayText(0.085, y)
    return y + 0.022
end

local function drawPicked(entity)
    local model = GetEntityModel(entity)
    local kind = GetEntityType(entity)
    local pos = GetEntityCoords(entity)
    local _, max = GetModelDimensions(model)
    DrawMarker(0, pos.x, pos.y, pos.z + max.z + 0.45, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.25, 0.25, 0.25, 79, 216, 255, 210, true, false, 2, false, nil, nil, false)

    local networked = NetworkGetEntityIsNetworked(entity)
    local player = kind == 1 and IsPedAPlayer(entity)
    local name = ('0x%08X'):format(model & 0xffffffff)
    if kind == 2 then
        name = ('%s  %s'):format(GetDisplayNameFromVehicleModel(model), name)
    end

    DrawRect(0.105, 0.452, 0.19, 0.2, 9, 15, 28, 215)
    local y = 0.362
    SetTextFont(4)
    SetTextScale(0.0, 0.36)
    SetTextColour(79, 216, 255, 255)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(L('insp_title'))
    EndTextCommandDisplayText(0.018, y)
    y = y + 0.03

    y = row(y, L('insp_type'), L(TYPES[kind] or 'insp_object'))
    y = row(y, L('insp_model'), name)
    y = row(y, L('insp_net'), networked and NetworkGetNetworkIdFromEntity(entity) or L('insp_local'))
    if networked then
        local owner = NetworkGetEntityOwner(entity)
        y = row(y, L('insp_owner'), owner ~= -1 and ('%s [%d]'):format(GetPlayerName(owner), GetPlayerServerId(owner)) or '-')
        y = row(y, L('insp_creator'), extra and (extra.creator or L('insp_world')) or '...', 255, 192, 97)
        if extra and extra.script then
            y = row(y, L('insp_script'), extra.script)
        end
    end
    y = row(y, L('insp_health'), GetEntityHealth(entity))
    if networked and not player then
        row(y, L('insp_delete'), '', 255, 143, 133)
        if IsControlJustPressed(0, 178) or IsDisabledControlJustPressed(0, 178) then
            TriggerServerEvent('vantix:inspect:delete', NetworkGetNetworkIdFromEntity(entity))
        end
    end
end

local function inspect()
    if inspecting then return end
    inspecting = true
    CreateThread(function()
        local nextRay = 0
        while cfg.inspector or cfg.freecam do
            local now = GetGameTimer()
            if now >= nextRay then
                nextRay = now + 120
                local entity = lookedAt()
                if entity ~= picked then
                    picked, extra = entity, nil
                    if entity and NetworkGetEntityIsNetworked(entity) then
                        TriggerServerEvent('vantix:inspect', NetworkGetNetworkIdFromEntity(entity))
                    end
                end
            end
            if picked and DoesEntityExist(picked) then
                drawPicked(picked)
            else
                picked = nil
            end
            Wait(0)
        end
        inspecting, picked = false, nil
    end)
end

local cam
local camSpeed = 1.0
local KEEP = { 245, 249, 199, 200 }

local function stopCam(moveTo)
    if not cam then return end
    local ped = PlayerPedId()
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(cam, false)
    cam = nil
    ClearFocus()
    if moveTo then
        local found, ground = GetGroundZFor_3dCoord(moveTo.x, moveTo.y, moveTo.z, false)
        SetEntityCoordsNoOffset(ped, moveTo.x, moveTo.y, found and ground + 1.0 or moveTo.z, false, false, false)
    end
    FreezeEntityPosition(ped, false)
    SetEntityVisible(ped, true, false)
    SetEntityCollision(ped, true, true)
    -- A couple of seconds of grace so arriving in the air or in a fight is not a death.
    SetTimeout(moveTo and 3000 or 0, function()
        SetEntityInvincible(PlayerPedId(), false)
    end)
end

local function hint()
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L('cam_hint', '~INPUT_FRONTEND_ACCEPT~', '~INPUT_FRONTEND_RRIGHT~'))
    EndTextCommandDisplayHelp(0, false, false, -1)
end

local function startCam()
    if cam then return false end
    local pos, rot = GetGameplayCamCoord(), GetGameplayCamRot(2)
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, rot.x, 0.0, rot.z, GetGameplayCamFov(), false, 2)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, false)

    -- The body stays where it was, hidden and safe, while the camera travels.
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCollision(ped, false, false)
    SetEntityInvincible(ped, true)
    local arrive

    CreateThread(function()
        while cam and cfg.freecam do
            DisableAllControlActions(0)
            for _, control in ipairs(KEEP) do
                EnableControlAction(0, control, true)
            end

            rot = vector3(
                math.max(-89.0, math.min(89.0, rot.x - GetDisabledControlNormal(0, 2) * 8.0)),
                0.0,
                rot.z - GetDisabledControlNormal(0, 1) * 8.0
            )
            if IsDisabledControlJustPressed(0, 15) then camSpeed = math.min(8.0, camSpeed * 1.25) end
            if IsDisabledControlJustPressed(0, 14) then camSpeed = math.max(0.1, camSpeed / 1.25) end

            local rx, rz = math.rad(rot.x), math.rad(rot.z)
            local forward = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
            local right = vector3(math.cos(rz), math.sin(rz), 0.0)
            local step = camSpeed * (IsDisabledControlPressed(0, 21) and 60.0 or 18.0) * GetFrameTime()
            local up = (IsDisabledControlPressed(0, 38) and 1.0 or 0.0) - (IsDisabledControlPressed(0, 44) and 1.0 or 0.0)
            pos = pos - forward * GetDisabledControlNormal(0, 31) * step + right * GetDisabledControlNormal(0, 30) * step + vector3(0.0, 0.0, up * step)

            SetCamCoord(cam, pos.x, pos.y, pos.z)
            SetCamRot(cam, rot.x, rot.y, rot.z, 2)
            SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
            DrawRect(0.5, 0.5, 0.0016, 0.0028, 79, 216, 255, 220)
            hint()

            if IsDisabledControlJustPressed(0, 201) then
                arrive = pos
                cfg.freecam = false
                TriggerServerEvent('vantix:freecam:stop', true)
            elseif IsDisabledControlJustPressed(0, 177) then
                cfg.freecam = false
                TriggerServerEvent('vantix:freecam:stop')
            end
            Wait(0)
        end
        stopCam(arrive)
    end)
    return true
end

return {
    set = function(new)
        cfg = new
        if cfg.on then
            loop()
        end
        if cfg.inspector or cfg.freecam then
            inspect()
        end
        local started = cfg.freecam and startCam()
        if not cfg.on or not cfg.blips then
            clearBlips()
        end
        return started
    end,
    info = function(netId, data)
        if picked and NetworkGetEntityIsNetworked(picked) and NetworkGetNetworkIdFromEntity(picked) == netId then
            extra = data
        end
    end,
    data = function(list)
        info = {}
        for _, p in ipairs(list) do
            info[p.id] = p
        end
        if cfg.on and cfg.blips then
            updateBlips(list)
        end
    end,
}
