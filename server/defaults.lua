local function rule(severity, action, score, extra)
    local r = { on = true, severity = severity, action = action, score = score }
    for k, v in pairs(extra or {}) do
        r[k] = v
    end
    return r
end

Vantix.Defaults = {}

Vantix.Defaults.general = {
    cooldown = 8,
    appealUrl = '',
    risk = { decay = 2, observe = 40, kick = 90, ban = 140 },
    connect = {
        require = { 'license' },
        minTokens = 1,
        altAction = 'observe',
        discordMinAgeDays = 0,
        lock = false,
        vpn = false,
    },
    heartbeat = { interval = 10, timeout = 45, loadTimeout = 120 },
    -- From this ping on, and for a few seconds after, movement detections need twice the samples and add half the risk.
    lag = { ping = 250, seconds = 5 },
    -- Discord role that marks someone as staff. The bot token lives in the vantix_discord_bot convar.
    staff = { guild = '', role = '', roleName = '', panelRole = '' },
}

Vantix.Defaults.rules = {
    entity_blacklist = rule('critical', 'kick', 80, { group = 'entities', again = 7 }),
    entity_attach = rule('high', 'log', 45, { group = 'entities' }),
    vehicle_plate = rule('high', 'log', 50, { group = 'entities' }),
    ped_model = rule('medium', 'log', 30, { group = 'entities' }),
    entity_spam = rule('high', 'kick', 50, {
        group = 'entities',
        limits = { vehicle = { 8, 10 }, ped = { 10, 10 }, object = { 30, 10 } },
    }),

    explosion_blacklist = rule('critical', 'kick', 80, { group = 'explosions', again = 7 }),
    explosion_spam = rule('high', 'kick', 60, { group = 'explosions', limit = 6, seconds = 10 }),
    explosion_tamper = rule('medium', 'log', 30, { group = 'explosions', maxScale = 1.0 }),
    explosion_remote = rule('high', 'log', 45, { group = 'explosions', max = 500.0 }),

    weapon_blacklist = rule('high', 'kick', 60, { group = 'weapons' }),
    damage_modifier = rule('medium', 'log', 30, { group = 'weapons', max = 500 }),
    damage_distance = rule('medium', 'log', 30, { group = 'weapons', max = 500.0 }),
    mass_kill = rule('high', 'kick', 60, { group = 'weapons', limit = 5, seconds = 10 }),
    aim_stats = rule('low', 'log', 20, { group = 'weapons', minHits = 40, ratio = 0.8 }),
    aim_long_head = rule('high', 'log', 40, { group = 'weapons', distance = 60.0, hits = 5, seconds = 60 }),
    aim_offcam = rule('high', 'log', 40, { group = 'weapons', angle = 60.0, distance = 15.0, hits = 4, seconds = 30 }),
    weapon_mismatch = rule('high', 'log', 35, { group = 'weapons', limit = 4, seconds = 20 }),
    multi_target = rule('high', 'log', 45, { group = 'weapons', targets = 5, seconds = 2 }),
    weapon_give = rule('high', 'kick', 60, { group = 'weapons' }),
    weapon_remove = rule('high', 'kick', 60, { group = 'weapons' }),
    clear_tasks = rule('medium', 'log', 30, { group = 'griefing', limit = 3, seconds = 10 }),
    ptfx_spam = rule('medium', 'kick', 40, { group = 'griefing', limit = 15, seconds = 10 }),
    projectile_spam = rule('medium', 'log', 30, { group = 'griefing', limit = 25, seconds = 10 }),
    fire_spam = rule('medium', 'kick', 40, { group = 'griefing', limit = 20, seconds = 10 }),
    taser_spam = rule('medium', 'log', 30, { group = 'griefing', limit = 6, seconds = 10 }),

    teleport = rule('medium', 'log', 25, { group = 'movement', speed = 200.0 }),
    teleport_player = rule('high', 'log', 35, { group = 'movement', distance = 150.0, near = 6.0 }),
    camera_far = rule('medium', 'log', 30, { group = 'camera', distance = 150.0, samples = 5 }),
    spectate_player = rule('high', 'log', 40, { group = 'camera', distance = 100.0, near = 25.0, samples = 5 }),
    speed_foot = rule('medium', 'log', 25, { group = 'movement', max = 14.0, samples = 4 }),
    speed_vehicle = rule('medium', 'log', 25, { group = 'movement', max = 130.0, samples = 3 }),
    fly = rule('medium', 'log', 30, { group = 'movement', rise = 6.0, samples = 3 }),
    godmode = rule('medium', 'log', 30, { group = 'health', samples = 15 }),
    damage_ignored = rule('medium', 'log', 30, { group = 'health', limit = 3, seconds = 60 }),
    health_overflow = rule('medium', 'log', 30, { group = 'health', maxHealth = 200, maxArmour = 100 }),

    statebag_tamper = rule('high', 'kick', 60, { group = 'events' }),
    statebag_spam = rule('medium', 'log', 30, { group = 'events', limit = 200, seconds = 5 }),
    statebag_size = rule('high', 'log', 45, { group = 'events', key = 128, value = 32768 }),
    trap_event = rule('critical', 'kick', 100, { group = 'events', again = 7 }),
    event_spam = rule('high', 'kick', 50, { group = 'events' }),

    heartbeat_lost = rule('high', 'kick', 50, { group = 'integrity' }),
    heartbeat_invalid = rule('critical', 'kick', 80, { group = 'integrity' }),
    report_spam = rule('high', 'kick', 50, { group = 'integrity' }),
    client_stalled = rule('high', 'log', 50, { group = 'integrity', beats = 4 }),
    -- Several different detections in a short time weigh more than each one alone.
    multi_signal = rule('high', 'log', 40, { group = 'integrity', rules = 3, seconds = 300 }),

    ban_evasion = rule('critical', 'ban', 100, { group = 'identity' }),
    alt_account = rule('medium', 'log', 0, { group = 'identity' }),
    spoof_signals = rule('medium', 'log', 20, { group = 'identity' }),
    name_suspect = rule('low', 'log', 15, { group = 'identity' }),
    soft_match = rule('medium', 'log', 25, { group = 'identity', hours = 72 }),

    -- Reported by the client. Useful as evidence, never trusted alone.
    c_noclip = rule('medium', 'log', 30, { group = 'movement', height = 6.0, samples = 4 }),
    c_invisible = rule('medium', 'log', 25, { group = 'visibility', samples = 5 }),
    c_godmode = rule('medium', 'log', 30, { group = 'health', samples = 5 }),
    c_spectate = rule('medium', 'log', 30, { group = 'camera' }),
    c_freecam = rule('medium', 'log', 30, { group = 'camera', distance = 80.0, samples = 4 }),
    c_vision = rule('low', 'log', 15, { group = 'camera' }),
    c_weapon_blacklist = rule('high', 'log', 40, { group = 'weapons' }),
    c_damage_modifier = rule('medium', 'log', 35, { group = 'weapons', max = 1.0 }),
    c_silent_aim = rule('high', 'log', 45, { group = 'weapons', angle = 35.0, distance = 15.0, hits = 4, seconds = 30 }),
    c_no_los = rule('medium', 'log', 35, { group = 'weapons', distance = 10.0, hits = 4, seconds = 30 }),
    c_infinite_ammo = rule('medium', 'log', 30, { group = 'weapons', shots = 25 }),
    c_superjump = rule('medium', 'log', 30, { group = 'movement', height = 3.5 }),
    c_aim_snap = rule('high', 'log', 40, { group = 'weapons', angle = 20.0, hits = 4, seconds = 60 }),
    c_aim_lock = rule('high', 'log', 40, { group = 'weapons', error = 0.3, ms = 900, distance = 12.0 }),
    c_triggerbot = rule('high', 'log', 40, { group = 'weapons', ms = 45, hits = 8, seconds = 120 }),
    c_accuracy = rule('medium', 'log', 30, { group = 'weapons', shots = 30, ratio = 0.85, distance = 25.0 }),
    c_rapid_fire = rule('medium', 'log', 30, { group = 'weapons', max = 25 }),
    c_no_recoil = rule('medium', 'log', 30, { group = 'weapons' }),
    c_vehicle_god = rule('medium', 'log', 25, { group = 'health', samples = 8 }),
    c_vehicle_boost = rule('medium', 'log', 30, { group = 'movement', max = 1.5 }),
    c_vehicle_speed = rule('medium', 'log', 25, { group = 'movement', factor = 1.5, margin = 10.0, samples = 3 }),
    c_tiny_ped = rule('medium', 'log', 30, { group = 'visibility', samples = 5 }),
    c_hitbox = rule('high', 'log', 45, { group = 'weapons', change = 0.1 }),
    c_weapon_stats = rule('medium', 'log', 35, { group = 'weapons', change = 0.25 }),
    c_explosive_ammo = rule('high', 'log', 45, { group = 'weapons' }),
    c_no_ragdoll = rule('low', 'log', 20, { group = 'health', samples = 30 }),
    c_stamina = rule('low', 'log', 15, { group = 'movement', seconds = 45 }),
    c_ai_task = rule('low', 'log', 20, { group = 'movement', samples = 5 }),
    c_player_blips = rule('medium', 'log', 25, { group = 'camera', players = 3, samples = 5 }),
    -- Traces of a known menu. Each one is reported once per session.
    c_menu_command = rule('critical', 'log', 70, { group = 'integrity' }),
    c_menu_texture = rule('critical', 'log', 70, { group = 'integrity' }),
    c_resource_injected = rule('high', 'log', 60, { group = 'integrity' }),
    c_resource_stopped = rule('high', 'log', 60, { group = 'integrity' }),
}

