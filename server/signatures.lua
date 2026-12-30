-- Traces that public cheat menus leave behind. None of this is configurable from the panel:
-- a name only belongs here when no normal script would ever use it.
local Sig = {}
Vantix.Signatures = Sig

-- Chat commands some Lua menus register to open themselves.
Sig.commands = {
    'killmenu', 'panickey', 'purgemenu', 'brutan', 'brutanpremium', 'hammafia', 'hamhaxia', 'redstonia',
    'desudo', 'lynx9_fixed', 'd0pamine', 'dopamine', 'dopamina', 'tiagomodz', 'sovieth4x', 'jolmany',
    'functionok', 'serverfck', 'banall', 'jailall', 'injected', 'hoax', 'hyra', 'opk', 'ssssss',
}

-- Texture dictionaries the menus create for their headers and checkboxes.
Sig.textures = {
    'dopameme', 'dopamemes', 'dopatest', 'kentascheckboxdict', 'kentasmenu', 'hydromenuheader', 'hoaxmenu',
    'hammafia', 'ismmenuheader', 'fivesense', 'kekhack', 'mmpremium', 'bartowmenu', 'skidmenu', 'urubu3',
    'malossimenu', 'memeeee', 'fendin', 'godmenu', 'auttaja', 'oblivious', 'brutan', 'alokas66', 'antario',
    'mafins',
}

-- Plates stamped on the vehicles they spawn.
Sig.plates = {
    'LynxMenu', 'Lynx Menu', 'AKTeam', 'BRUTAN', 'Desudo', 'HamHaxia', 'HamMafia', 'eulencheats', 'EulenMenu',
    'Swag Menu', 'AlikhanMenu', 'AlphaV', 'S1MLLER', 'iSeekFR', 'Skaza', 'TITOModz', 'ZajacMenu', 'Malossi',
    'MalossiMenu V3', 'Lux Menu', 'CK GANG', 'obl2',
}

-- Brands people advertise in their name.
Sig.names = {
    'eulencheats', 'lynxmenu', 'atgmenu', 'chocohax', 'hamhaxia', 'hammafia', 'd0pamine', 'tiagomodz',
    'brutanpremium', 'redengine', 'skriptgg',
}

-- Models nobody plays as. Dogs stay out: K9 scripts turn players into them.
Sig.models = {
    'a_c_humpback', 'a_c_killerwhale', 'a_c_sharktiger', 'a_c_sharkhammer', 'a_c_dolphin', 'a_c_fish',
    'a_c_stingray', 'a_c_chimp', 'a_c_rhesus', 'a_c_boar', 'a_c_cow', 'a_c_pig', 'a_c_deer', 'a_c_mtlion',
    'a_c_hen', 'a_c_crow', 'a_c_seagull', 'a_c_pigeon', 'a_c_chickenhawk', 'a_c_cormorant', 'a_c_rat',
    'u_m_y_juggernaut_01', 'u_m_y_zombie_01', 's_m_m_movalien_01',
}

local function compact(text)
    return (tostring(text):lower():gsub('[^%w]', ''))
end
Sig.compact = compact

local plates
-- A plate holds 8 characters, so the game cuts longer names before they get here.
function Sig.plate(text)
    if not plates then
        plates = {}
        for _, name in ipairs(Sig.plates) do
            plates[compact(name:sub(1, 8))] = name
        end
    end
    local key = compact(text or '')
    return #key >= 4 and plates[key] or nil
end

-- Returns why a player name looks wrong, or nil.
function Sig.name(name)
    name = tostring(name or '')
    if name:find('<%s*/?%s*%a') or name:find('&#') then return 'markup' end
    local key = compact(name)
    for _, brand in ipairs(Sig.names) do
        if key:find(brand, 1, true) then return brand end
    end
end

function Sig.client()
    return { commands = Sig.commands, textures = Sig.textures }
end
