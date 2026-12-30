local Panic = {}
Vantix.Panic = Panic

local Settings = Vantix.Settings

-- Deletes everything a player has created. The first owner survives ownership migration.
function Panic.wipe(src)
    local removed = 0
    for _, list in ipairs({ GetAllVehicles(), GetAllPeds(), GetAllObjects() }) do
        for _, entity in ipairs(list) do
            if DoesEntityExist(entity) and NetworkGetFirstEntityOwner(entity) == src and not IsPedAPlayer(entity) then
                DeleteEntity(entity)
                removed = removed + 1
            end
        end
    end
    return removed
end

function Panic.lock(on)
    Settings.update('general', { connect = { lock = on and true or false } })
end

function Panic.locked()
    return Settings.get('general').connect.lock
end
