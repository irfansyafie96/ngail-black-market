# Tech Context — Ngail: Black Market

## Stack
- **Engine:** Roblox Studio (Luau).
- **Project sync:** Rojo. `default.project.json` maps:
  - `src/shared` -> `ReplicatedStorage.Shared`
  - `src/server` -> `ServerScriptService.Server`
  - `src/client` -> `StarterPlayer.StarterPlayerScripts.Client`
- **Version control:** GitHub (`ngail-black-market`) + Studio Cloud save.

## Layout
```
.ai/memory-bank/        Memory Bank docs
default.project.json    Rojo project file
src/shared/             Shared modules (Network, FishConfig, GearConfig)
src/server/             Server scripts/modules (empty, Phase 1+)
src/client/             Client scripts/modules (empty, Phase 1+)
```

## Constraints
- Roblox limits: RemoteEvent payloads should stay small; `DataChanged` sends a snapshot of `PlayerData` (small by design).
- DataStore size/value limits apply; `PlayerData` must stay compact and JSON-safe (no Color3/Vector3 in saved data; `Cooler` entries are plain numbers/strings).
- Mobile-first controls and UI.
- Static map parts must be `Anchored = true`.

## Dependencies
- Rojo CLI (not yet confirmed installed locally).
- No external packages; everything is standard Roblox APIs + Luau.

## Tool patterns
- Roblox Studio MCP is connected (device `PJNBIrfanSyafie`, current place "Place1", Edit mode). Use it to inspect or edit the place.
- Read all Memory Bank files at the start of each task.
- Keep fish/gear numbers inside config modules only; do not hardcode stats in services or UI.
- Placeholder files: `src/server/.gitkeep` and `src/client/.gitkeep` keep the Rojo paths valid until real scripts exist.

## Notes
- `Network.Init()` is a helper for the server; it creates `ReplicatedStorage.Remotes` and instances from `Network.Remotes`. It is not called anywhere yet.
- Workspace currently holds only default objects (Camera, Baseplate, Terrain, SpawnLocation).
