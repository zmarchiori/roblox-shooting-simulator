# (+1) Weapon Evolution — Roblox Shooting Clicker

A "+1"-style clicker for Roblox with a shooting theme. Players click or tap anywhere on the screen to fire a weapon and earn **Power**. Floating numbers pop up on every click, and standing inside a **stand zone** multiplies the gains and auto-fires at a target. Progress is saved with DataStore.

> **Status: work in progress.** The core click/shoot loop, progression, rebirth, HUD, settings and saving are implemented. Weapons shop, pets, additional stands, enemy areas and further worlds are planned but not built yet (see [Roadmap](#roadmap)).

All in-game text is in English, since the target audience is global.

## What is implemented

### Core gameplay loop
- **Click anywhere to shoot.** A click (mouse) or tap (touch) anywhere on the screen fires one shot; holding the button does not auto-fire. An on-screen **Attack** button fires straight ahead and shows a short "reload" animation.
- **Power** is the main stat (shown on the leaderboard and in the HUD). Each shot gives `1 × click multiplier × stand multiplier`.
- **Level and XP.** XP is gained together with Power. XP needed for each level grows exponentially (`floor(25 × 1.35^(level-1))`), with a "LEVEL UP (N)" banner and sound.
- **Rebirth.** Resets Power, level and XP in exchange for a permanent +1 to the click multiplier. The level required grows with every rebirth (10 for the first, +3 each time). The server validates the level; the client cannot skip it. A rebirth plays confetti, a firework sound and a "REBIRTH (N)" banner.
- **Auto Clicker.** A free Auto Clicker unlocks after 3.5 minutes in the game (with a countdown on the button). An "OP Auto Clicker" button (double speed) and an "Auto Rebirth" button exist in the UI as placeholders for future paid passes.
- **Large-number formatting** (`1.23K`, `47.4B`, … up to `Dc`) shared by all UI through a single module.

### Stands (multiplier zones)
- A stand is a `Part` tagged `ZonaStand` with a `Multiplier` attribute and an `Alvo` (target) `ObjectValue`.
- Standing **inside** the zone applies its multiplier (it does not depend on hitting the target) and enables **automatic shooting** at the target. Outside a zone a click is worth 1×.
- Zones can require rebirths (`RenascimentosNecessarios` attribute). A player without them can still walk in, but gets no multiplier and no auto-fire (no hard barrier).
- The current stand is the **x1.5** stand (0 rebirths required). The target reacts to hits with a spring-damped "knock back", a highlight flash, a muzzle flash and a light at the impact point.
- The map already contains nine fenced stand lots; only the first stand is functional so far.

### Weapon
- Starter weapon: a stylized white/neon-blue pistol (`Tool`) that spawns **already equipped** (the backpack bar is hidden).
- Muzzle flash built from particle emitters (flash star, fire streaks, sparks, smoke) plus a light, with randomized pitch on the gunshot sound.
- **Procedural animation** (no animation assets):
  - arm recoil on every shot, replicated to all other players through the server;
  - "rest pose": the arm lowers after 7 seconds without shooting;
  - shooter stance (body turned diagonally while aiming);
  - idle breathing when standing still holding the weapon.
- **Performance**: particles and lights from *other* players' weapons are disabled beyond 60 studs. Effects are cooldown-limited so rapid clicking does not become a particle storm.

### UI / HUD (built entirely in code)
- Bottom-center panel: multiplier, total Power, level/XP bar, three Robux-pack buttons (visual only), Auto Clicker buttons.
- Left side: Rebirth button (with progress %, pulses when ready) and rebirth counter; Rebirth window with current → next multiplier, level progress and Skip/Auto buttons.
- Floating "+N 💪" numbers with gradient and thick outline at random positions across the central screen area.
- Hover/press animations for every button (a single script applies them to any button in `PlayerGui`).
- All UI scales with the viewport size.
- World-space signs keep a constant outline thickness regardless of camera distance.

### Settings and audio
- Settings window (top-right gear): independent on/off and volume for **Sound Effects** and **Music**, plus a "Now Playing" label.
- Background music shuffles through a playlist without repeating the previous track.
- Footstep volume is lowered.
- Settings are persisted together with progress.

### Persistence
- DataStore (`DadosJogador_v1`) saves Power, level, XP, rebirths and audio settings.
- Safe loading: retries up to 3 times, and a player whose data failed to load is **never saved**, so an error cannot overwrite real progress.
- Saves on an interval (60 s), when a player leaves, and on server shutdown (`BindToClose`).
- Loaded values are type- and range-checked before being applied.

### Admin tools (owner only)
- Chat commands (`/level`, `/rebirth`, `/power`, `/xp`, `/unlockauto`, `/op`, `/reset`, `/admin`) for testing, accepting suffixes such as `1k`, `2.5m`, `3b`.
- The owner check is done on the **server**; the client only forwards the request. Messages starting with `/` are never delivered to other players' chat.

## Architecture

Server-authoritative: the server owns Power, XP, level, rebirths and all multipliers. Clients only send "I clicked here" requests, which the server rate-limits (cooldown) and validates (character alive, tool equipped). Derived values (level, multipliers, countdowns) are published to the client as **player attributes**, which the HUD listens to.

```
src/
├── ReplicatedStorage/
│   └── Numeros.lua                         ModuleScript: number abbreviation
├── ServerScriptService/
│   ├── MainServer.server.lua               Stats, zones, shooting, rebirth, auto clicker, DataStore, admin
│   ├── RecuoArma.server.lua                Relays weapon recoil to other players (rate-limited)
│   └── BloquearComandosChat.server.lua     Hides "/" messages from chat
└── StarterPlayerScripts/
    ├── CliqueTiro.client.lua               Input, shot FX/sound, floating numbers, target reaction, recoil
    ├── HUD.client.lua                      Panel, level bar, rebirth window, attack button, banners
    ├── Ajustes.client.lua                  Settings window and sound groups
    ├── MusicaFundo.client.lua              Shuffled background music
    ├── HoverBotoes.client.lua              Hover effect for all buttons
    ├── ContornoPlacas.client.lua           Constant-thickness outlines on world signs
    ├── VolumePassos.client.lua             Footstep volume
    ├── RespiracaoIdle.client.lua           Idle breathing animation
    ├── EfeitosArmaDistancia.client.lua     Disables far-away weapon FX
    └── AdminComandos.client.lua            Owner chat commands (client side)
```

Studio name → file: `ServerScriptService.Script` → `MainServer.server.lua`; every other script keeps its Studio name. File suffixes (`.server.lua`, `.client.lua`) follow the [Rojo](https://rojo.space) convention.

### Remote events (in `ReplicatedStorage`)

| Event | Direction | Purpose |
| --- | --- | --- |
| `TiroAcertou` | client → server | Player clicked (target position, shot id) |
| `PontoGanho` | server → client | Gain amount, to show the floating number |
| `TiroAutomatico` | server → client | Auto-fire at the stand target |
| `AutoClique` | client → server | Toggle auto clicker |
| `PedirRenascimento` | client → server | Request rebirth |
| `AlternarRenascimentoAuto` | client → server | Toggle auto rebirth |
| `Renascido` | server → client | Rebirth effects |
| `RecuoArma`, `SalvarAjustes`, `AdminComando` | created at runtime | Recoil relay, audio settings, admin commands |

### World layout (Studio, not in this repository)

Models, meshes and map are authored in Roblox Studio and are not included here. `Workspace.MAPA` contains the floor, walls, decoration, invisible barriers, a spawn area, nine stand lots, a weapons area, an eggs area, a reward area and a "Stage 1" entrance.

## Roadmap

Planned, **not implemented yet**:

- More stands, each with its own multiplier and rebirth requirement (about nine in the first world).
- 50–60 weapons, each raising the multiplier, with stylized (non-realistic) sounds and different shot effects; a staircase area where weapons float on pedestals.
- Several worlds, each with its own, more polished weapon set.
- Pet eggs that add to the multiplier.
- Enemy (mob) area in the lobby's front path, ending with wins/trophies and a paid "2x Wins".
- Reward chest near the spawn for players who join the group.
- Real Robux purchases (currently placeholder buttons) and mobile-specific polish.
- Saving weapons and pets in the DataStore (the save format is versioned so fields can be added).

## Running it

1. Open the place in Roblox Studio and publish it (DataStore requires a published place).
2. Enable *Game Settings → Security → Enable Studio Access to API Services* to test saving in Studio.
3. Copy the scripts from `src/` into the matching services (or sync them with Rojo).
4. Optional: to use the admin commands, put your own `UserId` in `DONOS` (`MainServer.server.lua`) and `DONO_ID` (`AdminComandos.client.lua`). Both ship empty, so the commands are disabled by default.

## Credits

Sound and music assets are Roblox library assets referenced by ID. 3D models were created with [Tripo 3D](https://www.tripo3d.ai).
