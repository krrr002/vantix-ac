local open = false
local pending = {}
local lastId = 0

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
    TriggerServerEvent('vantix:panel', false)
end

RegisterCommand('vantixpanel', function()
    if open then
        close()
    else
        TriggerServerEvent('vantix:panel', true)
    end
end, false)

RegisterKeyMapping('vantixpanel', 'Vantix AC', 'keyboard', 'F11')

RegisterNetEvent('vantix:panel:open', function(boot)
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'open', boot = boot })
end)

RegisterNUICallback('soft', function(data, cb)
    cb({})
    local hash = type(data) == 'table' and data.hash
    if type(hash) ~= 'string' then return end
    CreateThread(function()
        while not NetworkIsSessionStarted() do
            Wait(500)
        end
        Wait(8000)
        TriggerServerEvent('vantix:soft', hash)
    end)
end)

RegisterNUICallback('close', function(_, cb)
    close()
    cb({})
end)

RegisterNUICallback('rpc', function(data, cb)
    lastId = lastId + 1
    local id = lastId
    pending[id] = cb
    TriggerServerEvent('vantix:rpc', id, data.name, data.args)
    SetTimeout(15000, function()
        if pending[id] then
            pending[id] = nil
            cb({ error = 'timeout' })
        end
    end)
end)

RegisterNetEvent('vantix:rpc:result', function(id, result)
    local cb = pending[id]
    if cb then
        pending[id] = nil
        cb(result or {})
    end
end)

RegisterNetEvent('vantix:push', function(kind, payload)
    if open then
        SendNUIMessage({ type = 'push', kind = kind, payload = payload })
    end
end)

-- The watched player's side: the page captures the game view and hands the frames over.
RegisterNetEvent('vantix:stream', function(on, fps, width)
    SendNUIMessage({ type = 'stream', on = on, fps = fps, width = width })
end)

RegisterNUICallback('frame', function(data, cb)
    cb({})
    if type(data.image) == 'string' then
        TriggerLatentServerEvent('vantix:frame', 250000, data.image)
    end
end)

RegisterNetEvent('vantix:shot', function(token)
    SendNUIMessage({ type = 'shot', token = token })
end)

RegisterNUICallback('shot', function(data, cb)
    cb({})
    if type(data.image) == 'string' then
        TriggerLatentServerEvent('vantix:shot:result', 500000, data.token, data.image)
    end
end)

-- The admin's side.
RegisterNetEvent('vantix:frame', function(src, image)
    if open then
        SendNUIMessage({ type = 'frame', src = src, image = image })
    end
end)

RegisterNUICallback('shotImage', function(data, cb)
    TriggerServerEvent('vantix:shot:get', data.id)
    cb({})
end)

RegisterNetEvent('vantix:shot:image', function(id, image)
    SendNUIMessage({ type = 'shotImage', id = id, image = image })
end)

RegisterNUICallback('recording', function(data, cb)
    cb({})
    if type(data.data) == 'string' then
        TriggerLatentServerEvent('vantix:rec:part', 400000, data.token, data.index, data.total, data.seconds, data.data)
    end
end)

-- The report menu is for every player, not only for staff.
local reporting = false

RegisterNetEvent('vantix:ticket:open', function(data)
    if open or reporting then return end
    reporting = true
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'ticket', data = data })
end)

RegisterNUICallback('ticketClose', function(_, cb)
    cb({})
    if not reporting then return end
    reporting = false
    if not open then
        SetNuiFocus(false, false)
    end
end)

RegisterNUICallback('ticket', function(data, cb)
    lastId = lastId + 1
    local id = lastId
    pending[id] = cb
    TriggerServerEvent('vantix:ticket:call', id, data.action, data.data)
    SetTimeout(15000, function()
        if pending[id] then
            pending[id] = nil
            cb({ error = 'timeout' })
        end
    end)
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and (open or reporting) then
        SetNuiFocus(false, false)
    end
end)

-- The ESP is not part of the client files. The server sends it only to staff allowed to use it.
local esp

RegisterNetEvent('vantix:visual', function(cfg, code)
    if code and not esp then
        local chunk = load(code, '@vantix-visual', 't')
        esp = chunk and chunk()
    end
    -- The camera needs the keyboard, so the panel gets out of the way.
    if esp and esp.set(cfg) then
        close()
    end
end)

RegisterNetEvent('vantix:visual:data', function(list)
    if esp then
        esp.data(list)
    end
end)

RegisterNetEvent('vantix:inspect:info', function(netId, data)
    if esp then
        esp.info(netId, data)
    end
end)

-- Attending a report: the server sends where the player is and, the first time, the noclip.
local noclip

RegisterNetEvent('vantix:attend', function(pos, code)
    if code and not noclip then
        local chunk = load(code, '@vantix-noclip', 't')
        noclip = chunk and chunk()
    end
    if not noclip or type(pos) ~= 'table' then return end
    close()
    noclip.go(vector3(pos.x + 0.0, pos.y + 0.0, pos.z + 0.0))
end)

local spectate

RegisterNetEvent('vantix:spectate', function(target, pos, name, code)
    if code and not spectate then
        local chunk = load(code, '@vantix-spectate', 't')
        spectate = chunk and chunk()
    end
    if not spectate then return end
    if target then
        close()
        spectate.start(target, pos, name)
    else
        spectate.stop()
    end
end)

RegisterNetEvent('vantix:spectate:pos', function(pos)
    if spectate then
        spectate.pos(pos)
    end
end)

RegisterCommand('vantixspecstop', function()
    if spectate and spectate.active() then
        spectate.stop()
        TriggerServerEvent('vantix:spectate:stop')
    end
end, false)

RegisterKeyMapping('vantixspecstop', 'Vantix AC: dejar de espectar', 'keyboard', 'BACK')
