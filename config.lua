Config = {}

-- Owners have every permission and cannot be demoted from the panel.
-- Use full identifiers ('license:abc...', 'discord:123...') or grant the ace
-- below from server.cfg:  add_ace group.admin vantix.owner allow
Config.owners = {}
Config.ownerAce = 'vantix.owner'

Config.locale = 'es'

-- 'auto' uses oxmysql when it is running and JSON files otherwise.
Config.storage = 'auto'

Config.command = 'vantix'

-- Players open the report menu with this command. Set it to false to turn reports off.
Config.reportCommand = 'report'

-- Staff on duty show or hide the "STAFF" tag over their head with this command. false removes it.
Config.tagCommand = 'tag'
