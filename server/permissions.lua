local Perms = {}
Vantix.Perms = Perms

local Settings = Vantix.Settings
local admins
local owners = {}
local OWNER_RANK = 1000

local function identifiersOf(src)
    return GetPlayerIdentifiers(src) or {}
end

function Perms.isOwner(src)
    if src == 0 then return true end
    if IsPlayerAceAllowed(src, Config.ownerAce) then return true end
    for _, id in ipairs(identifiersOf(src)) do
        if owners[id] then return true end
    end
    return false
end

local function entryOf(src)
    for _, id in ipairs(identifiersOf(src)) do
        local entry = admins:get(id)
        if entry then return entry, id end
    end
end

function Perms.roleOf(src)
    if Perms.isOwner(src) then
        return 'owner', { name = 'Dev', rank = OWNER_RANK }
    end
    local entry = entryOf(src)
    local roleId = entry and entry.role or Vantix.Staff.panelRole(src)
    local role = roleId and Settings.get('roles')[roleId]
    if not role then return nil end
    return roleId, role
end

-- Staff are never punished automatically: a panel role or the Discord staff role is enough.
function Perms.isProtected(src)
    if Perms.roleOf(src) ~= nil or Vantix.Staff.has(src) then return true end
    local s = Vantix.Players.get(src)
    return s ~= nil and s.external == true
end

-- Rank of whoever owns these identifiers, connected or not.
function Perms.rankOfIds(ids)
    local top = 0
    for _, id in ipairs(ids) do
        if owners[id] then return OWNER_RANK end
        local entry = admins:get(id)
        local role = entry and Settings.get('roles')[entry.role]
        if role and role.rank > top then top = role.rank end
    end
    return top
end

function Perms.rank(src)
    local _, role = Perms.roleOf(src)
    return role and role.rank or 0
end

function Perms.has(src, perm)
    local id, role = Perms.roleOf(src)
    if not id then return false end
    if id == 'owner' then return true end
    return role.perms[perm] == true
end

function Perms.isStaff(src)
    return Perms.roleOf(src) ~= nil
end

-- Nobody touches someone of the same or higher rank.
function Perms.canActOn(src, target)
    if src == 0 then return true end
    if src == target then return false end
    return Perms.rank(src) > Perms.rank(target)
end

function Perms.online(perm)
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if Perms.has(src, perm) then
            out[#out + 1] = src
        end
    end
    return out
end

function Perms.admins()
    return admins:all()
end

function Perms.setAdmin(identifier, roleId, actor)
    local role = Settings.get('roles')[roleId]
    if not role then return false, 'role' end
    if owners[identifier] then return false, 'owner' end
    if actor ~= 0 and role.rank >= Perms.rank(actor) then return false, 'rank' end
    local current = admins:get(identifier)
    if current and actor ~= 0 then
        local currentRole = Settings.get('roles')[current.role]
        if currentRole and currentRole.rank >= Perms.rank(actor) then return false, 'rank' end
    end
    admins:set(identifier, { role = roleId, by = actor == 0 and 'console' or GetPlayerName(actor), at = os.time() })
    return true
end

function Perms.removeAdmin(identifier, actor)
    local current = admins:get(identifier)
    if not current then return false, 'missing' end
    local role = Settings.get('roles')[current.role]
    if actor ~= 0 and role and role.rank >= Perms.rank(actor) then return false, 'rank' end
    admins:delete(identifier)
    return true
end

Vantix.onStart(function()
    admins = Vantix.Store.open('admins')
    for _, id in ipairs(Config.owners) do
        owners[id] = true
    end
end)
