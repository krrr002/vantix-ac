local Players = Vantix.Players
local Perms = Vantix.Perms
local Audit = Vantix.Audit
local Admin = Vantix.Admin
local U = Vantix.Utils

local FLAGS = { 'boxes', 'lines', 'names', 'distance', 'health', 'invisible', 'blips', 'inspector', 'freecam' }
local res = GetCurrentResourceName()
local code
local state = {}
local sent = {}
local asks = U.counter()

local function defaults()
    return {
        on = false, boxes = true, lines = false, names = true, distance = true, health = true,
        invisible = true, blips = false, inspector = false, freecam = false, maxDistance = 300,
    }
end

local function push(src)
    TriggerClientEvent('vantix:visual', src, state[src], not sent[src] and code or nil)
    sent[src] = true
end

Admin.on('visual.get', 'visual.esp', function(src)
    return { config = state[src] or defaults() }
end)

Admin.on('visual.set', 'visual.esp', function(src, args)
    local s = Players.get(src)
    local wanted = type(args.config) == 'table' and args.config or {}
    if not s then return { error = 'gone' } end
    if not code then return { error = 'unavailable' } end
    if (wanted.on or wanted.inspector or wanted.freecam) and not s.duty then return { error = 'duty' } end

    local cfg = state[src] or defaults()
    local was, inspecting, flying = cfg.on, cfg.inspector, cfg.freecam
    for _, flag in ipairs(FLAGS) do
        if type(wanted[flag]) == 'boolean' then cfg[flag] = wanted[flag] end
    end
    cfg.on = wanted.on == true
    cfg.maxDistance = math.max(50, math.min(500, math.floor(tonumber(wanted.maxDistance) or cfg.maxDistance)))
    if not Perms.has(src, 'visual.blips') then cfg.blips = false end
    if not Perms.has(src, 'visual.inspector') then cfg.inspector = false end
    if not Perms.has(src, 'visual.freecam') then cfg.freecam = false end

    state[src] = cfg
    push(src)
    if cfg.on ~= was then
        Audit.log(src, cfg.on and 'esp.on' or 'esp.off')
    end
    if cfg.inspector ~= inspecting then
        Audit.log(src, cfg.inspector and 'inspector.on' or 'inspector.off')
    end
    if cfg.freecam ~= flying then
        Audit.log(src, cfg.freecam and 'freecam.on' or 'freecam.off')
    end
    return { ok = true, config = cfg }
end)

local function inspected(src, netId)
    local cfg, s = state[src], Players.get(src)
    if not cfg or not s or not s.duty then return nil end
    local allowed = (cfg.inspector and Perms.has(src, 'visual.inspector')) or (cfg.freecam and Perms.has(src, 'visual.freecam'))
    if not allowed then return nil end
    if type(netId) ~= 'number' or asks:hit(src, 'inspect', 5) > 40 then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return nil end
    return entity
end

local function creatorOf(entity)
    local first = NetworkGetFirstEntityOwner(entity)
    local creator = first and Players.get(first)
    return creator and ('%s [%d]'):format(creator.name, first) or nil
end

RegisterNetEvent('vantix:inspect', function(netId)
    local src = source
    local entity = inspected(src, netId)
    if not entity then return end
    TriggerClientEvent('vantix:inspect:info', src, netId, { creator = creatorOf(entity), script = GetEntityScript(entity) })
end)

RegisterNetEvent('vantix:freecam:stop', function(moved)
    local src = source
    local cfg = state[src]
    if cfg and cfg.freecam then
        cfg.freecam = false
        if moved then
            Vantix.Detect.exempt(src, 'movement', 10000)
        end
        Audit.log(src, moved and 'freecam.teleport' or 'freecam.off')
    end
end)

RegisterNetEvent('vantix:inspect:delete', function(netId)
    local src = source
    local entity = inspected(src, netId)
    if not entity or IsPedAPlayer(entity) then return end
    local data = { model = ('0x%08X'):format(GetEntityModel(entity) & 0xffffffff), net = netId }
    local creator = creatorOf(entity)
    DeleteEntity(entity)
    Audit.log(src, 'entity.delete', creator, data)
end)

Vantix.onStart(function()
    code = LoadResourceFile(res, 'client/esp.lua')

    CreateThread(function()
        while true do
            Wait(2000)
            local list
            for src, cfg in pairs(state) do
                local s = Players.get(src)
                if (cfg.on or cfg.inspector or cfg.freecam) and (not s or not s.duty or not Perms.has(src, 'visual.esp')) then
                    cfg.on, cfg.inspector, cfg.freecam = false, false, false
                    if s then push(src) end
                elseif cfg.on then
                    if not list then
                        list = {}
                        for id, other in pairs(Players.all()) do
                            local ped = GetPlayerPed(id)
                            local pos = ped ~= 0 and GetEntityCoords(ped) or vector3(0.0, 0.0, 0.0)
                            list[#list + 1] = {
                                id = id, name = other.name, risk = math.floor(other.risk), observed = other.observed or false,
                                x = pos.x, y = pos.y, z = pos.z,
                            }
                        end
                    end
                    TriggerClientEvent('vantix:visual:data', src, list)
                end
            end
        end
    end)
end)

AddEventHandler('vantix:dutyOff', function(src)
    local cfg = state[src]
    if cfg and (cfg.on or cfg.inspector or cfg.freecam) then
        cfg.on, cfg.inspector, cfg.freecam = false, false, false
        push(src)
    end
end)

AddEventHandler('vantix:playerGone', function(src)
    state[src] = nil
    sent[src] = nil
    asks:forget(src)
end)
