-- Sent only to staff, the first time they attend a report.
local active = false
local speed = 1.0
local KEEP = { 1, 2, 245, 249, 199, 200 }

-- True when some noclip already holds the character, this one or the one of another admin menu.
local function held(ped)
    return not IsEntityVisible(ped) or GetEntityCollisionDisabled(ped)
end

local function place(pos)
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        ClearPedTasksImmediately(ped)
    end
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    SetEntityCoordsNoOffset(ped, pos.x, pos.y, pos.z, false, false, false)
end

local function hint()
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L('noclip_hint', '~INPUT_FRONTEND_RRIGHT~'))
    EndTextCommandDisplayHelp(0, false, false, -1)
end

local function stop()
    active = false
    local ped = PlayerPedId()
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    SetEntityVisible(ped, true, false)
    -- A few seconds of grace: leaving it in the air must not be a death.
    SetTimeout(4000, function()
        if not active then SetEntityInvincible(PlayerPedId(), false) end
    end)
end

local function start()
    if active then return end
    active = true
    CreateThread(function()
        while active do
            local ped = PlayerPedId()
            FreezeEntityPosition(ped, true)
            SetEntityCollision(ped, false, false)
            SetEntityVisible(ped, false, false)
            SetEntityInvincible(ped, true)

            DisableAllControlActions(0)
            for _, control in ipairs(KEEP) do
                EnableControlAction(0, control, true)
            end
            if IsDisabledControlJustPressed(0, 15) then speed = math.min(8.0, speed * 1.25) end
            if IsDisabledControlJustPressed(0, 14) then speed = math.max(0.1, speed / 1.25) end

            local rot = GetGameplayCamRot(2)
            local rx, rz = math.rad(rot.x), math.rad(rot.z)
            local forward = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
            local right = vector3(math.cos(rz), math.sin(rz), 0.0)
            local step = speed * (IsDisabledControlPressed(0, 21) and 60.0 or 18.0) * GetFrameTime()
            local up = (IsDisabledControlPressed(0, 38) and 1.0 or 0.0) - (IsDisabledControlPressed(0, 44) and 1.0 or 0.0)

            local pos = GetEntityCoords(ped)
            pos = pos - forward * GetDisabledControlNormal(0, 31) * step + right * GetDisabledControlNormal(0, 30) * step + vector3(0.0, 0.0, up * step)
            SetEntityCoordsNoOffset(ped, pos.x, pos.y, pos.z, false, false, false)
            SetEntityHeading(ped, rot.z)
            hint()

            if IsDisabledControlJustPressed(0, 177) then break end
            Wait(0)
        end
        stop()
    end)
end

return {
    go = function(pos)
        if active or held(PlayerPedId()) then
            return place(pos)
        end
        -- An admin menu with its own noclip can answer this event, turn it on and cancel the event.
        TriggerEvent('vantix:noclip')
        if not WasEventCanceled() then
            start()
            return place(pos)
        end
        CreateThread(function()
            local limit = GetGameTimer() + 2000
            while GetGameTimer() < limit and not held(PlayerPedId()) do
                Wait(50)
            end
            if not held(PlayerPedId()) then start() end
            place(pos)
        end)
    end,
}
