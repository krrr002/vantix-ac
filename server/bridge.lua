local Bridge = {}
Vantix.Bridge = Bridge

local Players = Vantix.Players
local custom = {}
local adapter

local function money(value)
    return ('%d'):format(math.floor(tonumber(value) or 0))
end

local function row(label, value)
    if value == nil or value == '' then return nil end
    return { label = label, value = tostring(value):sub(1, 80) }
end

local function rows(...)
    local out = {}
    for _, item in ipairs({ ... }) do
        out[#out + 1] = item
    end
    return out
end

local function qb(data)
    if not data then return nil end
    local char, job, gang, cash = data.charinfo or {}, data.job or {}, data.gang or {}, data.money or {}
    return rows(
        row(L('info_character'), ('%s %s'):format(char.firstname or '', char.lastname or '')),
        row(L('info_job'), job.label and ('%s · %s'):format(job.label, job.grade and job.grade.name or '-')),
        row(L('info_gang'), gang.label ~= 'No Gang' and gang.label or nil),
        row(L('info_money'), ('%s / %s'):format(money(cash.cash), money(cash.bank)))
    )
end

-- Known frameworks. Anything else can use the setPlayerInfo export.
local adapters = {
    es_extended = function(src)
        local x = exports.es_extended:getSharedObject().GetPlayerFromId(src)
        if not x then return nil end
        local job = x.getJob()
        return rows(
            row(L('info_character'), x.getName()),
            row(L('info_job'), ('%s · %s'):format(job.label, job.grade_label)),
            row(L('info_money'), ('%s / %s'):format(money(x.getMoney()), money(x.getAccount('bank').money)))
        )
    end,
    ['qb-core'] = function(src)
        local player = exports['qb-core']:GetCoreObject().Functions.GetPlayer(src)
        return qb(player and player.PlayerData)
    end,
    qbx_core = function(src)
        local player = exports.qbx_core:GetPlayer(src)
        return qb(player and player.PlayerData)
    end,
    rp_core = function(src)
        local p = exports.rp_core:GetPlayer(src)
        if not p then return nil end
        return rows(
            row(L('info_character'), p.name),
            row(L('info_job'), ('%s · %s'):format(p.job.label, p.job.gradeLabel)),
            row(L('info_gang'), p.gang.name ~= 'ninguna' and ('%s · %s'):format(p.gang.label, p.gang.gradeLabel) or nil),
            row(L('info_money'), ('%s / %s'):format(money(p.money.cash), money(p.money.bank)))
        )
    end,
}

local function pick()
    for name, fn in pairs(adapters) do
        if GetResourceState(name) == 'started' then return fn end
    end
end

function Bridge.refresh(s)
    local info = custom[s.src]
    if not info then
        adapter = adapter or pick()
        if not adapter then return end
        local ok, data = pcall(adapter, s.src)
        info = ok and data or nil
    end
    if not info or #info == 0 then return end

    local profile = Players.profile(s.key)
    if not profile then return end
    local encoded = json.encode(info)
    if s.infoSeen ~= encoded then
        s.infoSeen = encoded
        profile.info = info
        Players.saveProfile(s.key, profile)
    end
end

-- exports['vantix-ac']:setPlayerInfo(source, { Trabajo = 'Policía', Rango = 'Oficial' })
exports('setPlayerInfo', function(src, data)
    src = tonumber(src)
    local s = src and Players.get(src)
    if not s or type(data) ~= 'table' then return false end
    local info = {}
    for label, value in pairs(data) do
        if #info < 12 then
            info[#info + 1] = row(tostring(label):sub(1, 32), value)
        end
    end
    table.sort(info, function(a, b) return a.label < b.label end)
    custom[src] = info
    Bridge.refresh(s)
    return true
end)

AddEventHandler('vantix:playerGone', function(src)
    custom[src] = nil
end)

Vantix.onStart(function()
    CreateThread(function()
        while true do
            Wait(60000)
            for _, s in pairs(Players.all()) do
                Bridge.refresh(s)
            end
        end
    end)
end)
