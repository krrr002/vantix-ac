local Players = Vantix.Players
local Perms = Vantix.Perms
local Admin = Vantix.Admin
local Audit = Vantix.Audit

local TEXT = 'STAFF'
local tagged = {}

local function sync(to)
    local list = {}
    for src in pairs(tagged) do
        list[#list + 1] = src
    end
    TriggerClientEvent('vantix:tags', to or -1, list, TEXT)
end

local function set(src, on)
    if (tagged[src] == true) == on then return end
    tagged[src] = on or nil
    sync()
end

local function toggle(src)
    local s = Players.get(src)
    if not s or not Perms.has(src, 'panel.open') then return nil, 'forbidden' end
    if not s.duty then return nil, 'duty' end
    set(src, not tagged[src])
    Audit.log(src, tagged[src] and 'tag.on' or 'tag.off')
    return tagged[src] == true
end

Admin.on('tag.get', 'panel.open', function(src)
    local command = Config.tagCommand
    return { on = tagged[src] == true, command = type(command) == 'string' and command ~= '' and command or nil }
end)

Admin.on('tag.toggle', 'panel.open', function(src)
    local on, err = toggle(src)
    if on == nil then return { error = err } end
    return { ok = true, on = on }
end)

-- The game of whoever wears the tag says when it has to go: only it knows about noclip and invisibility.
RegisterNetEvent('vantix:tag:hidden', function()
    local src = source
    if not tagged[src] then return end
    set(src, false)
    Vantix.notify(src, L('tag_hidden'), 'info')
end)

AddEventHandler('vantix:ready', function()
    local src = source
    if next(tagged) then sync(src) end
end)

AddEventHandler('vantix:dutyOff', function(src)
    set(src, false)
end)

AddEventHandler('vantix:playerGone', function(src)
    set(src, false)
end)

Vantix.onStart(function()
    local command = Config.tagCommand
    if type(command) ~= 'string' or command == '' then return end
    RegisterCommand(command, function(src)
        if src == 0 then return end
        local on, err = toggle(src)
        if on == nil then
            if err == 'duty' then Vantix.notify(src, L('need_duty'), 'warn') end
            return
        end
        Vantix.notify(src, L(on and 'tag_on' or 'tag_off'), 'info')
    end, false)
end)
