local KolamStateUtils = require("KolamStateUtils")

-- Bomb cooldown
check(KolamStateUtils.IsOnBombCooldown(100, 50) == true, "bomb cooldown active before end")
check(KolamStateUtils.IsOnBombCooldown(100, 100) == false, "bomb cooldown inactive at end")
check(KolamStateUtils.IsOnBombCooldown(100, 150) == false, "bomb cooldown inactive after end")
check(KolamStateUtils.GetBombCooldownEnd(10) == 70, "bomb cooldown end +60")

-- Spooked
check(KolamStateUtils.IsSpooked(100, 50) == true, "spooked active")
check(KolamStateUtils.IsSpooked(100, 150) == false, "spooked inactive")
check(KolamStateUtils.GetSpookedEnd(10) == 55, "spooked end +45")

-- Poisoned
check(KolamStateUtils.IsPoisoned(100, 50) == true, "poisoned active")
check(KolamStateUtils.IsPoisoned(100, 150) == false, "poisoned inactive")
check(KolamStateUtils.GetPoisonedEnd(10) == 55, "poisoned end +45")

-- Floating fish
check(KolamStateUtils.GetFloatingFishDespawn(10) == 22, "floating despawn +12")
check(KolamStateUtils.ClampFloatingFishCount(1) == 3, "clamp min")
check(KolamStateUtils.ClampFloatingFishCount(10) == 5, "clamp max")
check(KolamStateUtils.ClampFloatingFishCount(4) == 4, "clamp mid")
check(KolamStateUtils.RollFloatingFishCount() >= 3 and KolamStateUtils.RollFloatingFishCount() <= 5, "roll range")

-- Mutated
check(KolamStateUtils.GetMutatedValue(100) == 180, "mutated value 1.8x")
check(KolamStateUtils.RollMutated(false, 0.1) == false, "not poisoned no mutate")
check(KolamStateUtils.RollMutated(true, 0.1) == true, "poisoned low roll mutate")
check(KolamStateUtils.RollMutated(true, 0.9) == false, "poisoned high roll no mutate")

-- Spooked bite multiplier
check(KolamStateUtils.GetSpookedBiteMultiplier(true) == 1.25, "spooked bite multiplier")
check(KolamStateUtils.GetSpookedBiteMultiplier(false) == 1, "normal bite multiplier")

-- Proximity
check(KolamStateUtils.IsNearKolam({X=0,Y=0,Z=0}, {X=5,Y=0,Z=0}, 10) == true, "near kolam")
check(KolamStateUtils.IsNearKolam({X=0,Y=0,Z=0}, {X=50,Y=0,Z=0}, 10) == false, "far kolam")

-- Display name
check(KolamStateUtils.GetFishDisplayName("Ikan Toman", false) == "Ikan Toman", "normal name")
check(KolamStateUtils.GetFishDisplayName("Ikan Toman", true) == "[Mutated] Ikan Toman", "mutated name")