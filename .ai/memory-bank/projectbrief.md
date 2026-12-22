# Project Brief — Ngail: Black Market

## What this is
A Roblox multiplayer fishing game with a black-market economy. Players catch strange fish, pack them into a cooler box, and sell them for Cash to grow a shady fish-trading business.

## Core requirements
- **Server-authoritative:** `Cash`, fish catches, cooler grid placement, market sales, and gear purchases are validated only in `src/server/`.
- **Single source of truth for data:** Fish stats and shapes live in `src/shared/FishConfig.luau`. Rod, cooler box, and caravan tiers live in `src/shared/GearConfig.luau`. Every remote is declared in `src/shared/Network.luau`.
- **Mobile-first:** touch controls, readable small screens, short sessions.
- **Roblox + Rojo:** `src/server`, `src/client`, `src/shared`, synced with Rojo and saved to Studio Cloud.

## Game loop
1. Fish from a zone with the equipped rod (`DockPond` at the start).
2. Catch a fish; the server decides species, size, and value.
3. Place the fish into the equipped cooler box grid. Fish are Tetris shapes; they must fit without overlap.
4. Sell fish at the market or from the caravan for Cash.
5. Spend Cash on better rods (reach, reel speed, luck, zone access), bigger cooler boxes (4x3 -> 5x4 -> 6x5), and bigger caravans (more sale slots, better prices, faster buyers).
6. Repeat to unlock deeper zones (`DeepCreek`, `Swamp`, `HiddenCove`) and chase rare fish.

## Fishing zones
`DockPond`, `DeepCreek`, `Swamp`, `HiddenCove`. Zone events (explosives/poison) affect one zone for 60–90 seconds only.

## Scope for Phases 0–7
See `progress.md`. Phase 0 is the foundation only: docs, Rojo project, and shared config modules. No map, fishing scripts, or UI yet.

## Source of truth hierarchy
1. `projectbrief.md` (this file) — scope and loop.
2. `productContext.md` — feel and UX.
3. `systemPatterns.md` — architecture and contracts.
4. `techContext.md` — stack and constraints.
5. `activeContext.md` — current focus.
6. `progress.md` — status by phase.
