local Settings = { version = 0 }
Vantix.Settings = Settings

local U = Vantix.Utils
local store
local sections = {}

function Settings.get(section)
    return sections[section]
end

local function save(section)
    store:set(section, sections[section])
    Settings.version = Settings.version + 1
    TriggerEvent('vantix:settingsChanged', section)
end

function Settings.update(section, patch)
    if not sections[section] then return false end
    U.assign(sections[section], patch)
    save(section)
    return true
end

function Settings.replace(section, key, value)
    if not sections[section] then return false end
    sections[section][key] = value
    save(section)
    return true
end

function Settings.reset(section)
    if not Vantix.Defaults[section] then return false end
    sections[section] = U.clone(Vantix.Defaults[section])
    save(section)
    return true
end

Vantix.onStart(function()
    store = Vantix.Store.open('settings')
    for section, defaults in pairs(Vantix.Defaults) do
        local saved = store:get(section)
        if section == 'roles' then
            sections[section] = U.clone(defaults)
        elseif section == 'rules' then
            -- The panel only switches rules on and off. Everything else follows the version installed.
            local rules = U.clone(defaults)
            for id, rule in pairs(rules) do
                local old = type(saved) == 'table' and saved[id]
                if type(old) == 'table' and type(old.on) == 'boolean' then rule.on = old.on end
            end
            sections[section] = rules
            store:set(section, rules)
        else
            sections[section] = U.merge(saved, defaults)
            if not saved then
                store:set(section, sections[section])
            end
        end
    end
    Vantix.lang = sections.general.locale or Config.locale
end)