Vantix.Defaults.lists = {
    vehicles = {
        'rhino', 'khanjali', 'apc', 'hydra', 'lazer', 'besra', 'hunter', 'savage', 'akula', 'annihilator',
        'buzzard', 'valkyrie', 'oppressor', 'oppressor2', 'deluxo', 'scramjet', 'vigilante', 'ruiner2',
        'cargoplane', 'jet', 'titan', 'bombushka', 'volatol', 'avenger', 'tula', 'strikeforce', 'starling',
        'rogue', 'pyro', 'molotok', 'nokota', 'seabreeze', 'blimp', 'blimp2', 'blimp3', 'kosatka',
        'thruster', 'chernobog', 'halftrack', 'insurgent', 'insurgent3', 'technical', 'barrage', 'minitank',
        'technical2', 'technical3', 'dune3', 'dune4', 'dune5', 'phantom2', 'tampa3', 'trailersmall2', 'menacer',
        'caracara', 'limo2', 'rcbandito', 'stromberg', 'toreador', 'mogul', 'alkonost', 'annihilator2', 'patrolboat',
        'speedo4', 'mule4', 'pounder2', 'trailerlarge',
    },
    peds = {
        'a_c_humpback', 'a_c_killerwhale', 'a_c_sharktiger', 'a_c_sharkhammer', 'a_c_dolphin',
        'u_m_y_juggernaut_01', 's_m_y_swat_01', 's_m_m_movalien_01', 'u_m_y_zombie_01',
    },
    objects = {
        'stt_prop_stunt_track_start', 'stt_prop_stunt_soccer_ball', 'stt_prop_stunt_bowling_ball',
        'prop_windmill_01', 'p_spinning_anus_s', 'hei_prop_carrier_radar_1_l1', 'prop_container_01a',
        'prop_gold_cont_01', 'p_cablecar_s', 'prop_rock_1_a', 'prop_dummy_plane', 'sr_prop_spec_tube_xxs_01a',
        'xs_prop_hamburgher_wl', 'prop_fnclink_05crnr1', 'apa_mp_h_bed_double_08',
        'stt_prop_stunt_track_start_02', 'stt_prop_stunt_track_dwuturn', 'stt_prop_stunt_track_uturn',
        'stt_prop_stunt_track_funnel', 'stt_prop_stunt_track_hill', 'stt_prop_stunt_tube_l', 'stt_prop_stunt_jump_loop',
        'stt_prop_stunt_landing_zone_01', 'stt_prop_stunt_bblock_huge_01', 'stt_prop_stunt_bblock_huge_02',
        'stt_prop_stunt_bblock_huge_03', 'stt_prop_stunt_bblock_huge_04', 'stt_prop_stunt_bblock_huge_05',
        'stt_prop_ramp_jump_xxl', 'stt_prop_ramp_spiral_l', 'stt_prop_ramp_spiral_l_xxl', 'stt_prop_ramp_spiral_xxl',
        'stt_prop_ramp_multi_loop_rb', 'ar_prop_ar_bblock_huge_01', 'prop_ld_ferris_wheel', 'prop_ferris_car_01',
        'p_ferris_car_01', 'p_tram_crash_s', 'p_crahsed_heli_s', 'hei_prop_carrier_jet', 'hei_prop_carrier_cargo_02a',
        'prop_air_bigradar', 'prop_dock_crane_01', 'prop_dock_crane_02_cab', 'prop_dock_crane_lift', 'p_dock_crane_cabl_s',
        'prop_rock_4_big2', 'prop_windmill_01_l1', 'prop_alien_egg_01',
        -- Whole pieces of the map dropped on top of people.
        'dt1_05_build1_damage', 'dt1_lod_slod3', 'cs4_lod_04_slod2', 'po1_lod_slod4', 'id2_lod_slod4', 'ap1_lod_slod4',
        'sm_lod_slod2_22', 'csx_seabed_rock3_', 'csx_seabed_bldr4_', 'db_apart_03_', 'db_apart_09_', 'ce_xr_ctr2',
    },
    weapons = {
        'weapon_rpg', 'weapon_hominglauncher', 'weapon_grenadelauncher', 'weapon_minigun', 'weapon_railgun',
        'weapon_railgunxm3', 'weapon_rayminigun', 'weapon_raycarbine', 'weapon_raypistol', 'weapon_firework',
        'weapon_compactlauncher', 'weapon_emplauncher', 'weapon_stickybomb', 'weapon_proxmine', 'weapon_pipebomb',
        'weapon_stinger', 'weapon_garbagebag',
    },
    explosions = { 4, 5, 25, 29, 32, 33, 36, 37, 41, 42, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 59, 60, 62, 63, 70 },
    -- Events no legitimate script calls. Cheat menus and money spawners trigger them blindly.
    -- The ones named after a framework or a script only count on servers that do not run it.
    traps = {
        'antilynx8:anticheat', 'antilynxr4:detect', 'antilynxr6:detection', 'ynx8:anticheat', 'lynx8:anticheat',
        'adminmenu:allowall', 'AdminMenu:giveCash', 'AdminMenu:giveBank', 'h4ckm3nu:kick', 'mellotrainer:s_adminKill',
        'mellotrainer:adminTempBan', 'mellotrainer:adminKick', 'hentailover:xdlol', 'antilynx8r4a:anticheat',
        'kickAllPlayer', 'js:jailuser', 'NB:recruterplayer', 'NB:destituerplayer', 'DiscordBot:playerDied',
        'esx:giveInventoryItem', 'esx_billing:sendBill', 'esx_jobs:caution:give_back', 'esx_garbagejob:pay',
        'esx_pizza:pay', 'esx_truckerjob:pay', 'esx_gopostaljob:pay', 'esx_banksecurity:pay', 'esx_carthief:pay',
        'esx_ranger:pay', 'esx_godirtyjob:pay', 'esx_fueldelivery:pay', 'esx_slotmachine:sv:2',
        'esx_moneywash:deposit', 'esx_blanchisseur:washMoney', 'esx_society:depositMoney',
        'esx_vehicleshop:setVehicleOwned', 'esx_dmvschool:addLicense', 'esx_ambulancejob:revive',
        'esx_policejob:handcuff', 'esx-qalle-jail:jailPlayer', 'esx_jail:sendToJail', 'esx_jailer:sendToJail',
        'esx_drugs:startHarvestWeed', 'esx_drugs:startSellWeed', 'esx_skin:responseSaveSkin',
        'QBCore:Server:AddItem', 'qb-admin:server:giveweapon', 'qb-bankrobbery:server:recieveItem',
        'qb-drugs:server:giveDeliveryItems', 'qb-garbagejob:server:PayShift', 'qb-trucker:server:01101110',
        'vrp_slotmachine:server:2', 'lscustoms:payGarage', 'bank:deposit', 'bank:withdraw', 'bank:transfer',
        'Banca:deposit', 'Banca:withdraw', 'paramedic:revive', 'gcPhone:tchat_addMessage',
        'esx_tankerjob:pay', 'esx_brinksjob:pay', 'esx_postejob:pay', 'esx_garbage:pay', 'esx_carteirojob:pay',
        'esx_pilot:success', 'esx_taxijob:success', 'esx_mugging:giveMoney', 'esx_robnpc:giveMoney',
        'esx_vehicletrunk:giveDirty', 'esx_moneywash:withdraw', 'esx_fishing:receiveFish', 'esx_deliveries:AddCashMoney',
        'esx_loffe_fangelse:Pay', 'esx_mechanicjob:startCraft', 'esx_mecanojob:onNPCJobCompleted',
        'esx_blanchisseur:startWhitening', 'esx_drugs:startTransformWeed', 'esx_drugs:startHarvestCoke',
        'esx_drugs:startTransformCoke', 'esx_drugs:startSellCoke', 'esx_drugs:startHarvestMeth',
        'esx_drugs:startTransformMeth', 'esx_drugs:startSellMeth', 'esx_drugs:startHarvestOpium',
        'esx_drugs:startTransformOpium', 'esx_drugs:startSellOpium', 'esx_policejob:requestarrest',
        'esx_handcuffs:unlocking', 'esx_mafiajob:confiscatePlayerItem', 'esx:confiscatePlayerItem',
        'esx-qalle-hunting:reward', 'esx_vangelico_robbery:gioielli1', '99kr-burglary:addMoney', 'lenzh_chopshop:sell',
        'AdminMenu:giveDirtyMoney', 'adminmenu:setsalary', 'SEM_InteractionMenu:Jail', 'ljail:jailplayer',
        'llotrainer:adminKick', 'LegacyFuel:PayFuel', 'gcPhone:_internalAddMessage',
    },
    -- ['event:name'] = { limit, seconds }
    watched = {
        ['esx:giveInventoryItem'] = { 20, 10 },
        ['esx_billing:sendBill'] = { 6, 10 },
        ['esx_policejob:handcuff'] = { 8, 10 },
        ['esx_vehicleshop:setVehicleOwned'] = { 3, 10 },
        ['LegacyFuel:PayFuel'] = { 10, 10 },
        ['CarryPeople:sync'] = { 8, 10 },
        ['gcPhone:_internalAddMessage'] = { 10, 10 },
        ['InteractSound_SV:PlayOnAll'] = { 4, 10 },
        ['InteractSound_SV:PlayWithinDistance'] = { 12, 10 },
    },
    protectedBags = {},
}

