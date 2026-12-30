local target, name, back
local last
local DEPTH = 40.0
local KEY = ('~INPUT_%08X~'):format(GetHashKey('vantixspecstop') & 0xffffffff)

local function park(pos)
    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, pos.x, pos.y, pos.z - DEPTH, false, false, false)
end

local function hide(on)
    local ped = PlayerPedId()
    SetEntityVisible(ped, not on, false)
    SetEntityCollision(ped, not on, not on)
    FreezeEntityPosition(ped, on)
    SetEntityInvincible(ped, on)
end

local function targetPed()
    local player = GetPlayerFromServerId(target)
    if player == -1 then return nil end
    local ped = GetPlayerPed(player)
    return ped ~= 0 and ped or nil
end

local function stop()
    if not target then return end
    target = nil
    NetworkSetInSpectatorMode(false, PlayerPedId())
    if back then
        local ped = PlayerPedId()
        RequestCollisionAtCoord(back.x, back.y, back.z)
        SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, false)
        back = nil
    end
    hide(false)
end

local function start(id, pos, label)
    if target then
        NetworkSetInSpectatorMode(false, PlayerPedId())
    else
        back = GetEntityCoords(PlayerPedId())
    end
    target, name, last = id, label, pos
    hide(true)
    park(pos)

    CreateThread(function()
        local attached, moved = nil, 0
        while target == id do
            local ped = targetPed()
            if ped and ped ~= attached then
                NetworkSetInSpectatorMode(true, ped)
                attached = ped
            end
            local now = GetGameTimer()
            if now - moved > 1000 then
                moved = now
                park(ped and GetEntityCoords(ped) or last)
            end
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(L('spec_hint', name, id, KEY))
            EndTextCommandDisplayHelp(0, false, false, -1)
            Wait(0)
        end
    end)
end

return {
    start = start,
    stop = stop,
    active = function() return target ~= nil end,
    pos = function(pos) last = pos end,
}
