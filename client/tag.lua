local tagged, text = {}, 'STAFF'
local running = false
local REACH = 40.0

local function draw(pos, dist)
    local visible, x, y = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z)
    if not visible then return end
    local scale = math.max(0.45, math.min(1.3, 7.0 / dist))
    SetTextScale(0.0, scale)
    SetTextFont(4)
    SetTextColour(255, 45, 45, 255)
    SetTextCentre(true)
    SetTextOutline()
    SetTextDropshadow(2, 0, 0, 0, 255)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

-- Noclip and invisibility take the tag off: a hidden staff member must not give themselves away.
local function hidden(ped)
    if not IsEntityVisible(ped) then return true end
    return not IsPedInAnyVehicle(ped, false) and GetEntityCollisionDisabled(ped)
end

local function loop()
    if running then return end
    running = true
    CreateThread(function()
        local me = GetPlayerServerId(PlayerId())
        local nextCheck = 0
        while next(tagged) do
            local cam = GetFinalRenderedCamCoord()
            for id in pairs(tagged) do
                local player = GetPlayerFromServerId(id)
                local ped = player ~= -1 and GetPlayerPed(player) or 0
                if ped ~= 0 and IsEntityVisible(ped) then
                    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
                    local pos = vector3(head.x, head.y, head.z + 0.55)
                    local dist = #(cam - pos)
                    if dist < REACH then draw(pos, dist) end
                end
            end
            if tagged[me] and GetGameTimer() > nextCheck then
                nextCheck = GetGameTimer() + 500
                if hidden(PlayerPedId()) then
                    tagged[me] = nil
                    TriggerServerEvent('vantix:tag:hidden')
                end
            end
            Wait(0)
        end
        running = false
    end)
end

RegisterNetEvent('vantix:tags', function(list, label)
    tagged = {}
    for _, id in ipairs(list) do
        tagged[id] = true
    end
    text = label or text
    loop()
end)
