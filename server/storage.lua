local Store = { backend = 'json' }
Vantix.Store = Store

local res = GetCurrentResourceName()
local collections = {}
local preloaded = {}

local Collection = {}
Collection.__index = Collection

local function query(sql, params)
    local p = promise.new()
    exports.oxmysql:query(sql, params or {}, function(rows)
        p:resolve(rows or {})
    end)
    return Citizen.Await(p)
end

function Collection:get(id)
    return self.rows[tostring(id)]
end

function Collection:set(id, row)
    id = tostring(id)
    if self.rows[id] == nil then
        self.size = self.size + 1
    end
    self.rows[id] = row
    if Store.backend == 'mysql' then
        exports.oxmysql:query(
            'INSERT INTO vantix_data (collection, id, data) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)',
            { self.name, id, json.encode(row) })
    else
        self.dirty = true
    end
end

function Collection:delete(id)
    id = tostring(id)
    if self.rows[id] == nil then return end
    self.rows[id] = nil
    self.size = self.size - 1
    if Store.backend == 'mysql' then
        exports.oxmysql:query('DELETE FROM vantix_data WHERE collection = ? AND id = ?', { self.name, id })
    else
        self.dirty = true
    end
end

function Collection:all()
    return self.rows
end

function Collection:count()
    return self.size
end

function Collection:find(fn)
    local out = {}
    for id, row in pairs(self.rows) do
        if fn(row, id) then
            out[#out + 1] = row
        end
    end
    return out
end

-- Append-only log with a size cap. Ids are sequential so the oldest row is easy to drop.
function Collection:push(row)
    self.seq = self.seq + 1
    row.id = self.seq
    self:set(self.seq, row)
    if self.cap and self.size > self.cap then
        self:delete(self.seq - self.cap)
    end
    return row
end

function Collection:latest(limit)
    local out = {}
    for i = self.seq, math.max(1, self.seq - limit + 1), -1 do
        local row = self.rows[tostring(i)]
        if row then
            out[#out + 1] = row
        end
    end
    return out
end

local function readFile(name)
    local raw = LoadResourceFile(res, ('data/%s.json'):format(name))
    if not raw or raw == '' then return {} end
    local ok, rows = pcall(json.decode, raw)
    if not ok or type(rows) ~= 'table' then
        Vantix.log('error', 'data/%s.json is corrupt, starting it empty. The broken file was kept as %s.bad.json', name, name)
        SaveResourceFile(res, ('data/%s.bad.json'):format(name), raw, -1)
        return {}
    end
    return rows
end

function Store.open(name, opts)
    if collections[name] then return collections[name] end
    local loaded = Store.backend == 'mysql' and (preloaded[name] or {}) or readFile(name)
    local rows = {}
    for id, row in pairs(loaded) do
        rows[tostring(id)] = row
    end
    local col = setmetatable({ name = name, rows = rows, size = 0, seq = 0, cap = opts and opts.cap }, Collection)
    for id in pairs(rows) do
        col.size = col.size + 1
        local n = tonumber(id)
        if n and n > col.seq then
            col.seq = n
        end
    end
    collections[name] = col
    return col
end

function Store.flush()
    if Store.backend == 'mysql' then return end
    for name, col in pairs(collections) do
        if col.dirty then
            col.dirty = false
            SaveResourceFile(res, ('data/%s.json'):format(name), json.encode(col.rows), -1)
        end
    end
end

function Store.init()
    local wanted = Config.storage
    if wanted ~= 'json' and GetResourceState('oxmysql') == 'started' then
        query([[CREATE TABLE IF NOT EXISTS vantix_data (
            collection VARCHAR(32) NOT NULL,
            id VARCHAR(64) NOT NULL,
            data LONGTEXT NOT NULL,
            PRIMARY KEY (collection, id)
        )]])
        for _, row in ipairs(query('SELECT collection, id, data FROM vantix_data')) do
            preloaded[row.collection] = preloaded[row.collection] or {}
            preloaded[row.collection][row.id] = json.decode(row.data)
        end
        Store.backend = 'mysql'
    elseif wanted == 'mysql' then
        Vantix.log('warn', 'Config.storage is "mysql" but oxmysql is not running. Falling back to JSON files.')
    end

    CreateThread(function()
        while true do
            Wait(5000)
            Store.flush()
        end
    end)
end

AddEventHandler('onResourceStop', function(name)
    if name == res then
        Store.flush()
    end
end)
