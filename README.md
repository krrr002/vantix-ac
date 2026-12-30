# Vantix AC

**English** · [Español](README.es.md)

A free anticheat for FiveM servers, specialized in anti-spoof and with a full admin menu. It has lots of rules to find cheaters and works on its own, without ESX, QBCore or any other framework.

https://github.com/user-attachments/assets/ed77ce27-804e-4867-b045-6a98fef17ce6

[Watch it in full quality on YouTube](https://www.youtube.com/watch?v=D6vYbCz3rcI)

> **Status: 0.1.1, in development.**

![The Vantix AC panel](docs/panel.jpg)

| | |
|:-:|:-:|
| ![A cheater banned, with the rules that caught them](docs/detections.jpg) | ![Live player screens](docs/screens.jpg) |
| ![Discord alerts with a screenshot as evidence](docs/discord.jpg) | ![ESP, free camera, spectate and the staff tag](docs/ingame.jpg) |

## What it does

- **Server-side detections**: blacklisted entities and explosions, explosions far from whoever creates them, objects attached to other players, vehicle, ped and object spam, impossible damage, shots from a weapon the player is not holding, damage to many players at once, lethal bullets that do no damage, banned weapons, giving or removing other players' weapons, particle and projectile spam, teleporting (including landing next to another player), impossible speed and climbing, invincibility, taser bursts, huge state values sent to choke everyone else, trap events and a rate limit per event.
- **Aim, seen from the server**: the server knows where each player's camera is pointing through the game's own sync, without asking our script. With that it detects hits on someone who is outside the shooter's camera (silent aim, magic bullet), and it also counts long-range headshots with unscoped weapons and the headshot ratio.
- **Camera, seen from the server**: if the game is loading the map far from the player's body, their camera is somewhere else. If that place is another player, they are watching them; if nobody is there, it is a free camera. It needs a recent FXServer (artifact 12882 or later); on an older one this check does not run.
- **Client-side checks**: noclip, invisibility, free camera, spectating without permission, thermal vision, damage multiplier, hits without aiming (silent aim), hits through walls, a crosshair that jumps to the target by itself or never leaves it (aimbot), shots the instant the crosshair touches someone or without pressing the trigger (triggerbot), impossible accuracy at range, impossible fire rate, removed recoil, infinite ammo, super jump, a vehicle that is invincible, has modified power or goes faster than its model allows, enlarged bodies that are easier to hit, weapons whose damage or fire rate changes in the middle of a session, explosive bullets, a shrunken character, infinite stamina, never falling over, every player marked on the map, and injected or stopped resources. A state that stays on counts as a single detection, however long it lasts. These only add risk and provide evidence: the client never decides a punishment. If the checks stop running while the client keeps answering, that is detected too.
- **Traces of known menus**: commands and images loaded by public cheat menus, the licence plate they stamp on the vehicles they spawn, playing as an animal model, and names with cheat advertising or HTML. The list lives in `server/signatures.lua` and only holds names a normal script would never use.
- **Combined signals**: three detections of different kinds within five minutes count as one more detection. A cheat usually sets off several things at once; a false positive almost never does.
- **Evidence before punishing**: before kicking or banning, a screenshot of the player's screen is taken (it waits 3 seconds at most) and attached to the detection. Serious detections that are only logged get a screenshot too.
- **Player reports**: `/report` opens a menu with categories (player, bug, help, other). Reports reach the panel and Discord. When staff take one, they go straight to the player in noclip. If three different players report the same person within ten minutes, that person goes under observation; a report never punishes by itself.
- **Duty**: the panel only works while on duty. Off duty it shows nothing and no detection alerts arrive, and going off duty turns off the ESP, the free camera, spectating and the tag.
- **Staff tag**: anyone on duty can wear STAFF in red over their head, from Visual or with `/tag`. It comes off by itself when they turn on noclip or go invisible.
- **Anti-spoofing**: bans by identifiers, hardware tokens and a persistent marker; detection of alternate accounts through shared hardware and of hardware that changes between sessions; Discord account age. It also keeps a fingerprint of the machine that a spoofer does not change (graphics card, installed fonts, time zone) and warns when a brand-new account arrives from a machine that matches a banned one. That is a hint for staff, never a ban.
- **Trap events per framework**: the ESX, QBCore and vRP events that money generators fire blindly are traps on servers that do not use that framework or that script. Whoever fires them is kicked, and banned if it happens again within a week.
- **Server hardening**: it checks the FXServer settings that shut down whole families of cheats and tells you which line is missing from `server.cfg`.
- **Accumulated risk**: every detection adds points that decay over time. Past the thresholds the player goes under observation, is kicked or is banned. Only ban evasion bans on a single detection: blacklisted entities and explosions and trap events kick the first time and ban if it happens again within a week.
- **Lag is not a cheat**: while a player's ping is high, and for a few seconds after, speed, flying and teleport detections need twice the samples and add half the risk. They are never switched off, because lag can be faked.
- **It reads your scripts**: on start, and every time a new resource starts, it reads the server's scripts to learn what your server does on purpose. If your admin menu has noclip, a job uses a blacklisted weapon or a script really registers a trap event, it takes that into account instead of treating it as a cheat.
- **Protected staff**: anyone with a role in the panel or with your Discord's staff role is not detected for noclip, invisibility, invincibility or camera. If something more serious goes off, Discord is notified with a screenshot as evidence, but they are never punished automatically.
- **Fixed roles**: Dev, Head Admin, Admin, Moderator and Helper. Only Dev and the owner see Rules, Discord and Settings. Head Admin can add people of a lower rank to the team. Nobody can act on someone of their own rank or higher.
- **Discord logs**: one webhook per category, with a queue and retries.

## Requirements

- A FiveM server with OneSync on.
- Optional: [oxmysql](https://github.com/overextended/oxmysql). Without it, data is stored in JSON files inside `data/`.

## Installation

1. Download `vantix-ac.zip` from the [latest release](https://github.com/krrr002/vantix-ac/releases/latest) and extract it into `resources`. The folder has to be called `vantix-ac`: the resource does not start under any other name. If you use Code > Download ZIP instead, rename `vantix-ac-main` to `vantix-ac`.
2. Add to `server.cfg`:

   ```
   ensure vantix-ac
   add_ace group.admin vantix.owner allow
   ```

   You can also put your identifier in `Config.owners` inside `config.lua`.
3. Restart the server. Punishments are active from the first start.

The panel and the messages are in Spanish by default. For English, set `Config.locale = 'en'` in `config.lua`.

## First steps

Everything is driven by the `vantix` command, from the console or in game:

| Command | What it does |
|---|---|
| `vantix status` | Version, players and whether the server is locked |
| `vantix webhook detections <url>` | Connects a Discord webhook |
| `vantix role <id> <role>` | Assigns a role (`helper`, `mod`, `admin`, `headadmin`, `dev`, `none`) |
| `vantix duty` | Goes on or off duty |
| `vantix ban <id> <30m/12h/7d/perm> [reason]` | Bans a connected player |
| `vantix unban <ban ID>` | Lifts a ban |
| `vantix exempt <id> <rule or group> [minutes]` | Exempts a player from a detection |
| `vantix wipe <id>` | Deletes every entity a player created |
| `vantix lock on/off` | Closes the server to new accounts |
| `vantix harden` | Goes through the FXServer settings that stop cheats |

## Discord staff

Webhooks cannot read roles, so a bot is needed:

1. Create an application in the Discord developer portal, add a bot to it and invite it to your Discord server. It needs no special permission.
2. Put its token in `server.cfg`. The token is never typed into the panel or stored in the resource's data:

   ```
   set vantix_discord_bot "TOKEN"
   ```

3. In the panel, Settings > Discord staff: type the Discord server ID, load the roles and pick the staff one. Optionally, choose which panel role they get.

Players need Discord linked to FiveM to be recognised.

## Panel

It opens with **F11** (change it in the game settings, under Key Bindings > FiveM) or with the `vantixpanel` command. Only people with permission to open it can see it.

Sections: Home, Players, Search (every player who has been on the server, online or not, with the option to ban them even when they are offline), Detections, Reports, Screens (live, screenshots and recordings), Visual (ESP and free camera), Bans, Logs, Team, Rules, Discord and Settings. Every action is checked on the server against the permissions and rank of whoever asks for it.

Recordings last one minute at most and are uploaded to the webhook of the "Recordings and screenshots" category (or the detections one if there is no other). The link Discord returns stays in the panel so you can copy it and download the video. Without a webhook you cannot record. The "20 s clip" button, on the enlarged screen and on the player card, records twenty seconds and sends them without you having to stop it.

In the free camera your character is hidden and invulnerable. Enter brings your character to where the camera is; Backspace leaves and takes you back to where you were.

### Reports

The command is changed or removed in `config.lua`:

```lua
Config.reportCommand = 'report' -- false registers no command
```

The Reports section of the panel has two lists: Pending and Attended. Each report shows who sent it and why. **Take it** moves it to Attended, tells the player and takes you to their side in noclip, so they do not see you appear; leave noclip with Backspace. From Attended you can **reopen** it or **ask for help**, which sends it back to Pending and alerts the rest of the team.

Helpers can already see and take reports. To get them in Discord too, connect a webhook in Discord > Player reports.

If your admin menu has its own noclip, you can have that one used instead of Vantix AC's. In a client script:

```lua
AddEventHandler('vantix:noclip', function()
    CancelEvent()
    -- turn on your noclip here
end)
```

### Staff tag

```lua
Config.tagCommand = 'tag' -- false registers no command
```

### Roles

| | Helper | Moderator | Admin | Head Admin | Dev |
|---|:-:|:-:|:-:|:-:|:-:|
| See players, detections and bans; spectate; warn | ✓ | ✓ | ✓ | ✓ | ✓ |
| Reports and staff tag | ✓ | ✓ | ✓ | ✓ | ✓ |
| Screenshots, live screens and recordings | | ✓ | ✓ | ✓ | ✓ |
| Freeze, teleport and notes | | ✓ | ✓ | ✓ | ✓ |
| Kick and temporary ban | | ✓ | ✓ | ✓ | ✓ |
| ESP, players on the map and free camera | | ✓ | ✓ | ✓ | ✓ |
| Permanent ban, unban and edit bans | | | ✓ | ✓ | ✓ |
| Watch, exempt and mark false positives | | | ✓ | ✓ | ✓ |
| Logs, entity inspector and locking the server | | | ✓ | ✓ | ✓ |
| Add and remove team members (lower ranks) | | | | ✓ | ✓ |
| Rules, Discord and Settings | | | | | ✓ |

The panel ships built in `web/dist`. You only need Node if you want to modify it:

```
cd web
npm install
npm run build
```

## Integration with other resources

If one of your scripts teleports players, gives weapons or creates many entities, tell Vantix AC **from the server** so it does not go off by mistake:

```lua
exports['vantix-ac']:exempt(source, 'teleport', 5000)
```

The second parameter is a rule (`teleport`), a group (`movement`, `entities`, `weapons`, `health`, `camera`) or `'*'`.

If you already have an admin menu, tell Vantix AC who is on your team. While marked they are treated as staff: they are not detected for noclip, invisibility, invincibility or camera, and they are never punished automatically.

```lua
exports['vantix-ac']:setStaff(source, true)
```

To open the report menu from your own command or key:

```lua
exports['vantix-ac']:openReport(source)
```

Other exports: `flag`, `ban`, `unban`, `getRisk`, `isObserved`, `isStaff`, `hasPermission`.

Search shows the character, job and money if you use ESX, QBCore or Qbox. With any other framework, pass it whatever you want to see:

```lua
exports['vantix-ac']:setPlayerInfo(source, { Job = 'Police', Rank = 'Officer' })
```

There is no client export to exempt yourself, on purpose: a cheat could use it.

## Privacy

To detect ban evasion, Vantix AC stores each player's identifiers, their hardware tokens as FiveM hands them over and a random marker on the player's machine. It also stores a hash of machine traits read from the game's UI: graphics card model, number of cores, approximate memory, time zone, language and installed fonts. Only that hash leaves the player's machine, not the data. IPs are not used to identify anyone. If your server is subject to data protection rules, tell your players.

**VPN blocking.** It ships turned off. If you turn it on in Settings > Connection, the IP of every player who tries to join is sent to [Scamalytics](https://scamalytics.com) to find out whether it is a VPN, a proxy or Tor. It is the only data that leaves your server for a third party, and only with that switch on. Scamalytics states that it does not store the IPs it is asked about.

You need an account, which is free up to 5,000 lookups a month: request it at [scamalytics.com/ip/api/pricing](https://scamalytics.com/ip/api/pricing) and they reply by email with your username, your key and the server assigned to you. They go in `server.cfg`, never in the panel:

```
set vantix_scamalytics_user "USERNAME"
set vantix_scamalytics_key "KEY"
set vantix_scamalytics_host "api11.scamalytics.com"
```

The last line is only needed if the email gives you a different server. Each IP is looked up once a day at most, and the panel shows how many lookups you have left this month. Without an account, or if the service does not answer, the player joins as normal.

Whatever Scamalytics marks as a VPN, a proxy or Tor is refused. A data-centre IP is only refused if it also has a high risk score, because cloud gaming comes out of data centres too. Staff skip this check.

If it refuses someone who is not using a VPN, they show up in Settings > Connection with the "Not a VPN" button: from then on that player always gets in. Only the first half of the IP is shown.

## Server hardening

Some cheats do not need detecting because FXServer can stop them outright. `vantix harden` and Settings > Scripts show where your server stands:

| Setting | What it closes |
|---|---|
| `set onesync on` | Without OneSync the server sees nothing and almost no detection works |
| `sv_scriptHookAllowed 0` | Joining with Script Hook |
| `set sv_filterRequestControl 2` | Taking control of other players' vehicles and entities |
| `set sv_enableNetworkedSounds false` | Sounds played to the whole server |
| `set sv_enableNetworkedScriptEntityStates false` | Remote state changes on other players' entities |
| `set sv_enableNetworkedPhoneExplosions false` | Phone explosions |
| `set sv_endpointPrivacy true` | Player IP addresses showing in the server's public information |
| `sv_enforceGameBuild <build>` | Exploits of older game builds. Only read at startup; it can leave out maps or vehicles made for another build |
| `set sv_entityLockdown relaxed` | Clients creating entities: the only thing that cuts spawners off at the root. **It breaks scripts that create vehicles or objects from the client**; test it first |
| `set sv_pureLevel 1` | Modified game files. It also keeps out graphics and sound packs |

Vantix AC only checks them. It never changes any of them by itself.

## What it covers of a cheat menu, and what it does not

| Cheat feature | What gives it away | Where it falls short |
|---|---|---|
| Aimbot that snaps to the target | The crosshair turns sharply in one frame and hits; hits outside the camera seen by the server | |
| Smoothed or "humanised" aimbot | Crosshair glued to a moving player, accuracy at range, distant headshots | With heavy smoothing and a small field of view it looks like a good player. It shows in the statistics over time, not instantly |
| Silent aim and magic bullet | Hits outside the camera (server and client), through walls, at an impossible distance or with a weapon the player is not holding | |
| Triggerbot | A shot less than 45 ms after the crosshair touches someone, or without pressing the trigger | If the cheat adds a longer random delay, it cannot be told apart from a person |
| No recoil, no spread | The weapon's recoil changes in the middle of a session; impossible accuracy | Spread cannot be read. If the cheat was already on when the player joined, only accuracy is left |
| Rapid fire, infinite ammo, one-shot kills | Fire rate, ammo that does not go down, modified damage | |
| Invincibility | Invincible state, lethal bullets that do no damage, health above the maximum | |
| Noclip, flying, speed, super jump | Impossible movement seen by the server, plus client checks | |
| Teleport | An impossible jump in position; flagged separately if it lands next to a player | Teleports from your own scripts need the `exempt` export |
| Free camera and spectating | The server sees the map loading far from the body | A free camera that does not move map loading is only seen by the client check |
| ESP, wallhack, radar | **Nothing.** They only read the game's memory and draw on top | It cannot be detected from a resource. What shows is what the player does with that information |
| Streamproof | **Nothing.** The menu does not appear in screenshots or recordings | The screenshot shows the game, which is where you see what they do |
| Vehicle and weapon spawner | Blacklists, entity spam, giving weapons to others, the plate of a known menu | A normal car created by a cheat looks the same as one taken out of a garage. `sv_entityLockdown` stops it |
| Invincible or boosted vehicle | Client check and impossible speed on the server | Colours, neons and plates are not watched |
| Money and item generator, event interceptor | Trap events and the rate limit per event | **There is no generic fix.** If one of your scripts gives money because the client asks for it, a cheat can ask too. The script has to check distance, job and amount on the server |
| Lua executor | Injected resources, commands and images of known menus, signed heartbeat, checks that stop running, trap events | An executor that puts its code inside a resource that already exists does not show up as a new resource. Traces only catch known public menus; a private or renamed one leaves none |
| Spoofer | Hardware tokens, on-disk marker, machine fingerprint, linked accounts | A new account on a clean machine looks the same as a new player. The machine fingerprint is a hint, not proof |
| "Anticheat bypass" | Punishments come from what the server sees. A cheat can silence the client script, and that is detected too | No resource can promise 100% |

## Security

If you find a way around a detection, or a bug that affects the servers running it, do not open a public issue: follow [SECURITY.md](SECURITY.md).

## Limitations

The script scan cannot read resources encrypted with Cfx's escrow system; the panel lists them in Settings > Scripts. For those, use the `exempt` export.

No anticheat built as a FiveM resource is infallible: everything that runs on the client can be tampered with. That is why automatic punishments come from what the server sees, and what the client reports is treated as a hint.

## License

[Vantix AC License](LICENSE). You may use it and modify it on your servers. You may not rename it, remove its credits, present it as a different product or sell it.
