local Staff = {}
Vantix.Staff = Staff

local Settings = Vantix.Settings
local Players = Vantix.Players
local API = 'https://discord.com/api/v10'
local queue = {}

local function token()
    return GetConvar('vantix_discord_bot', '')
end

local function cfg()
    return Settings.get('general').staff
end

function Staff.hasToken()
    return token() ~= ''
end

function Staff.ready()
    local c = cfg()
    return token() ~= '' and c.guild ~= '' and c.role ~= ''
end

function Staff.has(src)
    local s = Players.get(src)
    return s ~= nil and s.discordStaff == true
end

function Staff.panelRole(src)
    if not Staff.has(src) then return nil end
    local role = cfg().panelRole
    return role ~= '' and role or nil
end

local function request(path, cb)
    PerformHttpRequest(API .. path, function(status, body)
        local ok, data = pcall(json.decode, body or '')
        cb(tonumber(status) or 0, ok and data or nil)
    end, 'GET', '', { Authorization = 'Bot ' .. token() })
end

local function check(s)
    local id = s.ids.discord and s.ids.discord:match('^discord:(%d+)$')
    if not id or not Staff.ready() then
        s.discordStaff = false
        return
    end
    local c = cfg()
    request(('/guilds/%s/members/%s'):format(c.guild, id), function(status, member)
        if status == 200 and type(member) == 'table' and type(member.roles) == 'table' then
            s.discordStaff = false
            for _, role in ipairs(member.roles) do
                if role == c.role then s.discordStaff = true end
            end
        elseif status == 404 then
            s.discordStaff = false
        end
        -- Anything else (rate limit, Discord down) keeps the last known answer.
    end)
end

function Staff.check(s)
    if s.staffQueued then return end
    s.staffQueued = true
    queue[#queue + 1] = s
end

function Staff.refresh()
    for _, s in pairs(Players.all()) do
        Staff.check(s)
    end
end

-- Roles of a guild, for the picker in the panel. cb(roles) or cb(nil, why).
function Staff.roles(guild, cb)
    if token() == '' then return cb(nil, 'token') end
    if type(guild) ~= 'string' or not guild:match('^%d+$') then return cb(nil, 'guild') end
    request('/guilds/' .. guild .. '/roles', function(status, roles)
        if status ~= 200 or type(roles) ~= 'table' then
            return cb(nil, status == 401 and 'token' or (status == 403 or status == 404) and 'guild' or 'discord')
        end
        local out = {}
        for _, role in ipairs(roles) do
            if role.name ~= '@everyone' and not role.managed then
                out[#out + 1] = { id = role.id, name = role.name, position = role.position or 0 }
            end
        end
        table.sort(out, function(a, b) return a.position > b.position end)
        cb(out)
    end)
end

AddEventHandler('vantix:playerJoined', function(src)
    local s = Players.get(src)
    if s then Staff.check(s) end
end)

AddEventHandler('vantix:settingsChanged', function(section)
    if section == 'general' and Vantix.started then
        Staff.refresh()
    end
end)

Vantix.onStart(function()
    Staff.refresh()

    CreateThread(function()
        local last = GetGameTimer()
        while true do
            Wait(300)
            local s = table.remove(queue, 1)
            if s then
                s.staffQueued = nil
                if Players.get(s.src) == s then check(s) end
            end
            if GetGameTimer() - last > 600000 then
                last = GetGameTimer()
                Staff.refresh()
            end
        end
    end)
end)
