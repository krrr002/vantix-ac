local MARKER_KEY = 'vx_marker'
local ready = false

Vantix.duty = false

RegisterNetEvent('vantix:init', function(init)
    if ready then return end
    ready = true
    Vantix.lang = init.lang or Vantix.lang
    Vantix.staff = init.staff

    if init.marker then
        SetResourceKvp(MARKER_KEY, init.marker)
    end
    if not init.code then return end

    local chunk = load(init.code, '@vantix', 't')
    init.code = nil
    if chunk then
        chunk()(init)
    end
end)

RegisterNetEvent('vantix:duty', function(on)
    Vantix.duty = on
end)

RegisterNetEvent('vantix:notify', function(data)
    local text = ('~b~%s~s~ %s'):format(Vantix.Brand.name, tostring(data.text or ''))
    BeginTextCommandThefeedPost('STRING')
    -- A single text component holds 99 characters at most.
    for i = 1, #text, 99 do
        AddTextComponentSubstringPlayerName(text:sub(i, i + 98))
    end
    EndTextCommandThefeedPostTicker(data.kind ~= 'info', true)
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do
        Wait(250)
    end
    while not ready do
        TriggerServerEvent('vantix:ready', GetResourceKvpString(MARKER_KEY))
        Wait(5000)
    end
end)