Vantix.Defaults.discord = {
    username = 'Vantix AC',
    mention = '',
    webhooks = {
        detections = '',
        bans = '',
        sanctions = '',
        admin = '',
        connections = '',
        config = '',
        system = '',
        media = '',
        reports = '',
    },
}

Vantix.Permissions = {
    'panel.open',
    'players.view', 'players.spectate', 'players.screenshot', 'players.live', 'players.record', 'players.freeze',
    'players.teleport', 'players.notes', 'players.watch', 'players.exempt',
    'sanction.warn', 'sanction.kick', 'sanction.tempban', 'sanction.permban', 'sanction.unban',
    'detections.view', 'detections.falsepositive',
    'bans.view', 'bans.edit', 'logs.view', 'reports.view', 'reports.handle',
    'visual.esp', 'visual.blips', 'visual.inspector', 'visual.freecam',
    'rules.edit', 'discord.edit', 'roles.manage', 'panic.use',
    'system.manage',
    'bypass.detections',
}

local function perms(list)
    local out = {}
    for _, p in ipairs(list) do
        out[p] = true
    end
    return out
end

local helper = {
    'panel.open', 'players.view', 'players.spectate', 'detections.view', 'bans.view', 'sanction.warn',
    'reports.view', 'reports.handle',
}
local mod = {
    'players.screenshot', 'players.live', 'players.record', 'players.freeze', 'players.teleport', 'players.notes',
    'sanction.kick', 'sanction.tempban', 'visual.esp', 'visual.blips', 'visual.freecam', 'bypass.detections',
}
local admin = {
    'players.watch', 'players.exempt', 'sanction.permban', 'sanction.unban', 'detections.falsepositive',
    'bans.edit', 'logs.view', 'visual.inspector', 'panic.use',
}
local team = { 'roles.manage' }
local dev = { 'rules.edit', 'discord.edit', 'system.manage' }

local function stack(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, p in ipairs(list) do
            out[#out + 1] = p
        end
    end
    return perms(out)
end

-- Roles are fixed. The configuration sections are reserved for the dev role and the owner;
-- a head admin can also give roles below their own.
Vantix.Defaults.roles = {
    dev = { name = 'Dev', rank = 100, perms = stack(helper, mod, admin, team, dev) },
    headadmin = { name = 'Head Admin', rank = 80, perms = stack(helper, mod, admin, team) },
    admin = { name = 'Admin', rank = 60, perms = stack(helper, mod, admin) },
    mod = { name = 'Moderador', rank = 40, perms = stack(helper, mod) },
    helper = { name = 'Ayudante', rank = 20, perms = stack(helper) },
}
