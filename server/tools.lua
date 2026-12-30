local Players = Vantix.Players
local Perms = Vantix.Perms
local Detect = Vantix.Detect
local Audit = Vantix.Audit
local Admin = Vantix.Admin

local res = GetCurrentResourceName()
local code
local sent = {}
local EXEMPT = { 'camera', 'visibility', 'movement', 'health' }

local function exempt(src, ms)
    for _, what in ipairs(EXEMPT) do
        Detect.exempt(src, what, ms)
    end
end

local function stop(src, tell)
    local s = Players.get(src)
    if not s or not s.spectating then return end
    s.spectating = nil
    exempt(src, 15000)
    if tell then
        TriggerClientEvent('vantix:spectate', src, false)
    end
    Audit.log(src, 'spectate.stop')
end

Admin.on('spectate.start', 'players.spectate', function(src, args)
    local s, target = Players.get(src), Players.get(args.src)
    if not s or not target then return { error = 'gone' } end
    if not code then return { error = 'unavailable' } end
    if target.src == src then return { error = 'invalid' } end

    local ped = GetPlayerPed(target.src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return { error = 'gone' } end
    local pos = GetEntityCoords(ped)

    s.spectating = target.src
    exempt(src, 3600000)
    TriggerClientEvent('vantix:spectate', src, target.src, { x = pos.x, y = pos.y, z = pos.z }, target.name, not sent[src] and code or nil)
    sent[src] = true
    Audit.log(src, 'spectate.start', ('%s [%s]'):format(target.name, target.src))
    return { ok = true }
end)

RegisterNetEvent('vantix:spectate:stop', function()
    stop(source, false)
end)

AddEventHandler('vantix:dutyOff', function(src)
    stop(src, true)
end)

Vantix.onStart(function()
    code = LoadResourceFile(res, 'client/spectate.lua')

    CreateThread(function()
        while true do
            Wait(2000)
            for src, s in pairs(Players.all()) do
                if s.frozen then
                    local ped = GetPlayerPed(src)
                    if ped and ped ~= 0 and DoesEntityExist(ped) then
                        FreezeEntityPosition(ped, true)
                    end
                end
                -- Follow the target so it stays in range of the spectator.
                if s.spectating then
                    local ped = GetPlayerPed(s.spectating)
                    if not Players.get(s.spectating) or not Perms.has(src, 'players.spectate') then
                        stop(src, true)
                    elseif ped and ped ~= 0 and DoesEntityExist(ped) then
                        local pos = GetEntityCoords(ped)
                        TriggerClientEvent('vantix:spectate:pos', src, { x = pos.x, y = pos.y, z = pos.z })
                    end
                end
            end
        end
    end)
end)

AddEventHandler('vantix:playerGone', function(src)
    sent[src] = nil
    for id, s in pairs(Players.all()) do
        if s.spectating == src then
            stop(id, true)
        end
    end
end)
