# Project Brief — Ngail: Black Market

## What this is
A Roblox multiplayer fishing game with a black-market economy. Players catch strange fish, pack them into a cooler box, and sell them for Cash to grow a shady fish-trading business.

## Setting: Malaysia
**Ngail: Black Market** is set in Malaysia.
- **Realistic local habitats:** freshwater ponds and drains (`Kolam Parit`) -> deep rivers (`Sungai Dalam`) -> future mangrove and sea zones (`Swamp`, `Hidden Cove`).
- **Authentic Malay fish and zone names:** `Ikan Sepat`, `Ikan Haruan`, `Ikan Keli` (pond/drain), `Ikan Baung`, `Ikan Toman` (deep river). Zone display names: `Kolam Parit`, `Sungai Dalam`.
- **Tone:** Malaysian night-dock noir — *Dredge* x kampung. Warm lamp light on dark water, rusty stalls, quiet river sounds, shady buyers.

## Core requirements
- **Server-authoritative:** `Cash`, fish catches, cooler grid placement, market sales, and gear purchases are validated only in `src/server/`.
- **Single source of truth for data:** Fish stats and shapes live in `src/shared/FishConfig.luau`. Rod, cooler box, and caravan tiers live in `src/shared/GearConfig.luau`. Every remote is declared in `src/shared/Network.luau`.
- **Mobile-first:** touch controls, readable small screens, short sessions.
- **Roblox + Rojo:** `src/server`, `src/client`, `src/shared`, synced with Rojo and saved to Studio Cloud.

## Game loop
1. Fish from a zone with the equipped rod (`KolamParit` at the start).
2. Catch a fish; the server decides species, size, and value.
3. Place the fish into the equipped cooler box grid. Fish are Tetris shapes; they must fit without overlap.
4. Sell fish at the market or from the caravan for Cash.
5. Spend Cash on better rods (reach, reel speed, luck, zone access), bigger cooler boxes (6x4 -> 7x5 -> 8x6), and bigger caravans (more sale slots, better prices, faster buyers).
6. Repeat to unlock deeper zones (`SungaiDalam`, `Swamp`, `HiddenCove`) and chase rare fish.

## Fishing zones
| ZoneId | Display name | Habitat | Fish |
| --- | --- | --- | --- |
| `KolamParit` | Kolam Parit | Freshwater pond / drain | `ikan_sepat` (Ikan Sepat), `ikan_haruan` (Ikan Haruan), `ikan_keli` (Ikan Keli) |
| `SungaiDalam` | Sungai Dalam | Deep river | `ikan_baung` (Ikan Baung), `ikan_toman` (Ikan Toman), `ikan_patin` (Ikan Patin) |
| `Swamp` | Swamp | Mangrove (future) | - |
| `HiddenCove` | Hidden Cove | Sea cove (future) | `ikan_kelah` (Ikan Kelah) |

Zone events (explosives/poison) affect one zone for 60–90 seconds only. Fish ids are Malay snake_case (`ikan_sepat`, `ikan_haruan`, `ikan_keli`, `ikan_baung`, `ikan_toman`, `ikan_patin`, `ikan_kelah`); `name` is the Malay display name. Rarities: Common, Uncommon, Rare, Epic (Epic added for the Black Market distinct-wanted-species guarantee).

## Scope for Phases 0–7
See `progress.md`. Phase 0 is the foundation only: docs, Rojo project, and shared config modules. No map, fishing scripts, or UI yet.

## Source of truth hierarchy
1. `projectbrief.md` (this file) — scope and loop.
2. `productContext.md` — feel and UX.
3. `systemPatterns.md` — architecture and contracts.
4. `techContext.md` — stack and constraints.
5. `activeContext.md` — current focus.
6. `progress.md` — status by phase.
