fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'vantix-ac'
description 'Vantix AC - anticheat for FiveM'
author 'Vantix AC'
version '0.1.0'

shared_scripts {
    'shared/brand.lua',
    'shared/utils.lua',
    'locales/*.lua',
}

server_scripts {
    'config.lua',
    'server/boot.lua',
    'server/storage.lua',
    'server/defaults.lua',
    'server/signatures.lua',
    'server/settings.lua',
    'server/permissions.lua',
    'server/players.lua',
    'server/staff.lua',
    'server/bridge.lua',
    'server/discord.lua',
    'server/audit.lua',
    'server/bans.lua',
    'server/fingerprint.lua',
    'server/connect.lua',
    'server/detect.lua',
    'server/scan.lua',
    'server/scan.js',
    'server/upload.js',
    'server/detections/*.lua',
    'server/harden.lua',
    'server/panic.lua',
    'server/admin.lua',
    'server/screens.lua',
    'server/visual.lua',
    'server/tools.lua',
    'server/search.lua',
    'server/reports.lua',
    'server/tag.lua',
    'server/commands.lua',
    'server/api.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
    'client/nui.lua',
    'client/tag.lua',
}

ui_page 'web/dist/index.html'

files {
    'web/dist/index.html',
    'web/dist/assets/*',
}

-- client/checks.lua is not listed on purpose: the server sends it at runtime.
