local U = {}
Vantix.Utils = U
Vantix.Locales = {}
Vantix.lang = 'es'

function L(key, ...)
    local lang = Vantix.Locales[Vantix.lang] or Vantix.Locales.en
    local str = lang[key] or Vantix.Locales.en[key] or key
    if select('#', ...) > 0 then
        return str:format(...)
    end
    return str
end

function U.hash(str)
    local a, b = 0x811c9dc5, 0x9747b28c
    for i = 1, #str do
        local c = str:byte(i)
        a = ((a ~ c) * 16777619) & 0xffffffff
        b = ((b ~ c) * 0x5bd1e995 + i) & 0xffffffff
    end
    return ('%08x%08x'):format(a, b)
end

function U.isArray(t)
    return #t > 0 or next(t) == nil
end

function U.clone(v)
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do
        out[k] = U.clone(x)
    end
    return out
end

function U.merge(saved, defaults)
    if type(saved) ~= 'table' then return U.clone(defaults) end
    for k, v in pairs(defaults) do
        if saved[k] == nil then
            saved[k] = U.clone(v)
        elseif type(v) == 'table' and type(saved[k]) == 'table' and not U.isArray(v) then
            U.merge(saved[k], v)
        end
    end
    return saved
end

function U.assign(target, patch)
    for k, v in pairs(patch) do
        if type(v) == 'table' and type(target[k]) == 'table' and not U.isArray(v) then
            U.assign(target[k], v)
        else
            target[k] = v
        end
    end
    return target
end

function U.set(list)
    local out = {}
    for _, v in ipairs(list or {}) do
        out[v] = true
    end
    return out
end

local alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'

function U.randomId(len)
    local out = {}
    for i = 1, len do
        local n = math.random(#alphabet)
        out[i] = alphabet:sub(n, n)
    end
    return table.concat(out)
end

function U.urlencode(str)
    return (tostring(str):gsub('[^%w%-_%.~]', function(c)
        return ('%%%02X'):format(c:byte())
    end))
end

local units = { m = 60, h = 3600, d = 86400, w = 604800 }

-- '30m', '12h', '7d', '2w'. Anything else (perm, 0, nil) means permanent.
function U.parseDuration(str)
    local n, unit = tostring(str or ''):lower():match('^(%d+)([mhdw])$')
    if not n then return nil end
    return tonumber(n) * units[unit]
end

function U.formatDuration(seconds)
    if not seconds then return L('permanent') end
    if seconds >= 86400 then return ('%dd'):format(seconds // 86400) end
    if seconds >= 3600 then return ('%dh'):format(seconds // 3600) end
    return ('%dm'):format(math.max(1, seconds // 60))
end

local Counter = {}
Counter.__index = Counter

function U.counter()
    return setmetatable({ hits = {} }, Counter)
end

function Counter:hit(owner, name, seconds)
    local now = GetGameTimer()
    local mine = self.hits[owner]
    if not mine then
        mine = {}
        self.hits[owner] = mine
    end
    local list = mine[name]
    if not list then
        list = {}
        mine[name] = list
    end
    local cut, n = now - seconds * 1000, 0
    for i = 1, #list do
        if list[i] > cut then
            n = n + 1
            list[n] = list[i]
        end
    end
    for i = n + 2, #list do
        list[i] = nil
    end
    list[n + 1] = now
    return n + 1
end

function Counter:forget(owner, name)
    if not name then
        self.hits[owner] = nil
    elseif self.hits[owner] then
        self.hits[owner][name] = nil
    end
end
