# Zhanji Aoyou

**English** | [简体中文](README.zh-CN.md)

A portrait-orientation single-player idle game built with **Godot 4.6.1 (pure GDScript)**. Your fighter automatically finds and mines asteroids; you decide when to upgrade weapons, roll for new ones, or rebirth.

**No ads, no IAP, no network, no external art assets.** Source code is released under the MIT License.

- 480×900 portrait logical canvas; playable with mouse click/drag and touch pinch-zoom
- 21 GDScript files (~7,000 lines) under `src/`, GL Compatibility renderer

> In-game text and the detailed documentation under `docs/` are in Simplified Chinese.

## Play

- **Windows build**: download `zhanji-aoyou-win64.zip` from the Releases page, extract it and run `战机遨游.exe`.
- **Android build**: download `zhanji-aoyou-arm64-release.apk` from Releases and install it (arm64-v8a / x86_64).
- **From source**: install Godot 4.6.1, import `project.godot`, and press F5.
- Saves live at `%APPDATA%\Godot\app_userdata\战机遨游\pilot_3.dat` (delete to reset); settings are stored in `settings.cfg`.

## Gameplay

- **Auto-mining**: the fighter finds ore, flies and attacks on its own; once a planet is cleared it moves on to the next one.
- **Weapons**: 14 weapons with distinct mechanics, 3 slots at the start and up to 7; upgraded with in-run gold, no level cap, damage doubles at levels 10 / 25 / 50 / 100 / 200… New weapons are picked from 3 candidates, with one free reroll per offer.
- **Bonds**: 13 weapon synergy groups — two matching weapons activate a bond, a third adds a bonus. "Dual Blades" (双刃共舞) is unlocked by default; the rest are permanently unlocked with stars.
- **Rebirth**: available from the 4th planet; deeper runs grant more stars (8th: 102, 12th: 238, 20th: 702), spent on permanent upgrades.
- **Skills**: equip up to 6 active skills; click the icons or press 1–6 / Space.
- **Equipment**: 10 models each of hull / reactor / thruster sharing a 300-slot bag (expandable to 600); every 5 levels an item rolls a bonus substat; three pieces of the same model trigger a set bonus; Divine chests can drop "Ancient" rarity.
- **Galaxies**: Balance / Gold / Crystal / Lava — each with exclusive weapons, effects and permanent investment bonuses.
- **Daily & offline**: daily quests, daily supplies, and offline earnings.

## Technical highlights

- **Zero external art or audio assets**: the whole UI is drawn in code (`src/ui/art.gd`, `src/ui/widgets.gd`); all sound effects and four looping BGM tracks are synthesized at runtime (`src/ui/feedback.gd`). The repository contains a single icon, `assets/icon.svg`.
- **Rendering optimization**: when zoomed out to the overview, asteroid layers switch from per-polygon drawing to merged batched geometry with cached buffers, rebuilt only when an asteroid breaks or the planet changes.
- **Saves**: written to `.tmp` and then atomically renamed; older save versions are migrated.
- **Automated tests**: 16 GDScript assertion suites under `tests/` covering rules, progression, bonds, galaxies, weapons, controls, audio, UI screenshots and trial entry points.

## Project layout

| Path | Contents |
| --- | --- |
| `src/data/` | Balance tables and static config: `balance.gd` (weapons, probabilities, skills, galaxies, upgrade curves), `bonds.gd` (bonds) |
| `src/game/` | Pure logic: `flight.gd` (simulation entry), `progression.gd`, `ordnance.gd`, `inventory.gd`, `storage.gd`, `settings.gd`, etc. |
| `src/ui/` | Drawing, input routing and feedback: `main.gd`, `art.gd`, `widgets.gd`, `hud.gd`, `shop.gd`, `hangar.gd`, `feedback.gd`, etc. |
| `tests/` | Assertion tests and screenshot checks, run with `run.ps1` |
| `docs/` | Design docs, balance docs, developer handover guide and preview screenshots (Chinese) |

## Running tests

Requires PowerShell 7 and Godot 4.6.1. From the project directory:

```powershell
./tests/run.ps1 -Engine 'C:\path\to\Godot_v4.6.1-stable_win64_console.exe'
./tests/run.ps1 -Engine 'C:\path\to\Godot_v4.6.1-stable_win64_console.exe' -Screenshots
```

If `-Engine` is omitted, the script falls back to its default local Godot path.

## Documentation

| Topic | Document |
| --- | --- |
| Rules and design trade-offs | [Game design (游戏设计)](docs/游戏设计.md) |
| Weapons, odds, equipment, skills and worked examples | [Balance & economy (数值与经济)](docs/数值与经济.md) |
| Module breakdown, save migration, tests, next steps | [Developer handover (开发接手指南)](docs/开发接手指南.md) |
| Development stages and acceptance criteria | [Roadmap (开发路线图)](docs/开发路线图.md) |
| Personal design drafts | [New weapons (新武器设计)](docs/我自己的设计/新武器设计.md) · [Permanent stats (永久属性设计)](docs/我自己的设计/永久属性设计.md) |

Preview screenshots: [docs/预览](docs/预览).

## License

[MIT](LICENSE)
