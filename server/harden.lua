local Harden = {}
Vantix.Harden = Harden

local function on(value)
    value = tostring(value):lower()
    return value == 'true' or value == '1' or value == 'on'
end

-- FXServer settings that close whole families of cheats before any detection has to run.
-- must: no reason to leave it open. good: safe on nearly every server. careful: can break scripts.
local CHECKS = {
    { id = 'onesync', level = 'must', default = 'off', fix = 'set onesync on',
      ok = function(v) return v == 'on' end },
    { id = 'sv_scriptHookAllowed', level = 'must', default = 'false', fix = 'sv_scriptHookAllowed 0',
      ok = function(v) return not on(v) end },
    { id = 'sv_filterRequestControl', level = 'good', default = '0', fix = 'set sv_filterRequestControl 2',
      ok = function(v) local n = tonumber(v) or 0 return n == -1 or n >= 2 end },
    { id = 'sv_enableNetworkedSounds', level = 'good', default = 'true', fix = 'set sv_enableNetworkedSounds false',
      ok = function(v) return not on(v) end },
    { id = 'sv_enableNetworkedScriptEntityStates', level = 'good', default = 'true', fix = 'set sv_enableNetworkedScriptEntityStates false',
      ok = function(v) return not on(v) end },
    { id = 'sv_enableNetworkedPhoneExplosions', level = 'good', default = 'false', fix = 'set sv_enableNetworkedPhoneExplosions false',
      ok = function(v) return not on(v) end },
    { id = 'sv_endpointPrivacy', level = 'good', default = 'false', fix = 'set sv_endpointPrivacy true',
      ok = function(v) return on(v) end },
    { id = 'sv_enforceGameBuild', level = 'careful', default = '', fix = 'sv_enforceGameBuild <build>',
      ok = function(v) return v ~= '' end },
    { id = 'sv_entityLockdown', level = 'careful', default = 'inactive', fix = 'set sv_entityLockdown relaxed',
      ok = function(v) return v == 'relaxed' or v == 'strict' or v == 'full' end },
    { id = 'sv_pureLevel', level = 'careful', default = '0', fix = 'set sv_pureLevel 1',
      ok = function(v) return (tonumber(v) or 0) >= 1 end },
}

function Harden.report()
    local list = {}
    for _, check in ipairs(CHECKS) do
        local value = GetConvar(check.id, check.default)
        list[#list + 1] = { id = check.id, level = check.level, value = value, ok = check.ok(value) and true or false, fix = check.fix }
    end
    return list
end

function Harden.missing()
    local count = 0
    for _, row in ipairs(Harden.report()) do
        if not row.ok and row.level ~= 'careful' then count = count + 1 end
    end
    return count
end

Vantix.onStart(function()
    local missing = Harden.missing()
    if missing > 0 then
        Vantix.log('warn', '%d server settings that stop cheats are off. Type "vantix harden" to see them.', missing)
    end
end)
