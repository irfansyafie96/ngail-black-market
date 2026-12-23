# Product Context — Ngail: Black Market

## Why it exists
Players like short, cozy, slightly creepy fishing loops and the satisfaction of packing a grid well. A black-market selling layer adds risk and progression: the fish are not just trophies, they are stock to move.

## Setting
Malaysia. Freshwater ponds and drains (`Kolam Parit`) lead to deep rivers (`Sungai Dalam`), then future mangrove and sea zones. Fish and zone names are authentic Malay (`Ikan Sepat`, `Ikan Haruan`, `Ikan Keli`, `Ikan Baung`, `Ikan Toman`). The tone is Malaysian night-dock noir: *Dredge* x kampung — warm lamp light, dark water, quiet river nights, shady buyers.

## Inspiration
**Dredge x Alice Greenfinger x Schedule 1**
- *Dredge*: moody fishing, strange fish, zone-based hazards and events.
- *Alice Greenfinger*: handcrafted, quirky, slightly eerie tone and character.
- *Schedule 1*: production and distribution loop, inventory packing, upgrades, shady customers.

## Player fantasy
Start with a bent wire rod and a rusty cooler. End with a caravan, a freezer full of rare fish, and a name in the black market.

## How it should feel
- **Cozy-creepy:** calm fishing moments, odd fish, dark corners. Not horror-gore.
- **Tactile packing:** placing fish into the cooler grid is a small puzzle. Rotation and fit matter.
- **Steady progress:** every session should afford a small upgrade.
- **Risk:** market prices and zone events make timing matter.

## UX goals (mobile-first)
- One thumb can fish: tap to cast, tap/hold to reel.
- Large touch targets (at least 44 px), no tiny buttons.
- Cooler grid readable at a glance: fish cells have distinct colors and border highlight on the selected piece.
- Short sell flow: select fish -> tap "Sell".
- Clear feedback for every server rejection (reason string -> readable message).
- Keep UI minimal: HUD shows Cash, equipped gear, current zone.

## Player problems solved
- "My inventory is boring": grid packing makes each catch a placement decision.
- "Selling is tedious": quick-sell slots and caravan automation.
- "Nothing to chase": zone unlocks, rare fish, gear tiers.

## World & Progression Direction (Phase 4B.3 & Phase 5+)
- **Phase 4B.3 (Low-Poly Malay *Kampung* Look):** Locked 16-color matte `SmoothPlastic` palette (zero noisy realism clash), coconut palms, banana clusters, *bunga raya* bushes, background *rumah kampung* silhouettes, organic overhanging pond banks with lily pads, *Schedule I*–style asphalt road with trimmed curbs, wooden footbridge trail to **`Sungai Dalam`**, and warm late-afternoon golden-hour lighting (`ClockTime = 16.2`).
- **Phase 5+ (Travel & Gear):** Purchasable caravan at **`KARAVAN PAK MAT`** to travel to new fishing spots (`Swamp`, `Hidden Cove`, etc.), paired with a simple kid-friendly **`GEAR` tab** covering `Joran` (rod), `Tali` (line), `Bait`, and `Vest`.
