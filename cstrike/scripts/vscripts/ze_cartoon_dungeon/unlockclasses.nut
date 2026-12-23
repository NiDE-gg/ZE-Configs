// =============================================================================
// unlockclasses.nut - the classes only an achievement unlocks (round 24 - the user: "these are only unlockable via
// achievements"). Included by mapmanager.nut after achievements.nut. Each has `unlock` = the achievement that gives it
// (classes.nut RoleUnlocked: random picks, preferences and the class menu leave a locked one out).
//
//   PALADIN      (Marathon Champion)  (round 26 - the user: "a tank and a healer at the same time ... a cleric and a tank
//                ... that smites and burns skeletons ... a really strong model and that has a lot of abilities as he is a
//                reward for completing marathon mode") 200 health, 30% less from zombie abilities / skeletons / bosses.
//                SMITE (left click): every blow of his on a skeleton is x2.5 and sets it burning (skeleton bosses x1.25).
//                Right click - CONSECRATE: holy ground - zombies in it burn and slow, skeletons burn hard, humans heal.
//                R - LAY ON HANDS: the human in his sights (or himself) healed 50, slows and frostbite gone, 1.5s immune (b1: was 70, 2s).
//                Shift + E - DIVINE SHIELD: 3s untouchable (b1: was 4s) (no damage - no infection), zombies round him thrown back.
//                Devotion Aura: humans near him take 15% less damage from zombie abilities, skeletons and bosses.
//   DRUID        (Dungeon Conqueror)  Thorn Bolt (aimed). Right click - ENTANGLING ROOTS: the zombie in the crosshair is
//                rooted. (Her animal forms - bear, wolf, eagle - come with their models.)
//   BLACK KNIGHT (Dark No More)       the boss, human-sized. Dark Cleave. Right click - DREAD CHARGE (a shield charge).
//                Dark Armour: 20% less damage from zombie abilities, skeletons and bosses.
//   ENGINEER     (Scrap Metal)        Wrench. Right click - DEPLOY TURRET: it shoots the nearest zombie - (round 43g) or
//                                     what he aims at, if it can; skeletons, bosses, the Hall's dummies too. (round 43h) It
//                                     stays until he picks it up or zombies break it; the cooldown starts when it's lost.
//                Shift + E by it: picked up - placed again at once; from afar: recalled (its cooldown runs on).
//                R - TELEPORTER (round 40): an entrance, then an exit - humans who step on the entrance come out at the exit.
//   CAVEMAN      (Thaw)               Club Bonk - a huge knockback. Right click - BOULDER: lobbed; where it lands zombies
//                are stunned and thrown. Thick Skull: slows on him last half as long.
//   WAND WITCH   (Secret Keeper)      (round 45) a support: Sparkle Bolt; Right click - BUBBLE (the next zombie hit does
//                                     nothing); R - SPARKLE BURST (heal round her); Shift + E - STARLIGHT (+15% damage and
//                                     speed round her). Fairy Dust: humans near her regenerate. See WAND WITCH below.
//   TIEFLING     (Demonbane)          Hellfire Slash - sets zombies alight. Right click - INFERNAL LEAP (a leap slam,
//                bursting into fire). Hellborn: zombies close to her burn.
//   WEREWOLF     (Bone Collector)     a ZOMBIE - fast claws. Right click - HOWL: zombies round him run faster for a
//                while. Bloodlust: faster for a moment after each human he infects.
//   WRAITH       (Grim Reaper)        a ZOMBIE (round 35 - the user's own design, wraith_build.py: a hooded, floating reaper
//                with a scythe and a soul lantern). REAP: a wide scythe sweep. Right click - SOUL CHAINS: the human in its
//                sights held fast. Shift + E - PHASE: see-through, faster, no knockback. Reaper's Toll: each infection
//                brings Soul Chains back sooner. Drift: it floats (hold Space in the air).
//   SPIDER       (Broodbane)          a ZOMBIE (round 46 - the user: the secret Broodmother "could reward a new spider character for
//                the zombies"; npc_models/spider_build.py - her design, small, green-black). FANG BITE: a quick bite.
//                Right click - WEB SHOT: the human in its sights webbed - held almost still, no jumping, 2s (no damage).
//                Hunter's Rush: faster for a moment after each human it infects. Wall Climb: walk into a wall to climb it
//                (movement.nut SpiderClimb). Shift + E - WEB LINE: a web to where it aims - pulled up there (SpiderWeb).
// =============================================================================

local anims = { idleAnim = "idle_a", walkAnim = "walking_a", runAnim = "running_a", airAnim = "jump_idle", landAnim = "jump_land", attackAnim = "throw",
                duckOffset = 0.0, viewOffset = 10.0 }
local function WithAnims(t) { foreach (k, v in anims) if (!(k in t)) t[k] <- v; return t }

// ------------------------------------------------------------------------------------------------- PALADIN
DungeonCartoon.Models.human_paladin <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_paladin.mdl"
    unlock         = "marathon"
    jumpVelocity   = 300.0
    speedMultiplier = 0.93
    displayName    = "Paladin"
    pushBack       = 500.0
    chatColor      = "FFF59D"
    attackName     = "Smite"
    attackDesc     = "a hammer blow - x2.5 on skeletons, and they burn"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Devotion Aura"
    passiveDesc    = "humans near you take 15% less damage from zombie abilities, skeletons and bosses; your blows burn skeletons (x2.5)"
    passive        = { type = "devotion", radius = 300.0, mult = 0.85 }
    movementName   = "Steadfast"
    movementDesc   = "keep moving to build up to +15% speed - at full speed, slows can't hold you"   // (round 42 - the user: it barely did anything)
    movement       = { type = "momentum", rampTime = 2.0, max = 0.15, minSpeed = 150.0, sparks = true, steady = true }
    abilityDamageTaken = 0.8   // (b1 - the user: "nerf the Paladin, he's too strong overall - but not super weak") was 0.7 (the Knight's 0.75)
    undeadMult     = 2.5    // (round 26 - SMITE: x on everything he does to a skeleton, and it burns - summons.nut DamageSummon)
    undeadBossMult = 1.25   // (...the skeleton bosses: the Colossus, the Headsman, the Warlord)
    attackType     = "melee"
    attackDamage   = 30.0   // (b1 - the user: "nerf the Paladin, he's too strong overall - but not super weak") was 36 / 1.7s - the Knight's 30 / 1.8s
    attackCooldown = 1.8
    attackDistance = 320.0   // (round 48: +15% - was 280)
    attackRadius   = 62.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 160.0   // (b1 - the user: "nerf the Paladin, he's too strong overall - but not super weak") was 200 (Knight 125, Black Knight 135)
    maxCount       = 2

    // Right click: holy ground at his feet.
    secondaryType     = "consecrate"
    secondaryName     = "Consecrate"
    secondaryDesc     = "holy ground round your feet for 6s - zombies in it burn and slow, skeletons burn hard, humans in it heal"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 30.0   // (b1 - the user: "nerf the Paladin, he's too strong overall - but not super weak") was 26; its heal 3 -> 2 a tick
    secondaryAnim     = "use_item"
    special = { radius = 230.0, time = 6.0, tick = 0.5, damage = 4.0, npcDamage = 20.0, slow = 0.6, heal = 2.0,
                color = "255 225 120", particle = "druid_tranquility" }

    // R: Lay on Hands (no firebomb). Shift + E: Divine Shield.
    rAbility  = "lay_on_hands"
    rName     = "Lay on Hands"
    rDesc     = "the human in your sights (or you) healed 50, slows and frostbite gone, 1.5s immune"
    rCooldown = 50.0   // (b1 - the user: "nerf the Paladin, he's too strong overall - but not super weak") was 40, heal 70, 2s immune
    layOnHands = { range = 500.0, heal = 50.0, immune = 1.5, color = "255 215 90", particle = "druid_tranquility" }
    commandKey = "PaladinShield"
    modeHint   = "Shift + E: Divine Shield - 3s untouchable (not even infection), zombies round you thrown back (60s)"
    divineShield = { time = 3.0, cooldown = 60.0,   // (b1: was 4s / 50s)
                      radius = 220.0, push = 520.0, color = "255 225 120" }
})

// ------------------------------------------------------------------------------------------------- DRUID
DungeonCartoon.Models.human_druid <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_druid.mdl"
    unlock         = "conqueror"
    jumpVelocity   = 300.0
    displayName    = "Druid"
    chatColor      = "A5D6A7"
    attackName     = "Thorn Bolt"
    attackDesc     = "a thorn bolt where you aim"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Wild Growth"
    passiveDesc    = "humans right next to you regain 2 health a second"
    passive        = { type = "blessed_aura", radius = 160.0, amount = 2, interval = 1.0 }
    passiveFx      = { particle = "tsunade_heal_icon", time = 0.2 }
    movementName   = "Leaf Drift"
    movementDesc   = "hold Space in the air to float (up to 2s, then 6s to recharge)"
    movement       = { type = "hover", time = 2.0, cooldown = 6.0, particle = "vorti3" }
    attackType     = "projectile"
    attackDamage   = 14.0
    attackCooldown = 1.4
    attackRadius   = 30.0
    attackRange    = 1100.0
    projectileSpeed       = 1300.0
    projectileLifetime    = 2.0
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.3
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "120 220 90"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxCount       = 2

    // Right click: roots the zombie in the crosshair.
    secondaryType     = "roots"
    secondaryName     = "Entangling Roots"
    secondaryDesc     = "roots the zombie in your crosshair to the spot"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 14.0
    secondaryAnim     = "use_item"
    special = { range = 950.0, time = 1.6, damage = 6.0, particle = "poison_impact", color = "90 200 70" }
})

// ------------------------------------------------------------------------------------------------- BLACK KNIGHT
DungeonCartoon.Models.human_black_knight <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_black_knight.mdl"
    unlock         = "boss_knight"
    jumpVelocity   = 290.0
    speedMultiplier = 0.92
    displayName    = "Black Knight"
    pushBack       = 470.0
    chatColor      = "9575CD"
    attackName     = "Dark Cleave"
    attackDesc     = "a slow, heavy cleave"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Dark Armour"
    passiveDesc    = "20% less damage from zombie abilities, skeletons and bosses"
    abilityDamageTaken = 0.8
    passiveFx      = { sparks = true, gap = 0.2 }
    // (round 47 - the user: Dread Landing "makes 0 sense - change it for something else that works with his kit") a tank
    // in plate who doesn't get moved: zombie slows on him last half as long, their pushes move him half as far - always on
    movementName   = "Iron Stride"
    movementDesc   = "always on: zombie slows on you last half as long, and their pushes move you only half as far"
    movement       = { type = "shamble" }
    slowTimeMult   = 0.5
    knockbackTaken = 0.5
    attackType     = "melee"
    attackDamage   = 34.0
    attackCooldown = 2.0
    attackDistance = 320.0   // (round 48: +15% - was 280)
    attackRadius   = 58.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 135.0
    maxCount       = 3

    secondaryType     = "shield_charge"
    secondaryName     = "Dread Charge"
    secondaryDesc     = "charge forward behind your shield, bowling zombies over; no damage to you for 3s"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 18.0
    special = { speed = 820.0, duration = 0.45, reach = 85.0, width = 50.0, height = 100.0, damage = 24.0, knockback = 480.0, immuneTime = 3.0,
                startParticle = "dc_dust_puff", hitParticle = "sword_impact" }
})

// ------------------------------------------------------------------------------------------------- ENGINEER
DungeonCartoon.Models.human_engineer <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_engineer.mdl"
    unlock         = "boss_clanker"
    jumpVelocity   = 300.0
    displayName    = "Engineer"
    pushBack       = 400.0
    chatColor      = "FFB74D"
    attackName     = "Wrench"
    attackDesc     = "a wrench swing - each hit takes time off your turret's cooldown"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Tinkerer"
    passiveDesc    = "a hit with the wrench takes 1s off the turret's cooldown"
    tinker         = 1.0
    attackType     = "melee"
    attackDamage   = 24.0
    attackCooldown = 1.5
    attackDistance = 295.0   // (round 48: +15% - was 255)
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 110.0
    maxCount       = 2

    secondaryType     = "turret"
    secondaryName     = "Deploy Turret"
    secondaryDesc     = "set down a turret - it stays until you pick it up or zombies break it; it shoots what you aim at, else the nearest enemy"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 35.0
    secondaryAnim     = "use_item"
    // (round 43g - the user: "target target dummies and have a way to control who the turret shoots at") aimRange: how
    // far he can point it at something - it still shoots only what's within its own `range` and in its sight
    // (round 43h) it stays out until picked up or broken: `tough` x a breakable's health (breakables.nut - one zombie alone
    // needs ~3s x this), `label` on its health bar; the cooldown starts when it's lost
    special = { every = 0.7, range = 700.0, aimRange = 2500.0, damage = 9.0, npcDamage = 14.0, place = 90.0, pickRange = 200.0,
                tough = 2.5, label = "Turret", breakName = "dc_break_zombies_turret",
                model = "models/dungeon_cartoon_models/characters/engineer_turret.mdl", color = "255 200 120",
                // (round 47 - the user: "the turret spins / faces the direction it's shooting") turn: degrees a second it
                // turns at; yawOffset: 0 - in its idle pose (what the game draws: the sequence turns the mesh) its barrels
                // point along +X (claude_tools: turret_posed.py measured it - the round's +90 / -90 were both off); scan: how
                // far it sweeps either way, and how fast, with nothing to shoot
                turn = 600.0, yawOffset = 0.0, scan = 35.0, scanSpeed = 0.7,
                // (round 47 - the user: "the shooting should come from the holes" / a screenshot: from the barrels' ends)
                // its barrels' muzzles from its middle (40 up): this far ahead, this far either side (the two in turn), this
                // much up - the posed tips: 26.5 ahead, ~7.3 aside, 44.3 up
                muzzle = [28.0, 7.3, 4.3] }
    modeHint = "Shift + E by your turret: pick it up (place it again at once) - from afar: recall it (its cooldown starts)"
    commandKey = "EngineerPickup"   // (core.nut: Shift + E)

    // R: the Teleporter (round 40 - the user: instead of the Spring Boots; on R instead of his firebomb)
    rAbility  = "teleporter"
    rName     = "Teleporter"
    rCooldown = 20.0
    rDesc     = "R: an entrance at your feet, R again: its exit - humans who step on the entrance come out at the exit"
    // (round 43g - the user: its pads sat a bit below the floor: the floor props stand up to ~7 over the ground he stands
    // on - `lift` the pad over it, as the area marks are)
    teleporter = { life = 60.0, cooldown = 20.0, packCooldown = 8.0, minGap = 320.0, radius = 46.0, again = 2.0, sabotage = 1.5, lift = 6.0,
                   // (round 47 - the user: "still really bad - a model like the one from TF2"): teleporter.mdl
                   // (claude_tools/teleporter_build.py) - skin 0 blue entrance, 1 orange exit; "spin" once linked
                   model = "models/dungeon_cartoon_models/fx/teleporter.mdl", scale = 1.0,
                   // (round 47 - the user: "an aura like Portal has" / "a portal sound, only played on the client
                   // itself") linked: the model's aura bodygroup (light columns, a swirl, a halo); the teleported human
                   // alone hears `sound` (claude_tools/teleport_sound_build.py)
                   auraBody = 1, sound = "dungeon_cartoon/sfx/teleport_portal.wav", soundVolume = 0.8,
                   inColor = "90 170 255", outColor = "255 150 60" }
})

// ------------------------------------------------------------------------------------------------- CAVEMAN
DungeonCartoon.Models.human_caveman <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_caveman.mdl"
    unlock         = "boss_frost"
    jumpVelocity   = 300.0
    speedMultiplier = 0.95
    displayName    = "Caveman"
    pushBack       = 620.0   // a club: the biggest shove
    chatColor      = "BCAAA4"
    attackName     = "Club Bonk"
    attackDesc     = "a club swing with a huge knockback"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Thick Skull"
    passiveDesc    = "slows on you last half as long"
    passive        = { type = "thick_skull", mult = 0.5 }
    movementName   = "Club Vault"
    movementDesc   = "jump while crouching to vault up and forward on your club"
    movement       = { type = "pole_vault", cooldown = 8.0, forward = 400.0, up = 380.0, particle = "dc_dust_puff" }
    attackType     = "melee"
    attackDamage   = 36.0
    attackCooldown = 2.1
    attackDistance = 310.0   // (round 48: +15% - was 270)
    attackRadius   = 56.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 125.0
    maxCount       = 3

    secondaryType     = "boulder"
    secondaryName     = "Boulder"
    secondaryDesc     = "lob a boulder - where it lands zombies are stunned and thrown"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 20.0
    secondaryAnim     = "throw"
    special = { speed = 900.0, up = 260.0, gravity = 800.0, maxTime = 2.5, radius = 150.0, damage = 25.0, npcDamage = 60.0, stun = 1.2,
                push = 420.0, model = "models/dungeon_cartoon_models/dungeon/rocks.mdl", particle = "dc_dust_burst" }
})

// ------------------------------------------------------------------------------------------------- TIEFLING
DungeonCartoon.Models.human_tiefling <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_tiefling.mdl"
    unlock         = "boss_demon"   // (round 40 - the user: Demonbane, the Demon Lord's; was Grand Tour - its old owners keep her: AchKeeps)
    jumpVelocity   = 310.0
    speedMultiplier = 1.03
    displayName    = "Tiefling"
    pushBack       = 400.0
    chatColor      = "EF5350"
    attackName     = "Hellfire Slash"
    attackDesc     = "a fiery slash that sets zombies alight"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Hellborn"
    passiveDesc    = "zombies close to you catch fire"
    passive        = { type = "hellborn", radius = 320.0, every = 2.0, burn = 2.0 }   // (round 47 - the user: "much larger" - was 140)
    movementName   = "Devil's Leap"
    movementDesc   = "jump again in the air"
    doubleJump     = true
    attackType     = "melee"
    attackDamage   = 28.0
    attackCooldown = 1.4
    attackDistance = 305.0   // (round 48: +15% - was 265)
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.2
    meleeBurn      = 3          // (core.nut: a hit sets the zombie alight this long)
    maxHealth      = 105.0
    maxCount       = 2

    secondaryType     = "leap_slam"
    secondaryName     = "Infernal Leap"
    secondaryDesc     = "leap where you aim and land in a burst of fire"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 22.0
    special = { forwardSpeed = 560.0, upSpeed = 520.0, minAir = 0.2, maxAir = 3.0, immuneTime = 3.0, radius = 220.0, height = 120.0, damage = 30.0,
                slowMultiplier = 0.6, slowDuration = 2.0, pop = 240.0, particle = "fireball_impact" }
})

// ------------------------------------------------------------------------------------------------- WEREWOLF (zombie)
DungeonCartoon.Models.zombie_werewolf <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/werewolf_bare.mdl"   // (round 46 - the user: no red t-shirt - werewolf_bare.py)
    unlock         = "bonecollector"
    jumpVelocity   = 330.0
    speedMultiplier = 1.06
    displayName    = "Werewolf"
    chatColor      = "90A4AE"
    attackName     = "Claws"
    attackDesc     = "quick claws"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Bloodlust"
    passiveDesc    = "after each human you infect: 25% faster for 4s"
    passive        = { type = "bloodlust", speed = 1.25, time = 4.0 }
    movementName   = "Wolf Bound"
    movementDesc   = "jump again in the air"
    doubleJump     = true
    attackType     = "melee"
    attackDamage   = 20.0
    attackCooldown = 0.8
    attackDistance = 190.0
    attackRadius   = 42.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxCount       = 3

    secondaryType     = "howl"
    secondaryName     = "Howl"
    secondaryDesc     = "every zombie near you runs faster for a while"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 25.0
    secondaryAnim     = "use_item"
    special = { radius = 520.0, speed = 1.3, time = 5.0, particle = "shockwave" }
})

// ------------------------------------------------------------------------------------------------- WRAITH (zombie)
// (round 35) Its model hovers - the robe's hem off the floor, spirit trails under it. (Round 36: in Characters.blend on the
// medium rig - wraith_parts.py / chars_add_wraith.py - its scythe and lantern on the hand slots like every weapon; its own
// float animations for standing, moving and jumping - wraith_anims.py - the attacks the shared ones.) Its two skins are the
// zombies' red / blue (wraith / wraith_b).
DungeonCartoon.Models.zombie_wraith <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/wraith.mdl"
    unlock         = "reaper"
    jumpVelocity   = 300.0
    displayName    = "Wraith"
    chatColor      = "80DEEA"
    attackName     = "Reap"
    attackDesc     = "a wide scythe sweep with a long reach"
    passiveName    = "Reaper's Toll"
    passiveDesc    = "each human you infect: Soul Chains ready 8s sooner"
    passive        = { type = "reapers_toll", cut = 8.0 }
    movementName   = "Drift"
    movementDesc   = "you float: you drift down slowly (never any fall damage); hold Space in the air to hover (3s, then 5s to recharge)"
    movement       = { type = "hover", time = 3.0, cooldown = 5.0, particle = "vorti3", slowFall = 170.0 }   // (round 36: it floats - movement.nut)
    attackType     = "melee"
    attackDamage   = 20.0
    attackCooldown = 1.1
    attackDistance = 230.0
    attackRadius   = 56.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxCount       = 3

    // Right click: the spectral chain thrown at the human in its sights.
    secondaryType     = "soul_chains"
    secondaryName     = "Soul Chains"
    secondaryDesc     = "chains the human in your sights - held almost still and no jumping for 1.5s"
    secondaryCooldown = 20.0
    secondaryAnim     = "use_item"
    special = { range = 750.0, time = 1.5, slow = 0.15, color = "120 230 230" }

    // Shift + E: Phase.
    commandKey = "WraithPhase"
    modeHint   = "Shift + E: Phase - 3s see-through and 30% faster, no knockback (30s)"
    phase      = { time = 3.0, cooldown = 30.0, speed = 1.3, alpha = 90, particle = "vorti3" }
})

// ------------------------------------------------------------------------------------------------- SPIDER (zombie)
// (round 46) the Broodmother's brood: low, wide and quick - its own sequences (spider_build.py class_anims)
DungeonCartoon.Models.zombie_spider <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/zombie_spider.mdl"
    unlock         = "boss_broodmother"
    noSkinSets     = true
    idleAnim = "idle", walkAnim = "walk", runAnim = "run", airAnim = "jump_idle", landAnim = "jump_land", attackAnim = "bite"
    jumpVelocity   = 320.0
    speedMultiplier = 1.08
    displayName    = "Spider"
    chatColor      = "9CCC65"
    attackName     = "Fang Bite"
    attackDesc     = "a quick bite"
    passiveName    = "Hunter's Rush"
    passiveDesc    = "after each human you infect: 20% faster for 4s"
    passive        = { type = "bloodlust", speed = 1.2, time = 4.0 }
    movementName   = "Wall Climb"
    movementDesc   = "walk into a wall to climb it - W up, S down, A / D sideways, let go to cling, Space to leap off; you never take fall damage"
    // (round 47 - the user: "wall climb works super bad - make it a lot better") it holds the wall's face, not the view:
    // side (A / D), down (S), roof (a ceiling this close over its head stops it going up); longer (time 4)
    // (round 47 - the user: "always climb, no limit") time 0: no limit on the climb
    movement       = { type = "wall_climb", time = 0.0, speed = 230.0, slide = 40.0, down = 260.0, side = 170.0, roof = 14.0, reach = 34.0,
                       leap = 360.0, leapUp = 270.0, over = 220.0, overUp = 250.0, slowFall = 560.0, check = 10.0, resend = 60.0 }   // (round 46: movement.nut SpiderClimb - slowFall: no fall damage)
    attackType     = "melee"
    attackDamage   = 18.0
    attackCooldown = 0.7
    attackDistance = 180.0
    attackRadius   = 40.0
    attackHeight   = 70.0
    attackDuration = 0.15
    maxCount       = 2     // (round 46 - the user: max 2)

    // Right click: web the human in its sights.
    secondaryType     = "web_shot"
    secondaryName     = "Web Shot"
    secondaryDesc     = "webs the human in your sights - held almost still and no jumping for 2s"
    secondaryCooldown = 18.0
    secondaryAnim     = "spit"
    special = { range = 850.0, time = 2.0, slow = 0.2, color = "230 240 225" }

    // Shift + E: Web Line - a web to where it aims (a wall, a ledge, the ceiling), pulled up to it.
    commandKey = "SpiderWeb"
    modeHint   = "Shift + E: Web Line - zip up to where you aim, then climb on (10s)"
    webLine    = { range = 1000.0, speed = 950.0, time = 1.3, near = 60.0, cooldown = 10.0, color = "235 245 230" }
})

// ------------------------------------------------------------------------------------------------- (round 47) THE SECRET BOSSES' CLASSES
// (the user: "Go ahead and build them") each secret boss, small, a zombie - npc_models/secret_export.py's class models (their own
// sequences: idle walk run jump_idle jump_land swing cast death death_pose; the Mimic's shut). Every special NO damage (any damaging
// zombie hit infects) - they hold, pull, slow.
local secretAnims = { idleAnim = "idle", walkAnim = "walk", runAnim = "run", airAnim = "jump_idle", landAnim = "jump_land", attackAnim = "swing" }
local function SecretClass(t) { foreach (k, v in secretAnims) if (!(k in t)) t[k] <- v; t.noSkinSets <- true; t.maxCount <- 2; t.secondaryAnim <- "cast"; return WithAnims(t) }

// MIMIC (Fool's Gold - the Mimic King): a chest on legs. Shut Tight: sit still as a chest; Tongue Lash holds a human fast.
DungeonCartoon.Models.zombie_mimic <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_mimic.mdl"
    unlock         = "boss_mimic_king"
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Mimic"
    chatColor      = "FFCD6E"
    attackName     = "Chomp"
    attackDesc     = "a snapping bite"
    passiveName    = "Lurker"
    passiveDesc    = "your first bite after 5s without attacking deals double damage"
    passive        = { type = "ambush", idle = 5.0, multiplier = 2.0 }
    movementName   = "Shut Tight"
    movementDesc   = "press R to shut your lid and sit still - just a treasure chest - R again to spring out"
    movement       = { type = "play_dead", cooldown = 12.0, time = 8.0, minTime = 0.5, getUp = 0.4, deathAnim = "shut", deathPoseAnim = "shut",
                       playMsg = "Shut tight - just a treasure chest... R to spring out" }
    attackType     = "melee"
    attackDamage   = 20.0
    attackCooldown = 0.9
    attackDistance = 190.0
    attackRadius   = 46.0
    attackHeight   = 70.0
    attackDuration = 0.15
    secondaryType     = "treasure_trap"
    secondaryName     = "Treasure Trap"
    secondaryDesc     = "set a fake treasure chest at your feet (20s) - the first human who comes near it is snapped up: thrown into the air and dragged to it (no damage)"
    secondaryCooldown = 20.0
    special = { life = 20.0, radius = 90.0, toss = 420.0, pull = 300.0, model = "models/dungeon_cartoon_models/dungeon/chest_gold.mdl", color = "255 205 110" }
})

// DROWNED (High Tide - the Drowned Lich): it floats. Undertow drags a human toward it.
DungeonCartoon.Models.zombie_drowned <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_drowned.mdl"
    unlock         = "boss_drowned_lich"
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Drowned"
    chatColor      = "5AE6D2"
    attackName     = "Trident"
    attackDesc     = "a long thrust of the trident"
    passiveName    = "Waterlogged"
    passiveDesc    = "slows on you last half as long"
    passive        = { type = "thick_skull", mult = 0.5 }
    movementName   = "Float"
    movementDesc   = "you drift down slowly (no fall damage); hold Space in the air to float (2.5s, then 5s to recharge)"
    movement       = { type = "hover", time = 2.5, cooldown = 5.0, particle = "vorti3", slowFall = 200.0 }
    attackType     = "melee"
    attackDamage   = 19.0
    attackCooldown = 1.1
    attackDistance = 240.0
    attackRadius   = 44.0
    attackHeight   = 80.0
    attackDuration = 0.18
    secondaryType     = "whirlpool"
    secondaryName     = "Whirlpool"
    secondaryDesc     = "a whirlpool where you aim (3s) - humans in it are dragged toward its middle (no damage)"
    secondaryCooldown = 40.0   // (2026-10-25 - the user: "Increase the CD from the lich from 20 seconds to like 40" - the Drowned's Whirlpool)
    special = { range = 700.0, radius = 260.0, time = 3.0, pull = 300.0, lift = 70.0, grip = 0.65, color = "90 230 210", particle = "frostbolt_impact" }   // (round 47: pull 220 -> 300, lift: standing ones too)
})

// HOLLOW (Soulbreaker - the Hollow Knight): empty armour - heavy, hard to push. Ground Slam throws humans up; Soul Phase.
DungeonCartoon.Models.zombie_hollow <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_hollow.mdl"
    unlock         = "boss_hollow_knight"
    jumpVelocity   = 290.0
    displayName    = "Hollow"
    chatColor      = "AA82FF"
    attackName     = "Soul Cleave"
    attackDesc     = "a wide, long greatsword sweep"
    passiveName    = "Bloodlust"
    passiveDesc    = "after each human you infect: 20% faster for 4s"
    passive        = { type = "bloodlust", speed = 1.2, time = 4.0 }
    movementName   = "Hollow Plate"
    movementDesc   = "5% slower, but pushes move you 35% less"
    movement       = { type = "shamble" }
    speedMultiplier = 0.95
    knockbackTaken = 0.65
    attackType     = "melee"
    attackDamage   = 22.0
    attackCooldown = 1.25
    attackDistance = 250.0
    attackRadius   = 58.0
    attackHeight   = 85.0
    attackDuration = 0.2
    secondaryType     = "soul_dash"
    secondaryName     = "Soul Dash"
    secondaryDesc     = "dash forward through anyone in your way - humans you pass are shoved aside (no damage)"
    secondaryCooldown = 14.0
    special = { speed = 1100.0, time = 0.45, radius = 70.0, shove = 450.0, particle = "vorti1" }
    commandKey = "WraithPhase"
    modeHint   = "Shift + E: Soul Phase - 3s see-through and 30% faster, no knockback (30s)"
    phase      = { time = 3.0, cooldown = 30.0, speed = 1.3, alpha = 90, particle = "vorti3" }
})

// EMBER CRAWLER (Wyrmslayer - the Ember Wyrm): a little lava serpent - it builds speed, and lunges.
DungeonCartoon.Models.zombie_ember <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_ember.mdl"
    unlock         = "boss_ember_wyrm"
    jumpVelocity   = 300.0
    speedMultiplier = 1.03
    displayName    = "Ember Crawler"
    chatColor      = "FF8C32"
    attackName     = "Searing Bite"
    attackDesc     = "a fast bite"
    passiveName    = "Bloodlust"
    passiveDesc    = "after each human you infect: 20% faster for 4s"
    passive        = { type = "bloodlust", speed = 1.2, time = 4.0 }
    movementName   = "Slither"
    movementDesc   = "keep moving to build up to +15% speed"
    movement       = { type = "momentum", rampTime = 3.0, max = 0.15, minSpeed = 140.0, sparks = false }
    attackType     = "melee"
    attackDamage   = 18.0
    attackCooldown = 0.8
    attackDistance = 190.0
    attackRadius   = 42.0
    attackHeight   = 70.0
    attackDuration = 0.15
    secondaryType     = "burrow"
    secondaryName     = "Burrow"
    secondaryDesc     = "dive under the floor for 2.5s - unseen and 30% faster, no attacks - then burst out: humans round you are thrown into the air (no damage)"
    secondaryCooldown = 18.0
    special = { time = 2.5, speed = 1.3, radius = 200.0, pop = 380.0, particle = "dc_dust_burst" }
})

// ICE WRAITH (Thaw - the Frost Witch): she glides; Frost Bind freezes a human in place.
DungeonCartoon.Models.zombie_icewraith <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_icewraith.mdl"
    unlock         = "boss_frost_witch"
    jumpVelocity   = 300.0
    speedMultiplier = 1.02
    displayName    = "Ice Wraith"
    chatColor      = "A0DCFF"
    attackName     = "Frost Claw"
    attackDesc     = "a sweep of the ice staff"
    passiveName    = "Cold Blood"
    passiveDesc    = "slows on you last half as long"
    passive        = { type = "thick_skull", mult = 0.5 }
    movementName   = "Glide"
    movementDesc   = "you drift down slowly (no fall damage); hold Space in the air to glide (3s, then 5s to recharge)"
    movement       = { type = "hover", time = 3.0, cooldown = 5.0, particle = "vorti3", slowFall = 180.0 }
    attackType     = "melee"
    attackDamage   = 19.0
    attackCooldown = 1.0
    attackDistance = 220.0
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.18
    secondaryType     = "ice_wall"
    secondaryName     = "Ice Wall"
    secondaryDesc     = "raise a wall of ice across where you aim (4s) - it blocks the way"
    secondaryCooldown = 22.0
    special = { range = 600.0, count = 3, spacing = 70.0, life = 4.0, model = "models/dungeon_cartoon_models/dungeon/th_ice_crystals.mdl", scale = 1.6 }
})

// SNOWBEAST (Meltdown - the Snowbeast, b1): a big lump of packed snow, empty-pawed (2026-12-12: no candy shiv - it throws snowballs) - slow to push about.
// Snowball: a snowball where it aims - the humans it splashes are slowed and shoved back (no damage).
DungeonCartoon.Models.zombie_snowbeast <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_snowbeast.mdl"
    unlock         = "boss_snowbeast"
    jumpVelocity   = 290.0
    displayName    = "Snowbeast"
    chatColor      = "C8EBFF"
    attackName     = "Snow Swipe"   // (2026-12-10 - the user: snowballs, not the candy cane - its left click stays a hit: it infects)
    attackDesc     = "a long swipe of a snowy paw"
    passiveName    = "Packed Snow"
    passiveDesc    = "slows on you last half as long"
    passive        = { type = "thick_skull", mult = 0.5 }
    movementName   = "Heavy Snow"
    movementDesc   = "5% slower, but pushes move you 30% less"
    movement       = { type = "shamble" }
    speedMultiplier = 0.95
    knockbackTaken = 0.7
    attackType     = "melee"
    attackDamage   = 21.0
    attackCooldown = 1.15
    attackDistance = 235.0
    attackRadius   = 48.0
    attackHeight   = 80.0
    attackDuration = 0.18
    secondaryType     = "snowball"
    secondaryName     = "Snowball"
    secondaryDesc     = "throw a snowball where you aim - humans it splashes are slowed for 2s and shoved back (no damage)"
    secondaryCooldown = 6.0    // (2026-12-10: its main thing now - was 16)
    special = { range = 900.0, radius = 150.0, flight = 0.35, slow = 0.5, time = 2.0, shove = 320.0, up = 160.0, color = "220 240 255",
                particle = "frostbolt_impact" }
    // R: Snowball Barrage - three snowballs fanned out where it aims (2026-12-10; a zombie's R - combat.nut UpdateCombat)
    s7             = true
    rAbility       = "snow_barrage"
    rName          = "Snowball Barrage"
    rDesc          = "three snowballs fanned out where you aim - each slows and shoves (no damage)"
    rCooldown      = 18.0
    barrage        = { spread = 14.0, radius = 120.0, gap = 0.18 }
})

// (2026-12-22 - the user: "Add the Orc ogre and the Orc model for zombies as a reward") the Orc Warchief's two (Warbreaker):
// KayKit's Orc Raider (the medium rig - a fast striker) and Orc Brute (the large rig, small - a tank). newchars_orc_build.py.
// ORC RAIDER: fast, rallies the zombies round it (R), dashes through the humans in its way (no damage).
DungeonCartoon.Models.zombie_orc_raider <- SecretClass({
    model          = "models/dungeon_cartoon_models/characters/zombie_orc_raider.mdl"
    unlock         = "boss_orc_warchief"
    jumpVelocity   = 310.0
    speedMultiplier = 1.05
    displayName    = "Orc Raider"
    chatColor      = "8CDC5A"
    attackName     = "Axe Chop"
    attackDesc     = "a quick chop of its axe"
    passiveName    = "Bloodlust"
    passiveDesc    = "after each human you infect: 20% faster for 4s"
    passive        = { type = "bloodlust", speed = 1.2, time = 4.0 }
    movementName   = "War Cry"
    movementDesc   = "press R: you and the zombies around you run 10% faster for 3s"
    movement       = { type = "war_cry", cooldown = 20.0, radius = 300.0, duration = 3.0, speed = 1.1, particle = "dc_dust_burst",
                       glowSprite = "sprites/redglow1.vmt", glowColor = "140 220 90", glowScale = 0.3 }
    attackType     = "melee"
    attackDamage   = 20.0
    attackCooldown = 0.85
    attackDistance = 200.0
    attackRadius   = 44.0
    attackHeight   = 80.0
    attackDuration = 0.15
    secondaryType     = "soul_dash"
    secondaryName     = "Raider Rush"
    secondaryDesc     = "dash forward through anyone in your way - humans you pass are shoved aside (no damage)"
    secondaryCooldown = 12.0
    special = { speed = 1150.0, time = 0.4, radius = 70.0, shove = 420.0, particle = "dc_dust_burst" }
})

// (2026-12-22 - the user: only the Orc Raider - "we only want the one you added as the stalker") the Orc Brute class is gone;
// its model is still the Warchief's own (npcs/orc_warchief.mdl)

// ---------------------------------------------------------------- the rosters (before the default classes)
foreach (r in ["human_paladin", "human_druid", "human_black_knight", "human_engineer", "human_caveman", "human_tiefling"])
{
    if (DungeonCartoon.HumanRoles.find(r) != null)
        continue
    local at = DungeonCartoon.HumanRoles.len()
    foreach (i, x in DungeonCartoon.HumanRoles)
        if (DungeonCartoon.HumanDefaultRoles.find(x) != null)
        {
            at = i
            break
        }
    DungeonCartoon.HumanRoles.insert(at, r)
}
if (DungeonCartoon.ZombieRoles.find("zombie_werewolf") == null)
    DungeonCartoon.ZombieRoles.insert(DungeonCartoon.ZombieRoles.len() - 1, "zombie_werewolf")   // (before the default)
if (DungeonCartoon.ZombieRoles.find("zombie_wraith") == null)
    DungeonCartoon.ZombieRoles.insert(DungeonCartoon.ZombieRoles.len() - 1, "zombie_wraith")     // (round 35: after the Werewolf)
if (DungeonCartoon.ZombieRoles.find("zombie_spider") == null)
    DungeonCartoon.ZombieRoles.insert(DungeonCartoon.ZombieRoles.len() - 1, "zombie_spider")     // (round 46: after the Wraith)
foreach (r in ["zombie_mimic", "zombie_drowned", "zombie_hollow", "zombie_ember", "zombie_icewraith", "zombie_snowbeast", "zombie_orc_raider"])   // (round 47: the secret bosses' - b1: the Snowbeast's)
    if (DungeonCartoon.ZombieRoles.find(r) == null)
        DungeonCartoon.ZombieRoles.insert(DungeonCartoon.ZombieRoles.len() - 1, r)
// their words for !dc class, their role tags, their sounds
foreach (k, v in { paladin = "human_paladin", holy = "human_paladin", druid = "human_druid", nature = "human_druid", shaman = "human_druid",
                   blackknight = "human_black_knight", darkknight = "human_black_knight", bk = "human_black_knight",
                   engineer = "human_engineer", tinker = "human_engineer", turret = "human_engineer",
                   caveman = "human_caveman", club = "human_caveman", tiefling = "human_tiefling", devil = "human_tiefling", demon = "human_tiefling" })
    DungeonCartoon.ClassCfg.aliases[k] <- v
foreach (k, v in { werewolf = "zombie_werewolf", wolf = "zombie_werewolf", wolfman = "zombie_werewolf",
                   wraith = "zombie_wraith", reaper = "zombie_wraith", ghost = "zombie_wraith", scythe = "zombie_wraith",
                   spider = "zombie_spider", brood = "zombie_spider", web = "zombie_spider",
                   mimic = "zombie_mimic", chest = "zombie_mimic", drowned = "zombie_drowned", lich = "zombie_drowned",
                   hollow = "zombie_hollow", armour = "zombie_hollow", armor = "zombie_hollow", ember = "zombie_ember", crawler = "zombie_ember",
                   wyrm = "zombie_ember", icewraith = "zombie_icewraith", ice = "zombie_icewraith", frostwraith = "zombie_icewraith",
                   snowbeast = "zombie_snowbeast", snowman = "zombie_snowbeast", snow = "zombie_snowbeast", yeti = "zombie_snowbeast",
                   orc = "zombie_orc_raider", raider = "zombie_orc_raider", orcraider = "zombie_orc_raider" })
    DungeonCartoon.ClassCfg.zombieAliases[k] <- v
foreach (k, v in { human_paladin = "Tank", human_black_knight = "Tank", human_druid = "Healer", human_engineer = "Support", human_caveman = "DPS",
                   human_tiefling = "DPS" })
    DungeonCartoon.ClassRoleTags[k] <- v
DungeonCartoon.RoleSounds.human_paladin      <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("heal_wave"), heal = DC_Sfx("heal_chime") }
DungeonCartoon.RoleSounds.human_druid        <- { attack = DC_Sfx("cast_holy"), hit = DC_Sfx("hit_thunk", 2), secondary = DC_Sfx("rope_throw"), heal = DC_Sfx("heal_chime") }
DungeonCartoon.RoleSounds.human_black_knight <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("whoosh_big", 2), passive = DC_Sfx("block_clang") }
DungeonCartoon.RoleSounds.human_engineer     <- { attack = DC_Sfx("swing_med", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("armor_clink"), impact = DC_Sfx("bolt_fire") }
DungeonCartoon.RoleSounds.human_caveman      <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("throw", 2), impact = DC_Sfx("stone_hit", 2) }
DungeonCartoon.RoleSounds.human_tiefling     <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("fire_hit", 2), secondary = DC_Sfx("whoosh_big", 2) }
DungeonCartoon.RoleSounds.zombie_werewolf    <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("boss_roar", 3) }
DungeonCartoon.RoleSounds.zombie_spider      <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("rope_throw"),
                                                  specialHit = DC_Sfx("rope_wrap") }
DungeonCartoon.RoleSounds.zombie_mimic       <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("rope_throw"), specialHit = DC_Sfx("rope_wrap") }
DungeonCartoon.RoleSounds.zombie_drowned     <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("throw", 2), movement = DC_Sfx("hover_1") }
DungeonCartoon.RoleSounds.zombie_hollow      <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("whoosh_big", 2), phase = DC_Sfx("whoosh_long") }
DungeonCartoon.RoleSounds.zombie_ember       <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("whoosh_big", 2) }
DungeonCartoon.RoleSounds.zombie_icewraith   <- { attack = DC_Sfx("swing_med", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("rope_throw"), specialHit = DC_Sfx("rope_wrap"),
                                                  movement = DC_Sfx("hover_1") }
DungeonCartoon.RoleSounds.zombie_snowbeast   <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("throw", 2),
                                                  specialHit = DC_Sfx("stone_hit", 2) }
DungeonCartoon.RoleSounds.zombie_orc_raider  <- { attack = DC_Sfx("swing_med", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("whoosh_big", 2),
                                                  movement = DC_Sfx("boss_roar", 3) }
DungeonCartoon.RoleSounds.zombie_wraith      <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("rope_throw"),
                                                  specialHit = DC_Sfx("rope_wrap"), phase = DC_Sfx("whoosh_long"), movement = DC_Sfx("hover_1") }

foreach (r in ["human_paladin", "human_druid", "human_black_knight", "human_engineer", "human_caveman", "human_tiefling", "zombie_werewolf",
               "zombie_wraith", "zombie_spider", "zombie_mimic", "zombie_drowned", "zombie_hollow", "zombie_ember", "zombie_icewraith",
               "zombie_snowbeast", "zombie_orc_raider"])
{
    PrecacheModel(DungeonCartoon.Models[r].model)
    // (their sounds: sounds.nut hands every class its table when it loads - before this file)
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)   // (round 47: and the "#" name they play by - sounds.nut MusicChanName)
}
PrecacheModel(DungeonCartoon.Models.human_engineer.special.model)
PrecacheModel(DungeonCartoon.Models.human_engineer.teleporter.model)
PrecacheSound(DungeonCartoon.Models.human_engineer.teleporter.sound)
PrecacheSound("#" + DungeonCartoon.Models.human_engineer.teleporter.sound)
PrecacheModel(DungeonCartoon.Models.human_caveman.special.model)
DC_EveryRound(function() { DungeonCartoon.Turrets <- {} })   // owner entindex -> its turret this round

// ------------------------------------------------------------------------------------------------- the DRUID's forms
// (round 24 - the user: "the ability to transform into animals and that each stand gives him special powers") - Shift + E
// cycles Druid -> Bear -> Wolf -> Eagle -> Druid. Each form is a class of its own (not in the roster: `formOf` the Druid)
// on its own model (animals_build.py - four-legged, its own animations): the switch rebuilds the player on it, keeping
// their health and cooldowns (core.nut SetupPlayer: a form and its Druid count as one class - and for the class limit).
//   BEAR   a tank: slow, tough (Thick Hide: 20% less damage from zombie abilities, skeletons, bosses). Swipe - a big shove.
//          Right click - ROAR: a slam round her, zombies thrown and slowed.
//   WOLF   fast. Bite - quick. Right click - HOWL: every human round her runs faster for a while.
//   EAGLE  light, flies (round 25: Space again in the air - movement.nut Flight). Feather bolts (aimed). Right click - GALE DASH (two dashes).
DungeonCartoon.DruidForms <- ["human_druid", "human_druid_bear", "human_druid_wolf", "human_druid_eagle"]
DungeonCartoon.DruidCfg <- { switchGap = 2.5,
    sounds = { shift = DC_Sfx("druid_shift"), human_druid_bear = DC_Sfx("form_bear"), human_druid_wolf = DC_Sfx("form_wolf"),
               human_druid_eagle = DC_Sfx("form_eagle") } }
foreach (s in DungeonCartoon.DruidCfg.sounds)
    DungeonCartoon.PrecacheSoundEntry(s)

DungeonCartoon.Models.human_druid_bear <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/druid_bear.mdl"
    formOf         = "human_druid"
    unlock         = "conqueror"
    noSkinSets     = true    // (not a class of its own in the wardrobe -)
    formSkins      = true    // (- but it wears the Druid's skin set: round 47, druid_forms_skins.py)
    jumpVelocity   = 280.0
    speedMultiplier = 0.88
    displayName    = "Druid (Bear)"
    pushBack       = 580.0
    chatColor      = "A5D6A7"
    attackName     = "Swipe"
    attackDesc     = "a heavy swipe that shoves zombies far back"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Thick Hide"
    passiveDesc    = "20% less damage from zombie abilities, skeletons and bosses"
    abilityDamageTaken = 0.8
    movementName   = "Charge"
    movementDesc   = "keep running to build up to +12% speed"
    movement       = { type = "momentum", rampTime = 3.0, max = 0.12, minSpeed = 150.0, sparks = false }
    attackType     = "melee"
    attackDamage   = 34.0
    attackCooldown = 1.8
    attackDistance = 300.0   // (round 48: +15% - was 260)
    attackRadius   = 62.0
    attackHeight   = 90.0
    attackDuration = 0.2
    maxHealth      = 150.0
    secondaryType     = "ground_slam"
    secondaryName     = "Roar"
    secondaryDesc     = "roar - zombies round you are thrown and slowed"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 16.0
    secondaryAnim     = "use_item"
    special = { radius = 230.0, height = 120.0, damage = 16.0, slowMultiplier = 0.55, slowDuration = 2.5, pop = 240.0, particle = "shockwave" }
    modeHint = "Shift + E: your next form (Wolf)"
    commandKey = "DruidShift"
})
DungeonCartoon.Models.human_druid_wolf <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/druid_wolf.mdl"
    formOf         = "human_druid"
    unlock         = "conqueror"
    noSkinSets     = true    // (not a class of its own in the wardrobe -)
    formSkins      = true    // (- but it wears the Druid's skin set: round 47, druid_forms_skins.py)
    jumpVelocity   = 330.0
    speedMultiplier = 1.18
    displayName    = "Druid (Wolf)"
    pushBack       = 380.0
    chatColor      = "A5D6A7"
    attackName     = "Bite"
    attackDesc     = "a quick bite"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Swift"
    passiveDesc    = "the fastest of the forms"
    movementName   = "Bound"
    movementDesc   = "jump again in the air"
    doubleJump     = true
    attackType     = "melee"
    attackDamage   = 22.0
    attackCooldown = 0.9
    attackDistance = 275.0   // (round 48: +15% - was 240)
    attackRadius   = 44.0
    attackHeight   = 70.0
    attackDuration = 0.15
    maxHealth      = 100.0
    secondaryType     = "howl"
    secondaryName     = "Howl"
    secondaryDesc     = "every human near you runs faster for a while"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 22.0
    secondaryAnim     = "use_item"
    special = { radius = 520.0, speed = 1.25, time = 5.0, particle = "shockwave" }
    modeHint = "Shift + E: your next form (Eagle)"
    commandKey = "DruidShift"
})
DungeonCartoon.Models.human_druid_eagle <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/druid_eagle.mdl"
    formOf         = "human_druid"
    unlock         = "conqueror"
    noSkinSets     = true    // (not a class of its own in the wardrobe -)
    formSkins      = true    // (- but it wears the Druid's skin set: round 47, druid_forms_skins.py)
    jumpVelocity   = 320.0
    speedMultiplier = 1.05
    displayName    = "Druid (Eagle)"
    chatColor      = "A5D6A7"
    attackName     = "Feather Bolt"
    attackDesc     = "a feather bolt where you aim"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Keen Eye"
    passiveDesc    = "light on the wing"
    movementName   = "Flight"
    movementDesc   = "in the air press Space again to fly - hold it: W A S D fly where you look, Ctrl down (12s a flight, then you glide down; 20s rest after landing)"
    // (round 25: was two more jumps and a glide - the user: "should be able to fly a bit like noclip just not through objects";
    //  round 26: 12s, a glide when it runs out, a rest after, a timer on screen, steered ahead by her ping - movement.nut)
    movement       = { type = "flight", time = 12.0, cooldown = 20.0, glideFall = 120.0, minStart = 0.5, speed = 470.0, accel = 7.0,   // (round 28: 330 -> 470 - the user: "very slow")
                       resend = 25.0, lift = 160.0, leadMax = 30.0, particle = null }
    flyAnim        = "running_a"   // (the Eagle's flapping - animals_build.py)
    attackType     = "projectile"
    attackDamage   = 12.0
    attackCooldown = 1.0
    attackRadius   = 28.0
    attackRange    = 1200.0
    projectileSpeed       = 1500.0
    projectileLifetime    = 1.6
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.25
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "240 230 200"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 90.0
    secondaryType     = "gale_dash"
    secondaryName     = "Gale Dash"
    secondaryDesc     = "two quick dashes where you look, cutting every zombie on the way"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 10.0
    secondaryCharges  = 2
    secondaryGap      = 0.3
    special = { speed = 1100.0, time = 0.19, maxPitch = 35.0, radius = 64.0, damage = 14.0, knockback = 380.0, keep = 0.35, particle = null,
                hitParticle = "sword_impact" }
    modeHint = "Shift + E: back to your own form"
    commandKey = "DruidShift"
})
DungeonCartoon.Models.human_druid.modeHint <- "Shift + E: change form (Bear, Wolf, Eagle)"
// (2026-10-30 - the user: "Wolf is the same amount of hits as a DPS role") its knife hits a DPS's - !dc knives dps too; the
// Eagle stays the Druid's (Healer: 1 hit), the Bear has its own (perClass: a Tank's)
DungeonCartoon.ClassRoleTags.human_druid_wolf <- "DPS"

DungeonCartoon.Models.human_druid.commandKey <- "DruidShift"
foreach (r in ["human_druid_bear", "human_druid_wolf", "human_druid_eagle"])
{
    PrecacheModel(DungeonCartoon.Models[r].model)
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds.human_druid
}
DungeonCartoon.RoleSounds.human_druid.secondary <- DC_Sfx("rope_throw")
// (2026-10-25) the Bear's Roar roared nothing - the forms share the Druid's sounds, so it was the Roots' rope throw: the
// Bear's own table, its right click the bear's call (form_bear - the one a switch to her plays)
DungeonCartoon.Models.human_druid_bear.sounds <- clone DungeonCartoon.RoleSounds.human_druid
DungeonCartoon.Models.human_druid_bear.sounds.secondary <- DungeonCartoon.DruidCfg.sounds.human_druid_bear
DC_Keep("DruidFormCd", {})   // (2026-10-25) userid -> { round, forms = { role -> its right click's cooldown } } - DruidShift

// Shift + E: the next form (core.nut's command key)
function DungeonCartoon::DruidShift(data)
{
    local p = data.player
    local now = Time()
    if (("druidAt" in data) && now < data.druidAt)
    {
        DungeonCartoon.CenterMsg(p, "Still changing form...", 0.8)
        return
    }
    local forms = DungeonCartoon.DruidForms
    local i = forms.find(data.role)
    local next = forms[((i == null) ? 0 : i + 1) % forms.len()]
    // (round 28 - the user: "Why is the particle a health particle when changing form ... a little puff at where the druid is")
    DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 8), "dc_dust_burst", 0.8)
    DungeonCartoon.Fx(p.GetCenter(), "dc_dust_puff", 0.8)
    // (2026-10-25 - the user: "I also think the bear right click form attack does not work?") every form has a right click
    // of its own, but the rebuild kept ONE right-click cooldown for them all (core.nut SetupPlayer) - Entangling Roots (14s)
    // and then the Bear's Roar: "On cooldown" in chat, nothing happened. Each form's own cooldown now, kept by userid for
    // the round: leaving a form keeps its time, coming back to it gets it back (a switch still never refreshes one).
    local fc = DungeonCartoon.DruidFormCd
    if (!(data.userid in fc) || fc[data.userid].round != DungeonCartoon.RoundNow())
        fc[data.userid] <- { round = DungeonCartoon.RoundNow(), forms = {} }
    local mine = fc[data.userid].forms
    local was = { t = data.nextSecondaryTime }
    if ("chargesLeft" in data)
    {
        was.left <- data.chargesLeft
        was.back <- data.chargesBackAt
    }
    mine[data.role] <- was
    DungeonCartoon.SetupPlayer(p, data.userid, next)
    // (round 26 - the user: "There should be a sound effect for when you change form") a shimmer, and the animal's call
    local snd = DungeonCartoon.DruidCfg.sounds
    DungeonCartoon.ClassSound(snd.shift, p)
    if (next in snd)
        DungeonCartoon.ClassSound(snd[next], p)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
    {
        d.druidAt <- now + DungeonCartoon.DruidCfg.switchGap
        local s = (next in mine) ? mine[next] : null
        d.nextSecondaryTime = (s != null) ? s.t : 0.0
        d.readyPending = d.nextSecondaryTime > now   // ("Roar is ready!" when it's back)
        foreach (k in ["chargesLeft", "chargesBackAt"])
            if (k in d)
                delete d[k]
        if (s != null && ("left" in s))
        {
            d.chargesLeft   <- s.left
            d.chargesBackAt <- s.back
        }
        local c = DungeonCartoon.Models[next]
        local wait = d.nextSecondaryTime - now
        DungeonCartoon.CenterMsg(p, c.displayName.toupper() + " - left click: " + c.attackName + "   right click: " + c.secondaryName
            + ((wait > 0.0) ? " (" + (wait + 0.99).tointeger() + "s)" : ""), 2.5)
    }
}

// (a form and its Druid: the one class - core.nut keeps the cooldowns across a switch, counts them as one for its limit)
function DungeonCartoon::RoleFamily(role)
{
    if (role == null || !(role in DungeonCartoon.Models))
        return role
    local c = DungeonCartoon.Models[role]
    return ("formOf" in c) ? c.formOf : role
}

// ------------------------------------------------------------------------------------------------- the DRUID's R: REJUVENATION
// (round 25 - the user: "How does the druid heal atm I dont see anything related to healing") - Wild Growth only touched
// humans right beside her, 2 a second, and showed little. R now: she and every human round her heal `each` a second for
// `ticks` seconds - a green bloom at her feet, the same on each of them while it works, the healing icon on every tick.
// In every form (the cooldown is hers, kept across a switch: DruidBloomAt by userid). She has no firebomb for it.
// (2026-10-25 - the user: "Druid healing needs to last longer atm its too weak to even heal") 8 a second for 10s - 80
// (was 7 for 5s - 35, about two zombie hits): the Lightbinder's Healing Wave's 80, over time and in a smaller ring; the
// green glow on each of them the first auraTime s (edicts), the + icons every tick
DungeonCartoon.DruidBloom <- { helpful = true, cooldown = 24.0, radius = 340.0, ticks = 10, each = 8.0, gap = 1.0, particle = "druid_tranquility",
                               tickParticle = "tsunade_heal_icon", auraTime = 5.0 }
DC_Keep("DruidBloomAt", {})
foreach (r in DungeonCartoon.DruidForms)
{
    local c = DungeonCartoon.Models[r]
    c.rAbility  <- "bloom"
    c.rName     <- "Rejuvenation"
    c.rDesc     <- "you and every human near you heal " + (DungeonCartoon.DruidBloom.each * DungeonCartoon.DruidBloom.ticks).tointeger()
                   + " over " + DungeonCartoon.DruidBloom.ticks + "s"
    c.rCooldown <- DungeonCartoon.DruidBloom.cooldown
}
PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = DungeonCartoon.DruidBloom.tickParticle })

// combat.nut: R, for a class whose rAbility is "bloom"
function DungeonCartoon::RAbility_bloom(data)
{
    local h   = data.player
    local b   = DungeonCartoon.DruidBloom
    local now = Time()
    local at  = DungeonCartoon.DruidBloomAt
    if ((data.userid in at) && now < at[data.userid])
    {
        DungeonCartoon.CenterMsg(h, format("Rejuvenation: %ds", (at[data.userid] - now + 0.99).tointeger()), 1.0)
        return false
    }
    at[data.userid] <- now + b.cooldown
    local pos = h.GetOrigin()
    DungeonCartoon.AoeFlash(h, pos, b.radius, b, ("auraTime" in b) ? b.auraTime : b.ticks * b.gap)   // (round 42: who it heals; 2026-10-25: the first auraTime s)
    local who = []
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", pos, DungeonCartoon.ZoneSearch(b.radius)); )
    {
        if (!o.IsAlive() || o.GetTeam() != h.GetTeam() || !DungeonCartoon.ZoneHas(o.GetOrigin(), pos, b.radius))   // (2026-10-18: up and down the same - ZoneHas)
            continue
        local od = DungeonCartoon.RecordOf(o)
        if (od != null && od.dying)
            continue
        who.append(o)
        DungeonCartoon.FxOn(o, b.particle, ("auraTime" in b) ? b.auraTime : b.ticks * b.gap)   // (2026-10-25: the first auraTime s)
        if (o != h)
            DungeonCartoon.CenterMsg(o, "Rejuvenation - the Druid is healing you", 2.0)
    }
    DungeonCartoon.FxTimed(pos + Vector(0, 0, 4), b.particle, 1.5, 3.0)
    DungeonCartoon.PlayRoleSound(data.cfg, "heal", null, pos)
    DungeonCartoon.ForceAnimation(h, "use_item")
    DungeonCartoon.CenterMsg(h, (who.len() > 1) ? format("Rejuvenation - healing you and %d more", who.len() - 1) : "Rejuvenation - healing you", 2.0)
    local dums = (h.GetTeam() == DC_HUMAN_TEAM) ? DungeonCartoon.DummiesNear(pos, b.radius) : []   // (round 30: the training dummies too)
    DungeonCartoon.RunOverTime(pos, b.ticks * b.gap + 1.0, { h = h, who = who, dums = dums, left = b.ticks, at = now + b.gap }, function(s)
    {
        local now = Time()
        if (now < s.at)
            return true
        s.at = now + DungeonCartoon.DruidBloom.gap
        foreach (o in s.who)
        {
            if (o == null || !o.IsValid() || !o.IsAlive())
                continue
            local amt = DungeonCartoon.HealPlayer(o, DungeonCartoon.DruidBloom.each)
            if (amt > 0)
            {
                if (s.h != null && s.h.IsValid())
                    DungeonCartoon.StatHealBy(s.h, amt, o)   // (the round's MVP; Field Medic counts it)
                DungeonCartoon.Fx(o.GetCenter() + Vector(0, 0, 30), DungeonCartoon.DruidBloom.tickParticle, 0.6)
            }
        }
        foreach (d in s.dums)
            DungeonCartoon.DummyHeal(d, DungeonCartoon.DruidBloom.each, s.h)
        s.left--
        return s.left > 0
    })
    return true
}

// ------------------------------------------------------------------------------------------------- the PALADIN's R and Shift + E
DC_Keep("PaladinAt", {})   // userid -> { r = when Lay on Hands is ready, e = when Divine Shield is }

function DungeonCartoon::PaladinReady(data, key)
{
    local at = DungeonCartoon.PaladinAt
    return (data.userid in at && key in at[data.userid]) ? at[data.userid][key] : 0.0
}

function DungeonCartoon::PaladinSet(data, key, t)
{
    local at = DungeonCartoon.PaladinAt
    if (!(data.userid in at))
        at[data.userid] <- {}
    at[data.userid][key] <- t
}

// R - Lay on Hands: the human in his sights, else himself.
function DungeonCartoon::RAbility_lay_on_hands(data)
{
    local h   = data.player
    local c   = data.cfg.layOnHands
    local now = Time()
    local ready = DungeonCartoon.PaladinReady(data, "r")
    if (now < ready)
    {
        DungeonCartoon.CenterMsg(h, format("Lay on Hands: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return false
    }
    local t = DungeonCartoon.FindAimTarget(h, c.range, true)
    if (t != null && t.GetClassname() != "player" && ("DummyHeal" in DungeonCartoon))
    {
        // (round 30: aimed at a training dummy - it shows what it would have healed)
        local sc = t.GetScriptScope()
        if (sc != null && ("isDummy" in sc))
        {
            DungeonCartoon.PaladinSet(data, "r", now + data.cfg.rCooldown)
            DungeonCartoon.DummyHeal(t, c.heal, h)
            DungeonCartoon.Fx(t.GetOrigin() + Vector(0, 0, 4), c.particle, 1.5)
            DungeonCartoon.PlayRoleSound(data.cfg, "heal", null, t.GetOrigin())
            DungeonCartoon.ForceAnimation(h, "use_item")
            return true
        }
    }
    if (t == null || t.GetClassname() != "player" || !t.IsAlive() || t.GetTeam() != h.GetTeam())
        t = h
    DungeonCartoon.PaladinSet(data, "r", now + data.cfg.rCooldown)
    local amt = DungeonCartoon.HealPlayer(t, c.heal)
    if (t != h)
        DungeonCartoon.StatHealBy(h, amt, t)
    DungeonCartoon.Cleanse(t)
    DungeonCartoon.GrantImmunity(t, c.immune)
    DungeonCartoon.Fx(t.GetOrigin() + Vector(0, 0, 4), c.particle, 1.5)
    DungeonCartoon.Fx(t.GetCenter() + Vector(0, 0, 30), "tsunade_heal_icon", 0.8)
    DungeonCartoon.GlowOn(t, "sprites/light_glow02_add.vmt", c.color, 0.8, 1.2)
    DungeonCartoon.PlayRoleSound(data.cfg, "heal", null, t.GetOrigin())
    DungeonCartoon.ForceAnimation(h, "use_item")
    if (t != h)
    {
        DungeonCartoon.CenterMsg(t, "Lay on Hands - the Paladin healed you", 2.0)
        DungeonCartoon.CenterMsg(h, "Lay on Hands: +" + amt.tointeger() + " to " + DungeonCartoon.PlayerName(t), 2.0)
    }
    else
        DungeonCartoon.CenterMsg(h, "Lay on Hands: +" + amt.tointeger(), 2.0)
    return true
}

// Shift + E - Divine Shield (core.nut's command key).
function DungeonCartoon::PaladinShield(data)
{
    local h   = data.player
    local c   = data.cfg.divineShield
    local now = Time()
    local ready = DungeonCartoon.PaladinReady(data, "e")
    if (now < ready)
    {
        DungeonCartoon.CenterMsg(h, format("Divine Shield: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    DungeonCartoon.PaladinSet(data, "e", now + c.cooldown)
    DungeonCartoon.GrantImmunity(h, c.time)
    DungeonCartoon.GlowOn(h, "sprites/light_glow02_add.vmt", c.color, 1.6, c.time)
    DungeonCartoon.BossRing(h.GetOrigin(), c.radius, 0.8, c.color, 16, DungeonCartoon.AoeSideHelp(h))   // (2026-10-14: a shield - AoeSideHelp)
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), "shockwave", 1.0)
    DungeonCartoon.PlayRoleSound(data.cfg, "secondary", null, h.GetOrigin())
    foreach (z in DungeonCartoon.EnemiesNear(h, h.GetCenter(), c.radius, 90.0))
        DungeonCartoon.ApplyKnockback(h, z, c.push)
}

// SMITE: x on what a Paladin does to a skeleton (summons.nut DamageSummon) - and it burns.
function DungeonCartoon::UndeadMult(attacker, hSummon, s)
{
    local d = DungeonCartoon.RecordOf(attacker)
    if (d == null || !("undeadMult" in d.cfg))
        return 1.0
    if (s != null && ("isBoss" in s))
        return (("kind" in s) && (s.kind == "unarmed" || s.kind == "onehand" || s.kind == "dual")) ? d.cfg.undeadBossMult : 1.0
    if (s == null || ("isNecro" in s))
        return 1.0   // (round 30: a training dummy counts as a skeleton - the Smite shows on its readout)
    EntFireByHandle(hSummon, "IgniteLifeTime", "2", 0.0, null, null)
    return d.cfg.undeadMult
}

// =============================================================================
// The right clicks (abilities.nut UseSpecial: "Special_" + its type)
// =============================================================================
// PALADIN - Consecrate: holy ground at his feet.
function DungeonCartoon::Special_consecrate(data, cfg, sp)
{
    local h = data.player
    local pos = h.GetOrigin()
    DungeonCartoon.CenterMsg(h, "CONSECRATE - zombies on this ground burn and slow, humans on it heal", 2.5)   // (round 27 - the user: "what does it do?")
    DungeonCartoon.BossRing(pos, sp.radius, sp.time, sp.color, 16, DungeonCartoon.AoeSideHelp(h))   // (2026-10-14: it heals - AoeSideHelp)
    local qf = DungeonCartoon.QuietFx(sp.time - 0.4, sp.time + 0.3)   // (2026-10-14: a boss fight - a short puff)
    DungeonCartoon.FxTimed(pos + Vector(0, 0, 4), sp.particle, qf[0], qf[1])
    DungeonCartoon.RunOverTime(pos, sp.time + 0.3, { owner = h, team = h.GetTeam(), pos = pos, sp = sp, cfg = cfg, next = 0.0 }, function(v) {
        if (!v.owner.IsValid() || v.owner.GetTeam() != v.team)
            return false
        if (Time() < v.next)
            return true
        v.next = Time() + v.sp.tick
        local c = v.pos + Vector(0, 0, 36)
        foreach (z in DungeonCartoon.EnemiesNear(v.owner, c, v.sp.radius, 80.0))
        {
            DungeonCartoon.NotALeftClick++
            DungeonCartoon.DamageIfEnemy(z, v.sp.damage, v.owner)
            DungeonCartoon.NotALeftClick--
            DungeonCartoon.ApplySlow(z, v.sp.slow, v.sp.tick + 0.5)
        }
        DungeonCartoon.HoardHitNpcs(v.pos, v.sp.radius, v.sp.npcDamage, v.owner, false)
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.pos, DungeonCartoon.ZoneSearch(v.sp.radius)); )
            if (p.IsAlive() && p.GetTeam() == v.team && DungeonCartoon.ZoneHas(p.GetOrigin(), v.pos, v.sp.radius))   // (2026-10-18: up and down the same - ZoneHas)
                DungeonCartoon.StatHealBy(v.owner, DungeonCartoon.HealPlayer(p, v.sp.heal), p)
        if (v.team == DC_HUMAN_TEAM)
            foreach (d in DungeonCartoon.DummiesNear(v.pos, v.sp.radius))
                DungeonCartoon.DummyHeal(d, v.sp.heal, v.owner)   // (round 30: the Hall's training dummies)
        return Time() - v.started < v.sp.time
    })
    return true
}

// DRUID - Entangling Roots: the zombie in the crosshair, held fast.
function DungeonCartoon::Special_roots(data, cfg, sp)
{
    local h = data.player
    local t = DungeonCartoon.FindAimTarget(h, sp.range, false)
    if (t == null || t.GetClassname() != "player")
    {
        DungeonCartoon.CenterMsg(h, "No zombie in your sights for the roots", 1.0)
        return false   // (no cooldown spent)
    }
    DungeonCartoon.NotALeftClick++
    DungeonCartoon.DamageIfEnemy(t, sp.damage, h)
    DungeonCartoon.NotALeftClick--
    DungeonCartoon.ApplySlow(t, 0.02, sp.time)
    DungeonCartoon.NoJump(t, sp.time)
    DungeonCartoon.FxTimed(t.GetOrigin() + Vector(0, 0, 8), sp.particle, sp.time - 0.2, sp.time)
    DungeonCartoon.BossRing(t.GetOrigin(), 50.0, sp.time, sp.color, 8, DungeonCartoon.AoeSide(h))
    DungeonCartoon.CenterMsg(t, "ENTANGLED - roots hold you fast!", sp.time)
    return true
}

// ENGINEER - Deploy Turret: set down in front of him; it shoots what he aims at, else the nearest enemy it can see.
// (round 43h - the user: "A turret should not be able to disappear - it stays until picked up or destroyed by zombies and
// first goes on cooldown the moment the user forgets his trusty turret") It stays out - a breakable only zombies can
// break (breakables.nut: its health bar, their swings and specials; `soft`: the humans' attacks go through it). Setting
// it down costs no cooldown: that starts when it's destroyed, or recalled from afar (EngineerPickup).
function DungeonCartoon::Special_turret(data, cfg, sp)
{
    local h = data.player
    local k = h.entindex()
    if (("Turrets" in DungeonCartoon) && (k in DungeonCartoon.Turrets) && DungeonCartoon.Turrets[k].h != null && DungeonCartoon.Turrets[k].h.IsValid())
    {
        DungeonCartoon.CenterMsg(h, "Your turret is still out - Shift + E by it to pick it up", 1.5)
        return false   // (no cooldown spent)
    }
    DungeonCartoon.TurretRemove(k)
    local at = DungeonCartoon.FloorAhead(h, sp.place)
    local face = h.EyeAngles().y   // (its barrels the way he looks - round 47)
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = at, angles = Vector(0, face + sp.yawOffset, 0), model = sp.model, solid = 0,
                                                             disableshadows = 1, targetname = sp.breakName })
    if (e == null)
        return false
    // zombies can break it
    e.ValidateScriptScope()
    local rec = DungeonCartoon.BreakableFrom(e, e.GetScriptScope())
    rec.label    = sp.label
    rec.material = "metal"
    rec.tough    = sp.tough
    rec.soft    <- true
    DungeonCartoon.Breakables[e.entindex()] <- rec
    DungeonCartoon.Turrets[k] <- { h = e, owner = h, rec = rec }
    // no cooldown while it's out (it starts when it's lost - TurretLost)
    data.nextSecondaryTime = 0.0
    data.readyPending      = false
    DungeonCartoon.Fx(at + Vector(0, 0, 6), "dc_dust_puff", 0.5)
    DungeonCartoon.RunOverTime(at, 36000.0, { k = k, e = e, rec = rec, owner = h, team = h.GetTeam(), pos = at + Vector(0, 0, 40), sp = sp, cfg = cfg, next = 0.0,
                                              yaw = face, home = face, want = face, tgt = null, last = Time(), sentYaw = face, barrel = 0, role = data.role }, function(v) {
        if (!(v.k in DungeonCartoon.Turrets) || DungeonCartoon.Turrets[v.k].h != v.e)
            return false   // (picked up / recalled / another one)
        local od = v.owner.IsValid() ? DungeonCartoon.RecordOf(v.owner) : null
        if (!v.owner.IsValid() || v.owner.GetTeam() != v.team || (od != null && od.role != v.role))
        {
            DungeonCartoon.TurretRemove(v.k)   // (he left, he's a zombie now - round 47, the user: or he's another class now)
            return false
        }
        if (!v.e.IsValid() || v.rec.broken)
        {
            DungeonCartoon.TurretLost(v.k, "Your turret was destroyed!")
            return false
        }
        DungeonCartoon.TurretTurn(v)   // (round 47: it faces what it shoots)
        if (Time() < v.next)
            return true
        v.next = Time() + v.sp.every
        local best = DungeonCartoon.TurretTarget(v.owner, v.pos, v.sp)
        v.tgt = best
        if (best == null)
            return true
        local at = DungeonCartoon.TurretAimPoint(best)
        DungeonCartoon.TurretShot(DungeonCartoon.TurretMuzzle(v), at, v.sp.color)   // (round 47: from a barrel's muzzle)
        DungeonCartoon.NotALeftClick++
        if (best.GetClassname() == "player")
            DungeonCartoon.DamageIfEnemy(best, v.sp.damage, v.owner)
        else
            DungeonCartoon.DamageSummon(best, v.sp.npcDamage, v.owner)   // (a skeleton, a boss, a creature, a dummy)
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.PlayRoleSound(v.cfg, "impact", null, v.pos)
        return true
    })
    return true
}

// (round 47 - the user: "the shooting should come from the holes") where a shot leaves: the muzzle of one barrel, then
// the other - ahead of its middle along the way it faces
function DungeonCartoon::TurretMuzzle(v)
{
    local m = v.sp.muzzle
    v.barrel = 1 - v.barrel
    local fwd = QAngle(0, v.yaw, 0).Forward()
    local right = QAngle(0, v.yaw - 90.0, 0).Forward()
    return v.pos + fwd * m[0] + right * (v.barrel ? m[1] : -m[1]) + Vector(0, 0, m[2])
}

// (round 47 - the user: "the turret spins / faces the direction it's shooting") each tick: toward its target (followed
// between shots), else a slow sweep round where it was set down; at most `turn` degrees a second; the angles sent only
// when they've moved
function DungeonCartoon::TurretTurn(v)
{
    local now = Time()
    local dt = now - v.last
    v.last = now
    local sp = v.sp
    if (v.tgt != null && v.tgt.IsValid() && (v.tgt.GetClassname() != "player" || v.tgt.IsAlive()))
    {
        local d = v.tgt.GetOrigin() - v.pos
        if (d.x * d.x + d.y * d.y > 1.0)
            v.want = atan2(d.y, d.x) * 57.29578
    }
    else
    {
        v.tgt = null
        v.want = v.home + sp.scan * sin(now * sp.scanSpeed * 6.2831853)
    }
    local diff = v.want - v.yaw
    while (diff > 180.0)
        diff -= 360.0
    while (diff < -180.0)
        diff += 360.0
    local step = sp.turn * dt
    v.yaw += (diff > step) ? step : ((diff < -step) ? -step : diff)
    local moved = v.yaw - v.sentYaw
    if (moved > 0.75 || moved < -0.75)
    {
        v.sentYaw = v.yaw
        v.e.SetLocalAngles(QAngle(0, v.yaw + sp.yawOffset, 0))
    }
}

// (round 43g - the user: it should hit the training dummies, and he should be able to say who it shoots) What it shoots:
// what its Engineer aims at - a zombie, a skeleton, a boss, a creature, a dummy - if that's within its range and in its
// sight; else the nearest of them it can see. null: nothing.
function DungeonCartoon::TurretTarget(owner, pos, sp)
{
    local npcs = DungeonCartoon.HitsSummons(owner)
    local ok = function(t) {
        if (t == null || !t.IsValid())
            return false
        if (t.GetClassname() == "player")
        {
            if (!t.IsAlive() || t.GetTeam() != DungeonCartoon.GetEnemyTeam(owner.GetTeam()))
                return false
        }
        else
        {
            if (!npcs || !(t.entindex() in DungeonCartoon.Summons))
                return false
            local sc = t.GetScriptScope()
            if (sc != null && ((("dying" in sc) && sc.dying) || (("dead" in sc) && sc.dead)))
                return false
        }
        local at = DungeonCartoon.TurretAimPoint(t)
        return (at - pos).Length() <= sp.range && DungeonCartoon.ClearShot(pos, at)
    }
    // his aim first
    local aimed = (owner.IsValid() && owner.IsAlive()) ? DungeonCartoon.FindAimTarget(owner, sp.aimRange, false) : null
    if (ok(aimed))
        return aimed
    // else the nearest it can see
    local best = null, bd = sp.range + 1.0
    foreach (z in DungeonCartoon.EnemiesNear(owner, pos, sp.range, 300.0))
    {
        local d = (z.GetCenter() - pos).Length()
        if (d < bd && ok(z))
        {
            bd = d
            best = z
        }
    }
    if (npcs)
        foreach (idx, entry in DungeonCartoon.Summons)
        {
            local t = entry.prop
            if (t == null || !t.IsValid())
                continue
            local d = (DungeonCartoon.SummonHitCenter(entry) - pos).Length()
            if (d < bd && ok(t))
            {
                bd = d
                best = t
            }
        }
    return best
}

// where on it the turret aims (a summon: its hit centre - a boss's middle, a dummy's chest)
function DungeonCartoon::TurretAimPoint(t)
{
    local idx = t.entindex()
    if (t.GetClassname() != "player" && (idx in DungeonCartoon.Summons))
        return DungeonCartoon.SummonHitCenter(DungeonCartoon.Summons[idx])
    return t.GetCenter()
}

// a quick tracer from the turret to what it shot
function DungeonCartoon::TurretShot(from, to, color)
{
    local d = to - from
    for (local i = 1; i <= 4; i++)
        DungeonCartoon.BossGlow(from + d * (i / 4.0), color, 0.15, 0.12, 220)
    DungeonCartoon.Fx(to, "sword_impact", 0.3)
}

function DungeonCartoon::TurretRemove(k)
{
    if (!("Turrets" in DungeonCartoon) || !(k in DungeonCartoon.Turrets))
        return false
    local t = DungeonCartoon.Turrets[k]
    if (t.h != null && t.h.IsValid())
    {
        local idx = t.h.entindex()
        if (idx in DungeonCartoon.Breakables)
            delete DungeonCartoon.Breakables[idx]
        DungeonCartoon.Fx(t.h.GetOrigin() + Vector(0, 0, 10), "dc_dust_puff", 0.5)
        t.h.Kill()
    }
    delete DungeonCartoon.Turrets[k]
    return true
}

// (round 43h) His turret is gone (destroyed, or recalled from afar): now its cooldown starts.
function DungeonCartoon::TurretLost(k, why)
{
    local t = (("Turrets" in DungeonCartoon) && (k in DungeonCartoon.Turrets)) ? DungeonCartoon.Turrets[k] : null
    DungeonCartoon.TurretRemove(k)
    if (t == null || t.owner == null || !t.owner.IsValid())
        return
    local data = DungeonCartoon.RecordOf(t.owner)
    if (data == null || !("secondaryType" in data.cfg) || data.cfg.secondaryType != "turret")
        return
    data.nextSecondaryTime = Time() + data.cfg.secondaryCooldown
    data.readyPending      = true   // ("Deploy Turret is ready!" when it's back)
    DungeonCartoon.CenterMsg(t.owner, why + " Ready again in " + data.cfg.secondaryCooldown.tointeger() + "s", 2.0)
}

// Shift + E (core.nut's command key) - (round 40 - the user) next to his turret: he PICKS IT UP - right click sets it down
// again at once; away from it: he RECALLS it - (round 43h) that's leaving it behind: its cooldown starts.
function DungeonCartoon::EngineerPickup(data)
{
    local h = data.player
    local k = h.entindex()
    if (!("Turrets" in DungeonCartoon) || !(k in DungeonCartoon.Turrets))
    {
        DungeonCartoon.CenterMsg(h, "No turret out", 1.0)
        return
    }
    local t = DungeonCartoon.Turrets[k]
    local sp = data.cfg.special
    local near = t.h != null && t.h.IsValid() && (t.h.GetOrigin() - h.GetOrigin()).Length() <= sp.pickRange
    if (near)
    {
        DungeonCartoon.TurretRemove(k)
        data.nextSecondaryTime = Time()   // (ready to set down again - now)
        data.readyPending      = false
        DungeonCartoon.CenterMsg(h, "Turret picked up - right click to set it down again", 1.5)
    }
    else
        DungeonCartoon.TurretLost(k, "Turret recalled.")
}

// ENGINEER - the Teleporter (R - combat.nut "RAbility_" + its rAbility). See the class's `teleporter`.
DC_EveryRound(function() { DungeonCartoon.Teleporters <- {} })   // owner entindex -> { a, b, ga, gb, until, next }
DC_Keep("TeleReadyAt", {})   // userid -> when he can set one up again
// (round 47 - two Engineers' pairs could chain: A's exit on B's entrance, B's exit on A's - a human standing still
// ping-ponged between them) entindex -> where they came out: no teleporter takes them again until they've stepped off it
DC_EveryRound(function() { DungeonCartoon.TeleArrive <- {} })

// (round 47) a pad of ANOTHER Engineer's within `gap` of `at` - no pads on top of each other
function DungeonCartoon::TeleporterNear(at, gap, ownerK)
{
    foreach (k, tp in DungeonCartoon.Teleporters)
    {
        if (k == ownerK)
            continue
        foreach (pad in [tp.a, tp.b])
            if (pad != null && pad.IsValid())
            {
                local d = pad.GetOrigin() - at
                if (d.x * d.x + d.y * d.y < gap * gap && fabs(d.z) < 100.0)
                    return true
            }
    }
    return false
}

function DungeonCartoon::RAbility_teleporter(data)
{
    local h = data.player
    local c = data.cfg.teleporter
    local k = h.entindex()
    local now = Time()
    local tp = (k in DungeonCartoon.Teleporters) ? DungeonCartoon.Teleporters[k] : null
    if (tp != null && tp.b != null)
    {
        // both out: packed up
        DungeonCartoon.TeleporterRemove(k)
        DungeonCartoon.TeleReadyAt[data.userid] <- now + c.packCooldown
        DungeonCartoon.CenterMsg(h, "Teleporter packed up", 1.2)
        return
    }
    local ready = (data.userid in DungeonCartoon.TeleReadyAt) ? DungeonCartoon.TeleReadyAt[data.userid] : 0.0
    if (tp == null && now < ready && ready - now <= c.cooldown)
    {
        DungeonCartoon.CenterMsg(h, format("Teleporter: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    if (!(h.GetFlags() & FL_ONGROUND))
    {
        DungeonCartoon.CenterMsg(h, "Stand on the ground to set it down", 1.0)
        return
    }
    local at = h.GetOrigin()
    if (DungeonCartoon.TeleporterNear(at, c.radius * 2.0 + 8.0, k))
    {
        DungeonCartoon.CenterMsg(h, "Another Engineer's teleporter is here - move over a bit", 1.2)
        return
    }
    if (tp == null)
    {
        local a = DungeonCartoon.TeleporterPad(at, h.EyeAngles().y, c, c.inColor, 0)
        if (a == null)
            return
        DungeonCartoon.Teleporters[k] <- { a = a[0], ga = a[1], b = null, gb = null, until = now + c.life, owner = h, next = {}, bad = 0.0 }
        DungeonCartoon.CenterMsg(h, "Teleporter ENTRANCE set - R again where its exit goes", 2.0)
        DungeonCartoon.PlayRoleSound(data.cfg, "secondary", null, at)   // (round 47 - the user: the entrance made no sound, only the exit)
        DungeonCartoon.TeleporterThink(k, c)
        return
    }
    if ((at - tp.a.GetOrigin()).Length() < c.minGap)
    {
        DungeonCartoon.CenterMsg(h, "Too close to the entrance - further away", 1.0)
        return
    }
    local b = DungeonCartoon.TeleporterPad(at, h.EyeAngles().y, c, c.outColor, 1)
    if (b == null)
        return
    tp.b = b[0]
    tp.gb = b[1]
    foreach (pad in [tp.a, tp.b])   // (round 47: linked - both spinners turn, the aura lights up)
        if (pad != null && pad.IsValid())
        {
            pad.AcceptInput("SetAnimation", "spin", null, null)
            pad.AcceptInput("SetDefaultAnimation", "spin", null, null)
            DungeonCartoon.SetBodygroup(pad, "aura", c.auraBody)   // (heroes.nut: by name)
        }
    tp.until = now + c.life
    DungeonCartoon.CenterMsg(h, "Teleporter EXIT set - humans who step on the entrance come out here", 2.0)
    DungeonCartoon.PlayRoleSound(data.cfg, "secondary", null, at)
}

// a pad: the teleporter model (skin 0 blue entrance / 1 orange exit) and a glow over it - [prop, glow]
function DungeonCartoon::TeleporterPad(at, yaw, c, color, skin = 0)
{
    // (round 47: the model's own colours - its skin, not a tint)
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = at + Vector(0, 0, c.lift), angles = Vector(0, yaw, 0), model = c.model, solid = 0,
                                                             disableshadows = 1, skin = skin, DefaultAnim = "idle" })
    if (e == null)
        return null
    try { e.SetModelScale(c.scale, 0.0) } catch (x) {}
    local g = SpawnEntityFromTable("env_sprite", { origin = at + Vector(0, 0, 20), model = "sprites/light_glow02_add.vmt", rendermode = 5,
                                                   rendercolor = color, renderamt = 220, scale = 0.6, spawnflags = 1 })
    DungeonCartoon.Fx(at + Vector(0, 0, 6), "dc_dust_puff", 0.5)
    return [e, g]
}

function DungeonCartoon::TeleporterRemove(k)
{
    if (!("Teleporters" in DungeonCartoon) || !(k in DungeonCartoon.Teleporters))
        return false
    local tp = DungeonCartoon.Teleporters[k]
    foreach (e in [tp.a, tp.ga, tp.b, tp.gb])
        if (e != null && e.IsValid())
            e.Kill()
    delete DungeonCartoon.Teleporters[k]
    return true
}

// its think: humans stepping onto the entrance go to the exit; a zombie standing on a pad breaks the pair
function DungeonCartoon::TeleporterThink(k, c)
{
    DungeonCartoon.RunOverTime(DungeonCartoon.Teleporters[k].a.GetOrigin(), c.life * 2.0 + 5.0, { k = k, c = c, at = 0.0 }, function(v) {
        local c = v.c
        if (!(v.k in DungeonCartoon.Teleporters))
            return false
        if (Time() < v.at)
            return true
        v.at = Time() + 0.1   // (a look every 0.1s)
        local tp = DungeonCartoon.Teleporters[v.k]
        local now = Time()
        local o = tp.owner
        local od = o.IsValid() ? DungeonCartoon.RecordOf(o) : null
        if (!o.IsValid() || !o.IsAlive() || o.GetTeam() != DC_HUMAN_TEAM || now >= tp.until || tp.a == null || !tp.a.IsValid()
            || (od != null && od.role != "human_engineer"))   // (round 47: his pads go with the class too)
        {
            DungeonCartoon.TeleporterRemove(v.k)
            if (o.IsValid())
            {
                local d = DungeonCartoon.RecordOf(o)
                if (d != null)
                    DungeonCartoon.TeleReadyAt[d.userid] <- now + c.cooldown
            }
            return false
        }
        // a zombie standing on either pad: sabotage
        local onPad = false
        foreach (pad in [tp.a, tp.b])
        {
            if (pad == null || !pad.IsValid())
                continue
            for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pad.GetOrigin(), c.radius + 20.0); )
                if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM)
                    onPad = true
        }
        tp.bad = onPad ? tp.bad + 0.1 : 0.0
        if (tp.bad >= c.sabotage)
        {
            DungeonCartoon.Fx(tp.a.GetOrigin() + Vector(0, 0, 10), "sword_impact", 0.6)
            DungeonCartoon.CenterMsg(o, "Your teleporter was SABOTAGED by a zombie!", 2.0)
            tp.until = now   // (gone next tick - its cooldown starts)
            return true
        }
        if (tp.b == null || !tp.b.IsValid())
            return true
        // (round 47) whoever came out of a teleporter and has walked off it may be taken again
        foreach (pk, ar in clone DungeonCartoon.TeleArrive)
        {
            local d = ar.p.IsValid() ? ar.p.GetOrigin() - ar.at : null
            if (d == null || d.x * d.x + d.y * d.y >= (c.radius + 24.0) * (c.radius + 24.0) || fabs(d.z) >= 80.0)
                delete DungeonCartoon.TeleArrive[pk]
        }
        // humans onto the entrance: out at the exit
        local exitAt = tp.b.GetOrigin() + Vector(0, 0, 10.0 - c.lift)   // (10 over the ground, as before the pad's lift)
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", tp.a.GetOrigin(), c.radius + 20.0); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
                continue
            local d = p.GetOrigin() - tp.a.GetOrigin()
            if (d.x * d.x + d.y * d.y > c.radius * c.radius || fabs(d.z) > 60.0)
                continue
            local pk = p.entindex()
            if ((pk in tp.next) && now < tp.next[pk])
                continue
            if (pk in DungeonCartoon.TeleArrive)
                continue   // (round 47: just came out of a teleporter - any Engineer's - and still standing on it)
            tp.next[pk] <- now + c.again
            DungeonCartoon.TeleArrive[pk] <- { p = p, at = exitAt }
            p.SetAbsVelocity(Vector(0, 0, 0))
            p.SetAbsOrigin(exitAt)
            DungeonCartoon.Fx(tp.a.GetOrigin() + Vector(0, 0, 30), "vorti3", 0.5)
            DungeonCartoon.Fx(exitAt + Vector(0, 0, 30), "vorti3", 0.5)
            DungeonCartoon.CenterMsg(p, "TELEPORTED!", 1.0)
            DungeonCartoon.SoundToPlayer(c.sound, p, c.soundVolume)   // (round 47: the portal sound - them alone)
        }
        return true
    })
}

// CAVEMAN - Boulder: lobbed; where it lands, zombies are stunned and thrown.
function DungeonCartoon::Special_boulder(data, cfg, sp)
{
    local h = data.player
    local eye = h.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local rock = SpawnEntityFromTable("prop_dynamic_override", { origin = eye + dir * 30.0, model = sp.model, solid = 0, disableshadows = 1 })
    DungeonCartoon.RunOverTime(eye, sp.maxTime + 0.3, { owner = h, team = h.GetTeam(), pos = eye + dir * 30.0, vel = dir * sp.speed + Vector(0, 0, sp.up),
                                                       rock = rock, sp = sp, cfg = cfg, last = Time() }, function(v) {
        local now = Time()
        local dt = now - v.last
        v.last = now
        local np = v.pos + v.vel * dt
        v.vel = Vector(v.vel.x, v.vel.y, v.vel.z - v.sp.gravity * dt)
        local f = DC_TraceLine(v.pos, np, v.owner.IsValid() ? v.owner : null)
        local hit = f < 1.0 || now - v.started >= v.sp.maxTime
        if (!hit && v.owner.IsValid())
            foreach (z in DungeonCartoon.EnemiesNear(v.owner, np, 50.0, 60.0))
                hit = true
        if (!hit)
        {
            v.pos = np
            if (v.rock != null && v.rock.IsValid())
                v.rock.SetAbsOrigin(np)
            return true
        }
        local at = v.pos + (np - v.pos) * ((f < 1.0) ? f : 1.0)
        if (v.rock != null && v.rock.IsValid())
            v.rock.Kill()
        DungeonCartoon.Fx(at + Vector(0, 0, 10), v.sp.particle, 1.0)
        DungeonCartoon.PlayRoleSound(v.cfg, "impact", null, at)
        if (!v.owner.IsValid() || v.owner.GetTeam() != v.team)
            return false
        DungeonCartoon.AoeFlash(v.owner, at, v.sp.radius, v.sp)   // (round 42)
        foreach (z in DungeonCartoon.EnemiesNear(v.owner, at, v.sp.radius, 90.0))
        {
            DungeonCartoon.NotALeftClick++
            DungeonCartoon.DamageIfEnemy(z, v.sp.damage, v.owner)
            DungeonCartoon.NotALeftClick--
            DungeonCartoon.ApplySlow(z, 0.05, v.sp.stun)
            DungeonCartoon.NoJump(z, v.sp.stun)
            DungeonCartoon.ApplyKnockback(v.owner, z, v.sp.push, at)
        }
        DungeonCartoon.HoardHitNpcs(at, v.sp.radius, v.sp.npcDamage, v.owner, false)
        return false
    })
    return true
}

// WEREWOLF - Howl: every zombie round him (him too) runs faster for a while.
function DungeonCartoon::Special_howl(data, cfg, sp)
{
    local h = data.player
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 10), sp.particle, 1.0)
    if (DungeonCartoon.AoeWanted(h))   // (a zombie's buff: no mark - a human's Eagle still shows)
        DungeonCartoon.AoeFlash(h, h.GetOrigin(), sp.radius, sp, 1.0)   // (round 42: who it reaches)
    local n = 0
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", h.GetOrigin(), DungeonCartoon.ZoneSearch(sp.radius)); )
        if (p.IsAlive() && p.GetTeam() == h.GetTeam() && DungeonCartoon.ZoneHas(p.GetOrigin(), h.GetOrigin(), sp.radius))   // (2026-10-18: up and down the same - ZoneHas)
        {
            DungeonCartoon.ApplySlow(p, sp.speed, sp.time)
            if (p != h)
                DungeonCartoon.CenterMsg(p, "THE HOWL - you run faster!", 2.0)
            n++
        }
    DungeonCartoon.CenterMsg(h, "HOWL - " + ((n > 1) ? (n - 1) + " more of the pack run faster" : "you run faster"), 2.0)
    return true
}

// WRAITH - Soul Chains: the human in its sights, held almost still (no jumping) - a spectral chain to them.
function DungeonCartoon::Special_soul_chains(data, cfg, sp)
{
    local h = data.player
    local t = DungeonCartoon.FindAimTarget(h, sp.range, false)
    if (t == null || t.GetClassname() != "player" || t.GetTeam() != DC_HUMAN_TEAM)
    {
        DungeonCartoon.CenterMsg(h, "No human in your sights for the chains", 1.0)
        return false   // (no cooldown spent)
    }
    if (DungeonCartoon.IsImmune(t))
    {
        DungeonCartoon.CenterMsg(h, "They're shielded - the chains won't hold", 1.0)
        return false
    }
    DungeonCartoon.ApplySlow(t, sp.slow, sp.time, true)
    DungeonCartoon.NoJump(t, sp.time)
    DungeonCartoon.SoulChainLine(h.GetCenter() + Vector(0, 0, 10), t.GetCenter(), sp.color)
    if (DungeonCartoon.AoeWanted(h))   // (a zombie's slow, no damage: no mark - the chain shows it)
        DungeonCartoon.BossRing(t.GetOrigin(), 50.0, sp.time, sp.color, 8, DungeonCartoon.AoeSide(h))
    DungeonCartoon.PlayRoleSound(cfg, "specialHit", null, t.GetOrigin())
    DungeonCartoon.CenterMsg(t, "SOUL CHAINS - the Wraith holds you fast!", sp.time)
    DungeonCartoon.CenterMsg(h, "SOUL CHAINS - they're held fast", 1.5)
    return true
}

// SPIDER - Web Shot (right click): the human in its sights webbed - held almost still, no jumping (Soul Chains' way, no damage:
// a damaging zombie hit infects).
function DungeonCartoon::Special_web_shot(data, cfg, sp)
{
    local h = data.player
    local t = DungeonCartoon.FindAimTarget(h, sp.range, false)
    if (t == null || t.GetClassname() != "player" || t.GetTeam() != DC_HUMAN_TEAM)
    {
        DungeonCartoon.CenterMsg(h, "No human in your sights for the web", 1.0)
        return false   // (no cooldown spent)
    }
    if (DungeonCartoon.IsImmune(t))
    {
        DungeonCartoon.CenterMsg(h, "They're shielded - the web won't stick", 1.0)
        return false
    }
    DungeonCartoon.ApplySlow(t, sp.slow, sp.time, true)
    DungeonCartoon.NoJump(t, sp.time)
    DungeonCartoon.SoulChainLine(h.GetCenter() + Vector(0, 0, 4), t.GetCenter(), sp.color)
    if (DungeonCartoon.AoeWanted(h))
        DungeonCartoon.BossRing(t.GetOrigin(), 50.0, sp.time, sp.color, 8, DungeonCartoon.AoeSide(h))
    DungeonCartoon.PlayRoleSound(cfg, "specialHit", null, t.GetOrigin())
    DungeonCartoon.CenterMsg(t, "WEBBED - the Spider has you stuck!", sp.time)
    DungeonCartoon.CenterMsg(h, "WEB SHOT - they're stuck", 1.5)
    return true
}

// MIMIC - Treasure Trap: a fake chest at its feet (sp.life). The first human who comes within sp.radius is snapped up:
// tossed into the air and dragged to the chest. No damage, no hold or slow - it moves them. One trap per mimic.
DC_Keep("MimicTraps", {})   // userid -> the trap's chest entity
function DungeonCartoon::Special_treasure_trap(data, cfg, sp)
{
    local h = data.player
    if (!h.IsAlive())
        return false
    local old = (data.userid in DungeonCartoon.MimicTraps) ? DungeonCartoon.MimicTraps[data.userid] : null
    if (old != null && old.IsValid())
        old.Kill()   // (a new one replaces the old)
    local at = h.GetOrigin()
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = at, angles = Vector(0, h.EyeAngles().y, 0), model = sp.model, solid = 0, disableshadows = 1 })
    if (e == null)
        return false
    DungeonCartoon.MimicTraps[data.userid] <- e
    EntFireByHandle(e, "Kill", "", sp.life, null, null)
    DungeonCartoon.Fx(at + Vector(0, 0, 6), "dc_dust_puff", 0.5)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "TREASURE TRAP set - wait for a greedy human", 1.5)
    DungeonCartoon.RunOverTime(at, sp.life + 0.2, { e = e, at = at, sp = sp, cfg = cfg, uid = data.userid, h = h, next = 0.0 }, function(v) {
        if (!v.e.IsValid() || !(v.uid in DungeonCartoon.MimicTraps) || DungeonCartoon.MimicTraps[v.uid] != v.e)
            return false   // (gone, or replaced by a newer trap)
        local now = Time()
        if (now < v.next)
            return true
        v.next = now + 0.1   // (checked every 0.1s - cheap)
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.at, v.sp.radius); )
        {
            if (!p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsImmune(p) || DungeonCartoon.InSafeZone(p))
                continue
            // snap: tossed up and dragged to the chest
            local d = v.at - p.GetOrigin()
            d = Vector(d.x, d.y, 0)
            local l = d.Length()
            local pull = (l > 1.0) ? d * (v.sp.pull / l) : Vector(0, 0, 0)
            p.SetAbsVelocity(Vector(pull.x, pull.y, v.sp.toss))
            DungeonCartoon.Fx(v.at + Vector(0, 0, 20), "dc_dust_burst", 0.6)
            DungeonCartoon.BossRing(v.at, v.sp.radius, 0.4, v.sp.color, 8, "human")
            DungeonCartoon.PlayRoleSound(v.cfg, "specialHit", null, v.at)
            DungeonCartoon.CenterMsg(p, "SNAPPED UP - that chest was a Mimic!", 1.5)
            if (v.h.IsValid())
                DungeonCartoon.CenterMsg(v.h, "TREASURE TRAP - a human took the bait", 1.5)
            v.e.Kill()
            delete DungeonCartoon.MimicTraps[v.uid]
            return false
        }
        return true
    })
    return true
}

// DROWNED - Whirlpool: where it aims (the ground under the aim point, sp.range), for sp.time every human within
// sp.radius is dragged toward the middle - their velocity blended toward it at sp.pull. No slow, no damage.
function DungeonCartoon::Special_whirlpool(data, cfg, sp)
{
    local h = data.player
    if (!h.IsAlive())
        return false
    local eye = h.EyePosition()
    local dir = h.EyeAngles().Forward()
    local fr  = DC_TraceLine(eye, eye + dir * sp.range, h)
    local p   = eye + dir * (sp.range * fr - ((fr < 1.0) ? 20.0 : 0.0))
    local down = DC_TraceLine(p, p - Vector(0, 0, 600), h)
    local at = p - Vector(0, 0, 600.0 * down - 2.0)
    DungeonCartoon.Fx(at + Vector(0, 0, 4), sp.particle, 1.0)
    DungeonCartoon.BossRing(at, sp.radius, sp.time, sp.color, 12, DungeonCartoon.AoeSide(h))
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "WHIRLPOOL - dragging them in", 1.5)
    DungeonCartoon.RunOverTime(at, sp.time + 0.2, { at = at, sp = sp, t0 = Time(), next = 0.0, fx = 0.0, told = {} }, function(v) {
        local now = Time()
        if (now - v.t0 > v.sp.time)
            return false
        if (now < v.next)
            return true
        v.next = now + 0.1
        if (now >= v.fx) { v.fx = now + 0.6; DungeonCartoon.Fx(v.at + Vector(0, 0, 4), v.sp.particle, 0.6) }
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.at, v.sp.radius); )
        {
            if (!p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsImmune(p) || DungeonCartoon.InSafeZone(p))
                continue
            local d = v.at - p.GetOrigin()
            d = Vector(d.x, d.y, 0)
            local l = d.Length()
            if (l < 24.0)
                continue   // (in the middle: let them be)
            local want = d * (v.sp.pull / l)
            local cur = p.GetAbsVelocity()
            local g = ("grip" in v.sp) ? v.sp.grip : 0.5
            local nv = Vector(cur.x + (want.x - cur.x) * g, cur.y + (want.y - cur.y) * g, cur.z)
            // (round 47 - the user: "only pulls them when they are moving, not when standing still") on the ground the
            // engine's friction ate it - a little off it, as a push lifts them (ApplyKnockback)
            if ((p.GetFlags() & FL_ONGROUND) && ("lift" in v.sp) && nv.z < v.sp.lift)
                nv = Vector(nv.x, nv.y, v.sp.lift)
            p.SetAbsVelocity(nv)
            local k = p.entindex()
            if (!(k in v.told)) { v.told[k] <- true; DungeonCartoon.CenterMsg(p, "WHIRLPOOL - you're being dragged in!", 1.5) }
        }
        return true
    })
    return true
}

// SNOWBEAST - Snowball: where it aims (the ground under the aim point, sp.range), sp.flight s later - every human within
// sp.radius slowed (sp.slow, sp.time) and shoved away from the splash. No damage (any damaging zombie hit infects).
// (2026-12-10) R: Snowball Barrage - three Snowballs (Special_snowball) fanned out where it aims, a moment apart
function DungeonCartoon::RAbility_snow_barrage(data)
{
    local h = data.player
    local cfg = data.cfg
    local b = cfg.barrage
    if (!h.IsAlive() || !DungeonCartoon.S7Check(data, "r", cfg.rName))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    local ang = h.EyeAngles()
    foreach (k, yaw in [-b.spread, 0.0, b.spread])
    {
        local dir = QAngle(ang.x, ang.y + yaw, 0).Forward()
        local key = "zsnowb_" + h.entindex() + "_" + k
        if (k == 0)
            DungeonCartoon.Special_snowball(data, cfg, cfg.special, dir, b.radius, key)
        else
            DungeonCartoon.RunOverTime(h.GetOrigin(), k * b.gap + 0.5, { data = data, dir = dir, key = key, wait = k * b.gap }, function(v) {
                if (Time() - v.started < v.wait)
                    return true
                if (v.data.player.IsValid() && v.data.player.IsAlive() && v.data.player.GetTeam() == DC_ZOMBIE_TEAM)
                    DungeonCartoon.Special_snowball(v.data, v.data.cfg, v.data.cfg.special, v.dir, v.data.cfg.barrage.radius, v.key)
                return false
            })
    }
}

function DungeonCartoon::Special_snowball(data, cfg, sp, dir = null, radius = null, key = null)
{
    local h = data.player
    if (!h.IsAlive())
        return false
    local eye = h.EyePosition()
    if (dir == null)
        dir = h.EyeAngles().Forward()
    if (radius != null)
    {
        sp = clone sp
        sp.radius = radius
    }
    local fr  = DC_TraceLine(eye, eye + dir * sp.range, h)
    local p   = eye + dir * (sp.range * fr - ((fr < 1.0) ? 20.0 : 0.0))
    local down = DC_TraceLine(p, p - Vector(0, 0, 600), h)
    local at = p - Vector(0, 0, 600.0 * down - 2.0)
    DungeonCartoon.BossRing(at, sp.radius, sp.flight + 0.2, sp.color, 8, DungeonCartoon.AoeSide(h))
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    // (2026-12-10 - the user: the boss's snowball, scaled down for the class) seen flying there - one reused a zombie
    if ("SnowballFly" in DungeonCartoon)
        DungeonCartoon.SnowballFly((key != null) ? key : "zsnow_" + h.entindex(), eye + dir * 30.0, at + Vector(0, 0, 18), sp.flight, 0.3, 90.0)
    DungeonCartoon.RunOverTime(at, sp.flight + 0.2, { at = at, sp = sp, cfg = cfg, h = h, done = false }, function(v) {
        if (v.done || Time() - v.started < v.sp.flight)
            return !v.done
        v.done = true
        DungeonCartoon.Fx(v.at + Vector(0, 0, 10), v.sp.particle, 1.0)
        local n = 0
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.at, v.sp.radius); )
        {
            if (!p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsImmune(p) || DungeonCartoon.InSafeZone(p))
                continue
            DungeonCartoon.ApplySlow(p, v.sp.slow, v.sp.time)
            local d = p.GetOrigin() - v.at
            d = Vector(d.x, d.y, 0)
            local l = d.Length()
            if (l > 1.0)
                p.SetAbsVelocity(Vector(d.x / l * v.sp.shove, d.y / l * v.sp.shove, v.sp.up))
            DungeonCartoon.CenterMsg(p, "SNOWBALLED - slowed by the Snowbeast!", 1.5)
            n++
        }
        DungeonCartoon.PlayRoleSound(v.cfg, "specialHit", null, v.at)
        if (n > 0 && v.h.IsValid())
            DungeonCartoon.CenterMsg(v.h, "SNOWBALL - " + n + ((n == 1) ? " human" : " humans") + " splashed", 1.5)
        return false
    })
    return true
}

// SPIDER - Web Line (Shift + E - core.nut's command key): a web shot to where it aims (within range: a wall, a ledge, the
// ceiling) - it's pulled along it there, and arrives clinging (Wall Climb ready again to climb on).
DC_Keep("SpiderWebAt", {})   // userid -> when Web Line is ready again
function DungeonCartoon::SpiderWeb(data)
{
    local h   = data.player
    local c   = data.cfg.webLine
    local now = Time()
    local ready = (data.userid in DungeonCartoon.SpiderWebAt) ? DungeonCartoon.SpiderWebAt[data.userid] : 0.0
    if (now < ready && ready - now <= c.cooldown)
    {
        DungeonCartoon.CenterMsg(h, format("Web Line: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    if (!h.IsAlive() || data.hooking)
        return
    local eye = h.EyePosition()
    local dir = h.EyeAngles().Forward()
    local frac = DC_TraceLine(eye, eye + dir * c.range, h)
    if (frac >= 1.0)
    {
        DungeonCartoon.CenterMsg(h, "Nothing in reach for the web", 1.0)
        return
    }
    local at = eye + dir * (c.range * frac - 20.0)
    DungeonCartoon.SpiderWebAt[data.userid] <- now + c.cooldown
    DungeonCartoon.SoulChainLine(eye, at, c.color)
    DungeonCartoon.PlayRoleSound(data.cfg, "secondary", h)
    DungeonCartoon.RunOverTime(at, c.time + 0.2, { h = h, at = at, d = data, t0 = now, role = data.role }, function(v) {
        // (round 47 - the user: switched from the Spider to another class mid-pull: it kept pulling the new one)
        // (round 47 - the user: the Spider bug "still present") a class switch makes a NEW record - the old one keeps its role
        if (!v.h.IsValid() || !v.h.IsAlive() || v.d.player != v.h || Time() - v.t0 > c.time || v.d.role != v.role
            || DungeonCartoon.RecordOf(v.h) != v.d)
            return false
        local o = v.h.EyePosition()
        local to = v.at - o
        local l = to.Length()
        if (l < c.near)
        {
            v.h.SetAbsVelocity(Vector(0, 0, 0))
            if ("climbLeft" in v.d)
                v.d.climbLeft = v.d.cfg.movement.time   // (arrived: a full climb to go on with)
            return false
        }
        v.h.SetAbsVelocity(to * (c.speed / l))
        return true
    })
}

// a moment's line of glows from the Wraith to the one it chained
function DungeonCartoon::SoulChainLine(from, to, color)
{
    local d = to - from
    for (local i = 1; i <= 6; i++)
        DungeonCartoon.BossGlow(from + d * (i / 7.0), color, 0.18, 0.35, 220)
}

// WRAITH - Phase (Shift + E - core.nut's command key): see-through, faster, no knockback for a few seconds.
DC_Keep("WraithAt", {})   // userid -> when Phase is ready again
function DungeonCartoon::WraithPhase(data)
{
    local h   = data.player
    local c   = data.cfg.phase
    local now = Time()
    local ready = (data.userid in DungeonCartoon.WraithAt) ? DungeonCartoon.WraithAt[data.userid] : 0.0
    if (now < ready && ready - now <= c.cooldown)   // (a clock gone back - a new map: ready)
    {
        DungeonCartoon.CenterMsg(h, format("Phase: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    DungeonCartoon.WraithAt[data.userid] <- now + c.cooldown
    if (!("phaseUntil" in data))
        data.phaseUntil <- 0.0
    data.phaseUntil = now + c.time
    DungeonCartoon.ApplySlow(h, c.speed, c.time)
    DungeonCartoon.WraithFade(data, c.alpha)
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 30), c.particle, 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "phase", null, h.GetOrigin())
    DungeonCartoon.CenterMsg(h, "PHASE - see-through, faster, no knockback", c.time)
    DungeonCartoon.RunOverTime(h.GetOrigin(), c.time + 0.5, { data = data, h = h }, function(v) {
        if (v.h.IsValid() && v.h.IsAlive() && Time() < v.data.phaseUntil)
            return true
        DungeonCartoon.WraithFade(v.data, 255)
        return false
    })
}

// its model see-through (alpha < 255) or solid again (passives.nut KnockbackTaken: none while it lasts)
function DungeonCartoon::WraithFade(data, alpha)
{
    local p = ("prop" in data) ? data.prop : null
    if (p == null || !p.IsValid())
        return
    NetProps.SetPropInt(p, "m_nRenderMode", (alpha < 255) ? 1 : 0)   // (kRenderTransColor)
    NetProps.SetPropInt(p, "m_clrRender", 0xFFFFFF | (alpha << 24))
}

// =============================================================================
// The passives
// =============================================================================
// PALADIN - Devotion Aura: x mult on what a human near a living Paladin takes (passives.nut ArmoredDamage).
function DungeonCartoon::DevotionMult(target)
{
    // (round 49 - a crowd: every hit asked every Devotion holder, and the target, again and again) the snapshot's
    local td = DungeonCartoon.SnapRec(target)
    if (target == null || ((td != null) ? (!td.sAlive || td.sTeam != DC_HUMAN_TEAM) : (!target.IsValid() || target.GetTeam() != DC_HUMAN_TEAM)))
        return 1.0
    local to = null
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = DungeonCartoon.PassiveOf(d.cfg, "devotion")
        if (p == null || d.player == null)
            continue
        local fresh = td != null && ("sAt" in d) && d.sAt == td.sAt
        if (fresh ? (!d.sAlive || d.sTeam != DC_HUMAN_TEAM) : (!d.player.IsValid() || !d.player.IsAlive() || d.player.GetTeam() != DC_HUMAN_TEAM))
            continue
        if (to == null)
            to = (td != null) ? td.sOrg : target.GetOrigin()
        if (DungeonCartoon.ZoneHas(fresh ? d.sOrg : d.player.GetOrigin(), to, p.radius))   // (2026-10-18: up and down the same - ZoneHas)
            return p.mult
    }
    return 1.0
}

// CAVEMAN - Thick Skull: x on how long a slow on him lasts (core.nut ApplySlow).
function DungeonCartoon::SlowTimeMult(target)
{
    local d = DungeonCartoon.RecordOf(target)
    if (d != null && ("slowTimeMult" in d.cfg))
        return d.cfg.slowTimeMult   // (round 47: the Black Knight's Iron Stride)
    local p = (d != null) ? DungeonCartoon.PassiveOf(d.cfg, "thick_skull") : null
    return (p != null) ? p.mult : 1.0
}

// ENGINEER - Tinkerer: a wrench hit takes `tinker` s off the turret (heroes.nut HeroOnHit).
function DungeonCartoon::TinkerHit(d)
{
    if (("tinker" in d.cfg) && DungeonCartoon.NotALeftClick == 0 && d.nextSecondaryTime > Time())
        d.nextSecondaryTime -= d.cfg.tinker
}

// TIEFLING - Hellborn: zombies close to her catch fire (every `every` s - the shared think, via UnlockThink).
// WEREWOLF - Bloodlust: after an infection (core.nut OnTeamChanged - the zombie that did it).
// WRAITH - Reaper's Toll: ...and its Soul Chains back sooner (round 35).
function DungeonCartoon::OnZombieInfected(by)
{
    local d = DungeonCartoon.RecordOf(by)
    if (d == null)
        return
    local p = DungeonCartoon.PassiveOf(d.cfg, "bloodlust")
    if (p != null)
    {
        DungeonCartoon.ApplySlow(by, p.speed, p.time)
        DungeonCartoon.CenterMsg(by, (("passiveName" in d.cfg) ? d.cfg.passiveName.toupper() : "BLOODLUST") + " - faster for " + p.time.tointeger() + "s", 1.5)   // (round 46: the Spider's Hunter's Rush too)
    }
    local rt = DungeonCartoon.PassiveOf(d.cfg, "reapers_toll")
    if (rt != null && d.nextSecondaryTime > Time())
    {
        d.nextSecondaryTime -= rt.cut
        DungeonCartoon.CenterMsg(by, "REAPER'S TOLL - Soul Chains " + rt.cut.tointeger() + "s sooner", 1.5)
    }
}

DC_Keep("HellbornAt", 0.0)
function DungeonCartoon::UnlockThink(now)
{
    DungeonCartoon.BubbleThink(now)   // (round 45: the Wand Witch's bubbles that ran out)
    if (now < DungeonCartoon.HellbornAt && DungeonCartoon.HellbornAt - now < 1.0)
        return   // (a clock gone back - a new map: start again)
    DungeonCartoon.HellbornAt = now + 0.5
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = DungeonCartoon.PassiveOf(d.cfg, "hellborn")
        if (p == null || d.dying || d.player == null || !d.player.IsValid() || !d.player.IsAlive() || d.player.GetTeam() != DC_HUMAN_TEAM)
            continue
        if (!("hellNext" in d))
            d.hellNext <- 0.0
        if (now < d.hellNext)
            continue
        d.hellNext = now + p.every
        foreach (z in DungeonCartoon.EnemiesNear(d.player, d.player.GetCenter(), p.radius, 80.0))
            EntFireByHandle(z, "IgniteLifeTime", "2", 0.0, null, null)
    }
}


// ================================================================================================= FINAL FANTASY MODE
// (round 41 - the user: "a button in the admin room that grants the option to pick 2 new characters their final fantasy 7
// characters ... add some final fantasy music throughout the entire map if the modifier is enabled ... a table that only
// appears if the modifier is enabled so it remains a secret ... max 4 on each team ... Cloud will be the human character
// and sephiroth the zombie one")
//   * the admin room's FINAL FANTASY button (DC_AdminDo(17)) switches it - kept until switched off
//   * while it's on: the Tavern's secret table shows (hidden and locked otherwise - claude_tools/tavern.py): E on Cloud's
//     figure - you're Cloud (now, if you may change class; and from then on); on Sephiroth's - when you turn, Sephiroth
//   * at most 4 of each at once (their maxCount); not in the class menu - only the table gives them
//   * the music: Final Fantasy's (FFMusic) - the Tavern their Prelude, the bosses One-Winged Angel...
// The models: (round 42 - the user: "Cloud and sephiroth is completely black just use the original models instead") the
// originals (models/3d/cloud, models/3d/sephiroth - Cloud's missing sword texture: materials/3d/cloud/diss_02, from the
// Cosmo Canyon map's), with their own sequences (animMap: the names the scripts use -> theirs). They lie along -X in
// their own space, facing +Z (their maps stand them up): propPitch 90 stands them up facing forward - every sequence,
// the run too (ff_export.py had taken "forward" from the idle stance, turned ~40 degrees: they ran sideways).
//   * the table's E: their own menu (FFMenu - a card each, ff_menu_<0|1>: their kit; click: be him)
DungeonCartoon.FFCfg <- {
    names = { table = "dc_ff_table", figs = ["dc_ff_cloud_fig", "dc_ff_seph_fig"], buttons = ["dc_ff_cloud_btn", "dc_ff_seph_btn"] }
}
DC_Keep("FFMode", false)
DC_Keep("FFPick", {})   // userid -> { human = Cloud, zombie = Sephiroth }

function DungeonCartoon::DeepClone(t)
{
    local out = clone t
    foreach (k, v in out)
        if (typeof v == "table" || typeof v == "array")
            out[k] = DungeonCartoon.DeepClone(v)
    return out
}

// CLOUD - the Barbarian's kit under his names: the Buster Sword, Braver (the leap slam), Limit Break (below half health
// he's faster, swings quicker), Climhazzard (the dive from the air)
local cloud = DungeonCartoon.DeepClone(DungeonCartoon.Models.human_barbarian)
cloud.model         <- "models/3d/cloud/cloud.mdl"
cloud.propPitch     <- 90.0
cloud.idleAnim      <- "idle"
cloud.walkAnim      <- "run"
cloud.runAnim       <- "run"
cloud.airAnim       <- "fall"
cloud.landAnim      <- "fallfinish"
cloud.attackAnim    <- ["attack", "attack2"]
cloud.animMap       <- { jump_start = "fly", use_item = "block", ["throw"] = "attack2", death_b = "defeat", death_b_pose = "defeat2",
                         idle_a = "idle", walking_a = "run", running_a = "run", jump_idle = "fall", jump_land = "fallfinish" }
cloud.displayName   <- "Cloud"
cloud.chatColor     <- "7FD4FF"
cloud.attackName    <- "Buster Sword"
cloud.attackDesc    <- "a huge sword's sweep - everything in front of you"
cloud.secondaryName <- "Braver"
cloud.secondaryDesc <- "leap where you aim and bring the sword down - zombies round you are hurt and thrown; no damage to you for 5s"
cloud.passiveName   <- "Limit Break"
cloud.passiveDesc   <- "below half health: +15% speed, 25% faster swings"
cloud.movementName  <- "Climhazzard"
cloud.movementDesc  <- "crouch while falling to drive down and shove zombies away"
cloud.maxCount      <- 10   // (round 42 - the user: 10 a team)
cloud.noSkinSets    <- true
cloud.ffOnly        <- true
if ("maxCountDefault" in cloud) delete cloud.maxCountDefault   // (the Barbarian's own limit - not his)
DungeonCartoon.Models.human_cloud <- cloud

// SEPHIROTH - the Rogue's kit under his names: the Masamune (a longer reach), Octaslash (the pounce), One Winged Angel (the
// first swing after a pause: double), Black Wing (he floats)
local seph = DungeonCartoon.DeepClone(DungeonCartoon.Models.zombie_rogue)
seph.model          <- "models/3d/sephiroth/sephiroth.mdl"
seph.propPitch      <- 90.0
seph.idleAnim       <- "idle"
seph.walkAnim       <- "run"
seph.runAnim        <- "run"
seph.airAnim        <- "falling"
seph.landAnim       <- "land"
seph.attackAnim     <- ["attack1", "attack2", "attack3", "attack6"]
seph.animMap        <- { jump_start = "fly", use_item = "cast", ["throw"] = "attack4", death_b = "defeat", death_b_pose = "defeat2",
                         idle_a = "idle", walking_a = "run", running_a = "run", jump_idle = "falling", jump_land = "land" }
seph.displayName    <- "Sephiroth"
seph.chatColor      <- "C8D0E8"
seph.attackName     <- "Masamune"
seph.attackDesc     <- "the long blade - a longer reach than any claw"
seph.attackDistance <- 230.0
seph.secondaryName  <- "Octaslash"
seph.secondaryDesc  <- "dash forward and cut down the first human you reach"
seph.passiveName    <- "One Winged Angel"
seph.passiveDesc    <- "your first swing after 5s without attacking deals double damage"
seph.doubleJump     <- false
seph.movementName   <- "Black Wing"
seph.movementDesc   <- "hold Space in the air to float on his wing"
seph.movement       <- DungeonCartoon.DeepClone(DungeonCartoon.Models.zombie_mage.movement)
seph.maxCount       <- 10
seph.ffOnly         <- true
// (round 47 - the user: "add a laser ability to the sephiroth character": a laser, as on the Mako Reactor - a bar of light that
// flies forward in a straight line and hurts the humans it touches) Shift + E: the Masamune Laser. Standing he sends it high
// (duck under it), crouching low (jump it). Attackerless damage, like every zombie ability - it hurts, it never infects.
seph.commandKey     <- "SephLaser"
seph.modeHint       <- "Shift + E: Masamune Laser - stand: a high one (duck it), crouch: a low one (jump it) - humans it touches are hurt (25s)"
seph.laser          <- { cooldown = 25.0, speed = 1250.0, range = 2400.0, half = 230.0, highZ = 66.0, lowZ = 14.0, thick = 6.0, damage = 25.0,
                         color = "128 255 255", width = 14.0, ahead = 48.0 }
if ("maxCountDefault" in seph) delete seph.maxCountDefault
DungeonCartoon.Models.zombie_sephiroth <- seph

local function FFSfx(name) { return "dungeon_cartoon/sfx/ff/" + name + ".mp3" }
// (round 42 - the user: "I do want more cloud sounds": the game's own - Braver: the Shield spell (no damage for 5s),
// Limit Break: a materia's chime, a Holy Font's drink: Cure; the Buster Sword and the landings: the Barbarian's)
DungeonCartoon.RoleSounds.human_cloud <- clone DungeonCartoon.RoleSounds.human_barbarian
DungeonCartoon.RoleSounds.human_cloud.secondary <- [FFSfx("cloud_shield")]
DungeonCartoon.RoleSounds.human_cloud.passive <- FFSfx("cloud_materia")
DungeonCartoon.RoleSounds.human_cloud.drink <- FFSfx("cloud_cure")
DungeonCartoon.RoleSounds.zombie_sephiroth <- {
    laser     = "npc/roller/blade_out.wav"   // (round 47: the Mako Reactor's own laser sound)
    attack    = DC_Sfx("swing_light", 3)
    hit       = DC_Sfx("hit_slice", 2)
    secondary = [FFSfx("seph_saygoodbye"), FFSfx("seph_dodgethis"), FFSfx("seph_slow"), FFSfx("seph_tolateforlaments"), FFSfx("seph_anylastwords"),
                 FFSfx("seph_iwasexpectingmore"), FFSfx("seph_pitfulfool"), FFSfx("seph_knowyourplace"), FFSfx("seph_despair")]   // Octaslash: a line
    passive   = [FFSfx("seph_impressive"), FFSfx("seph_seemsidonot"), FFSfx("seph_onlythechosen"), FFSfx("seph_yearn"), FFSfx("seph_seeyouagain")]   // One Winged Angel
    movement  = FFSfx("seph_fly")                                                                    // Black Wing
}
foreach (r in ["human_cloud", "zombie_sephiroth"])
{
    PrecacheModel(DungeonCartoon.Models[r].model)
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)   // (round 47: and the "#" name they play by - sounds.nut MusicChanName)
}

// ------------------------------------------------------------------ (round 47) SEPHIROTH'S MASAMUNE LASER
// A bar of cyan light across his front, flying forward flat (stopped by the first wall) - a beam between two glows (from a
// fixed pool of names - no new text to the engine); every human whose body it passes through is hurt once.
DC_Keep("SephLaserAt", {})   // userid -> when it's ready again
DC_Keep("SephLaserN", 0)
function DungeonCartoon::SephLaser(data)
{
    local h   = data.player
    local c   = data.cfg.laser
    local now = Time()
    local ready = (data.userid in DungeonCartoon.SephLaserAt) ? DungeonCartoon.SephLaserAt[data.userid] : 0.0
    if (now < ready && ready - now <= c.cooldown)
    {
        DungeonCartoon.CenterMsg(h, format("Masamune Laser: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    if (!h.IsAlive())
        return   // (in the Tavern too: DamageIfEnemy refuses any damage in a safe zone)
    DungeonCartoon.SephLaserAt[data.userid] <- now + c.cooldown
    local f = QAngle(0, h.EyeAngles().y, 0).Forward()
    f = Vector(f.x, f.y, 0)
    f.Norm()
    local side = Vector(-f.y, f.x, 0)
    local low  = (h.GetFlags() & FL_DUCKING) != 0
    local feet = h.GetOrigin()
    local bz   = feet.z + (low ? c.lowZ : c.highZ)
    local start = Vector(feet.x, feet.y, bz) + f * c.ahead
    // (as far as the first wall straight ahead - it never goes through into the next room)
    local reach = c.range * DC_TraceLine(start, start + f * c.range, h)
    DungeonCartoon.SephLaserN = (DungeonCartoon.SephLaserN + 1) % 32
    local pre = "dc_seph_laser_" + DungeonCartoon.SephLaserN + "_"
    local life = reach / c.speed + 0.1
    local ends = []
    foreach (k, sd in [-1.0, 1.0])
    {
        local g = SpawnEntityFromTable("env_sprite", { origin = start + side * (sd * c.half), model = "sprites/light_glow02_add.vmt", rendermode = 5,
            rendercolor = c.color, renderamt = 255, scale = 0.6, spawnflags = 1, targetname = pre + k })
        if (g != null)
        {
            EntFireByHandle(g, "Kill", "", life, null, null)
            ends.append(g)
        }
    }
    local bm = SpawnEntityFromTable("env_beam", { origin = start, LightningStart = pre + "0", LightningEnd = pre + "1", texture = "sprites/laserbeam.vmt",
        rendercolor = c.color, renderamt = 255, BoltWidth = c.width, NoiseAmplitude = 0.6, life = 0.0, spawnflags = 1 })
    if (bm != null)
    {
        bm.AcceptInput("TurnOn", "", null, null)
        EntFireByHandle(bm, "Kill", "", life, null, null)
    }
    DungeonCartoon.PlayRoleSound(data.cfg, "laser", h)
    DungeonCartoon.CenterMsg(h, low ? "Masamune Laser - LOW: they have to jump it" : "Masamune Laser - HIGH: they have to duck it", 1.2)
    DungeonCartoon.RunOverTime(start, life + 0.2, { h = h, ends = ends, start = start, f = f, side = side, bz = bz, reach = reach, hit = {}, last = 0.0 },
        function(v) {
            local d = (Time() - v.started) * c.speed
            if (d > v.reach)
                d = v.reach
            local at = v.start + v.f * d
            foreach (k, g in v.ends)
                if (g.IsValid())
                    g.SetAbsOrigin(at + v.side * ((k == 0) ? -c.half : c.half))
            // everyone it swept past since the last look - their body (crouched: shorter) across its height
            for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.start + v.f * ((v.last + d) * 0.5), (d - v.last) * 0.5 + c.half + 40.0); )
            {
                if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || (p in v.hit))
                    continue
                local o = p.GetOrigin() - v.start
                local along = o.x * v.f.x + o.y * v.f.y
                local across = o.x * v.side.x + o.y * v.side.y
                if (along < v.last - 24.0 || along > d + 24.0 || fabs(across) > c.half + 16.0)
                    continue
                local top = p.GetOrigin().z + (((p.GetFlags() & FL_DUCKING) != 0) ? 54.0 : 72.0)
                if (v.bz + c.thick < p.GetOrigin().z || v.bz - c.thick > top)
                    continue   // (over it - or under it)
                v.hit[p] <- true
                if (!v.h.IsValid())
                    continue
                // (as every zombie ability: DamageIfEnemy deals it with no attacker - it hurts, it never infects; armour, the Tavern)
                if (DungeonCartoon.DamageIfEnemy(p, c.damage, v.h))
                    DungeonCartoon.Fx(Vector(p.GetOrigin().x, p.GetOrigin().y, v.bz), "sword_impact", 0.6)
            }
            v.last = d
            return d < v.reach
        })
}

// the music while the mode is on: the track the map would play -> Final Fantasy's (music.nut MusicResolve)
// (round 42 - the user: "The same song cannot loop play something else from ff map so it goes on a shuffle board with
// some different songs": every part a playlist - shuffled, never the same track twice in a row (music.nut MusicListNow);
// and no wind, drips or dungeon noises while the mode is on - "we do not need the eviroment sounds during the ff mode")
DungeonCartoon.FFMusicCfg <- {
    tavern  = ["ff_prelude", "ff_cosmo_canyon", "ff_closed_village", "ff_planet_guardian"]
    dungeon = ["ff_mako_reactor", "ff_bombing_mission", "ff_fight_on", "ff_black_water", "ff_forgotten_city", "ff_jenova",
               "ff_trail_of_blood", "ff_battle_forgotten", "ff_chaotic_battlefield", "ff_jenova_short"]
    boss    = ["ff_owa_a", "ff_boss_theme", "ff_birth_of_god", "ff_otherworld"]
    escape  = ["ff_hurry", "ff_hurry_up", "ff_hurry_x"]   // (after a boss: the run out)
    victory = "ff_victory"
    // what the map plays -> which list: its first match (anything else plays as it is)
    byName  = [["isles_escape", "escape"], ["isles_knight", "boss"], ["dungeon_", "dungeon"], ["rift", "dungeon"], ["world_", "dungeon"],
               ["isles_bed", "dungeon"], ["bed", "dungeon"]]
    lengths = { ff_prelude = 171.207, ff_bombing_mission = 120.79, ff_mako_reactor = 160.444, ff_fight_on = 167.027, ff_hurry = 148.167,
                ff_black_water = 160.313, ff_forgotten_city = 159.713, ff_jenova = 166.113, ff_owa_a = 169.247, ff_owa_b = 63.242, ff_owa_c = 41.404,
                ff_cosmo_canyon = 242.05, ff_closed_village = 166.14, ff_planet_guardian = 150.13, ff_trail_of_blood = 153.63,
                ff_battle_forgotten = 160.16, ff_chaotic_battlefield = 150.15, ff_jenova_short = 78.73, ff_boss_theme = 135.86,
                ff_birth_of_god = 152.48, ff_otherworld = 131.08, ff_hurry_up = 151.56, ff_hurry_x = 162.17 }
}
foreach (k, v in DungeonCartoon.FFMusicCfg.lengths)
{
    DungeonCartoon.MusicCfg.lengths[k] <- v
    PrecacheSound(DungeonCartoon.MusicPath(k))
}
PrecacheSound(DungeonCartoon.MusicPath(DungeonCartoon.FFMusicCfg.victory))
DungeonCartoon.MusicCfg.prefixVolumes.ff_ <- 0.55

// `name` (what music.nut's MusicResolve came to - a track or a playlist): Final Fantasy's while the mode is on
function DungeonCartoon::FFMusic(want, resolved)
{
    local c = DungeonCartoon.ModeMusicCfg()   // (round 47: or the LOTR mode's)
    if (c == null || resolved == null)
        return resolved
    local first = (typeof resolved == "array") ? resolved[0] : resolved
    if (want == DungeonCartoon.MusicCfg.air || first.find("air") == 0)
        return null   // (round 42: no wind, no drips)
    if (DungeonCartoon.MusicZoneNow == "tavern")
        return c.tavern
    if (DungeonCartoon.MusicIsBoss(want) || first.find("boss_") == 0)
        return resolved   // (2026-10-18 - the user: "during bosses and secret bosses we should use the actual music of the boss instead of the modifier": was c.boss, the mode's list)
    foreach (m in c.byName)
        if (first.find(m[0]) != null)
            return c[m[1]]
    return resolved
}

// (round 47) the music lists of the mode that's on - Final Fantasy's, the Lord of the Rings' - or null (music.nut too)
function DungeonCartoon::ModeMusicCfg()
{
    if (DungeonCartoon.FFMode)
        return DungeonCartoon.FFMusicCfg
    if (("LOTRMode" in DungeonCartoon) && DungeonCartoon.LOTRMode)
        return DungeonCartoon.LOTRMusicCfg
    return null
}

// the admin room's button: on / off - the table, the music
// (sync false: switched off by the other mode's switch - it syncs the music once, for the mode that's on: two syncs in
// one tick left the first one's track playing under the second's - round 47, the user: "2 music playing at same time")
function DungeonCartoon::FFSwitch(on, sync = true)
{
    if (on && ("LOTRMode" in DungeonCartoon) && DungeonCartoon.LOTRMode)
        DungeonCartoon.LOTRSwitch(false, false)   // (round 47 - the user: "both modes cannot be played at the same time")
    DungeonCartoon.FFMode = on
    DungeonCartoon.FFShowTable()
    if (sync && ("GradeApply" in DungeonCartoon))
        DungeonCartoon.GradeApply()   // (round 42: the mode's own grade - green and dim - cutscene.nut)
    if (sync)
        DungeonCartoon.MusicSyncAll()
    if (on)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x077FD4FFFINAL FANTASY MODE \x07FFFFFFis on - something has appeared in the Tavern...")
    else
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAAFinal Fantasy mode is off.")
}

// the secret table: there (shown, its buttons work) only while the mode is on - every round (its entities come back)
function DungeonCartoon::FFShowTable()
{
    local c = DungeonCartoon.FFCfg.names
    local on = DungeonCartoon.FFMode
    local shown = [c.table]
    foreach (f in c.figs)
        shown.append(f)
    foreach (n in shown)
        for (local e = null; e = Entities.FindByName(e, n); )
            e.AcceptInput(on ? "Enable" : "Disable", "", null, null)
    foreach (n in c.buttons)
        for (local e = null; e = Entities.FindByName(e, n); )
            e.AcceptInput(on ? "Unlock" : "Lock", "", null, null)
}
DC_EveryRound(function() { DungeonCartoon.FFShowTable() })   // (the map's entities are there when a round's scripts run)

function DungeonCartoon::FFPickOf(p)
{
    local d = DungeonCartoon.RecordOf(p)
    if (d == null)
        return null
    if (!(d.userid in DungeonCartoon.FFPick))
        DungeonCartoon.FFPick[d.userid] <- { human = false, zombie = false }
    return DungeonCartoon.FFPick[d.userid]
}

// (classes.nut ChooseRole) their Final Fantasy pick for `team`, if the mode is on and there's room - else null
function DungeonCartoon::FFRoleFor(hPlayer, team)
{
    if (!DungeonCartoon.FFMode)
        return null
    local pick = DungeonCartoon.FFPickOf(hPlayer)
    if (pick == null)
        return null
    local role = (team == DC_HUMAN_TEAM) ? (pick.human ? "human_cloud" : null) : (pick.zombie ? "zombie_sephiroth" : null)
    if (role == null || !DungeonCartoon.RoleHasRoom(role, hPlayer.entindex()))
        return null
    return role
}

function DungeonCartoon::FFTableUse(p, team)
{
    if (!DungeonCartoon.FFMode || p == null || !p.IsValid() || !p.IsAlive())
        return
    local pick = DungeonCartoon.FFPickOf(p)
    local d = DungeonCartoon.RecordOf(p)
    if (pick == null || d == null)
        return
    local role = (team == DC_HUMAN_TEAM) ? "human_cloud" : "zombie_sephiroth"
    local key = (team == DC_HUMAN_TEAM) ? "human" : "zombie"
    local name = DungeonCartoon.Models[role].displayName
    // (round 42 - the user: "it should be insta applied if there is room and work like the class selection": one click
    // picks him - and makes you him now if you can be; it only un-picks him when he's already your pick and can't be
    // applied now - the menu line says which)
    if (d.role == role)
    {
        pick[key] = true
        DungeonCartoon.CenterMsg(p, "You are " + name + "!", 2.0)
        return
    }
    if (DungeonCartoon.ClassTeamOf(p) != team)
    {
        // (2026-10-16 - the user: "just block them from picking the class ... because their not on the right team ... similar to
        // how the main class system already works") the other team's card: nothing - as the class menu's other page
        DungeonCartoon.CenterMsg(p, name + ((team == DC_HUMAN_TEAM) ? " is for humans - you're a zombie now" : " is for zombies - you're a human now"), 2.0)
        return
    }
    if (pick[key] && !DungeonCartoon.FFCanNow(p, team))
    {
        pick[key] = false
        DungeonCartoon.CenterMsg(p, "You won't be " + name + " any more", 2.0)
        return
    }
    pick[key] = true
    if (DungeonCartoon.FFCanNow(p, team))
    {
        if (DungeonCartoon.RoleHasRoom(role, p.entindex()))
        {
            DungeonCartoon.SwitchClass(d, role)
            DungeonCartoon.CenterMsg(p, "You are " + name + "!", 2.0)
            return
        }
        DungeonCartoon.CenterMsg(p, name + " is FULL (10) - you'll be him when there's room", 2.5)
        return
    }
    DungeonCartoon.CenterMsg(p, (team == DC_HUMAN_TEAM) ? "You'll be Cloud from your next life" : "When you turn - you'll be Sephiroth (10 at most)", 2.5)
}

// (round 42) can a click make them him right now: on that team, alive, classes on. (2026-10-16 - the user: a click on
// Sephiroth "does not instantly give me sephiroth" - a zombie past its 10 s class window got "when you turn") the tables
// (FF and LOTR - their menus and buttons) are only reached at the Tavern's table: a click there is always now
function DungeonCartoon::FFCanNow(p, team)
{
    local d = DungeonCartoon.RecordOf(p)
    return d != null && !d.dying && p.IsAlive() && DungeonCartoon.ClassTeamOf(p) == team && p.GetTeam() == team && DungeonCartoon.ClassCfg.enabled
}

// E by the secret table's figures (core.nut - no buttons: hidden, the table mustn't be in anyone's way): the one they
// look at, close enough
function DungeonCartoon::FFUse(data)
{
    local p = data.player
    local eye = p.EyePosition()
    local fw = p.EyeAngles().Forward()
    foreach (k, n in DungeonCartoon.FFCfg.names.figs)
    {
        // (2026-10-30 - the user: "Add the special modes table to the marathon room") the Tavern's and the camp's: every figure of the name
        for (local f = null; f = Entities.FindByName(f, n); )
        {
            local d = f.GetOrigin() + Vector(0, 0, 14) - eye
            local l = d.Length()
            if (l > 120.0)
                continue
            if ((d.x * fw.x + d.y * fw.y + d.z * fw.z) / l < 0.6)
                continue
            DungeonCartoon.FFMenuOpen(p, k)   // (round 42 - the user: "setup a proper menu for cloud and sephiroth")
            return true
        }
    }
    return false
}

// ---------------------------------------------------------------- their menu (round 42)
// E by a figure: a card each - Cloud (the humans') / Sephiroth (the zombies') - their kit and how many are taken.
//   A / D (or the mouse): the other one      click: be him (Cloud now, if classes can change; Sephiroth when you turn) -
//   again: not any more      E or right click: close
// The frames: dungeon_cartoon_materials/menu/ff_menu_<0|1> (claude_tools/ff_mode/ff_menu_render.py); the live line
// under the card (MenuText) says how many are taken and what a click does now.
DungeonCartoon.FFMenuCfg <- {
    material = "dungeon_cartoon_materials/menu/ff_menu_%d"
    roles    = ["human_cloud", "zombie_sephiroth"]
    infoX    = -1
    infoY    = 0.86
    pick     = FFSfx("cloud_materia")
}
PrecacheSound(DungeonCartoon.FFMenuCfg.pick)

function DungeonCartoon::FFMenuOpen(p, sel)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || !DungeonCartoon.FFMode)
        return false
    local data = DungeonCartoon.RecordOf(p)
    if (data == null)
        return false
    if (DungeonCartoon.ClassMenuIsOpen(data))
    {
        if (Time() - data.menu.t0 >= 0.3)
            DungeonCartoon.ClassMenuClose(data)
        return false
    }
    if (Time() - DungeonCartoon.ClassMenuShutAt(p) < 0.5)
        return false
    local eye = p.EyeAngles()
    data.menu <- { kind = "ff", sel = sel, yaw = eye.y, pitch = eye.x, t0 = Time(), at = p.GetOrigin(), move = p.GetMoveType(), team = data.team }
    p.SetAbsVelocity(Vector(0, 0, 0))
    p.SetMoveType(0, 0)
    DungeonCartoon.ClassMenuSound(p, "soundOpen")
    local hh = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
    data.menu.hud <- DungeonCartoon.ClassMenuCfg.hideHud & ~hh
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", hh | DungeonCartoon.ClassMenuCfg.hideHud)
    foreach (ch in [1, 2, 3, 4, 5])
    {
        DungeonCartoon.MenuTextNow = true
        DungeonCartoon.ScreenText(p, ch, " ", "255 255 255", -1, 0.5, 0.05, 0.0, 0.0)
        DungeonCartoon.MenuTextNow = false
    }
    ClientPrint(p, DC_PRINT_CENTER, " ")
    DungeonCartoon.FFMenuShow(data)
    return true
}

// (classes.nut ClassMenuThink hands it over while it's open)
function DungeonCartoon::FFMenuThink(data, buttons, pressed)
{
    local m = data.menu
    local p = data.player
    if (!p.IsAlive() || !DungeonCartoon.FFMode || (p.GetOrigin() - m.at).Length() > DungeonCartoon.ClassMenuCfg.leaveDist)
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (Time() - m.t0 < 0.3)
        pressed = 0
    if (pressed & (IN_USE | IN_ATTACK2))
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (pressed & IN_ATTACK1)
    {
        // (closed first - becoming Cloud now builds them anew, as the class menu's click does)
        local team = (m.sel == 0) ? DC_HUMAN_TEAM : DC_ZOMBIE_TEAM
        DungeonCartoon.ClassMenuClose(data)
        EmitSoundEx({ sound_name = DungeonCartoon.FFMenuCfg.pick, volume = 0.8, pitch = 100, channel = 0, entity = p, filter_type = 4 })
        DungeonCartoon.FFTableUse(p, team)
        return
    }
    local dx = 0
    if (pressed & IN_MOVELEFT) dx = -1
    if (pressed & IN_MOVERIGHT) dx = 1
    local turn = p.EyeAngles().y - m.yaw
    while (turn > 180.0) turn -= 360.0
    while (turn < -180.0) turn += 360.0
    if (fabs(turn) >= DungeonCartoon.ClassMenuCfg.stepYaw)
    {
        m.yaw = p.EyeAngles().y
        dx = (turn > 0.0) ? -1 : 1
    }
    if (dx != 0)
    {
        local was = m.sel
        m.sel = (dx > 0) ? 1 : 0
        if (m.sel != was)
        {
            DungeonCartoon.ClassMenuSound(p, "soundMove")
            DungeonCartoon.FFMenuShow(data)
        }
    }
}

// the line under the card: how many are taken, and what a click does now (a handful of fixed texts - the string pool)
function DungeonCartoon::FFMenuLine(p, sel)
{
    local role = DungeonCartoon.FFMenuCfg.roles[sel]
    local cfg = DungeonCartoon.Models[role]
    local pick = DungeonCartoon.FFPickOf(p)
    local mine = pick != null && pick[(sel == 0) ? "human" : "zombie"]
    local d = DungeonCartoon.RecordOf(p)
    local n = DungeonCartoon.GetRoleCount(role)
    local line = n + " / " + cfg.maxCount + " taken"
    local team = (sel == 0) ? DC_HUMAN_TEAM : DC_ZOMBIE_TEAM
    local now = DungeonCartoon.FFCanNow(p, team)
    if (d != null && d.role == role)
        line += "  -  you are " + cfg.displayName
    else if (mine)
        line += "  -  " + ((sel == 0) ? "you'll be Cloud" : "you'll be Sephiroth when you turn")
    local wrong = DungeonCartoon.ClassTeamOf(p) != team   // (2026-10-16: the other team's card - as the class menu's other page)
    local click = (d != null && d.role == role) ? "(you are him)" : wrong ? ((team == DC_HUMAN_TEAM) ? "humans only - you're a zombie" : "zombies only - you're a human")
        : (mine && !now) ? "CLICK: not any more"
        : now ? ((sel == 0) ? "CLICK: be Cloud NOW" : "CLICK: be Sephiroth NOW") : ((sel == 0) ? "CLICK: be Cloud next life" : "CLICK: be Sephiroth when you turn")
    line += "\n" + click
    return line + "     A / D: the other one     E: close"
}

function DungeonCartoon::FFMenuShow(data)
{
    local m = data.menu
    local p = data.player
    local c = DungeonCartoon.FFMenuCfg
    p.SetScriptOverlayMaterial(format(c.material, m.sel))
    DungeonCartoon.MenuText(p, DungeonCartoon.FFMenuLine(p, m.sel), (m.sel == 0) ? "127 212 255" : "200 208 232", c.infoX, c.infoY, 30.0, 0.0, 0.1)
}

::DC_FFCloud <- function() { DungeonCartoon.FFTableUse(DC_Caller(this), DC_HUMAN_TEAM) }
::DC_FFSeph  <- function() { DungeonCartoon.FFTableUse(DC_Caller(this), DC_ZOMBIE_TEAM) }


// ================================================================================================= LORD OF THE RINGS MODE
// (round 47 - the user: "1 more additional modifier called LOTR that can be toggled in the admin room and works similar to
// the FF mode ... White Knight, Gandalf (humans) ... Balrog, Troll (zombies) ... scale the characters to approximately the
// right size like the other characters ... add various music from the map itself just like done from the final fantasy
// mode ... a menu, a table next to the FF ones aswell ... both modes cannot be played at the same time")
//   * the admin room's LORD OF THE RINGS button (DC_AdminDo(18)) switches it - and the Final Fantasy mode off (and back)
//   * while it's on: the Tavern's second secret table (beside the FF one - claude_tools/tavern.py) shows, four figures on
//     it; E by one: their menu (LOTRMenu - a card each, lotr_menu_<0..3>); click: be them (as the FF table)
//   * at most 5 of each at once - 10 a team, as the FF mode; not in the class menu - only the table gives them
//   * the music: ze_lotr_minas_tirith's own (the four are its models - claude_tools/lotr_mode/lotr_music_get.py)
// The models are the map's originals - standing up, facing forward as a player model does (lotr_mode/lotr_orient.py),
// but not our size: propScale brings each to about our classes' height (the Balrog is ~400 units tall as it comes). Each
// borrows a kit, as Cloud and Sephiroth do, under its own names; animMap: the sequences the scripts ask for -> theirs,
// animFallback for any other name a borrowed kit asks for (core.nut PropAnim).
DungeonCartoon.LOTRCfg <- {
    roles = ["human_white_knight", "human_gandalf", "zombie_balrog", "zombie_troll"]
    names = { table = "dc_lotr_table", figs = ["dc_lotr_knight_fig", "dc_lotr_gandalf_fig", "dc_lotr_balrog_fig", "dc_lotr_troll_fig"] }
    perClass = 5
}
DC_Keep("LOTRMode", false)
DC_Keep("LOTRPick", {})   // userid -> { human = their LOTR human (or null), zombie = their LOTR zombie (or null) }

local function LOTRClass(kitOf, own, map, fallback, t)
{
    local c = DungeonCartoon.DeepClone(DungeonCartoon.Models[kitOf])
    foreach (k in ["maxCountDefault", "unlock", "commandKey", "modeHint", "phase", "lookBody", "skins", "propPitch"])
        if (k in c)
            delete c[k]
    foreach (k, v in t)
        c[k] <- v
    local am = {}
    foreach (s in own)
        am[s] <- s
    foreach (k, v in map)
        am[k] <- v
    c.animMap      <- am
    c.animFallback <- fallback
    c.noSkinSets   <- true
    c.lotrOnly     <- true
    c.maxCount     <- DungeonCartoon.LOTRCfg.perClass
    return c
}
local function LOTRSfx(name) { return "dungeon_cartoon/sfx/lotr/" + name + ".mp3" }

// THE WHITE KNIGHT - the Knight's kit: the Sword of Gondor, the Charge of the White City (Gondor's horn), Mithril Mail
DungeonCartoon.Models.human_white_knight <- LOTRClass("human_knight",
    ["dog_defense", "dog_run", "dog_sword1", "dog_sword2", "dog_sword3", "dog_sword1heavy", "dog_sword2heavy", "dog_die", "dog_die_loop"],
    // (2026-12-21 - the user: "White knight when standing still does some weird animation. Keep the running animation at all
    // times when also standing still. Same goes for Gandalf") standing, in the air and landing: his run - was dog_defense
    { idle_a = "dog_run", walking_a = "dog_run", running_a = "dog_run", jump_start = "dog_run", jump_idle = "dog_run",
      jump_land = "dog_run", ["throw"] = ["dog_sword1", "dog_sword2", "dog_sword3"], use_item = "dog_sword1heavy",
      death_b = "dog_die", death_b_pose = "dog_die_loop" }, "dog_run", {
    model         = "models/dog_jugger.mdl"
    propScale     = 0.7      // (~157 tall as it comes, its sword raised - lotr_mode/lotr_portraits.py)
    idleAnim      = "dog_run"
    walkAnim      = "dog_run"
    runAnim       = "dog_run"
    airAnim       = "dog_run"
    landAnim      = "dog_run"
    attackAnim    = ["dog_sword1", "dog_sword2", "dog_sword3"]
    secondaryAnim = "dog_sword1heavy"
    displayName   = "White Knight"
    chatColor     = "F2F2EC"
    attackName    = "Sword of Gondor"
    attackDesc    = "a sweep of the sword"
    secondaryName = "Charge of the White City"
    secondaryDesc = "charge forward, bowling zombies over; no damage to you for 8s"
    passiveName   = "Mithril Mail"
    movementName  = "Rally"
})

// GANDALF - the Mage's kit: the Flame of Anor, "You Shall Not Pass!" (the nova that throws them back), the Eagles' wind
DungeonCartoon.Models.human_gandalf <- LOTRClass("human_mage",
    ["gandalf_attack1", "gandalf_attack2", "gandalf_run", "gandalf_die", "gandalf_die_idle"],
    { idle_a = "gandalf_run", walking_a = "gandalf_run", running_a = "gandalf_run", jump_start = "gandalf_run",   // (2026-12-21: his run standing too - was gandalf_attack1)
      jump_idle = "gandalf_run", jump_land = "gandalf_run", ["throw"] = "gandalf_attack2", use_item = "gandalf_attack2",
      gandalf_bolt = "gandalf_attack2",
      death_b = "gandalf_die", death_b_pose = "gandalf_die_idle" }, "gandalf_run", {
    model         = "models/player/slow/amberlyn/lotr/gandalf/slow_hannibal_rafuron.mdl"
    propScale     = 1.15     // (a player model's size as it comes - our classes stand taller)
    idleAnim      = "gandalf_run"
    walkAnim      = "gandalf_run"
    runAnim       = "gandalf_run"
    airAnim       = "gandalf_run"
    landAnim      = "gandalf_run"
    attackAnim    = "gandalf_bolt"      // (round 47 - the user: not the right click's: the opening thrust of his long move only)
    secondaryAnim = "gandalf_attack2"   // (the staff raised overhead - held to the burst)
    animTimes     = { gandalf_bolt = 0.8, gandalf_attack2 = 3.6 }
    displayName   = "Gandalf"
    chatColor     = "D8D8E8"
    attackName    = "Flame of Anor"
    attackDesc    = "a ball of white fire where you aim"
    secondaryName = "You Shall Not Pass!"
    secondaryDesc = "plant your staff and speak the words (you can't move) - 3.5s in, white light bursts out round you and throws every zombie in it far away"
    // (round 47 - the user: "the right click is the one that you charge to build up the shall not pass effect. only when
    // the sound effect finishes is when it is cast ... a burst that pushes all zombies away" - white: ShallNotPass)
    secondaryType = "shall_not_pass"
    special       = { charge = 3.5, radius = 380.0, height = 120.0, damage = 25.0, push = 750.0, color = "255 255 255",
                      glowZ = 62.0, pulse = 1.25 }
    passiveName   = "Secret Fire"
    passiveDesc   = "each Flame of Anor hit takes 2s off You Shall Not Pass!"
    // (round 47 - the user: "Gandalf space ... something more unique to LOTR" - not the Mage's hover: the Eagles)
    movementName  = "Call of the Eagles"
    movementDesc  = "press Space in the air: a great eagle swoops you up and forward, then you glide down slowly (10s)"
    movement      = { type = "eagle_lift", cooldown = 10.0, speed = 480.0, up = 420.0, glide = 2.5, glideFall = 110.0,
                      particle = "dc_dust_puff", color = "255 255 255" }
})

// THE BALROG - the Skeleton Warrior's swing and armour, the Whip of Flame and Shadow and Flame; (round 47 - the user: "his
// right click is the one that gives speed and makes him stuck to the ground ... idk about what his R should do figure
// something out") RIGHT CLICK Demon's Roar (DemonRoar: planted while he roars - the zombies round him faster), R Wings of
// Shadow (movement.nut wing_leap: a wing-beat leap forward)
DungeonCartoon.Models.zombie_balrog <- LOTRClass("zombie_warrior",
    ["idle_lower", "walk_lower", "run_lower", "Jump", "Idle_Shoot_KNIFE", "balrog_attack1", "balrog_groar", "balrog_death", "balrog_death_idle"],
    { idle_a = "idle_lower", walking_a = "walk_lower", running_a = "run_lower", jump_start = "Jump", jump_idle = "Jump",
      jump_land = "idle_lower", ["throw"] = ["Idle_Shoot_KNIFE", "balrog_attack1"], use_item = "balrog_groar",
      death_b = "balrog_death", death_b_pose = "balrog_death_idle" }, "idle_lower", {
    model         = "models/player/slow/amberlyn/lotr/balrog/balrog_rafuron_hannibal.mdl"
    propScale     = 0.22     // (~400 units tall as it comes - a boss's size; its wings ~1366 across: ~300 here)
    idleAnim      = "idle_lower"
    walkAnim      = "walk_lower"
    runAnim       = "run_lower"
    airAnim       = "Jump"
    landAnim      = "idle_lower"
    attackAnim    = ["Idle_Shoot_KNIFE", "balrog_attack1"]
    secondaryAnim = "balrog_groar"
    displayName   = "Balrog"
    chatColor     = "FF7A3D"
    attackName    = "Whip of Flame"
    attackDesc    = "a lash of the fiery whip"
    secondaryName = "Demon's Roar"
    secondaryDesc = "plant yourself and roar (2.5s - nothing moves you) - the zombies round you run 15% faster for 5s (not Balrogs)"
    secondaryType = "demon_roar"
    special       = { root = 2.5, radius = 400.0, speed = 1.15, duration = 5.0, particle = "dc_dust_burst",
                      glowSprite = "sprites/redglow1.vmt", glowColor = "255 110 40", glowScale = 0.3, color = "255 110 40" }
    passiveName   = "Shadow and Flame"
    passiveDesc   = "20% less damage from human abilities, and they push you back a bit less (not while your roar's speed lasts)"
    movementName  = "Wings of Shadow"
    movementDesc  = "press R: one beat of your wings throws you forward through the air (from the ground)"
    movement      = { type = "wing_leap", cooldown = 12.0, speed = 620.0, up = 360.0, particle = "fireball_impact" }
})

// THE TROLL - the Hollow's heavy kit: the Club Smash, the Troll Charge (through them - shoves, no damage), Stone Hide.
// (Not the Hollow's Soul Phase - a troll doesn't go see-through)
DungeonCartoon.Models.zombie_troll <- LOTRClass("zombie_hollow",
    ["idle_lower", "walk_lower", "run_lower", "Jump", "Idle_Shoot_KNIFE", "crouch_idle_lower"],
    { idle_a = "idle_lower", walking_a = "walk_lower", running_a = "run_lower", jump_start = "Jump", jump_idle = "Jump",
      jump_land = "idle_lower", ["throw"] = "Idle_Shoot_KNIFE", use_item = "run_lower",
      death_b = "crouch_idle_lower", death_b_pose = "crouch_idle_lower" }, "idle_lower", {
    model         = "models/player/slow/amberlyn/lotr/troll/slow.mdl"
    propScale     = 0.8      // (~120 tall as it comes, its horns)
    idleAnim      = "idle_lower"
    walkAnim      = "walk_lower"
    runAnim       = "run_lower"
    airAnim       = "Jump"
    landAnim      = "idle_lower"
    attackAnim    = "Idle_Shoot_KNIFE"   // (round 47 - the user: not its Walk/Run_Shoot_knife - delta layers, broken alone)
    secondaryAnim = "run_lower"
    displayName   = "Troll"
    chatColor     = "9DB08A"
    attackName    = "Club Smash"
    attackDesc    = "a wide, long club sweep"
    secondaryName = "Troll Charge"
    special       = { radius = 70.0, time = 0.45, speed = 1100.0, particle = "dc_dust_burst", shove = 450.0 }   // (the Hollow's dash - dust, not its soul fire)
    secondaryDesc = "charge forward through anyone in your way - humans you pass are shoved aside (no damage)"
    passiveName   = "Troll Rage"
    movementName  = "Stone Hide"
})

// (round 47 - the user: "give whiteknight longer immunity when charging - extend it with 3 seconds") 5s -> 8s, his alone
DungeonCartoon.Models.human_white_knight.special.immuneTime <- DungeonCartoon.Models.human_knight.special.immuneTime + 3.0

// their sounds: their kits' own, with the map's - Gondor's horn on the charge, the Balrog's scream, falling rock
DungeonCartoon.RoleSounds.human_white_knight <- clone DungeonCartoon.RoleSounds.human_knight
DungeonCartoon.RoleSounds.human_white_knight.secondary <- LOTRSfx("horn")
DungeonCartoon.RoleSounds.human_gandalf <- clone DungeonCartoon.RoleSounds.human_mage
DungeonCartoon.RoleSounds.human_gandalf.secondary <- LOTRSfx("shall_not_pass")   // (ze_lotr_mines_of_moria's - 7.5s; the charge 3.5s of it)
DungeonCartoon.RoleSounds.human_gandalf.burst <- DC_Sfx("cast_holy")
DungeonCartoon.RoleSounds.human_gandalf.movement <- DC_Sfx("whoosh_long")   // (the eagle's wingbeat)
DungeonCartoon.RoleSounds.zombie_balrog <- clone DungeonCartoon.RoleSounds.zombie_warrior
DungeonCartoon.RoleSounds.zombie_balrog.secondary <- LOTRSfx("balrog_scream")
DungeonCartoon.RoleSounds.zombie_balrog.movement <- DC_Sfx("whoosh_big", 2)   // (round 47 - the user: his R not the scream too - a wing beat)
DungeonCartoon.RoleSounds.zombie_troll <- clone DungeonCartoon.RoleSounds.zombie_hollow
DungeonCartoon.RoleSounds.zombie_troll.secondary <- LOTRSfx("fall_rock")
foreach (r in DungeonCartoon.LOTRCfg.roles)
{
    PrecacheModel(DungeonCartoon.Models[r].model)
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)
}

// the music while it's on: ze_lotr_minas_tirith's own - the Tavern its spawn's and first stage's, the dungeons its middle
// stages', the bosses its last stage's and its "extreme" (FFMusic picks the mode's lists - ModeMusicCfg)
DungeonCartoon.LOTRMusicCfg <- {
    tavern  = ["lotr_spawn", "lotr_stage_1_1", "lotr_stage_1_2"]
    dungeon = ["lotr_stage_2_1", "lotr_stage_2_2", "lotr_stage_3_1", "lotr_stage_3_2", "lotr_stage_4_1", "lotr_stage_4_2"]
    boss    = ["lotr_extreme", "lotr_stage_4_3", "lotr_stage_3_3"]
    escape  = ["lotr_stage_4_3_alt", "lotr_extreme"]
    victory = "lotr_stage_4_victory"
    byName  = DungeonCartoon.FFMusicCfg.byName
    lengths = { lotr_extreme = 91.193, lotr_spawn = 44.826, lotr_stage_1_1 = 71.21, lotr_stage_1_2 = 52.349, lotr_stage_2_1 = 203.598,
                lotr_stage_2_2 = 198.4, lotr_stage_3_1 = 226.482, lotr_stage_3_2 = 259.109, lotr_stage_3_3 = 116.193,
                lotr_stage_4_1 = 156.63, lotr_stage_4_2 = 121.783, lotr_stage_4_3 = 250.331, lotr_stage_4_3_alt = 125.231,
                lotr_stage_4_victory = 42.318 }
}
foreach (k, v in DungeonCartoon.LOTRMusicCfg.lengths)
{
    DungeonCartoon.MusicCfg.lengths[k] <- v
    PrecacheSound(DungeonCartoon.MusicPath(k))
}
DungeonCartoon.MusicCfg.prefixVolumes.lotr_ <- 0.55

// the admin room's button: on / off - the table, the music. (the user: "both modes cannot be played at the same time if
// 1 is toggled the other one gets disabled": on switches the Final Fantasy mode off - FFSwitch does the same back)
function DungeonCartoon::LOTRSwitch(on, sync = true)
{
    if (on && DungeonCartoon.FFMode)
        DungeonCartoon.FFSwitch(false, false)
    DungeonCartoon.LOTRMode = on
    DungeonCartoon.LOTRShowTable()
    if (sync && ("GradeApply" in DungeonCartoon))
        DungeonCartoon.GradeApply()   // (the FF mode's green grade off again, when this one switched it off)
    if (sync)
        DungeonCartoon.MusicSyncAll()
    if (on)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07F2E6B0LORD OF THE RINGS MODE \x07FFFFFFis on - something has appeared in the Tavern...")
    else
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAALord of the Rings mode is off.")
}

// its table: there (shown) only while the mode is on - every round (its entities come back)
function DungeonCartoon::LOTRShowTable()
{
    local c = DungeonCartoon.LOTRCfg.names
    local on = DungeonCartoon.LOTRMode
    local shown = [c.table]
    foreach (f in c.figs)
        shown.append(f)
    foreach (n in shown)
        for (local e = null; e = Entities.FindByName(e, n); )
            e.AcceptInput(on ? "Enable" : "Disable", "", null, null)
}
DC_EveryRound(function() { DungeonCartoon.LOTRShowTable() })

function DungeonCartoon::LOTRPickOf(p)
{
    local d = DungeonCartoon.RecordOf(p)
    if (d == null)
        return null
    if (!(d.userid in DungeonCartoon.LOTRPick))
        DungeonCartoon.LOTRPick[d.userid] <- { human = null, zombie = null }
    return DungeonCartoon.LOTRPick[d.userid]
}

// (classes.nut ChooseRole) their LOTR pick for `team`, if the mode is on and there's room - else null
function DungeonCartoon::LOTRRoleFor(hPlayer, team)
{
    if (!DungeonCartoon.LOTRMode)
        return null
    local pick = DungeonCartoon.LOTRPickOf(hPlayer)
    if (pick == null)
        return null
    local role = pick[(team == DC_HUMAN_TEAM) ? "human" : "zombie"]
    if (role == null || !DungeonCartoon.RoleHasRoom(role, hPlayer.entindex()))
        return null
    return role
}

// a click on one of the four (its menu): as the FF table's - be them now if you can; picked already and can't be now:
// not any more
function DungeonCartoon::LOTRTableUse(p, role)
{
    if (!DungeonCartoon.LOTRMode || p == null || !p.IsValid() || !p.IsAlive())
        return
    local pick = DungeonCartoon.LOTRPickOf(p)
    local d = DungeonCartoon.RecordOf(p)
    if (pick == null || d == null)
        return
    local team = DungeonCartoon.RoleTeam(role)
    local key = (team == DC_HUMAN_TEAM) ? "human" : "zombie"
    local name = DungeonCartoon.Models[role].displayName
    if (d.role == role)
    {
        pick[key] = role
        DungeonCartoon.CenterMsg(p, "You are " + name + "!", 2.0)
        return
    }
    if (DungeonCartoon.ClassTeamOf(p) != team)
    {
        // (2026-10-16 - the user: "just block them from picking the class ... because their not on the right team ... similar to
        // how the main class system already works") the other team's card: nothing - as the class menu's other page
        DungeonCartoon.CenterMsg(p, name + ((team == DC_HUMAN_TEAM) ? " is for humans - you're a zombie now" : " is for zombies - you're a human now"), 2.0)
        return
    }
    if (pick[key] == role && !DungeonCartoon.FFCanNow(p, team))
    {
        pick[key] = null
        DungeonCartoon.CenterMsg(p, "You won't be " + name + " any more", 2.0)
        return
    }
    pick[key] = role
    if (DungeonCartoon.FFCanNow(p, team))
    {
        if (DungeonCartoon.RoleHasRoom(role, p.entindex()))
        {
            DungeonCartoon.SwitchClass(d, role)
            DungeonCartoon.CenterMsg(p, "You are " + name + "!", 2.0)
            return
        }
        DungeonCartoon.CenterMsg(p, name + " is FULL (" + DungeonCartoon.LOTRCfg.perClass + ") - you'll be them when there's room", 2.5)
        return
    }
    DungeonCartoon.CenterMsg(p, (team == DC_HUMAN_TEAM) ? "You'll be " + name + " from your next life" : "When you turn - you'll be " + name, 2.5)
}

// E by the table's figures (core.nut - as the FF table's: no buttons): the one nearest their crosshair, close enough
// (four on one table: the best-aimed one, not the first in reach)
function DungeonCartoon::LOTRUse(data)
{
    local p = data.player
    local eye = p.EyePosition()
    local fw = p.EyeAngles().Forward()
    local best = -1, bestDot = 0.6
    foreach (k, n in DungeonCartoon.LOTRCfg.names.figs)
    {
        // (2026-10-30: the Tavern's and the camp's - every figure of the name)
        for (local f = null; f = Entities.FindByName(f, n); )
        {
            local d = f.GetOrigin() + Vector(0, 0, 14) - eye
            local l = d.Length()
            if (l > 120.0 || l < 1.0)
                continue
            local dot = (d.x * fw.x + d.y * fw.y + d.z * fw.z) / l
            if (dot > bestDot)
            {
                best = k
                bestDot = dot
            }
        }
    }
    if (best < 0)
        return false
    DungeonCartoon.LOTRMenuOpen(p, best)
    return true
}

// ------------------------------------------------------------------ GANDALF'S "YOU SHALL NOT PASS!" (right click)
// The click starts it: his line (ze_lotr_mines_of_moria's - TrySecondaryAbility plays it on him) and his staff raised;
// while he speaks a white light grows on him and white rings pulse where the burst will reach. When the line ends
// (sp.charge - round 47: the user, "3 seconds less", then less again: 3.5s of its 7.5s, the line goes on over the burst) it's cast: a white flash, and every zombie in reach hurt a little and thrown far away. Dead,
// turned or gone before then: nothing.
DC_Keep("ShallNotPassN", 0)
function DungeonCartoon::Special_shall_not_pass(data, cfg, sp)
{
    local h = data.player
    // (round 47 - the user: "make him briefly stuck for the duration of his push ... just like the roar") planted till the
    // burst: no moving, no jumping, nothing pushes him (rootUntil - passives.nut KnockbackTaken)
    data.rootUntil <- Time() + sp.charge
    DungeonCartoon.ApplySlow(h, 0.01, sp.charge)
    DungeonCartoon.NoJump(h, sp.charge)
    h.SetAbsVelocity(Vector(0, 0, h.GetAbsVelocity().z))
    DungeonCartoon.Later(sp.charge + 0.05, function() {
        if (data.player != null && data.player.IsValid() && data.player.IsAlive() && DungeonCartoon.RecordOf(data.player) == data)
            DungeonCartoon.RefreshBaseSpeed(data)
    })
    local g = SpawnEntityFromTable("env_sprite", { origin = h.GetOrigin() + Vector(0, 0, sp.glowZ), model = DungeonCartoon.BossCfg.sprite,
        rendermode = 5, rendercolor = sp.color, renderamt = 90, scale = 0.2, spawnflags = 1 })
    if (g != null)
    {
        g.AcceptInput("SetParent", "!activator", h, null)
        EntFireByHandle(g, "Kill", "", sp.charge + 0.3, null, null)
    }
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.charge + 0.5, { h = h, g = g, team = h.GetTeam(), cfg = cfg, sp = sp, pulses = 0, stage = -1 },
        function(v) {
            local alive = v.h.IsValid() && v.h.IsAlive() && v.h.GetTeam() == v.team
            local t = Time() - v.started
            if (!alive || t >= v.sp.charge)
            {
                if (v.g != null && v.g.IsValid())
                    v.g.Kill()
                if (alive)
                    DungeonCartoon.ShallNotPassBurst(v.h, v.cfg, v.sp)
                return false
            }
            // (the glow grows in ten steps - a fixed set of texts for the engine: the string pool)
            local stage = (t / v.sp.charge * 10.0).tointeger()   // (not "step": RunOverTime's own callback in this scope)
            if (stage != v.stage && v.g != null && v.g.IsValid())
            {
                v.stage = stage
                v.g.AcceptInput("SetScale", format("%.1f", 0.2 + stage * 0.12), null, null)
            }
            if (t >= v.pulses * v.sp.pulse)
            {
                v.pulses++
                DungeonCartoon.AoeFlash(v.h, v.h.GetOrigin(), v.sp.radius, v.sp)
            }
            return true
        })
    return true
}

function DungeonCartoon::ShallNotPassBurst(h, cfg, sp)
{
    local feet = h.GetOrigin()
    local center = feet + Vector(0, 0, 36)
    // (2026-10-18 - the user: "This should also be applied to gandalfs right click aswell") as the humans' zones: as far up and
    // down as across (ZoneReach - abilities.nut) - it was 60 above or below his middle (sp.height / 2); a wall or a floor
    // between still stops it (EnemiesNear's ClearShot)
    local hh = DungeonCartoon.ZoneReach(sp.radius)
    DungeonCartoon.BossGlow(feet + Vector(0, 0, sp.glowZ), sp.color, 3.0, 0.6, 255)
    for (local i = 0; i < 8; i++)
    {
        local a = i * 0.785398
        DungeonCartoon.BossGlow(center + Vector(cos(a) * sp.radius * 0.55, sin(a) * sp.radius * 0.55, 0), sp.color, 0.9, 0.45, 230)
    }
    DungeonCartoon.AoeFlash(h, feet, sp.radius, sp)
    DungeonCartoon.PlayRoleSound(cfg, "burst", null, center)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, center, sp.radius, hh))
    {
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageIfEnemy(z, sp.damage, h)
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.ApplyKnockback(h, z, sp.push, feet)
        n++
    }
    if (DungeonCartoon.HitsSummons(h))
        DungeonCartoon.DamageSummonsInRadius(center, sp.radius, hh, sp.damage, h)
    DungeonCartoon.BreakHitRadius(center, sp.radius, hh, sp.damage, h)
    DungeonCartoon.CenterMsg(h, (n > 0) ? "YOU SHALL NOT PASS! - " + n + " thrown back" : "YOU SHALL NOT PASS!", 1.5)
}

// ------------------------------------------------------------------ THE BALROG'S DEMON'S ROAR (right click)
// He plants himself and roars (TrySecondaryAbility: his roar, its animation): sp.root seconds he can't move, jump or be
// pushed (rootUntil - passives.nut KnockbackTaken); the zombies round him run sp.speed x for sp.duration at once,
// glowing (as a War Cry). (round 47 - the user: "balrog or other balrogs should not get the speed increase it gives":
// never him, never another Balrog)
function DungeonCartoon::Special_demon_roar(data, cfg, sp)
{
    local h = data.player
    local now = Time()
    data.rootUntil <- now + sp.root
    DungeonCartoon.ApplySlow(h, 0.01, sp.root)
    DungeonCartoon.NoJump(h, sp.root)
    h.SetAbsVelocity(Vector(0, 0, h.GetAbsVelocity().z))
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), sp.particle, 1.5)
    if (DungeonCartoon.AoeWanted(h))
        DungeonCartoon.AoeFlash(h, h.GetOrigin(), sp.radius, sp)
    local n = 0
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin(), sp.radius); )
    {
        if (o == h || !o.IsAlive() || o.GetTeam() != DC_ZOMBIE_TEAM)
            continue
        local od = DungeonCartoon.RecordOf(o)
        if (od == null || od.dying || od.role == "zombie_balrog")
            continue
        od.rallyUntil = now + sp.duration
        od.rallyMult  = sp.speed
        DungeonCartoon.RefreshBaseSpeed(od)
        DungeonCartoon.GlowOn(o, sp.glowSprite, sp.glowColor, sp.glowScale, sp.duration)
        n++
    }
    // (the root's end puts back the speed he had before it - his own again, just after)
    DungeonCartoon.Later(sp.root + 0.05, function() {
        if (data.player != null && data.player.IsValid() && data.player.IsAlive() && DungeonCartoon.RecordOf(data.player) == data)
            DungeonCartoon.RefreshBaseSpeed(data)
    })
    DungeonCartoon.CenterMsg(h, (n > 0) ? "DEMON'S ROAR - " + n + " zombies faster" : "DEMON'S ROAR", sp.root)
    return true
}

// ---------------------------------------------------------------- its menu
// E by a figure: four cards - the White Knight, Gandalf (the humans'), the Balrog, the Troll (the zombies') - their kit.
//   A / D (or the mouse): the next one      click: be them (a human now, if classes can change; a zombie when you turn) -
//   again: not any more      E or right click: close
// The frames: dungeon_cartoon_materials/menu/lotr_menu_<0..3> (claude_tools/lotr_mode/lotr_menu_render.py); the line under
// the card (MenuText): how many are taken, what a click does now.
DungeonCartoon.LOTRMenuCfg <- {
    material = "dungeon_cartoon_materials/menu/lotr_menu_%d"
    colors   = ["242 242 236", "216 216 232", "255 122 61", "157 176 138"]
    infoX    = -1
    infoY    = 0.86
}

function DungeonCartoon::LOTRMenuOpen(p, sel)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || !DungeonCartoon.LOTRMode)
        return false
    local data = DungeonCartoon.RecordOf(p)
    if (data == null)
        return false
    if (DungeonCartoon.ClassMenuIsOpen(data))
    {
        if (Time() - data.menu.t0 >= 0.3)
            DungeonCartoon.ClassMenuClose(data)
        return false
    }
    if (Time() - DungeonCartoon.ClassMenuShutAt(p) < 0.5)
        return false
    local eye = p.EyeAngles()
    data.menu <- { kind = "lotr", sel = sel, yaw = eye.y, pitch = eye.x, t0 = Time(), at = p.GetOrigin(), move = p.GetMoveType(), team = data.team }
    p.SetAbsVelocity(Vector(0, 0, 0))
    p.SetMoveType(0, 0)
    DungeonCartoon.ClassMenuSound(p, "soundOpen")
    local hh = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
    data.menu.hud <- DungeonCartoon.ClassMenuCfg.hideHud & ~hh
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", hh | DungeonCartoon.ClassMenuCfg.hideHud)
    foreach (ch in [1, 2, 3, 4, 5])
    {
        DungeonCartoon.MenuTextNow = true
        DungeonCartoon.ScreenText(p, ch, " ", "255 255 255", -1, 0.5, 0.05, 0.0, 0.0)
        DungeonCartoon.MenuTextNow = false
    }
    ClientPrint(p, DC_PRINT_CENTER, " ")
    DungeonCartoon.LOTRMenuShow(data)
    return true
}

// (classes.nut ClassMenuThink hands it over while it's open)
function DungeonCartoon::LOTRMenuThink(data, buttons, pressed)
{
    local m = data.menu
    local p = data.player
    if (!p.IsAlive() || !DungeonCartoon.LOTRMode || (p.GetOrigin() - m.at).Length() > DungeonCartoon.ClassMenuCfg.leaveDist)
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (Time() - m.t0 < 0.3)
        pressed = 0
    if (pressed & (IN_USE | IN_ATTACK2))
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (pressed & IN_ATTACK1)
    {
        local role = DungeonCartoon.LOTRCfg.roles[m.sel]
        DungeonCartoon.ClassMenuClose(data)
        DungeonCartoon.ClassMenuSound(p, "soundPick", 125)   // (round 47 - the user: no horn when you pick - the class menu's sound)
        DungeonCartoon.LOTRTableUse(p, role)
        return
    }
    local dx = 0
    if (pressed & IN_MOVELEFT) dx = -1
    if (pressed & IN_MOVERIGHT) dx = 1
    local turn = p.EyeAngles().y - m.yaw
    while (turn > 180.0) turn -= 360.0
    while (turn < -180.0) turn += 360.0
    if (fabs(turn) >= DungeonCartoon.ClassMenuCfg.stepYaw)
    {
        m.yaw = p.EyeAngles().y
        dx = (turn > 0.0) ? -1 : 1
    }
    if (dx != 0)
    {
        local n = DungeonCartoon.LOTRCfg.roles.len()
        m.sel = ((m.sel + dx) % n + n) % n
        DungeonCartoon.ClassMenuSound(p, "soundMove")
        DungeonCartoon.LOTRMenuShow(data)
    }
}

// the line under the card: how many are taken, and what a click does now (a handful of fixed texts - the string pool)
function DungeonCartoon::LOTRMenuLine(p, sel)
{
    local role = DungeonCartoon.LOTRCfg.roles[sel]
    local cfg = DungeonCartoon.Models[role]
    local team = DungeonCartoon.RoleTeam(role)
    local pick = DungeonCartoon.LOTRPickOf(p)
    local mine = pick != null && pick[(team == DC_HUMAN_TEAM) ? "human" : "zombie"] == role
    local d = DungeonCartoon.RecordOf(p)
    local line = DungeonCartoon.GetRoleCount(role) + " / " + cfg.maxCount + " taken"
    local now = DungeonCartoon.FFCanNow(p, team)
    local nm = cfg.displayName
    if (d != null && d.role == role)
        line += "  -  you are " + nm
    else if (mine)
        line += "  -  " + ((team == DC_HUMAN_TEAM) ? "you'll be " + nm : "you'll be " + nm + " when you turn")
    local wrong = DungeonCartoon.ClassTeamOf(p) != team   // (2026-10-16: the other team's card - as the class menu's other page)
    local click = (d != null && d.role == role) ? "(you are " + nm + ")" : wrong ? ((team == DC_HUMAN_TEAM) ? "humans only - you're a zombie" : "zombies only - you're a human")
        : (mine && !now) ? "CLICK: not any more"
        : now ? "CLICK: be " + nm + " NOW" : ((team == DC_HUMAN_TEAM) ? "CLICK: be " + nm + " next life" : "CLICK: be " + nm + " when you turn")
    return line + "\n" + click + "     A / D: the next one     E: close"
}

function DungeonCartoon::LOTRMenuShow(data)
{
    local m = data.menu
    local p = data.player
    local c = DungeonCartoon.LOTRMenuCfg
    p.SetScriptOverlayMaterial(format(c.material, m.sel))
    DungeonCartoon.MenuText(p, DungeonCartoon.LOTRMenuLine(p, m.sel), c.colors[m.sel], c.infoX, c.infoY, 30.0, 0.0, 0.1)
}


// ================================================================================================= WAND WITCH
// (round 45 - the user: "The levers could unlock the magic wand girl as a secret character, that can give bubbles around
// teammates, heal and just an overall buff character. And have it as an achievement.") Secret Keeper (every stage's
// secret lever - breakables.nut / achievements.nut) unlocks her. A pure support:
//   SPARKLE BOLT (left click)  a weak bolt where she aims.
//   BUBBLE (right click)       the human in her sights (or herself) in a bubble for `time` s: the first hit from a zombie
//                              player does NOTHING (zero damage - no infection: mapmanager.nut's damage hook ->
//                              BubbleDamage) and pops it; other damage (zombie abilities, bosses, creatures) eats into
//                              its `absorb` and pops it once that's gone.
//   SPARKLE BURST (R)          she and every human near her healed `heal`.
//   STARLIGHT (Shift + E)      every human near her (and her) +15% damage and speed for `time` s (the Cleric's Might /
//                              Haste - heroes.nut).
//   FAIRY DUST (passive)       humans near her regain 1 health a second.
//   FLUTTER (movement)         hold Space in the air to float.
DungeonCartoon.Models.human_wand_witch <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_wand_witch.mdl"   // (the second session's witch_build.py: the heal mage's rig - pink robe, witch's hat, the star wand in her hand)
    unlock         = "secrets"
    jumpVelocity   = 300.0
    displayName    = "Wand Witch"
    soundJitter    = 5
    pushBack       = 260.0
    chatColor      = "F48FB1"
    attackName     = "Sparkle Bolt"
    attackDesc     = "a little bolt of sparkles where you aim"
    passiveName    = "Fairy Dust"
    passiveDesc    = "humans near you regain 1 health a second"
    passive        = { type = "blessed_aura", radius = 240.0, amount = 1, interval = 1.0 }
    passiveFx      = { particle = "tsunade_heal_icon", time = 0.2 }
    movementName   = "Flutter"
    movementDesc   = "hold Space in the air to float (up to 2s, then 6s to recharge)"
    movement       = { type = "hover", time = 2.0, cooldown = 6.0, particle = "fulgor2" }
    attackType     = "projectile"
    attackDamage   = 10.0
    attackCooldown = 1.3
    attackRadius   = 30.0
    attackRange    = 1000.0
    projectileSpeed       = 1200.0
    projectileLifetime    = 2.0
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.3
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "255 150 230"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 100.0
    maxCount       = 2

    // Right click: a bubble on the human she aims at (or herself).
    secondaryType     = "bubble"
    secondaryName     = "Bubble"
    secondaryDesc     = "a bubble on the human you aim at (or you): the next zombie hit does nothing, and it soaks up 80 other damage (5s)"
    secondaryCooldown = 15.0
    secondaryAnim     = "use_item"
    special = { range = 900.0, time = 5.0, absorb = 80.0, grace = 0.25, color = "160 215 255", scale = 1.5, particle = "fulgor",
                model = "models/dungeon_cartoon_models/fx/bubble.mdl" }   // (round 47: the bubble round them)

    // R: Sparkle Burst (no firebomb). Shift + E: Starlight.
    rAbility  = "sparkle_burst"
    rName     = "Sparkle Burst"
    rDesc     = "you and every human near you healed 30"
    rCooldown = 24.0
    sparkleBurst = { helpful = true, radius = 320.0, heal = 30.0, color = "255 150 230", particle = "druid_tranquility", maxFx = 8 }   // (edicts: the + icons on at most maxFx of them)
    commandKey = "WitchStarlight"
    modeHint   = "Shift + E: Starlight - every human near you +15% damage and speed for 6s (45s)"
    starlight  = { radius = 380.0, time = 6.0, cooldown = 45.0, damage = 1.15, speed = 1.15, color = "255 225 140", maxGlows = 6 }   // (edicts: a glow on at most maxGlows - every one buffed)
})
if (DungeonCartoon.HumanRoles.find("human_wand_witch") == null)
    DungeonCartoon.HumanRoles.append("human_wand_witch")   // (last: every other class keeps its place - the class menu's frames, class_h<n>)
PrecacheModel(DungeonCartoon.Models.human_wand_witch.special.model)   // (round 47: the bubble)
foreach (k in ["witch", "wandwitch", "wand", "bubble", "fairy"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_wand_witch"
DungeonCartoon.ClassRoleTags.human_wand_witch <- "Support"
DungeonCartoon.RoleSounds.human_wand_witch <- { attack = DC_Sfx("cast_holy"), hit = DC_Sfx("magic_hit", 2), secondary = DC_Sfx("chime"), heal = DC_Sfx("heal_chime"),
                                                 pop = DC_Sfx("pop", 2), buff = DC_Sfx("heal_wave") }
PrecacheModel(DungeonCartoon.Models.human_wand_witch.model)
DungeonCartoon.Models.human_wand_witch.sounds <- DungeonCartoon.RoleSounds.human_wand_witch
foreach (k, v in DungeonCartoon.RoleSounds.human_wand_witch)
    DungeonCartoon.PrecacheSoundEntry(v, true)

DC_EveryRound(function() { DungeonCartoon.Bubbles <- {} })   // entindex -> { until, absorb, by, glow, popped }
DC_EveryRound(function() { DungeonCartoon.WitchAt <- {} })   // userid -> { r = Sparkle Burst ready, e = Starlight ready }

function DungeonCartoon::WitchReady(data, key)
{
    local at = DungeonCartoon.WitchAt
    return ((data.userid in at) && (key in at[data.userid])) ? at[data.userid][key] : 0.0
}

function DungeonCartoon::WitchSet(data, key, t)
{
    local at = DungeonCartoon.WitchAt
    if (!(data.userid in at))
        at[data.userid] <- {}
    at[data.userid][key] <- t
}

// the human she aims at (any - hurt or not), else null
function DungeonCartoon::WitchAimAlly(h, range)
{
    // (round 49 - asked every tick she aims: a search and questions each) her team near from this frame's snapshot
    local hd  = DungeonCartoon.SnapRec(h)
    local fresh = hd != null && hd.sAlive
    local eye = (fresh && hd.sEyePos != null) ? hd.sEyePos : h.EyePosition()
    local fwd = (fresh ? hd.sAng : h.EyeAngles()).Forward()
    local cosC = cos(DungeonCartoon.AimCfg.cone * 0.01745329)
    local best = null, bs = -1.0
    local cands = []
    if (fresh)
    {
        foreach (d in DungeonCartoon.SnapTeam(hd.sTeam))
            if (d.player != h && !d.dying && DungeonCartoon.SnapDist2(d, eye) <= range * range)
                cands.append([d.player, Vector(d.sOrg.x, d.sOrg.y, d.sCz)])
    }
    else for (local p = null; p = Entities.FindByClassnameWithin(p, "player", eye, range); )
    {
        if (p == h || !p.IsValid() || !p.IsAlive() || p.GetTeam() != h.GetTeam())
            continue
        local od = DungeonCartoon.RecordOf(p)
        if (od != null && od.dying)
            continue
        cands.append([p, p.GetCenter()])
    }
    foreach (pc in cands)
    {
        local p = pc[0]
        local d = pc[1] - eye
        local l = d.Length()
        if (l < 1.0)
            continue
        local dot = (d.x * fwd.x + d.y * fwd.y + d.z * fwd.z) / l
        if (dot < cosC || dot <= bs || DC_TraceLine(eye, pc[1], h) < 0.97)
            continue
        best = p
        bs = dot
    }
    return best
}

// Right click: the bubble.
function DungeonCartoon::Special_bubble(data, cfg, sp)
{
    local h = data.player
    local t = DungeonCartoon.WitchAimAlly(h, sp.range)
    if (t == null)
        t = h
    DungeonCartoon.BubbleOn(t, h, sp)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", null, t.GetOrigin())
    if (t != h)
    {
        DungeonCartoon.CenterMsg(t, "BUBBLED - the Wand Witch shields you", 2.0)
        DungeonCartoon.CenterMsg(h, "Bubble -> " + DungeonCartoon.PlayerName(t), 1.5)
    }
    else
        DungeonCartoon.CenterMsg(h, "Bubble - on you", 1.5)
    return true
}

function DungeonCartoon::BubbleOn(t, by, sp)
{
    local k = t.entindex()
    DungeonCartoon.BubbleOff(k, false)   // (a fresh one over an old one)
    // (round 47 - the user: "the bubble should have a visual model that surrounds that player in a blue colour")
    // bubble.mdl (claude_tools/bubble_build.py) round them - see-through, shimmering - instead of the glow
    // (round 47 - the user: "moved further down so it covers the model") at the model's own origin, not his feet: the model
    // hangs off his knife 30 below it (core.nut knifeOffsetZ) - set down at his feet the bubble stayed ~30 over it
    local hold = DungeonCartoon.FxHolder(t)
    local g = SpawnEntityFromTable("prop_dynamic_override", { origin = (hold != null && hold.IsValid()) ? hold.GetOrigin() : t.GetOrigin(),
                                                             angles = Vector(0, 0, 0), model = sp.model,
                                                             solid = 0, disableshadows = 1, targetname = "dungeon_cartoon_temp" })
    if (g != null)
    {
        g.AcceptInput("SetParent", "!activator", hold, null)
        EntFireByHandle(g, "Kill", "", sp.time + 0.5, null, null)   // (BubbleOff takes it sooner)
    }
    DungeonCartoon.Bubbles[k] <- { p = t, until = Time() + sp.time, absorb = sp.absorb, by = by, glow = g, popped = false, grace = sp.grace,
                                    particle = sp.particle }
}

// gone - popped (a burst, a pop) or just over
function DungeonCartoon::BubbleOff(k, popped)
{
    if (!(k in DungeonCartoon.Bubbles))
        return
    local b = DungeonCartoon.Bubbles[k]
    delete DungeonCartoon.Bubbles[k]
    if (b.glow != null && b.glow.IsValid())
        b.glow.Kill()
    if (popped && b.p.IsValid())
    {
        DungeonCartoon.Fx(b.p.GetCenter(), b.particle, 0.6)
        DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_wand_witch.pop, null, b.p.GetCenter(), ("by" in b && b.by != null && b.by.IsValid()) ? b.by : b.p)
        DungeonCartoon.CenterMsg(b.p, "Your bubble popped!", 1.2)
    }
}

// mapmanager.nut OnTakeDamage: a bubbled human's hit. A zombie player's: zero (no infection) and it pops - for a moment
// after (grace) every hit is still nothing (a double hit in one swing); anything else: what's left of its absorb.
function DungeonCartoon::BubbleDamage(dt)
{
    if (DungeonCartoon.Bubbles.len() == 0)
        return false
    local v = ("const_entity" in dt) ? dt.const_entity : null
    if (v == null || !v.IsValid() || !v.IsPlayer() || dt.damage <= 0)
        return false
    local k = v.entindex()
    if (!(k in DungeonCartoon.Bubbles))
        return false
    local b = DungeonCartoon.Bubbles[k]
    local now = Time()
    if (now >= b.until || v.GetTeam() != DC_HUMAN_TEAM)
    {
        DungeonCartoon.BubbleOff(k, false)
        return false
    }
    local a = ("attacker" in dt) ? dt.attacker : null
    local zombie = a != null && a.IsValid() && a.IsPlayer() && a.GetTeam() == DC_ZOMBIE_TEAM
    if (!zombie && !b.popped && dt.damage > b.absorb)
    {
        dt.damage -= b.absorb   // (more than it holds: the rest gets through - not a zombie's, so it never infects)
        DungeonCartoon.BubbleOff(k, true)
        return false
    }
    if (!b.popped)
    {
        if (zombie || dt.damage >= b.absorb)
        {
            if (zombie && ("StatSave" in DungeonCartoon) && b.by != null && b.by.IsValid() && b.by != v)
                DungeonCartoon.StatSave(b.by)   // (a save - the stage card: stats.nut)
            b.popped = true
            b.until = now + b.grace
            if (b.glow != null && b.glow.IsValid())
                b.glow.Kill()
            DungeonCartoon.Fx(v.GetCenter(), b.particle, 0.6)
            DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_wand_witch.pop, null, v.GetCenter(), (b.by != null && b.by.IsValid()) ? b.by : v)
            DungeonCartoon.CenterMsg(v, "Your bubble popped!", 1.2)
        }
        else
            b.absorb -= dt.damage
    }
    dt.damage = 0
    dt.attacker = null
    dt.early_out <- true
    return true
}

// R: Sparkle Burst.
function DungeonCartoon::RAbility_sparkle_burst(data)
{
    local h   = data.player
    local c   = data.cfg.sparkleBurst
    local now = Time()
    local ready = DungeonCartoon.WitchReady(data, "r")
    if (now < ready)
    {
        DungeonCartoon.CenterMsg(h, format("Sparkle Burst: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return false
    }
    DungeonCartoon.WitchSet(data, "r", now + data.cfg.rCooldown)
    local pos = h.GetOrigin()
    DungeonCartoon.AoeFlash(h, pos, c.radius, c, 0.8)
    local n = 0
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", pos, DungeonCartoon.ZoneSearch(c.radius)); )
    {
        if (!o.IsAlive() || o.GetTeam() != h.GetTeam() || !DungeonCartoon.ZoneHas(o.GetOrigin(), pos, c.radius))   // (2026-10-18: up and down the same - ZoneHas)
            continue
        local od = DungeonCartoon.RecordOf(o)
        if (od != null && od.dying)
            continue
        local amt = DungeonCartoon.HealPlayer(o, c.heal)
        if (amt > 0 && o != h)
            DungeonCartoon.StatHealBy(h, amt, o)
        if (n < c.maxFx)
            DungeonCartoon.Fx(o.GetCenter() + Vector(0, 0, 30), "tsunade_heal_icon", 0.6)
        n++
    }
    foreach (d in ((h.GetTeam() == DC_HUMAN_TEAM && ("DummiesNear" in DungeonCartoon)) ? DungeonCartoon.DummiesNear(pos, c.radius) : []))
        DungeonCartoon.DummyHeal(d, c.heal, h)   // (the Hall's training dummies show it)
    DungeonCartoon.FxTimed(pos + Vector(0, 0, 4), c.particle, 1.0, 2.5)
    DungeonCartoon.PlayRoleSound(data.cfg, "heal", null, pos)
    DungeonCartoon.ForceAnimation(h, "use_item")
    DungeonCartoon.CenterMsg(h, (n > 1) ? "Sparkle Burst - healed you and the others near you" : "Sparkle Burst", 1.5)
    return true
}

// Shift + E: Starlight (core.nut's command key).
function DungeonCartoon::WitchStarlight(data)
{
    local h   = data.player
    local c   = data.cfg.starlight
    local now = Time()
    local ready = DungeonCartoon.WitchReady(data, "e")
    if (now < ready)
    {
        DungeonCartoon.CenterMsg(h, format("Starlight: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return false
    }
    DungeonCartoon.WitchSet(data, "e", now + c.cooldown)
    local pos = h.GetOrigin()
    DungeonCartoon.AoeFlash(h, pos, c.radius, c, 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "buff", null, pos)
    DungeonCartoon.ForceAnimation(h, "use_item")
    local n = 0
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", pos, DungeonCartoon.ZoneSearch(c.radius)); )
    {
        if (!o.IsAlive() || o.GetTeam() != h.GetTeam() || !DungeonCartoon.ZoneHas(o.GetOrigin(), pos, c.radius))   // (2026-10-18: up and down the same - ZoneHas)
            continue
        local d = DungeonCartoon.RecordOf(o)
        if (d == null || d.dying)
            continue
        DungeonCartoon.HeroBuffInit(d)
        // (a stronger Might / Haste already on them stays as strong)
        d.heroMight = (now < d.heroMightUntil && d.heroMight > c.damage) ? d.heroMight : c.damage
        if (d.heroMightUntil < now + c.time)
            d.heroMightUntil = now + c.time
        d.heroSpeedMult = (now < d.heroSpeedUntil && d.heroSpeedMult > c.speed) ? d.heroSpeedMult : c.speed
        if (d.heroSpeedUntil < now + c.time)
            d.heroSpeedUntil = now + c.time
        DungeonCartoon.RefreshBaseSpeed(d)
        if (n < c.maxGlows)
            DungeonCartoon.GlowOn(o, "sprites/light_glow02_add.vmt", c.color, 0.6, c.time)
        DungeonCartoon.CenterMsg(o, "STARLIGHT: +15% damage and speed", 2.0)
        n++
    }
    return true
}

// (core.nut UnlockThink) the bubbles that ran out
function DungeonCartoon::BubbleThink(now)
{
    if (DungeonCartoon.Bubbles.len() == 0)
        return
    local gone = []
    foreach (k, b in DungeonCartoon.Bubbles)
        if (now >= b.until || !b.p.IsValid() || !b.p.IsAlive() || b.p.GetTeam() != DC_HUMAN_TEAM)
            gone.append(k)
    foreach (k in gone)
        DungeonCartoon.BubbleOff(k, false)
}

// ------------------------------------------------------------------------------------------------- (round 47) THE CLOWN
// (the user: "The Clown - idk a funny way to unlock it") Clumsy: be the first human infected in a round, three times -
// the unluckiest player's consolation prize. KayKit Mystery Monthly 4 (claude_tools/newchars_*.py): his squeaky mallet,
// his giant beach ball, his grinning bomb. A crowd controller: zombies fly.
DungeonCartoon.Models.human_clown <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_clown.mdl"
    unlock         = "clumsy"
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Clown"
    pushBack       = 520.0   // (big bonks)
    chatColor      = "FF7EC8"
    attackName     = "Squeaky Mallet"
    attackDesc     = "a big squeaky bonk - zombies fly"
    passiveName    = "Slapstick"
    passiveDesc    = "every 4th bonk is a BIG BONK - a honk, triple knockback, a dizzy zombie"
    slapstick      = { every = 4, push = 1000.0, slow = 0.6, slowTime = 1.5 }
    movementName   = "Balloon Float"
    movementDesc   = "hold Space while falling to float down slowly"
    movement       = { type = "feather_fall", maxFall = 130.0, particle = null }
    attackType     = "melee"
    attackDamage   = 16.0
    attackCooldown = 0.95
    attackDistance = 275.0   // (round 48: +15% - was 240)
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxHealth      = 100.0
    maxCount       = 2

    // Right click: the Big Top Ball - rolls where you aim (along the ground, a bounce off a wall), bowling every zombie it
    // meets over (knocked along, slowed)
    secondaryType     = "big_top_ball"
    secondaryName     = "Big Top Ball"
    secondaryDesc     = "a giant beach ball rolls where you aim and bowls zombies over"
    secondaryCooldown = 16.0
    // (2026-10-16 - the user: "Extend the ball ... to be longer so it can bounce more around") 4 s (was 1.8), off 4 walls (was 1)
    special = { model = "models/dungeon_cartoon_models/fx/clown_ball.mdl", speed = 620.0, time = 4.0, radius = 64.0, push = 750.0, damage = 8.0,
                slow = 0.7, slowTime = 1.5, size = 25.0, bounces = 4 }

    // R: the Clown Bomb (instead of a firebomb) - lobbed; it bursts into confetti
    rAbility  = "clown_bomb"
    rName     = "Clown Bomb"
    rDesc     = "a grinning bomb, lobbed - it bursts in confetti: zombies round it thrown back and dizzy"
    rCooldown = 26.0
    clownBomb = { model = "models/dungeon_cartoon_models/fx/clown_bomb.mdl", speed = 620.0, up = 280.0, gravity = 800.0, fuse = 1.3, radius = 240.0,
                  push = 800.0, damage = 10.0, slow = 0.55, slowTime = 2.0,
                  rest = 16.0,   // (2026-10-16 - the user: "spawn inside the ground") landed: this far above the floor
                  confetti = ["255 80 80", "255 220 60", "90 200 255", "120 255 120", "255 120 230"] }
})

// ------------------------------------------------------------------------------------------------- (round 47) 4GTN
// (the user: "4GTN = for playtesters only - I will submit a SteamID for all who playtested; kinda like a ninja, fast
// attacks, runs faster") the playtesters' own: unlock "playtester" - playtesters.nut PlaytesterIds (classes.nut
// RoleUnlocked). KayKit Mystery Monthly 6, the large rig (claude_tools/newchars_build.py retargets the classes' moves onto
// it). Two looks (players get them in turn): the white robot, and "Forgotten" - mossy, a rice hat (the bodygroup "look").
DungeonCartoon.Models.human_4gtn <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_4gtn.mdl"
    unlock         = "playtester"
    skins          = 2       // (its two looks - the bodygroup goes with them: lookBody)
    lookBody       = "look"
    jumpVelocity   = 320.0
    speedMultiplier = 1.15   // (a ninja - the quickest human)
    displayName    = "4GTN"
    pushBack       = 260.0   // (light cuts - many of them)
    chatColor      = "80F0FF"
    // (round 47 - the user: "4GTN is also a robot, so make his kit robotic also")
    attackName     = "Plasma Katana"
    attackDesc     = "quick, crackling energy cuts"
    attackAnim     = "melee_1h_slash"
    passiveName    = "Overclock"
    passiveDesc    = "each cut within 1.5s of the last overclocks it: +10% damage, up to +50%"
    rhythm         = { window = 1.5, step = 0.1, max = 5 }
    movementName   = "Booster Jump"
    movementDesc   = "fire its boosters to jump again in the air"
    doubleJump     = true
    attackType     = "melee"
    attackDamage   = 11.0
    attackCooldown = 0.45
    attackDistance = 290.0   // (round 48: +15% - was 250)
    attackRadius   = 44.0
    attackHeight   = 80.0
    attackDuration = 0.12
    maxHealth      = 90.0
    maxCount       = 2       // (the user: "limits for how many can have it just like the others")

    // Right click: Shadow Dash - two quick dashes where you look, cutting every zombie on the way (the Avian's Gale Dash)
    secondaryType     = "gale_dash"
    secondaryName     = "Thruster Dash"
    secondaryDesc     = "two thruster-powered dashes where you look, cutting every zombie on the way"
    secondaryCooldown = 10.0
    secondaryCharges  = 2
    secondaryGap      = 0.3
    special = { speed = 1150.0, time = 0.2, maxPitch = 35.0, radius = 64.0, damage = 15.0, knockback = 280.0, keep = 0.35,
                particle = "fireball_impact", hitParticle = "sword_impact" }   // (a jet of flame from its thrusters)

    // R: EMP Burst (instead of a firebomb) - an electric pulse round it: zombies near it jolted back, their systems
    // scrambled (slowed hard), a little damage
    rAbility  = "emp"
    rName     = "EMP Burst"
    rDesc     = "an electric pulse round you - zombies near you jolted back and slowed hard for 2s"
    rCooldown = 24.0
    emp       = { radius = 260.0, push = 420.0, damage = 6.0, slow = 0.35, slowTime = 2.0, color = "120 230 255" }
})

foreach (r in ["human_clown", "human_4gtn"])
{
    if (DungeonCartoon.HumanRoles.find(r) == null)
        DungeonCartoon.HumanRoles.append(r)   // (last: every other class keeps its place - the class menu's frames, class_h<n>)
    PrecacheModel(DungeonCartoon.Models[r].model)
}
PrecacheModel(DungeonCartoon.Models.human_clown.special.model)
PrecacheModel(DungeonCartoon.Models.human_clown.clownBomb.model)
foreach (k in ["clown", "joker", "jester", "honk", "circus"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_clown"
foreach (k in ["4gtn", "agtn", "ygtn", "robot", "ninja", "katana"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_4gtn"
DungeonCartoon.ClassRoleTags.human_clown <- "Support"
DungeonCartoon.ClassRoleTags.human_4gtn <- "DPS"
DungeonCartoon.RoleSounds.human_clown <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("clown_squeak", 2), secondary = DC_Sfx("boing", 3),
                                           honk = DC_Sfx("clown_honk"), bomb = DC_Sfx("explode_big", 3), toss = DC_Sfx("throw", 2), movement = DC_Sfx("pop", 2) }
DungeonCartoon.RoleSounds.human_4gtn <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("zap_small", 2), secondary = DC_Sfx("bs_clanker_servo", 2),
                                          doubleJump = DC_Sfx("zap_1"), emp = DC_Sfx("emp_blast"), beep = DC_Sfx("beep", 2) }   // (round 47: a robot's)
foreach (r in ["human_clown", "human_4gtn"])
{
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)
}
DC_Keep("ClownBombAt", {})   // userid -> when his next Clown Bomb is ready
DC_Keep("EmpAt", {})         // (round 47) userid -> when 4GTN's next EMP Burst is ready
if (("RoundCooldownTables" in DungeonCartoon) && DungeonCartoon.RoundCooldownTables.find("ClownBombAt") == null)
    DungeonCartoon.RoundCooldownTables.append("ClownBombAt")
if (("RoundCooldownTables" in DungeonCartoon) && DungeonCartoon.RoundCooldownTables.find("EmpAt") == null)
    DungeonCartoon.RoundCooldownTables.append("EmpAt")

// (round 47) 4GTN - EMP Burst (R): a pulse round it - every zombie near jolted back, slowed hard, a little damage; a ring
// of electric light where it reached
function DungeonCartoon::RAbility_emp(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.emp
    local now = Time()
    local ready = (data.userid in DungeonCartoon.EmpAt) ? DungeonCartoon.EmpAt[data.userid] : 0.0
    if (now < ready && ready - now <= cfg.rCooldown)
    {
        DungeonCartoon.CenterMsg(h, format("EMP Burst: %ds", (ready - now + 0.99).tointeger()), 1.0)
        DungeonCartoon.PlayRoleSound(cfg, "beep", h)
        return
    }
    DungeonCartoon.EmpAt[data.userid] <- now + cfg.rCooldown
    local at = h.GetOrigin()
    DungeonCartoon.PlayRoleSound(cfg, "emp", null, at + Vector(0, 0, 40))
    DungeonCartoon.AoeFlash(h, at, c.radius, c)
    for (local i = 0; i < 6; i++)
    {
        local a = i * 1.0471976
        DungeonCartoon.BossGlow(at + Vector(cos(a) * c.radius * 0.6, sin(a) * c.radius * 0.6, 30.0), c.color, 0.5, 0.4, 230)
    }
    DungeonCartoon.BossGlow(at + Vector(0, 0, 40), c.color, 1.2, 0.35, 255)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), c.radius, 90.0))
    {
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.ApplyKnockback(h, z, c.push, at)
        if (z.GetClassname() == "player")
            DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
        n++
    }
    DungeonCartoon.CenterMsg(h, (n > 0) ? "EMP BURST - " + n + " scrambled" : "EMP Burst", 1.2)
}

// THE CLOWN - the Big Top Ball (right click): it rolls along the ground where he aims, turning as it goes; a wall: it
// bounces back once (boing), the second time - or off an edge - it pops. Every zombie it meets: bowled along, slowed.
function DungeonCartoon::Special_big_top_ball(data, cfg, sp)
{
    local h = data.player
    local yaw = h.EyeAngles().y
    local dir = QAngle(0, yaw, 0).Forward()
    local o = h.GetOrigin()
    local start = o + dir * 40.0
    local gz = DungeonCartoon.SummonGroundZ(h, start.x, start.y, o.z + 30.0, 200.0)
    local pos = Vector(start.x, start.y, ((gz != null) ? gz : o.z) + sp.size)
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, yaw, 0), model = sp.model, solid = 0,
                                                             disableshadows = 1, targetname = "dungeon_cartoon_temp" })
    if (e == null)
        return false
    DungeonCartoon.PlayRoleSound(cfg, "secondary", null, pos)
    DungeonCartoon.RunOverTime(pos, sp.time + 0.5, { e = e, o = h, dir = dir, pos = pos, roll = 0.0, hit = {}, last = Time(), yaw = yaw, bounces = 0 }, function(v) {
        local now = Time()
        local dt = now - v.last
        v.last = now
        if (!v.e.IsValid())
            return false
        if (now - v.started >= sp.time || !v.o.IsValid())
        {
            DungeonCartoon.ClownBallPop(v.e)
            return false
        }
        local nxt = v.pos + v.dir * (sp.speed * dt)
        if (DC_TraceLine(v.pos, nxt + v.dir * sp.size, v.e) < 1.0)
        {
            if (v.bounces >= (("bounces" in sp) ? sp.bounces : 1))
            {
                DungeonCartoon.ClownBallPop(v.e)
                return false
            }
            v.bounces++
            // (2026-10-16 - the user: "so it can bounce more around") off the wall at its angle (the wall's normal - flat),
            // straight back when the wall can't be read; every zombie / thing it meets on the way back is hit again
            local t = ("TraceLineEx" in getroottable()) ? DC_TraceRun(v.pos, nxt + v.dir * sp.size, 16395, v.e) : {}
            local n = ("plane_normal" in t) ? Vector(t.plane_normal.x, t.plane_normal.y, 0) : null
            local d = v.dir * -1.0
            if (n != null && n.Length() > 0.3)
            {
                n.Norm()
                local dot = v.dir.x * n.x + v.dir.y * n.y
                d = Vector(v.dir.x - 2.0 * dot * n.x, v.dir.y - 2.0 * dot * n.y, 0)
                if (d.Length() < 0.1)
                    d = v.dir * -1.0
                d.Norm()
            }
            v.dir = d
            v.yaw = atan2(d.y, d.x) * 57.29578
            v.hit = {}
            DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_clown.secondary, null, v.pos)
            return true
        }
        local g = DungeonCartoon.SummonGroundZ(v.e, nxt.x, nxt.y, nxt.z + 30.0, 140.0)
        if (g == null)
        {
            DungeonCartoon.ClownBallPop(v.e)   // (off an edge)
            return false
        }
        nxt.z = g + sp.size
        v.pos = nxt
        v.roll = (v.roll + sp.speed * dt / sp.size * 57.3) % 360.0
        v.e.SetAbsOrigin(nxt)
        v.e.SetLocalAngles(QAngle(v.roll, v.yaw, 0))
        foreach (z in DungeonCartoon.EnemiesNear(v.o, nxt, sp.radius, 70.0))
        {
            if (z in v.hit)
                continue
            v.hit[z] <- true
            DungeonCartoon.NotALeftClick++
            DungeonCartoon.DamageIfEnemy(z, sp.damage, v.o)
            DungeonCartoon.NotALeftClick--
            DungeonCartoon.ApplyKnockback(v.o, z, sp.push, nxt - v.dir * 40.0)
            if (z.GetClassname() == "player")
                DungeonCartoon.ApplySlow(z, sp.slow, sp.slowTime)
            DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_clown.hit, null, z.GetCenter())
        }
        DungeonCartoon.ClownHitObjects(v.o, nxt, sp.radius, 70.0, sp.damage, v.hit)   // (2026-10-16: bosses, dummies, barricades...)
        return true
    })
    return true
}

// (2026-10-16 - the user: "the clown ball does no damage to bosses or targetdummies + barricades") what isn't a player in
// reach of `center`: the skeletons, the creatures, the bosses, the Hall's dummies (DungeonCartoon.Summons) and the
// breakables (barricades) - each once per `seen` (the caller's table: a rolling ball meets each once; null: all of them).
// How many were hit.
function DungeonCartoon::ClownHitObjects(owner, center, radius, halfHeight, damage, seen = null)
{
    if (owner == null || !owner.IsValid())
        return 0
    local n = 0
    if (DungeonCartoon.HitsSummons(owner))
        foreach (idx, entry in DungeonCartoon.Summons)
        {
            local h = entry.prop
            if (h == null || !h.IsValid() || (seen != null && (h in seen)))
                continue
            local pad  = ("pad" in entry) ? entry.pad : 0.0
            local hpad = ("hpad" in entry) ? entry.hpad : 0.0
            local at = DungeonCartoon.SummonHitCenter(entry)
            local d = at - center
            if (d.x * d.x + d.y * d.y > (radius + pad) * (radius + pad) || fabs(d.z) > halfHeight + hpad)
                continue
            if (!DungeonCartoon.ClearShot(center + Vector(0, 0, 4), at))
                continue
            if (seen != null)
                seen[h] <- true
            DungeonCartoon.DamageSummon(h, damage, owner)
            n++
        }
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if ((seen != null && (rec in seen)) || !DungeonCartoon.BreakNear(rec, center, radius + halfHeight) || !DungeonCartoon.BreakAlive(rec))
            continue
        DungeonCartoon.BreakBox(rec)
        local g = DungeonCartoon.BreakGap(rec, center)
        if (g[0] > radius || g[1] > halfHeight)
            continue
        if (seen != null)
            seen[rec] <- true
        DungeonCartoon.DamageBreakable(rec, damage, owner, false, center)
        n++
    }
    return n
}

function DungeonCartoon::ClownBallPop(e)
{
    if (e == null || !e.IsValid())
        return
    DungeonCartoon.Fx(e.GetOrigin(), "dc_dust_puff", 0.6)
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_clown.movement, null, e.GetOrigin())
    e.Kill()
}

// THE CLOWN - the Clown Bomb (R): lobbed where he looks; it lands (or hits a wall), its fuse runs out, it bursts into
// confetti - a honk, every zombie round it thrown back and dizzy (slowed), a little damage.
function DungeonCartoon::RAbility_clown_bomb(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.clownBomb
    local now = Time()
    local ready = (data.userid in DungeonCartoon.ClownBombAt) ? DungeonCartoon.ClownBombAt[data.userid] : 0.0
    if (now < ready && ready - now <= cfg.rCooldown)
    {
        DungeonCartoon.CenterMsg(h, format("Clown Bomb: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    DungeonCartoon.ClownBombAt[data.userid] <- now + cfg.rCooldown
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    flat.Norm()
    local pos = h.EyePosition() + flat * 24.0 - Vector(0, 0, 12.0)
    local vel = flat * c.speed + Vector(0, 0, c.up + fwd.z * c.speed * 0.6)
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, h.EyeAngles().y, 0), model = c.model, solid = 0,
                                                             disableshadows = 1, targetname = "dungeon_cartoon_temp" })
    if (e == null)
        return
    DungeonCartoon.ForceAnimation(h, "throw")
    DungeonCartoon.PlayRoleSound(cfg, "toss", h)
    DungeonCartoon.RunOverTime(pos, c.fuse + 0.5, { e = e, o = h, pos = pos, vel = vel, last = now, landed = false, spin = 0.0 }, function(v) {
        local t = Time()
        local dt = t - v.last
        v.last = t
        if (!v.e.IsValid())
            return false
        if (t - v.started >= c.fuse)
        {
            if (!v.landed && v.o.IsValid())
                DungeonCartoon.AoeFlash(v.o, v.pos, c.radius, c)   // (still in the air: where it bursts, as it bursts)
            DungeonCartoon.ClownBombBurst(v.o, v.pos, c)
            v.e.Kill()
            return false
        }
        if (!v.landed)
        {
            v.vel.z -= c.gravity * dt
            local nxt = v.pos + v.vel * dt
            local f = DC_TraceLine(v.pos, nxt, v.e)
            if (f < 1.0)
            {
                v.pos = v.pos + (nxt - v.pos) * (f * 0.9)
                v.landed = true
                // (2026-10-16 - the user: "the clownbomb spawn inside the ground") on the floor under it: `rest` above it
                local up = v.pos + Vector(0, 0, c.rest)
                local down = DC_TraceLine(up, up - Vector(0, 0, c.rest + 48.0), v.e)
                if (down < 1.0)
                    v.pos = Vector(v.pos.x, v.pos.y, up.z - (c.rest + 48.0) * down + c.rest)
                // (2026-10-16 - the user: "I do not see any radius field for the clownbomb") its blast's ring while the fuse burns
                if (v.o.IsValid())
                    DungeonCartoon.AoeFlash(v.o, v.pos - Vector(0, 0, c.rest), c.radius, c, (c.fuse - (t - v.started) > 0.3) ? c.fuse - (t - v.started) : 0.3)
            }
            else
                v.pos = nxt
            v.spin = (v.spin + 540.0 * dt) % 360.0
            v.e.SetAbsOrigin(v.pos)
            v.e.SetLocalAngles(QAngle(0, v.spin, 0))
        }
        return true
    })
}

function DungeonCartoon::ClownBombBurst(owner, at, c)
{
    DungeonCartoon.Fx(at + Vector(0, 0, 10), "dc_dust_burst", 1.0)
    foreach (i, col in c.confetti)
    {
        local a = i * 6.2831853 / c.confetti.len()
        DungeonCartoon.BossGlow(at + Vector(cos(a) * 50.0, sin(a) * 50.0, 30.0 + (i % 2) * 25.0), col, 0.6, 0.6, 230)
    }
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_clown.honk, null, at)
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_clown.bomb, null, at)
    if (owner == null || !owner.IsValid())
        return
    foreach (z in DungeonCartoon.EnemiesNear(owner, at + Vector(0, 0, 36), c.radius, 90.0))
    {
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageIfEnemy(z, c.damage, owner)
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.ApplyKnockback(owner, z, c.push, at - Vector(0, 0, 30.0))
        if (z.GetClassname() == "player")
            DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
    }
    DungeonCartoon.ClownHitObjects(owner, at + Vector(0, 0, 36), c.radius, 90.0, c.damage)   // (2026-10-16: bosses, dummies, barricades...)
}

// ================================================================================================= (b1) THE NEW HEROES
// (2026-12-09 - the user: "New characters ... humans": GothGirl - vampiric, "uses her own health to do abilities but also
// regains it by attacking ... agile and fast"; Spy - "you be the one making the interesting stuff"; UltraTurboHeroMan -
// "a character to reference megaman" - original names only, nothing lifted). KayKit Mystery Monthly Series 7
// (claude_tools/newchars_s7_*.py), the medium rig. Each unlocked by its own new achievement (achievements.nut):
//   Nightshade           - Mosh Pit         (survive 100 zombie hits)
//   Spy                  - Ghost Protocol   (get out of a stage without a single zombie hit)
//   Ultra Turbo Hero Man - Fully Charged    (land 300 fully charged left clicks on zombies)
// Their Shift + E / R cooldowns: S7At (userid -> { e, r }) - the hotbar shows them.

// (2026-12-11 - the user: "remove the music beat idea and just make her overall music ... actually good music - make her
// work like Sona from League of Legends") Nightshade, the BARD. Her three songs - Hymn of Valor (right click), Aria of
// Perseverance (R), Song of Celerity (Shift + E) - each does its thing at once AND becomes the song she plays round her
// (her aura: aura[song] - GothAuraTick, every think), its music heard round her while she's in the fight (aura.playing s
// since her last cast or note). Every powerChord.every-th thing she casts readies a POWER CHORD: her next left click
// x`mult` (Valor: x`valorMult`) - Perseverance's knocks the zombie far back, Celerity's slows it. Crescendo (Space in
// the air): a wave of music where she looks - every zombie in it stunned, dancing. Her left click: a note of music -
// the next note of her song's melody (GothRiffNote). All her sound: b1_bard_sfx.py (C major - it all fits together).
DungeonCartoon.Models.human_goth <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_goth.mdl"
    unlock         = "bloodline"   // (2026-12-10 - the user: Headliner, survive 10 stages; Blood Bank is the Vampire's)
    s7             = true   // (its Shift + E / R cooldowns: S7At - the hotbar)
    skins          = 2
    jumpVelocity   = 320.0
    speedMultiplier = 1.05
    displayName    = "Nightshade"
    pushBack       = 300.0
    chatColor      = "B455FF"
    attackName     = "Ethereal Chord"
    attackDesc     = "a note of music where you aim - each one the next note of your song's melody"
    attackAnim     = "ranged_magic_shoot"
    attackType     = "projectile"
    attackDamage   = 12.0
    attackCooldown = 0.55
    attackRadius   = 26.0
    attackRange    = 1300.0
    projectileSpeed       = 1700.0
    projectileLifetime    = 1.0
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.22
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "190 90 255"
    projectileIgnites     = false
    // her left click's notes: each song's melody, semitones over C5 (goth_harp - pitched by the script)
    riff           = { gap = 2.5, sound = DC_Sfx("goth_harp"),
                       melodies = { valor    = [0, 4, 7, 12, 11, 7, 9, 7, 5, 4, 2, 4],
                                    aria     = [9, 7, 4, 7, 9, 12, 7, 4, 5, 4, 2, 0],
                                    celerity = [0, 2, 4, 7, 9, 7, 4, 2, 4, 7, 12, 7] } }
    maxHealth      = 100.0
    maxCount       = 2

    // her songs - the one she cast last plays round her (`radius`): its aura always, its music while she plays
    aura           = { radius = 380.0, every = 0.5, time = 0.8, playing = 8.0, loop = 4.0, songVolume = 0.5,   // (2026-12-21: her song - hers alone, kept down; the map's music never lowered for it)
                       valor    = { name = "VALOR",        what = "humans near you hit 10% harder", damage = 1.10, sound = DC_Sfx("goth_aura_valor") }
                       aria     = { name = "PERSEVERANCE", what = "humans near you heal 1 a second", heal = 1.0, sound = DC_Sfx("goth_aura_aria") }
                       celerity = { name = "CELERITY",     what = "humans near you run 8% faster",  speed = 1.08, sound = DC_Sfx("goth_aura_celerity") } }
    passiveName    = "Power Chord"
    passiveDesc    = "every third thing you cast: your next left click is a Power Chord - double damage, and by your song: Valor triple, Perseverance knocks the zombie far back, Celerity slows it"
    powerChord     = { every = 3, mult = 2.0, valorMult = 3.0, push = 750.0, slow = 0.5, slowTime = 2.0, keep = 12.0, color = "255 200 90" }

    // Right click: Hymn of Valor - bolts of music at the `targets` zombies nearest her
    secondaryType     = "hymn_of_valor"
    secondaryName     = "Hymn of Valor"
    secondaryDesc     = "bolts of music hit the 2 zombies nearest you - your song becomes Valor (humans near you hit harder)"
    secondaryCooldown = 7.0
    secondaryAnim     = "ranged_magic_shoot"
    special = { range = 700.0, targets = 2, damage = 22.0, color = "255 150 60" }

    // Shift + E: Song of Celerity - her and the humans near her faster for a moment
    commandKey     = "GothCelerity"
    modeHint       = "Shift + E: Song of Celerity - you and the humans near you run 25% faster for 3s; your song becomes Celerity"
    celerity       = { cooldown = 12.0, radius = 420.0, speed = 1.25, time = 3.0, color = "120 200 255" }

    // R: Aria of Perseverance - heals her and the most hurt human near her
    rAbility  = "aria"
    rName     = "Aria of Perseverance"
    rDesc     = "heals you 15 and the most hurt human near you 25 - your song becomes Perseverance (humans near you heal)"
    rCooldown = 12.0
    aria      = { range = 650.0, self = 15.0, ally = 25.0, color = "120 255 160" }

    // Space in the air: Crescendo - her big one
    movementName   = "Crescendo"
    movementDesc   = "Space in the air: a wave of music where you look - every zombie in it stunned, dancing, for 1.5s (40s)"
    movement       = { type = "crescendo", cooldown = 40.0, length = 950.0, width = 170.0, damage = 20.0, stun = 1.5, color = "190 90 255" }
})

// ------------------------------------------------------------------------------------------------- THE SPY (Support)
// A silenced pistol, a watch with a laser, a hologram of himself, and a martini that leaves zombies shaken.
DungeonCartoon.Models.human_spy <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_spy.mdl"
    unlock         = "ghost"
    s7             = true
    skins          = 2
    jumpVelocity   = 300.0
    speedMultiplier = 1.05
    displayName    = "Spy"
    pushBack       = 300.0
    chatColor      = "9FB4C8"
    attackName     = "Silenced Pistol"
    attackDesc     = "quick, quiet shots where you aim"
    attackAnim     = "ranged_1h_shoot"
    passiveName    = "Backstab Rounds"
    passiveDesc    = "shots in a zombie's back deal +50% damage"
    backstab       = { mult = 1.5, dot = -0.2 }   // (heroes.nut HeroTargetMult) the zombie facing away: its forward . (to the spy) below this
    movementName   = "Vanishing Act"
    movementDesc   = "jump while holding S to leap backwards"
    movement       = { type = "disengage", cooldown = 6.0, backSpeed = 560.0, upSpeed = 300.0, particle = "dc_dust_puff" }
    attackType     = "projectile"
    attackDamage   = 11.0
    attackCooldown = 0.65
    attackRadius   = 26.0
    attackRange    = 1400.0
    projectileSpeed       = 2200.0
    projectileLifetime    = 1.2
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.15
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "200 215 230"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 100.0
    maxCount       = 3

    // Right click: Laser Watch - marks the zombie in your sights: it glows red for everyone and takes +30% damage from every
    // human for 6s, slowed a little
    secondaryType     = "laser_watch"
    secondaryName     = "Laser Watch"
    secondaryDesc     = "mark the zombie in your sights: it glows red and takes +30% damage from every human for 6s"
    secondaryCooldown = 14.0
    secondaryAnim     = "use_item"
    special = { range = 1600.0, time = 6.0, mult = 1.3, slow = 0.8, slowTime = 2.0, color = "255 40 40" }

    // Shift + E: Decoy - a hologram of him where he stands, and a burst of speed; the first zombie to touch it sets it off
    commandKey     = "SpyDecoy"
    modeHint       = "Shift + E: Decoy - a hologram of you; you sprint off. A zombie touching it is dazed (slowed, thrown back) (18s)"
    decoy          = { cooldown = 18.0, time = 6.0, touch = 70.0, radius = 200.0, slow = 0.45, slowTime = 2.5, push = 380.0,
                       speed = 1.3, speedTime = 2.5, color = "120 200 255" }

    // R: Shaken, Not Stirred - a martini, lobbed: where it smashes, zombies are stunned (nearly stopped) for 1.8s
    rAbility  = "martini"
    rName     = "Shaken, Not Stirred"
    rDesc     = "a martini, lobbed - where it smashes zombies are stunned (nearly stopped) for 1.8s"
    rCooldown = 26.0
    martini   = { model = "models/dungeon_cartoon_models/dungeon/bottle_c_green.mdl", tint = "220 255 230", speed = 700.0, up = 260.0,
                  gravity = 800.0, life = 2.5, radius = 210.0, damage = 8.0, slow = 0.15, slowTime = 1.8, push = 160.0, color = "170 255 190" }
})

// ------------------------------------------------------------------------------------------------- ULTRA TURBO HERO MAN (Ranged)
// A blue-armoured hero with an arm cannon. Hold left click to charge it (every human's left click charges - Combat.nut);
// a saber up close; a slide under the horde; and a Copy Core that fires the stage's own element.
DungeonCartoon.Models.human_turbo <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_turbo.mdl"
    unlock         = "fullcharge"   // Robot Master: Tick's fall - the Clockwork Duet, a secret boss (bosses4.nut - 2026-12-10)
    s7             = true
    skins          = 2
    jumpVelocity   = 330.0
    speedMultiplier = 1.0
    displayName    = "Ultra Turbo Hero Man"
    pushBack       = 320.0
    chatColor      = "3FA9FF"
    attackName     = "Turbo Buster"
    attackDesc     = "a plasma shot from your arm cannon"
    attackAnim     = "ranged_1h_shoot"
    passiveName    = "Energy Tank"
    passiveDesc    = "every 20 buster hits fill a tank: +25 health"
    eTank          = { every = 20, heal = 25.0 }   // (heroes.nut HeroOnHit)
    movementName   = "Turbo Boots"
    movementDesc   = "keep running to build up to +15% speed"
    movement       = { type = "momentum", rampTime = 2.5, max = 0.15, minSpeed = 150.0, sparks = false }
    attackType     = "projectile"
    attackDamage   = 16.0
    attackCooldown = 1.0
    attackRadius   = 30.0
    attackRange    = 1200.0
    projectileSpeed       = 1500.0
    projectileLifetime    = 1.6
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.32
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "120 255 140"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 100.0
    maxCount       = 2

    // Right click: Turbo Saber - a wide energy slash in front of you: big damage, zombies thrown
    secondaryType     = "turbo_saber"
    secondaryName     = "Turbo Saber"
    secondaryDesc     = "a wide energy slash in front of you - zombies hurt and thrown back"
    secondaryCooldown = 9.0
    secondaryAnim     = "melee_1h_attack_slice_diagonal"
    special = { radius = 200.0, cone = 70.0, damage = 28.0, push = 540.0, color = "80 200 255" }

    // Shift + E: Slide - a low, quick slide where you face
    commandKey     = "TurboSlide"
    modeHint       = "Shift + E: Slide - a quick low slide where you face, bumping zombies aside (5s)"
    slide          = { cooldown = 5.0,
                       dash = { speed = 950.0, time = 0.3, maxPitch = 0.0, radius = 50.0, damage = 6.0, knockback = 200.0, keep = 0.5,
                                particle = "dc_dust_puff", hitParticle = "sword_impact" } }

    // R: Copy Core - a piercing beam of the stage's own element: frost slows hard, fire burns, the crypt's bone shot
    // throws, the vault's gold shot hits harder
    rAbility  = "copy_core"
    rName     = "Copy Core"
    rDesc     = "a piercing beam of the stage's element - frost slows, fire burns, bone throws, gold hits harder"
    rCooldown = 22.0
    copyCore  = { range = 1000.0, width = 55.0, damage = 30.0,
                  kinds = { frost = { name = "ICE SHOT", color = "140 220 255", slow = 0.4, slowTime = 2.5 }
                            fire  = { name = "FLAME SHOT", color = "255 120 40", burn = 3.0 }
                            bone  = { name = "BONE SHOT", color = "230 230 200", push = 700.0 }
                            gold  = { name = "GOLD SHOT", color = "255 210 60", mult = 1.6 }
                            turbo = { name = "TURBO SHOT", color = "80 200 255", push = 450.0 } }
                  byStage = { [1] = "bone", [2] = "frost", [3] = "fire", [4] = "gold", [5] = "fire" } }
})

// ------------------------------------------------------------------------------------------------- THE VAMPIRE (DPS)
// (b1, later - the user: "Make the Vampire ... be able to turn into a bat and fly around and make it also use health and
// such for his abilities like the goth girl") KayKit Series 5's Vampire and his sword. Blood pays for everything (GothPay),
// his blade drinks it back; Shift + E turns him into a bat (human_vampire_bat, a form - as the Druid's) that flies.
DungeonCartoon.Models.human_vampire <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_vampire.mdl"
    unlock         = "bloodbank"   // (2026-12-10 - the user: Blood Bank, live through 100 zombie hits)
    s7             = true
    skins          = 1
    jumpVelocity   = 310.0
    speedMultiplier = 1.05
    displayName    = "Vampire"
    pushBack       = 320.0
    chatColor      = "D3263A"
    attackName     = "Crimson Blade"
    attackDesc     = "sword slashes - every hit on a zombie drinks 2 health back"
    attackAnim     = "melee_1h_attack_slice_diagonal"
    lifesteal      = 2.0
    passiveName    = "Bloodthirst"
    passiveDesc    = "below half health your hits drink twice as much"
    thirst         = { below = 0.5, mult = 2.0 }   // (heroes.nut HeroOnHit)
    movementName   = "Cape Glide"
    movementDesc   = "hold Space while falling to glide"   // (2026-12-10 - the user: the new classes too alike: no extra jump)
    movement       = { type = "wings", flaps = 0, glideFall = 120.0, particle = null }
    attackType     = "melee"
    attackDamage   = 15.0
    attackCooldown = 0.8
    attackDistance = 280.0
    attackRadius   = 44.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxHealth      = 100.0
    maxCount       = 2

    // Right click: Blood Drain - a red tether to the zombie in his sights: 4 pulses over 2s, each hurts and slows it and
    // gives him 4 back (16 for 6, if he keeps it close)
    secondaryType     = "blood_drain"
    secondaryName     = "Blood Drain"
    secondaryDesc     = "costs 6 health: drain the zombie in your sights for 2s - hurt and slowed, each of 4 pulses gives you 4 back"
    secondaryCooldown = 11.0
    secondaryAnim     = "ranged_magic_spellcasting"
    special = { cost = 6.0, range = 650.0, keep = 900.0, pulses = 4, gap = 0.5, damage = 8.0, slow = 0.6, slowTime = 0.7, heal = 4.0,
                color = "200 20 40" }

    // Shift + E: Bat Form - a bat: hold Space to fly (the Eagle's flight - movement.nut); landing (or Shift + E) turns him back
    commandKey     = "VampireBat"
    modeHint       = "Shift + E: Bat Form - become a bat and fly (hold Space) for as long as you like - it drains 1 health a second (Shift + E: back)"
    batForm        = { cost = 0.0, cooldown = 6.0, drain = 1.0, role = "human_vampire_bat" }   // (2026-12-10: no time limit - `drain` health a second; `cooldown` from turning back)

    // R: Blood Moon (2026-12-10 - the user: the new classes too alike - was Night Swarm, one more "hurt and slowed") - a
    // blood moon over him for `time` s: every OTHER human within `radius` of him drinks `heal` with each hit on a zombie
    // (his lifesteal, shared - BloodMoonHit)
    rAbility  = "blood_moon"
    rName     = "Blood Moon"
    rDesc     = "costs 12 health: a blood moon over you for 6s - every human near you heals 2 with each hit on a zombie"
    rCooldown = 28.0
    bloodMoon = { cost = 12.0, time = 6.0, radius = 380.0, heal = 2.0, color = "200 20 40" }
})

// his bat (not in the roster - `formOf` the Vampire: one class for the limit, the cooldowns kept - core.nut SetupPlayer)
DungeonCartoon.Models.human_vampire_bat <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/vampire_bat.mdl"   // (2026-12-21: its own vampire bat - membrane wings, collar; vampire_bat_build.py)
    formOf         = "human_vampire"
    unlock         = "bloodbank"   // (2026-12-10 - the user: Blood Bank, live through 100 zombie hits)
    noSkinSets     = true
    s7             = true
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Vampire (Bat)"
    chatColor      = "D3263A"
    idleAnim = "idle", walkAnim = "fly", runAnim = "fly", airAnim = "fly", landAnim = "fly", flyAnim = "fly"
    attackName     = "Bite"
    attackDesc     = "a quick bite - drinks 2 health back"
    attackAnim     = "attack"
    lifesteal      = 2.0
    passiveName    = "Bloodthirst"
    passiveDesc    = "below half health your hits drink twice as much"
    thirst         = { below = 0.5, mult = 2.0 }
    movementName   = "Bat Flight"
    movementDesc   = "hold Space to fly - W A S D where you look, Ctrl down. A bat as long as you like - it drains 1 health a second"
    movement       = { type = "flight", endless = true, time = 6.0, cooldown = 0.0, glideFall = 150.0, minStart = 0.3, speed = 430.0, accel = 7.0,
                       resend = 25.0, lift = 230.0, leadMax = 30.0, particle = null }
    attackType     = "melee"
    attackDamage   = 8.0
    attackCooldown = 0.6
    attackDistance = 190.0
    attackRadius   = 40.0
    attackHeight   = 90.0
    attackDuration = 0.12
    maxHealth      = 100.0
    secondaryType     = "gale_dash"
    secondaryName     = "Swoop"
    secondaryDesc     = "a quick swoop where you look, nipping every zombie on the way"
    secondaryCooldown = 8.0
    secondaryAnim     = "attack"
    special = { speed = 1000.0, time = 0.2, maxPitch = 35.0, radius = 56.0, damage = 8.0, knockback = 260.0, keep = 0.35, particle = null,
                hitParticle = "sword_impact" }
    commandKey     = "VampireBat"
    modeHint       = "Shift + E: back to your own form"
    batForm        = { cost = 0.0, cooldown = 6.0, drain = 1.0, role = "human_vampire_bat" }   // (2026-12-10: no time limit - `drain` health a second; `cooldown` from turning back)
    rAbility  = "blood_moon"   // (2026-12-10: his R in either form - was Night Swarm)
    rName     = "Blood Moon"
    rDesc     = "costs 12 health: a blood moon over you for 6s - every human near you heals 2 with each hit on a zombie"
    rCooldown = 28.0
    bloodMoon = { cost = 12.0, time = 6.0, radius = 380.0, heal = 2.0, color = "200 20 40" }
})

// ------------------------------------------------------------------------------------------------- THE NINJA (DPS)
// (b1, later - the user: "Make the Vampire and Ninja into new classes") KayKit Series 4's Ninja: shurikens from afar, his
// katana up close, a smoke bomb to vanish, and a storm of stars.
// (2026-12-10 - the user: the new classes "feel so similar" - his own) the SHADOW: Wall Jump (kick off walls - movement.nut
// "wall_jump"), Shadow Step (right click: blink behind the zombie in his sights and cut it - the Turbo Saber was his before),
// Pinning Kunai (R: the first zombie down his aim held in place).
DungeonCartoon.Models.human_ninja <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_ninja.mdl"
    unlock         = "shinobi"
    s7             = true
    skins          = 2
    jumpVelocity   = 340.0
    speedMultiplier = 1.12
    displayName    = "Ninja"
    pushBack       = 280.0
    chatColor      = "E5484D"
    // (2026-12-21 - the user: "it says the ninja is a DPS but the left mouse button does not really represent what it does.
    // It has a sword - charge fully: throw a shuriken, without a full charge: melee hit like the cleric") a katana slice on
    // a tap; a full charge throws the shuriken (chargeThrow - TryAttack, core.nut) - was a shuriken on every click
    attackName     = "Katana (charge it for a Shuriken)"
    attackDesc     = "a quick katana slice - charge it fully to throw a shuriken where you aim"
    attackAnim     = "melee_1h_attack_slice_horizontal"
    attackIcon     = "katana_slash"
    chargeThrow    = { mult = 0.85, radius = 24.0, anim = "throw" }   // (x the full charge's damage: 14.5 - its old one)
    passiveName    = "Silent Strike"
    passiveDesc    = "your first hit after 4s without attacking deals double damage"
    passive        = { type = "ambush", idle = 4.0, multiplier = 2.0 }
    movementName   = "Wall Jump"
    movementDesc   = "Space in the air by a wall: kick off it (4 before you land)"
    movement       = { type = "wall_jump", jumps = 4, reach = 34.0, push = 380.0, up = 340.0, particle = "dc_dust_puff" }
    attackType     = "melee"
    attackDamage   = 12.0      // (a tap 7.6 - ~15 a second, as the DPS swords; was a 10 shuriken)
    attackCooldown = 0.55
    attackDistance = 265.0
    attackRadius   = 40.0
    attackHeight   = 72.0
    attackDuration = 0.15
    attackRange    = 1300.0    // (the shuriken's)
    projectileSpeed       = 2300.0
    projectileLifetime    = 1.0
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.14
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "220 225 235"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 90.0
    maxCount       = 3

    // Right click: Shadow Step - blink behind the zombie in his sights (a dummy, a boss too) and cut it: x`mult` from behind
    // its back (it faced away - always, on a summon); `stay` s there - no immunity, zombies can hit him - then he blinks back
    // to where he struck from (2026-12-21 - the user: in, stab, back out, so he isn't left in the horde) (Special_shadow_step)
    secondaryType     = "shadow_step"
    secondaryName     = "Shadow Step"
    secondaryDesc     = "blink behind the zombie in your sights, cut it with your katana (+50% damage) and blink back"
    secondaryCooldown = 10.0
    secondaryAnim     = "melee_1h_attack_slice_horizontal"
    special = { range = 650.0, behind = 60.0, damage = 22.0, mult = 1.5, slow = 0.6, slowTime = 1.0, stay = 0.35, color = "150 80 200" }

    // Shift + E: Smoke Bomb - smoke where he stands: zombies in it slowed; he's nearly invisible and faster for a moment
    commandKey     = "NinjaSmoke"
    modeHint       = "Shift + E: Smoke Bomb - vanish: nearly invisible and 30% faster for 3s, zombies in the smoke slowed (16s)"
    smoke          = { cooldown = 16.0, time = 3.0, alpha = 25, speed = 1.3, radius = 220.0, slow = 0.55, slowTime = 2.0, color = "150 150 160" }

    // R: Pinning Kunai - a kunai straight down his aim: the first zombie it meets (within `width`) is hurt and PINNED -
    // held in place, no jumping - for `pin` s (RAbility_pinning_kunai)
    rAbility  = "pinning_kunai"
    rName     = "Pinning Kunai"
    rDesc     = "a kunai straight where you aim - the first zombie it hits is pinned in place for 2s"
    rCooldown = 20.0
    kunai     = { range = 1100.0, width = 40.0, damage = 20.0, pin = 2.0, hold = 0.05, color = "230 230 245" }
})

foreach (r in ["human_goth", "human_spy", "human_turbo", "human_vampire", "human_ninja"])
{
    if (DungeonCartoon.HumanRoles.find(r) == null)
        DungeonCartoon.HumanRoles.append(r)   // (last: every other class keeps its place - the menu's class_h<n>)
    PrecacheModel(DungeonCartoon.Models[r].model)
}
PrecacheModel(DungeonCartoon.Models.human_vampire_bat.model)
foreach (k in ["nightshade", "goth", "gothgirl", "singer"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_goth"
foreach (k in ["vampire", "vamp", "dracula", "count", "bat"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_vampire"
foreach (k in ["ninja", "shinobi", "shuriken"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_ninja"
DungeonCartoon.ClassRoleTags.human_vampire <- "DPS"
DungeonCartoon.ClassRoleTags.human_ninja <- "DPS"   // (2026-12-10 - the user: "The ninja has a sword so hes not 100% ranged" - was Ranged)
foreach (k in ["spy", "agent", "secretagent", "007"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_spy"
foreach (k in ["turbo", "ultraturboheroman", "heroman", "ultra", "uthm", "megaman"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_turbo"
DungeonCartoon.ClassRoleTags.human_goth <- "Support"   // (2026-12-11 - the user: "work like Sona" - the bard: was DPS)
DungeonCartoon.ClassRoleTags.human_spy <- "Support"
DungeonCartoon.ClassRoleTags.human_turbo <- "Ranged"
// (b1, later: her guitar - b1_music_sfx.py; the swing's own sound is her riff's note - GothRiffNote)
// (2026-12-11: the bard's - b1_bard_sfx.py; her left click's note is her melody's - GothRiffNote)
DungeonCartoon.RoleSounds.human_goth <- { attack = DC_Sfx("goth_harp"), hit = DC_Sfx("magic_hit", 2), secondary = DC_Sfx("goth_hymn"),
                                          aria = DC_Sfx("goth_aria"), celerity = DC_Sfx("goth_celerity"), chord = DC_Sfx("goth_powerchord"),
                                          crescendo = DC_Sfx("goth_crescendo") }
DungeonCartoon.RoleSounds.human_vampire <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("blood_drain"),
                                             swarm = DC_Sfx("bat_screech", 2), bat = DC_Sfx("bat_flap"), drink = DC_Sfx("heal_dark"),
                                             deny = DC_Sfx("aim_blip"), movement = DC_Sfx("whoosh_long") }
DungeonCartoon.RoleSounds.human_vampire_bat <- { attack = DC_Sfx("bat_screech", 2), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("whoosh_big", 2),
                                                 swarm = DC_Sfx("bat_screech", 2), bat = DC_Sfx("bat_flap"), drink = DC_Sfx("heal_dark"),
                                                 deny = DC_Sfx("aim_blip"), movement = DC_Sfx("bat_flap") }
DungeonCartoon.RoleSounds.human_ninja <- { attack = DC_Sfx("swing_light", 3), toss = DC_Sfx("throw", 2), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("swing_light", 3),
                                           smoke = DC_Sfx("smoke_hiss"), storm = DC_Sfx("whoosh_big", 2) }
DungeonCartoon.RoleSounds.human_spy <- { attack = DC_Sfx("zap_small", 2), hit = DC_Sfx("hit_punch", 3), secondary = DC_Sfx("laser_fire"),
                                         decoy = DC_Sfx("teleport_portal"), pop = DC_Sfx("pop", 2), toss = DC_Sfx("glass_toss"), smash = DC_Sfx("glass_break", 2) }
DungeonCartoon.RoleSounds.human_turbo <- { attack = DC_Sfx("bolt_fire"), hit = DC_Sfx("magic_hit", 2), secondary = DC_Sfx("swing_light", 3),
                                           slide = DC_Sfx("whoosh_long"), beam = DC_Sfx("laser_fire"), tank = DC_Sfx("heal_chime"), charge = DC_Sfx("charge_release") }
foreach (r in ["human_goth", "human_spy", "human_turbo", "human_vampire", "human_vampire_bat", "human_ninja"])
{
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)
}
foreach (k in ["valor", "aria", "celerity"])
    DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.Models.human_goth.aura[k].sound, true)   // (her songs' loops)
PrecacheModel(DungeonCartoon.Models.human_spy.martini.model)
PrecacheModel("sprites/redglow1.vmt")
DC_Keep("S7At", {})        // userid -> { e = when Shift + E is ready, r = when R is ready }
DungeonCartoon.SpyMarks <- {}   // zombie -> { until, mult } (the Laser Watch)
DC_EveryRound(function() { DungeonCartoon.SpyMarks <- {} })
if (("RoundCooldownTables" in DungeonCartoon) && DungeonCartoon.RoundCooldownTables.find("S7At") == null)
    DungeonCartoon.RoundCooldownTables.append("S7At")

// When their Shift + E (k "e") / R (k "r") is ready; `set`: start it now for `set` seconds.
function DungeonCartoon::S7Ready(data, k, set = null)
{
    local u = data.userid
    if (!(u in DungeonCartoon.S7At))
        DungeonCartoon.S7At[u] <- { e = 0.0, r = 0.0 }
    if (set != null)
        DungeonCartoon.S7At[u][k] = Time() + set
    return DungeonCartoon.S7At[u][k]
}

// Not ready yet: says so (and how long), false
function DungeonCartoon::S7Check(data, k, what)
{
    local left = DungeonCartoon.S7Ready(data, k) - Time()
    if (left <= 0.0)
        return true
    DungeonCartoon.CenterMsg(data.player, format("%s: %ds", what, (left + 0.99).tointeger()), 1.0)
    return false
}

// ---- the blood price (the Vampire's - Nightshade's until 2026-12-10)
// `cost` health off (SetHealth - not a hit: never infects), unless it would leave her at one zombie hit's
// worth or less (then the next zombie hit would turn her): not paid, false.
function DungeonCartoon::GothPay(data, cost, quiet = false)
{
    local h = data.player
    local hits = ("KnifeHitsOf" in DungeonCartoon) ? DungeonCartoon.KnifeHitsOf(data) : 1
    local mx = DungeonCartoon.MaxHealthOf(data) - DungeonCartoon.MealBonus(data)
    local floor = (hits > 1) ? ceil(mx / hits.tofloat()) + 1 : 1
    if (h.GetHealth() - cost < floor)
    {
        if (!quiet)
        {
            DungeonCartoon.CenterMsg(h, "Not enough blood!", 1.0)
            DungeonCartoon.PlayRoleSound(data.cfg, "deny", h)
        }
        return false
    }
    if (cost <= 0.0)
        return true
    h.SetHealth((h.GetHealth() - cost).tointeger())
    if (!quiet)
        DungeonCartoon.BossGlow(h.GetCenter(), "200 20 60", 0.45, 0.35, 220)
    return true
}

// ---- Nightshade (2026-12-11: the bard)
// (kept from her first songs: the buff a song puts on - Valor's / Celerity's aura - GothAuraTick)
// Her song `s` (songs.tempo / anthem / lullaby) round `at`, within `radius`, for `time` s, x`boost` (the Encore: 2 - a
// song's +12% is +24%): Tempo - every human (her too) faster, Anthem - every human hits harder (Haste's / Might's way: a
// stronger one already on them stays - the Starlight's), Lullaby - every zombie slowed (one slowed harder already is
// left as it is - ApplySlow sets, never adds). How many it touched.
function DungeonCartoon::GothSongApply(h, at, s, radius, time, boost = 1.0)
{
    local now = Time()
    local n = 0
    if ("slow" in s)
    {
        local m = 1.0 - (1.0 - s.slow) * boost
        foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), radius, 100.0))
        {
            if (z.GetClassname() != "player" || NetProps.GetPropFloat(z, "m_flLaggedMovementValue") < m)
                continue
            DungeonCartoon.ApplySlow(z, m, time)
            n++
        }
        return n
    }
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", at + Vector(0, 0, 36), radius); )
    {
        if (!o.IsAlive() || o.GetTeam() != DC_HUMAN_TEAM)
            continue
        local d = DungeonCartoon.RecordOf(o)
        if (d == null || d.dying)
            continue
        DungeonCartoon.HeroBuffInit(d)
        // (2026-12-10: as strong as her Groove - a song's own buff from before is replaced, so it weakens as the Groove
        // drains; a stronger one from anyone else - a Haste, a tonic - stays)
        if ("speed" in s)
        {
            local v = 1.0 + (s.speed - 1.0) * boost
            local own = ("songSpeed" in d) && d.heroSpeedMult == d.songSpeed
            if (own || !(now < d.heroSpeedUntil && d.heroSpeedMult > v))
            {
                d.heroSpeedMult = v
                d.songSpeed <- v
            }
            if (d.heroSpeedUntil < now + time)
                d.heroSpeedUntil = now + time
            DungeonCartoon.RefreshBaseSpeed(d)
        }
        if ("damage" in s)
        {
            local v = 1.0 + (s.damage - 1.0) * boost
            local own = ("songMight" in d) && d.heroMight == d.songMight
            if (own || !(now < d.heroMightUntil && d.heroMight > v))
            {
                d.heroMight = v
                d.songMight <- v
            }
            if (d.heroMightUntil < now + time)
                d.heroMightUntil = now + time
        }
        n++
    }
    return n
}

// The living humans round `at` within `radius` (her too)
function DungeonCartoon::GothHumansNear(at, radius)
{
    local out = []
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", at + Vector(0, 0, 36), radius); )
        if (o.IsAlive() && o.GetTeam() == DC_HUMAN_TEAM)
            out.append(o)
    return out
}

// A song cast (`song`: valor / aria / celerity - or null: the one she's on): it's the one playing round her now; every
// powerChord.every-th cast readies a Power Chord (her next left click, within powerChord.keep s)
function DungeonCartoon::GothCast(data, song)
{
    local now = Time()
    if (song != null)
        data.song <- song
    data.playingAt <- now
    data.chordN <- (("chordN" in data) ? data.chordN : 0) + 1
    local pc = data.cfg.powerChord
    if (data.chordN >= pc.every)
    {
        data.chordN = 0
        data.chordUntil <- now + pc.keep
        DungeonCartoon.CenterMsg(data.player, "POWER CHORD READY - your next left click", 1.5)
    }
}
function DungeonCartoon::GothChordReady(d)
{
    return ("chordUntil" in d) && Time() < d.chordUntil
}
function DungeonCartoon::GothSongOf(d)
{
    return ("song" in d) ? d.song : "valor"
}

// A Power Chord's x on the left click it rides (HeroTargetMult - a zombie; GothBeatSummon - a dummy / boss)
function DungeonCartoon::GothChordMult(d)
{
    local pc = d.cfg.powerChord
    return (DungeonCartoon.GothSongOf(d) == "valor") ? pc.valorMult : pc.mult
}

// ...and spent on it (HeroOnHit): Perseverance's knocks the zombie far back, Celerity's slows it
function DungeonCartoon::GothChordHit(d, attacker, target)
{
    if (!DungeonCartoon.GothChordReady(d))
        return
    local pc = d.cfg.powerChord
    d.chordUntil = 0.0
    local song = DungeonCartoon.GothSongOf(d)
    if (target != null && target.IsValid() && target.GetClassname() == "player")
    {
        if (song == "aria")
            DungeonCartoon.ApplyKnockback(attacker, target, pc.push, attacker.GetOrigin())
        else if (song == "celerity")
            DungeonCartoon.ApplySlow(target, pc.slow, pc.slowTime)
    }
    local at = (target != null && target.IsValid()) ? target.GetCenter() : attacker.GetCenter()
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_goth.chord, null, at, attacker)
    DungeonCartoon.BossGlow(at, pc.color, 0.7, 0.4, 230)
    DungeonCartoon.CenterMsg(attacker, "POWER CHORD!", 0.8)
}

// (heroes.nut HeroUpdate, every think) her song round her: its aura always, its music (a 4 s loop, aura.loop) while
// she's playing - cast or a note in the last aura.playing s. A new song's music starts at the next loop (never two at once)
function DungeonCartoon::GothAuraTick(data, now)
{
    local h = data.player
    if (h == null || !h.IsValid() || !h.IsAlive() || data.dying || h.GetTeam() != DC_HUMAN_TEAM)
        return
    if (("songAt" in data) && now < data.songAt)
        return
    local c = data.cfg.aura
    data.songAt <- now + c.every
    local s = c[DungeonCartoon.GothSongOf(data)]
    // (2026-12-21, final - the user: "the music she emits, it's only for her ... we don't tune down the actual map music, but we
    // just keep her music a bit more down, kind of like just attacks") her song: to her alone (whatever !dc atksnd says), at
    // c.songVolume - and the map's music (a boss's too) is never turned down for it
    if (("playingAt" in data) && now - data.playingAt <= c.playing && (!("songLoopAt" in data) || now >= data.songLoopAt))
    {
        data.songLoopAt <- now + c.loop
        DungeonCartoon.SoundToPlayer(s.sound, h, DungeonCartoon.SoundCfg.volume * c.songVolume, 100)   // (zones.nut: picks, the music channel)
    }
    if ("heal" in s)
    {
        if (("songHealAt" in data) && now < data.songHealAt)
            return
        data.songHealAt <- now + 1.0
        foreach (o in DungeonCartoon.GothHumansNear(h.GetOrigin(), c.radius))
            if (o.GetHealth() < DungeonCartoon.MaxHealthOf(DungeonCartoon.RecordOf(o)))
                DungeonCartoon.HealPlayer(o, s.heal)
        return
    }
    DungeonCartoon.GothSongApply(h, h.GetOrigin(), s, c.radius, c.time)
}

// Right click: Hymn of Valor - bolts of music at the `targets` zombies nearest her (a dummy / boss / skeleton too, when
// fewer zombies are near); her song becomes Valor
function DungeonCartoon::Special_hymn_of_valor(data, cfg, sp)
{
    local h = data.player
    local at = h.GetOrigin()
    local list = []
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), sp.range, 140.0))
        if (z.IsAlive())
            list.append([(z.GetOrigin() - at).Length(), z])
    list.sort(@(a, b) a[0] <=> b[0])
    local n = 0
    foreach (e in list)
    {
        if (n >= sp.targets)
            break
        local z = e[1]
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, sp.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        n++
        DungeonCartoon.BossBeam(h.GetCenter() + Vector(0, 0, 18), z.GetCenter(), 0.3,
            { color = sp.color, sa = 0.3, sb = 0.5, aa = 255, ab = 255, alpha = 230, width = 6.0, noise = 1.0 })
        DungeonCartoon.BossGlow(z.GetCenter(), sp.color, 0.45, 0.3, 210)
    }
    if (n < sp.targets)
        n += DungeonCartoon.ClownHitObjects(h, at + Vector(0, 0, 36), sp.range * 0.6, 140.0, sp.damage)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.GothCast(data, "valor")
    DungeonCartoon.CenterMsg(h, "HYMN OF VALOR" + ((n > 0) ? " - " + n + " hit" : "") + " - song: VALOR", 1.2)
    return true
}

// R: Aria of Perseverance - heals her and the most hurt human near her; her song becomes Perseverance
function DungeonCartoon::RAbility_aria(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.aria
    if (!DungeonCartoon.S7Check(data, "r", "Aria of Perseverance"))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.HealPlayer(h, c.self)
    local best = null, bestF = 2.0
    foreach (o in DungeonCartoon.GothHumansNear(h.GetOrigin(), c.range))
    {
        local d = DungeonCartoon.RecordOf(o)
        if (o == h || d == null || d.dying)
            continue
        local f = o.GetHealth() / DungeonCartoon.MaxHealthOf(d).tofloat()
        if (f < bestF)
        {
            bestF = f
            best = o
        }
    }
    if (best != null)
    {
        DungeonCartoon.HealPlayer(best, c.ally)
        DungeonCartoon.BossBeam(h.GetCenter() + Vector(0, 0, 18), best.GetCenter(), 0.5,
            { color = c.color, sa = 0.3, sb = 0.6, aa = 255, ab = 255, alpha = 220, width = 8.0, noise = 0.0 })
        DungeonCartoon.BossGlow(best.GetCenter(), c.color, 0.6, 0.5, 210)
    }
    DungeonCartoon.BossGlow(h.GetCenter(), c.color, 0.6, 0.5, 210)
    DungeonCartoon.ForceAnimation(h, "ranged_magic_spellcasting", 0.8)
    DungeonCartoon.PlayRoleSound(cfg, "aria", h)
    DungeonCartoon.GothCast(data, "aria")
    DungeonCartoon.CenterMsg(h, "ARIA OF PERSEVERANCE" + ((best != null) ? " - " + DungeonCartoon.PlayerName(best) + " healed" : "") + " - song: PERSEVERANCE", 1.4)
}

// Shift + E: Song of Celerity - her and the humans near her faster for a moment (a stronger speed on them stays); her
// song becomes Celerity. (Not GothSongApply's own buff: the aura's smaller one mustn't cut it short.)
function DungeonCartoon::GothCelerity(data)
{
    local h = data.player
    local c = data.cfg.celerity
    if (!DungeonCartoon.S7Check(data, "e", "Song of Celerity"))
        return
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    local now = Time()
    local n = 0
    foreach (o in DungeonCartoon.GothHumansNear(h.GetOrigin(), c.radius))
    {
        local d = DungeonCartoon.RecordOf(o)
        if (d == null || d.dying)
            continue
        DungeonCartoon.HeroBuffInit(d)
        if (!(now < d.heroSpeedUntil && d.heroSpeedMult > c.speed))
            d.heroSpeedMult = c.speed
        if (d.heroSpeedUntil < now + c.time)
            d.heroSpeedUntil = now + c.time
        DungeonCartoon.RefreshBaseSpeed(d)
        DungeonCartoon.BossGlow(o.GetCenter(), c.color, 0.4, 0.4, 200)
        n++
    }
    DungeonCartoon.PlayRoleSound(data.cfg, "celerity", h)
    DungeonCartoon.GothCast(data, "celerity")
    DungeonCartoon.CenterMsg(h, "SONG OF CELERITY - " + n + " faster - song: CELERITY", 1.4)
}

// (movement.nut "crescendo") Space in the air: Crescendo - a wave of music where she looks: every zombie in it hurt and
// stunned (dancing); it counts toward a Power Chord, her song stays
function DungeonCartoon::GothCrescendo(data, m)
{
    local now = Time()
    local h = data.player
    if (("moveReadyAt" in data) && now < data.moveReadyAt)
    {
        DungeonCartoon.CenterMsg(h, format("Crescendo: %ds", (data.moveReadyAt - now + 0.99).tointeger()), 1.0)
        return
    }
    data.moveReadyAt <- now + m.cooldown
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.LengthSqr() < 0.0001)
        flat = Vector(1, 0, 0)
    flat.Norm()
    local at = h.GetOrigin()
    DungeonCartoon.ForceAnimation(h, "ranged_magic_spellcasting", 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "crescendo", h)
    for (local i = 1; i <= 6; i++)
        DungeonCartoon.BossGlow(at + Vector(0, 0, 40) + flat * (i * m.length / 6.0), m.color, 0.6 + 0.15 * i, 0.5, 220)
    local mid = at + flat * (m.length * 0.5) + Vector(0, 0, 36)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, mid, m.length * 0.5 + m.width, 140.0))
    {
        local r = z.GetOrigin() - at
        local along = r.x * flat.x + r.y * flat.y
        if (along < 0.0 || along > m.length)
            continue
        local px = r.x - flat.x * along, py = r.y - flat.y * along
        if (px * px + py * py > m.width * m.width)
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, m.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        if (z.GetClassname() == "player" && z.IsAlive())
            DungeonCartoon.Stun(z, m.stun, "CRESCENDO - you're dancing!")
        DungeonCartoon.BossGlow(z.GetCenter(), m.color, 0.5, m.stun, 200)
        n++
    }
    n += DungeonCartoon.ClownHitObjects(h, mid, m.length * 0.5, 140.0, m.damage)
    DungeonCartoon.GothCast(data, null)
    DungeonCartoon.CenterMsg(h, "CRESCENDO" + ((n > 0) ? " - " + n + " stunned" : ""), 1.4)
}


// ---- the Spy
// Right click: Laser Watch
function DungeonCartoon::Special_laser_watch(data, cfg, sp)
{
    local h = data.player
    local z = DungeonCartoon.FindAimTarget(h, sp.range)
    if (z == null || !z.IsValid() || z.GetClassname() != "player" || z.GetTeam() != DC_ZOMBIE_TEAM || !z.IsAlive())
    {
        DungeonCartoon.CenterMsg(h, "Laser Watch: aim at a zombie", 1.0)
        return false   // (refunded)
    }
    DungeonCartoon.SpyMarks[z] <- { until = Time() + sp.time, mult = sp.mult }
    DungeonCartoon.GlowOn(z, "sprites/light_glow02_add.vmt", sp.color, 0.6, sp.time)
    DungeonCartoon.ApplySlow(z, sp.slow, sp.slowTime)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    local a = h.EyePosition(), b = z.GetCenter()
    for (local i = 1; i <= 5; i++)
        DungeonCartoon.BossGlow(a + (b - a) * (i / 5.0), sp.color, 0.2, 0.25, 230)
    DungeonCartoon.CenterMsg(h, "MARKED: " + DungeonCartoon.PlayerName(z) + " takes +" + ((sp.mult - 1.0) * 100.0 + 0.5).tointeger() + "% damage", 1.5)
    DungeonCartoon.CenterMsg(z, "MARKED by the Spy's watch - you take more damage!", 1.5)
    return true
}

// x on a hit on a marked zombie (heroes.nut HeroTargetMult)
function DungeonCartoon::SpyMarkMult(target)
{
    if (!(target in DungeonCartoon.SpyMarks))
        return 1.0
    local m = DungeonCartoon.SpyMarks[target]
    if (Time() < m.until && target.IsValid() && target.IsAlive() && target.GetTeam() == DC_ZOMBIE_TEAM)
        return m.mult
    delete DungeonCartoon.SpyMarks[target]
    return 1.0
}

// Shift + E: Decoy - his hologram (one reused prop a spy - ReusedEnt), a burst of speed
function DungeonCartoon::SpyDecoy(data)
{
    local h = data.player
    local c = data.cfg.decoy
    if (!DungeonCartoon.S7Check(data, "e", "Decoy"))
        return
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    local key = "spydecoy_" + h.entindex()
    local at = h.GetOrigin()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = at, angles = Vector(0, h.EyeAngles().y, 0), model = data.cfg.model,
                                                                      solid = 0, disableshadows = 1, rendermode = 1, renderamt = 150,
                                                                      rendercolor = c.color, DefaultAnim = "idle_a" })
    if (e == null)
        return
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.ReuseMove(e, at)
    e.SetLocalAngles(QAngle(0, h.EyeAngles().y, 0))
    e.AcceptInput("TurnOn", "", null, null)
    DungeonCartoon.PlayRoleSound(data.cfg, "decoy", null, at + Vector(0, 0, 40))
    DungeonCartoon.BossGlow(at + Vector(0, 0, 40), c.color, 0.8, 0.4, 220)
    // his sprint
    data.heroSpeedMult <- c.speed
    data.heroSpeedUntil <- Time() + c.speedTime
    DungeonCartoon.RefreshBaseSpeed(data)   // (heroes.nut's think puts it back when heroSpeedUntil passes)
    DungeonCartoon.RunOverTime(at, c.time, { o = h, at = at, key = key, gen = gen }, function(v) {
        if (!v.o.IsValid())
        {
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            return false
        }
        local near = DungeonCartoon.EnemiesNear(v.o, v.at + Vector(0, 0, 36), c.touch, 70.0)
        if (Time() - v.started >= c.time - 0.1 || near.len() > 0)
        {
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            if (near.len() > 0)
                DungeonCartoon.SpyDecoyPop(v.o, v.at, c)
            return false
        }
        return true
    })
}

function DungeonCartoon::SpyDecoyPop(h, at, c)
{
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_spy.pop, null, at + Vector(0, 0, 40))
    DungeonCartoon.BossGlow(at + Vector(0, 0, 40), c.color, 1.4, 0.4, 255)
    DungeonCartoon.AoeFlash(h, at, c.radius, c)
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), c.radius, 90.0))
    {
        DungeonCartoon.ApplyKnockback(h, z, c.push, at)
        DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
        DungeonCartoon.CenterMsg(z, "A DECOY!", 1.0)
    }
}

// R: Shaken, Not Stirred - the martini (one reused prop a spy), lobbed; it smashes where it lands
function DungeonCartoon::RAbility_martini(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.martini
    if (!DungeonCartoon.S7Check(data, "r", "Martini"))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    flat.Norm()
    local pos = h.EyePosition() + flat * 24.0 - Vector(0, 0, 12.0)
    local key = "spymartini_" + h.entindex()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = pos, model = c.model, solid = 0, disableshadows = 1, rendercolor = c.tint })
    if (e == null)
        return
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.ReuseMove(e, pos)
    e.AcceptInput("TurnOn", "", null, null)
    DungeonCartoon.ForceAnimation(h, "throw")
    DungeonCartoon.PlayRoleSound(cfg, "toss", h)
    DungeonCartoon.RunOverTime(pos, c.life, { e = e, o = h, pos = pos, vel = flat * c.speed + Vector(0, 0, c.up + fwd.z * c.speed * 0.6),
                                              last = Time(), spin = 0.0, key = key, gen = gen }, function(v) {
        local t = Time()
        local dt = t - v.last
        v.last = t
        if (!v.e.IsValid())
            return false
        v.vel.z -= c.gravity * dt
        local nxt = v.pos + v.vel * dt
        local f = DC_TraceLine(v.pos, nxt, v.e)
        local hitZ = (v.o.IsValid()) ? DungeonCartoon.EnemiesNear(v.o, nxt, 40.0, 50.0).len() > 0 : false
        if (f < 1.0 || hitZ || t - v.started >= c.life - 0.1)
        {
            local at = (f < 1.0) ? v.pos + (nxt - v.pos) * f : nxt
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            if (v.o.IsValid())
                DungeonCartoon.SpyMartiniSmash(v.o, at, c)
            return false
        }
        v.pos = nxt
        v.spin = (v.spin + 600.0 * dt) % 360.0
        v.e.SetAbsOrigin(v.pos)
        v.e.SetLocalAngles(QAngle(v.spin, 0, 0))
        return true
    })
}

function DungeonCartoon::SpyMartiniSmash(h, at, c)
{
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_spy.smash, null, at)
    DungeonCartoon.Fx(at + Vector(0, 0, 10), "dc_dust_burst", 0.8)
    DungeonCartoon.AoeFlash(h, at, c.radius, c)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), c.radius, 90.0))
    {
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.ApplyKnockback(h, z, c.push, at)
        DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
        DungeonCartoon.BossGlow(z.GetCenter() + Vector(0, 0, 30), c.color, 0.3, c.slowTime, 200)
        n++
    }
    DungeonCartoon.ClownHitObjects(h, at + Vector(0, 0, 36), c.radius, 90.0, c.damage)
    DungeonCartoon.CenterMsg(h, (n > 0) ? "SHAKEN, NOT STIRRED - " + n + " stunned" : "Shaken, not stirred", 1.2)
}

// ---- Ultra Turbo Hero Man
// Right click: Turbo Saber - everything in an arc in front of him
function DungeonCartoon::Special_turbo_saber(data, cfg, sp)
{
    local h = data.player
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    flat.Norm()
    local o = h.GetOrigin()
    local cosC = cos(sp.cone * 0.01745329)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    for (local i = -2; i <= 2; i++)
    {
        local a = atan2(flat.y, flat.x) + i * sp.cone * 0.01745329 / 2.5
        DungeonCartoon.BossGlow(o + Vector(cos(a) * sp.radius * 0.7, sin(a) * sp.radius * 0.7, 50.0), sp.color, 0.4, 0.25, 230)
    }
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, o + Vector(0, 0, 36), sp.radius, 80.0))
    {
        local d = z.GetOrigin() - o
        d.z = 0.0
        local l = d.Length()
        if (l > 1.0 && (d.x * flat.x + d.y * flat.y) / l < cosC)
            continue
        DungeonCartoon.NotALeftClick++   // (an ability: not a buster hit - the Energy Tank, the combo)
        local hit = DungeonCartoon.DamageIfEnemy(z, sp.damage, h)
        DungeonCartoon.NotALeftClick--
        if (hit)
        {
            DungeonCartoon.ApplyKnockback(h, z, sp.push, o)
            n++
        }
    }
    DungeonCartoon.ClownHitObjects(h, o + flat * (sp.radius * 0.5) + Vector(0, 0, 36), sp.radius * 0.6, 80.0, sp.damage)
    if (n > 0)
        DungeonCartoon.CenterMsg(h, (("name" in sp) ? sp.name : "TURBO SABER") + " - " + n + " hit", 0.8)   // (b1, later: the Ninja's Katana Slash too)
    return true
}

// Shift + E: Slide
function DungeonCartoon::TurboSlide(data)
{
    local c = data.cfg.slide
    if (!DungeonCartoon.S7Check(data, "e", "Slide"))
        return
    if (!(data.player.GetFlags() & FL_ONGROUND))
        return   // (on the ground only)
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    DungeonCartoon.ForceAnimation(data.player, "dodge_forward", 0.4)
    DungeonCartoon.PlayRoleSound(data.cfg, "slide", data.player)
    DungeonCartoon.GaleDash(data, data.cfg, c.dash)
}

// R: Copy Core - the stage's element (copyCore.byStage; a stage not listed: the Turbo Shot)
function DungeonCartoon::RAbility_copy_core(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.copyCore
    if (!DungeonCartoon.S7Check(data, "r", "Copy Core"))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    local sid = ("StageId" in DungeonCartoon) ? DungeonCartoon.StageId() : ""
    local n = 0
    try { n = sid.tointeger() } catch (e) { n = 0 }
    local kind = c.kinds[(n in c.byStage) ? c.byStage[n] : "turbo"]
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local len = c.range * DC_TraceLine(eye, eye + fwd * c.range, h)
    DungeonCartoon.ForceAnimation(h, "ranged_magic_shoot", 0.6)
    DungeonCartoon.PlayRoleSound(cfg, "beam", h)
    for (local d = 40.0; d < len; d += 70.0)
        DungeonCartoon.BossGlow(eye + fwd * d, kind.color, 0.35, 0.35, 230)
    local dmg = c.damage * (("mult" in kind) ? kind.mult : 1.0)
    local hits = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, eye + fwd * (len * 0.5), len * 0.5 + c.width, len * 0.5 + c.width))
    {
        local p = z.GetCenter() - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        if (t < 0.0 || t > len)
            continue
        local off = p - fwd * t
        if (off.Length() > c.width + 20.0)
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, dmg, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        hits++
        if ("slow" in kind)
            DungeonCartoon.ApplySlow(z, kind.slow, kind.slowTime)
        if ("burn" in kind)
            EntFireByHandle(z, "IgniteLifeTime", kind.burn.tostring(), 0.0, null, null)
        if ("push" in kind)
            DungeonCartoon.ApplyKnockback(h, z, kind.push, eye)
    }
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() > 0.1)
    {
        flat.Norm()
        local seen = {}
        DungeonCartoon.DamageSummonsInBox(h.GetOrigin(), flat, len, c.width, 80.0, dmg, seen, h)
        if (DungeonCartoon.Breakables.len() > 0)
            DungeonCartoon.BreakHitBox(h.GetOrigin(), flat, len, c.width, 80.0, dmg, seen, h)
    }
    DungeonCartoon.CenterMsg(h, kind.name + ((hits > 0) ? " - " + hits + " hit" : ""), 1.2)
}

// ---- Nightshade's riff (b1, later - the user: "make it play music sounds when attacking")
// Her swing's sound (core.nut, for a class with a `riff`): the riff's next note - one guitar note (goth_note) pitched by
// semitones (pitch % = 100 x 2^(n/12)); a pause longer than `gap` starts the riff over.
function DungeonCartoon::GothRiffNote(data)
{
    local r = data.cfg.riff
    local now = Time()
    local mel = r.melodies[DungeonCartoon.GothSongOf(data)]
    local n = (("riffN" in data) && now - data.riffAt <= r.gap) ? (data.riffN + 1) % mel.len() : 0
    data.riffN <- n
    data.riffAt <- now
    data.playingAt <- now   // (she's playing: her song's music goes on - GothAuraTick)
    DungeonCartoon.ClassNote(r.sound, data.player, (100.0 * pow(2.0, mel[n] / 12.0) + 0.5).tointeger())
}

// ---- the Vampire
// Right click: Blood Drain - a tether to the zombie in his sights: `pulses` pulses, `gap` apart, while it stays within `keep`
function DungeonCartoon::Special_blood_drain(data, cfg, sp)
{
    local h = data.player
    local z = DungeonCartoon.FindAimTarget(h, sp.range)
    // (2026-12-10 - the user: "the blood attacks dont work on the training dummies") a summon in his sights counts too - a
    // training dummy, a boss, a skeleton (DamageSummon)
    local isP = z != null && z.IsValid() && z.GetClassname() == "player"
    local isS = z != null && z.IsValid() && !isP && (z.entindex() in DungeonCartoon.Summons)
    if (!isS && (!isP || z.GetTeam() != DC_ZOMBIE_TEAM || !z.IsAlive()))
    {
        DungeonCartoon.CenterMsg(h, "Blood Drain: aim at a zombie", 1.0)
        return false   // (refunded)
    }
    if (!DungeonCartoon.GothPay(data, sp.cost))
        return false
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "BLOOD DRAIN - " + (isP ? DungeonCartoon.PlayerName(z) : "drinking"), 1.2)
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.pulses * sp.gap + 0.5, { o = h, z = z, n = 0, next = Time() }, function(v) {
        if (!v.o.IsValid() || !v.o.IsAlive() || v.o.GetTeam() != DC_HUMAN_TEAM)
            return false
        if (!v.z.IsValid() || (isP && (!v.z.IsAlive() || v.z.GetTeam() != DC_ZOMBIE_TEAM)) || (isS && !(v.z.entindex() in DungeonCartoon.Summons))
            || (v.z.GetCenter() - v.o.GetCenter()).Length() > sp.keep)
            return false
        if (Time() < v.next)
            return true
        v.next = Time() + sp.gap
        v.n++
        local a = v.o.EyePosition(), b = v.z.GetCenter()
        for (local i = 1; i <= 3; i++)
            DungeonCartoon.BossGlow(a + (b - a) * (i / 4.0), sp.color, 0.22, 0.3, 230)
        DungeonCartoon.NotALeftClick++
        local hit = true
        if (isP)
            hit = DungeonCartoon.DamageIfEnemy(v.z, sp.damage, v.o)
        else
            DungeonCartoon.DamageSummon(v.z, sp.damage, v.o)
        DungeonCartoon.NotALeftClick--
        if (hit)
        {
            if (isP)
                DungeonCartoon.ApplySlow(v.z, sp.slow, sp.slowTime)
            DungeonCartoon.HealPlayer(v.o, sp.heal)
        }
        return v.n < sp.pulses
    })
    return true
}

// Shift + E: Bat Form (as the Vampire) / back to himself (as the bat). The bat takes off at once - hold Space to keep
// flying (movement.nut Flight); HeroUpdate turns him back when he lands, or the flight's long over (VampireBatCheck).
function DungeonCartoon::VampireBat(data)
{
    local h = data.player
    if ("formOf" in data.cfg)
    {
        // (2026-12-10 - the user: "When I enter bat form I instantly get out of it") never the same Shift + E press
        if (("batAt" in data) && Time() - data.batAt < 0.5)
            return
        DungeonCartoon.VampireUnbat(data)
        return
    }
    local c = data.cfg.batForm
    if (!DungeonCartoon.S7Check(data, "e", "Bat Form") || !DungeonCartoon.GothPay(data, c.cost))
        return
    local now = Time()
    DungeonCartoon.Fx(h.GetCenter(), "dc_dust_puff", 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "bat", h)
    local held = data.lastButtons
    DungeonCartoon.SetupPlayer(h, data.userid, c.role)
    local d = DungeonCartoon.RecordOf(h)
    if (d == null)
        return
    d.lastButtons = held   // (the new record started at 0: the Shift + E still held read as a fresh press - straight back out)
    local m = d.cfg.movement
    d.batAt <- now
    d.batUntil <- 0.0                  // (2026-12-10: no cap - the marker HeroUpdate looks for: the drain, VampireBatCheck)
    d.batDrainAt <- now + 1.0
    d.flyLeft <- m.time
    d.flying <- false
    d.flySession <- true
    d.flyMsgAt <- 0.0
    d.flyHudAt <- 0.0
    DungeonCartoon.FlightStart(d, m)
    DungeonCartoon.CenterMsg(h, "BAT FORM - hold Space to fly, W A S D where you look - drains your health (Shift + E: back)", 2.0)
}

function DungeonCartoon::VampireUnbat(data)
{
    local h = data.player
    if (h == null || !h.IsValid() || !("formOf" in data.cfg))
        return
    if (("flying" in data) && data.flying)
        DungeonCartoon.FlightEnd(data, false)
    DungeonCartoon.Fx(h.GetCenter(), "dc_dust_puff", 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "bat", h)
    local held = data.lastButtons
    DungeonCartoon.SetupPlayer(h, data.userid, data.cfg.formOf)
    local nd = DungeonCartoon.RecordOf(h)
    if (nd != null)
        nd.lastButtons = held   // (the same: no fresh Shift + E - back into the bat)
    DungeonCartoon.S7Ready(data, "e", data.cfg.batForm.cooldown)   // (2026-12-10: the rest starts now - the bat had no limit)
    DungeonCartoon.CenterMsg(h, "VAMPIRE - your own form again", 1.2)
}

// (heroes.nut HeroUpdate, every think) (2026-12-10 - the user: "you can be inside it forever but it also drains your
// health overtime") the bat drains batForm.drain health a second (GothPay, quiet - never a hit: never infects); when it
// can't - one zombie hit's worth left - he drops back into his own form
function DungeonCartoon::VampireBatCheck(data, now)
{
    if (!("batForm" in data.cfg) || !("formOf" in data.cfg))
        return
    local h = data.player
    if (h == null || !h.IsValid() || !h.IsAlive() || data.dying)
        return
    if (!("batDrainAt" in data))
        data.batDrainAt <- now + 1.0
    if (now < data.batDrainAt)
        return
    data.batDrainAt = now + 1.0
    local c = data.cfg.batForm
    if (!DungeonCartoon.GothPay(data, c.drain, true))
    {
        DungeonCartoon.VampireUnbat(data)
        DungeonCartoon.CenterMsg(h, "OUT OF BLOOD - your own form again", 2.0)
        return
    }
    DungeonCartoon.CenterMsg(h, "BAT FORM - " + h.GetHealth() + " health (-" + c.drain.tointeger() + " a second) - Shift + E: back", 1.2)
}

// R: Blood Moon - a blood moon over him for bloodMoon.time s: the humans near him drink with their hits (BloodMoonHit)
DC_Keep("BloodMoons", {})   // userid -> { o = the Vampire, until, c = his bloodMoon }
DC_EveryRound(function() { DungeonCartoon.BloodMoons <- {} })
function DungeonCartoon::RAbility_blood_moon(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.bloodMoon
    if (!DungeonCartoon.S7Check(data, "r", "Blood Moon") || !DungeonCartoon.GothPay(data, c.cost))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.BloodMoons[data.userid] <- { o = h, until = Time() + c.time, c = c }
    DungeonCartoon.ForceAnimation(h, ("formOf" in cfg) ? "attack" : "ranged_magic_spellcasting", 0.8)
    DungeonCartoon.PlayRoleSound(cfg, "swarm", h)
    DungeonCartoon.GlowOn(h, "sprites/redglow1.vmt", c.color, 0.9, c.time)
    DungeonCartoon.BossGlow(h.GetOrigin() + Vector(0, 0, 140), c.color, 1.4, 0.6, 230)
    local n = 0
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin() + Vector(0, 0, 36), c.radius); )
        if (o != h && o.IsAlive() && o.GetTeam() == DC_HUMAN_TEAM)
        {
            DungeonCartoon.CenterMsg(o, "BLOOD MOON - stay near the Vampire: your hits heal you", 2.0)
            n++
        }
    DungeonCartoon.CenterMsg(h, "BLOOD MOON - " + n + ((n == 1) ? " human" : " humans") + " near you drink with their hits", 2.0)
}

// (heroes.nut - a left-click hit on a zombie or a summon) `attacker` within a Blood Moon (not its Vampire's own - he
// drinks already): + its heal. Over ones are dropped.
function DungeonCartoon::BloodMoonHit(attacker)
{
    if (DungeonCartoon.BloodMoons.len() == 0 || attacker == null || !attacker.IsValid() || attacker.GetTeam() != DC_HUMAN_TEAM)
        return
    local now = Time()
    local at = attacker.GetOrigin()
    local over = []
    foreach (u, m in DungeonCartoon.BloodMoons)
    {
        if (now > m.until || !m.o.IsValid() || !m.o.IsAlive() || m.o.GetTeam() != DC_HUMAN_TEAM)
        {
            over.append(u)
            continue
        }
        if (m.o != attacker && (m.o.GetOrigin() - at).LengthSqr() <= m.c.radius * m.c.radius)
        {
            DungeonCartoon.HealPlayer(attacker, m.c.heal)
            break
        }
    }
    foreach (u in over)
        delete DungeonCartoon.BloodMoons[u]
}

// (2026-12-10: not his R any more - the Blood Moon is; kept: a server's cfg may still name it)
// R: Night Swarm - a swarm of bats down where he looks, through every zombie in the way
function DungeonCartoon::RAbility_night_swarm(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.nightSwarm
    if (!DungeonCartoon.S7Check(data, "r", "Night Swarm") || !DungeonCartoon.GothPay(data, c.cost))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local len = c.range * DC_TraceLine(eye, eye + fwd * c.range, h)
    DungeonCartoon.ForceAnimation(h, ("formOf" in cfg) ? "attack" : "ranged_magic_shoot", 0.6)
    DungeonCartoon.PlayRoleSound(cfg, "swarm", h)
    for (local d = 40.0; d < len; d += 110.0)
        DungeonCartoon.BossGlow(eye + fwd * d, c.color, 0.3, 0.45, 220)
    local hits = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, eye + fwd * (len * 0.5), len * 0.5 + c.width, len * 0.5 + c.width))
    {
        local p = z.GetCenter() - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        if (t < 0.0 || t > len)
            continue
        if ((p - fwd * t).Length() > c.width + 20.0)
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        hits++
        DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
    }
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() > 0.1)
    {
        flat.Norm()
        local seen = {}
        DungeonCartoon.DamageSummonsInBox(h.GetOrigin(), flat, len, c.width, 80.0, c.damage, seen, h)
        if (DungeonCartoon.Breakables.len() > 0)
            DungeonCartoon.BreakHitBox(h.GetOrigin(), flat, len, c.width, 80.0, c.damage, seen, h)
    }
    local back = hits * c.heal
    if (back > c.healMax)
        back = c.healMax
    if (back > 0.0 && DungeonCartoon.HealPlayer(h, back) > 0.0)
        DungeonCartoon.PlayRoleSound(cfg, "drink", h)
    DungeonCartoon.CenterMsg(h, (hits > 0) ? "NIGHT SWARM - " + hits + " hit, +" + back.tointeger() + " health" : "Night Swarm", 1.2)
}

// ---- the Ninja
// The zombie (or summon - a dummy, a boss) in his sights within `range`: [it, is it a player]; null if none.
function DungeonCartoon::NinjaTarget(h, range)
{
    local z = DungeonCartoon.FindAimTarget(h, range)
    if (z == null || !z.IsValid())
        return null
    if (z.GetClassname() == "player")
        return (z.GetTeam() == DC_ZOMBIE_TEAM && z.IsAlive()) ? [z, true] : null
    return (z.entindex() in DungeonCartoon.Summons) ? [z, false] : null
}

// Right click: Shadow Step - to the spot `behind` units past the target from him (behind its back), if a body fits there
// (a hull from it to the spot clear); else as close behind as fits; then the cut
function DungeonCartoon::Special_shadow_step(data, cfg, sp)
{
    local h = data.player
    local t = DungeonCartoon.NinjaTarget(h, sp.range)
    if (t == null)
    {
        DungeonCartoon.CenterMsg(h, "Shadow Step: aim at a zombie", 1.0)
        return false   // (refunded)
    }
    local z = t[0], isP = t[1]
    local zo = z.GetOrigin()
    local dir = zo - h.GetOrigin()
    dir.z = 0.0
    local l = dir.Length()
    if (l < 1.0)
        dir = Vector(1, 0, 0)
    else
        dir = dir * (1.0 / l)
    // a zombie's back: where it looks away from (a player); else straight past it
    local back = dir
    if (isP)
    {
        local f = z.EyeAngles().Forward()
        f.z = 0.0
        if (f.Length() > 0.1)
        {
            f.Norm()
            back = f * -1.0
        }
    }
    local from = zo + Vector(0, 0, 8)
    local tr = DC_TraceRun(from, from + back * sp.behind, 16395, z, Vector(-16, -16, 0), Vector(16, 16, 72))
    local f = ("fraction" in tr) ? tr.fraction : 1.0
    if (("startsolid" in tr) && tr.startsolid)
        f = 0.0
    if (f < 0.6 && back != dir)
    {
        back = dir   // (its back's against a wall: past it from him instead)
        tr = DC_TraceRun(from, from + back * sp.behind, 16395, z, Vector(-16, -16, 0), Vector(16, 16, 72))
        f = (("startsolid" in tr) && tr.startsolid) ? 0.0 : (("fraction" in tr) ? tr.fraction : 1.0)
    }
    if (f < 0.6)
    {
        DungeonCartoon.CenterMsg(h, "Shadow Step: no room behind it", 1.0)
        return false
    }
    local spot = zo + back * (sp.behind * f - 2.0)
    local home = h.GetOrigin(), homeAng = h.EyeAngles()
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), "dc_dust_puff", 0.8)
    DungeonCartoon.BossGlow(h.GetCenter(), sp.color, 0.5, 0.35, 220)
    h.SetAbsOrigin(spot)
    h.SetAbsVelocity(Vector(0, 0, 0))
    local face = back * -1.0
    try { h.SnapEyeAngles(QAngle(0, atan2(face.y, face.x) * 57.29578, 0)) } catch (e) {}
    DungeonCartoon.BossGlow(spot + Vector(0, 0, 40), sp.color, 0.5, 0.35, 220)
    local dmg = sp.damage * sp.mult   // (always its back now)
    DungeonCartoon.NotALeftClick++
    if (isP)
    {
        if (DungeonCartoon.DamageIfEnemy(z, dmg, h))
            DungeonCartoon.ApplySlow(z, sp.slow, sp.slowTime)
    }
    else
        DungeonCartoon.DamageSummon(z, dmg, h)
    DungeonCartoon.NotALeftClick--
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "SHADOW STEP" + (isP ? " - " + DungeonCartoon.PlayerName(z) : ""), 1.0)
    // (2026-12-21) a split second there - then back where he struck from, facing the way he looked. Not if he fell or
    // was turned meanwhile, the round ended, or something solid stands there now (he stays where he is)
    local ser = DungeonCartoon.RoundSerial
    DungeonCartoon.Later(sp.stay, function() {
        if (DungeonCartoon.RoundSerial != ser || !h.IsValid() || !h.IsAlive() || h.GetTeam() != DC_HUMAN_TEAM || data.cfg != cfg)
            return
        local at = home + Vector(0, 0, 8)
        local tr = DC_TraceRun(at, at, 16395, h, Vector(-16, -16, 0), Vector(16, 16, 72))
        if (("startsolid" in tr) && tr.startsolid)
            return
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), "dc_dust_puff", 0.8)
        DungeonCartoon.BossGlow(h.GetCenter(), cfg.special.color, 0.5, 0.35, 220)
        h.SetAbsOrigin(home)
        h.SetAbsVelocity(Vector(0, 0, 0))
        try { h.SnapEyeAngles(homeAng) } catch (e) {}
        DungeonCartoon.BossGlow(home + Vector(0, 0, 40), cfg.special.color, 0.5, 0.35, 220)
    })
    return true
}

// Shift + E: Smoke Bomb - smoke at his feet (zombies in it slowed), and he nearly vanishes (his model see-through - the
// Wraith's WraithFade) and runs faster for `time` s
function DungeonCartoon::NinjaSmoke(data)
{
    local h = data.player
    local c = data.cfg.smoke
    if (!DungeonCartoon.S7Check(data, "e", "Smoke Bomb"))
        return
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    local at = h.GetOrigin()
    DungeonCartoon.Fx(at + Vector(0, 0, 8), "dc_dust_burst", 1.2)
    DungeonCartoon.Fx(at + Vector(0, 0, 40), "dc_dust_puff", 1.2)
    for (local i = 0; i < 5; i++)
    {
        local a = i * 1.2566
        DungeonCartoon.BossGlow(at + Vector(cos(a) * c.radius * 0.5, sin(a) * c.radius * 0.5, 40.0), c.color, 0.7, 0.9, 150)
    }
    DungeonCartoon.PlayRoleSound(data.cfg, "smoke", h)
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), c.radius, 90.0))
        if (z.GetClassname() == "player")
            DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
    DungeonCartoon.ApplySlow(h, c.speed, c.time)   // (x above 1: faster - the Wraith's Phase does the same)
    data.smokeUntil <- Time() + c.time
    DungeonCartoon.WraithFade(data, c.alpha)
    DungeonCartoon.CenterMsg(h, "SMOKE BOMB - nearly invisible, faster", c.time)
    DungeonCartoon.RunOverTime(at, c.time + 0.5, { data = data, h = h }, function(v) {
        if (v.h.IsValid() && v.h.IsAlive() && Time() < v.data.smokeUntil)
            return true
        DungeonCartoon.WraithFade(v.data, 255)
        return false
    })
}

// R: Shuriken Storm - a fan of stars: every zombie in the cone ahead hurt and slowed
// (2026-12-10: not his R any more - the Pinning Kunai is; kept: a server's cfg may still name it)
function DungeonCartoon::RAbility_shuriken_storm(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.storm
    if (!DungeonCartoon.S7Check(data, "r", "Shuriken Storm"))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    flat.Norm()
    local cosC = cos(c.cone * 0.01745329)
    DungeonCartoon.ForceAnimation(h, "throw", 0.5)
    DungeonCartoon.PlayRoleSound(cfg, "storm", h)
    local yaw = atan2(flat.y, flat.x)
    for (local k = -3; k <= 3; k++)   // (seven stars fanning out - two glints down each)
    {
        local a = yaw + k * c.cone * 0.01745329 / 3.0
        local dir = Vector(cos(a), sin(a), 0)
        DungeonCartoon.BossGlow(eye + dir * (c.range * 0.3), c.color, 0.18, 0.3, 230)
        DungeonCartoon.BossGlow(eye + dir * (c.range * 0.65), c.color, 0.18, 0.3, 230)
    }
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, h.GetOrigin() + Vector(0, 0, 36), c.range, 110.0))
    {
        local d = z.GetCenter() - eye
        d.z = 0.0
        local l = d.Length()
        if (l > 1.0 && (d.x * flat.x + d.y * flat.y) / l < cosC)
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        DungeonCartoon.ApplySlow(z, c.slow, c.slowTime)
        n++
    }
    DungeonCartoon.ClownHitObjects(h, h.GetOrigin() + flat * (c.range * 0.4) + Vector(0, 0, 36), c.range * 0.4, 100.0, c.damage)
    DungeonCartoon.CenterMsg(h, (n > 0) ? "SHURIKEN STORM - " + n + " hit" : "Shuriken Storm", 1.2)
}

// R: Pinning Kunai - down his aim to the first wall (`range` at most): the nearest zombie (or summon) within `width` of
// the line is hurt and pinned (a near-total slow, no jumping) for `pin` s
function DungeonCartoon::RAbility_pinning_kunai(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.kunai
    if (!DungeonCartoon.S7Check(data, "r", "Pinning Kunai"))
        return
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local len = c.range * DC_TraceLine(eye, eye + fwd * c.range, h)
    local best = null, bt = len + 1.0, isP = true
    foreach (z in DungeonCartoon.EnemiesNear(h, eye + fwd * (len * 0.5), len * 0.5 + c.width, len * 0.5 + c.width))
    {
        local p = z.GetCenter() - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        if (t < 0.0 || t > len || (p - fwd * t).Length() > c.width + 20.0 || t >= bt)
            continue
        best = z
        bt = t
    }
    foreach (idx, entry in DungeonCartoon.Summons)   // (a dummy, a boss - the first on the line)
    {
        local s = entry.prop
        if (s == null || !s.IsValid())
            continue
        local p = DungeonCartoon.SummonHitCenter(entry) - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        local pad = ("pad" in entry) ? entry.pad : 0.0
        if (t < 0.0 || t > len || (p - fwd * t).Length() > c.width + pad + 20.0 || t >= bt)
            continue
        best = s
        bt = t
        isP = false
    }
    if (best != null && isP && best.GetClassname() != "player")
        isP = false
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.ForceAnimation(h, "throw", 0.5)
    DungeonCartoon.PlayRoleSound(cfg, "storm", h)
    local reach = (best != null) ? bt : len
    for (local d = 60.0; d < reach; d += 140.0)
        DungeonCartoon.BossGlow(eye + fwd * d, c.color, 0.15, 0.25, 230)
    if (best == null)
    {
        DungeonCartoon.CenterMsg(h, "Pinning Kunai - missed", 1.0)
        return
    }
    DungeonCartoon.NotALeftClick++
    if (isP)
    {
        if (DungeonCartoon.DamageIfEnemy(best, c.damage, h))
        {
            DungeonCartoon.ApplySlow(best, c.hold, c.pin)
            DungeonCartoon.NoJump(best, c.pin)
            DungeonCartoon.CenterMsg(best, "PINNED by a kunai!", c.pin)
        }
    }
    else
        DungeonCartoon.DamageSummon(best, c.damage, h)
    DungeonCartoon.NotALeftClick--
    DungeonCartoon.BossGlow(best.GetCenter(), c.color, 0.5, c.pin, 230)
    DungeonCartoon.CenterMsg(h, "PINNED" + (isP ? ": " + DungeonCartoon.PlayerName(best) : ""), 1.2)
}

// =====================================================================================================================
// (2026-12-10 - the user: "Helper A and B (their like christmas elfs should be optained only during christmas / december)"
// and "Magical girl - She has like a wand maybe something like lulu from league of legends / lux") three human classes:
//   * the TOYMAKER (Helper A, Support) - presents: a wind-up present that waddles off and pops, Gift Wrap (a zombie held in
//     a present - the first human hit on it unwraps it for double), Spring Boots;
//   * the COCOA ELF (Helper B, Healer) - a lobbed flask of cocoa (heals, thaws), the Candy Cane Trail (humans on it faster,
//     zombies slowed), Sugar Rush (each heal of hers on someone else: she's faster);
//   * the MAGICAL GIRL (Ranged) - Star Bolts; Prism Bind (a beam - the first two zombies held), Whimsy (Shift + E: the
//     zombie in her sights a harmless rat for a moment), Prismatic Beam (R: everything down her aim), Starlight Mark
//     (her binds and beams mark - her next Star Bolt on a marked zombie x2), Sparkle Step (Space in the air: a blink).
// The elves: the achievement Christmas Spirit - a round played in December (achievements.nut AchRoundOver; 2026-12-11 - the user:
// it stays December, not the Snowbeast's). Kept for good once earned. IsDecember: the server's date.
// =====================================================================================================================

// (2026-12-10) the server's date: VScript's LocalTime (TF2's - CS:S's VScript has it; a server without it: never December).
// XmasForce (admin / the tests): true / false over the date, null = the date.
DungeonCartoon.XmasForce <- null
function DungeonCartoon::IsDecember()
{
    if (DungeonCartoon.XmasForce != null)
        return DungeonCartoon.XmasForce
    if (!("LocalTime" in getroottable()))
        return false
    local t = {}
    try { LocalTime(t) } catch (e) { return false }
    return ("month" in t) && t.month == 12
}
if ("LocalTime" in getroottable())
{
    local t_ = {}
    try { LocalTime(t_); printl("[DC] the server's date: " + (("year" in t_) ? t_.year : "?") + "-" + (("month" in t_) ? t_.month : "?")
        + "-" + (("day" in t_) ? t_.day : "?") + (DungeonCartoon.IsDecember() ? " - December" : "")) } catch (e) {}
}
else
    printl("[DC] no LocalTime on this server - Christmas Spirit (the elves) can't be earned here")

DungeonCartoon.Models.human_elf_a <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_elf_a.mdl"
    unlock         = "xmas"
    s7             = true
    skins          = 1
    jumpVelocity   = 300.0
    speedMultiplier = 1.05
    displayName    = "Toymaker"
    pushBack       = 300.0
    chatColor      = "3FB950"
    attackName     = "Toy Hammer"
    attackDesc     = "a tap of the toy hammer"
    attackType     = "melee"
    attackDamage   = 13.0
    attackCooldown = 0.7
    attackDistance = 240.0
    attackRadius   = 40.0
    attackHeight   = 80.0
    attackDuration = 0.15
    attackAnim     = "melee_1h_attack_chop"
    maxHealth      = 100.0
    maxCount       = 3
    passiveName    = "Stocking Stuffer"
    passiveDesc    = "whoever unwraps a zombie you gift-wrapped heals 15"
    passive        = { type = "stocking", heal = 15.0 }
    movementName   = "Spring Boots"
    movementDesc   = "jump while crouching to bounce up high"
    movement       = { type = "pole_vault", cooldown = 6.0, forward = 180.0, up = 560.0, particle = "dc_dust_puff" }

    // Right click: Wind-up Present - a present waddles off where she aims (along the ground) and pops at the first zombie
    // (or a wall, or after `life` s): zombies round it stunned (Special_windup_toy)
    secondaryType     = "windup_toy"
    secondaryName     = "Wind-up Present"
    secondaryDesc     = "a present waddles off where you aim and pops at the first zombie - zombies round it stunned 1.2s"
    secondaryCooldown = 14.0
    secondaryAnim     = "throw"
    special = { model = "models/dungeon_cartoon_models/fx/present_mimic_a.mdl", scale = 0.9, speed = 300.0, life = 3.5, reach = 60.0,
                radius = 170.0, damage = 10.0, stun = 1.2, color = "90 220 120" }

    // R: Gift Wrap - the first zombie down her aim wrapped in a present for `time` s: it can't move, jump, bite or use its
    // powers; the first human hit on it unwraps it for x`unwrap` (RAbility_gift_wrap - HeroTargetMult)
    rAbility  = "gift_wrap"
    rName     = "Gift Wrap"
    rDesc     = "the first zombie where you aim is wrapped in a present for 2.5s - the first hit on it unwraps it for double damage"
    rCooldown = 22.0
    wrap      = { range = 900.0, width = 40.0, damage = 5.0, time = 2.5, unwrap = 2.0, scale = 2.1,
                  model = "models/dungeon_cartoon_models/fx/present_mimic_b.mdl", color = "230 60 60" }
})

DungeonCartoon.Models.human_elf_b <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_elf_b.mdl"
    unlock         = "xmas"
    s7             = true
    skins          = 1
    jumpVelocity   = 300.0
    speedMultiplier = 1.08
    displayName    = "Cocoa Elf"
    pushBack       = 260.0
    chatColor      = "C0392B"
    attackName     = "Candy Cane"
    attackDesc     = "a swing of the candy cane"
    attackType     = "melee"
    attackDamage   = 11.0
    attackCooldown = 0.7
    attackDistance = 230.0
    attackRadius   = 40.0
    attackHeight   = 80.0
    attackDuration = 0.15
    attackAnim     = "melee_1h_attack_slice_diagonal"
    maxHealth      = 100.0
    maxCount       = 2
    passiveName    = "Sugar Rush"
    passiveDesc    = "each time you heal someone else you're 20% faster for 3s"
    passive        = { type = "sugar_rush", speed = 1.2, time = 3.0 }

    // Right click: Cocoa Toss - a flask of hot cocoa, lobbed: where it lands humans heal and thaw - slows and frostbite gone
    // (Special_cocoa_toss)
    secondaryType     = "cocoa_toss"
    secondaryName     = "Cocoa Toss"
    secondaryDesc     = "a flask of hot cocoa, lobbed - humans where it lands heal 25, slows and frostbite gone"
    secondaryCooldown = 9.0
    secondaryAnim     = "throw"
    special = { model = "models/dungeon_cartoon_models/dungeon/bottle_a_brown.mdl", tint = "255 230 200", speed = 650.0, up = 240.0,
                gravity = 800.0, life = 2.5, radius = 150.0, heal = 25.0, color = "200 120 60" }

    // R: Candy Cane Trail - for `time` s she leaves a red and white trail; for `life` s humans on it are faster, zombies on
    // it slowed (RAbility_candy_trail)
    rAbility  = "candy_trail"
    rName     = "Candy Cane Trail"
    rDesc     = "6s of red and white trail behind you - humans on it 25% faster, zombies on it slowed"
    rCooldown = 24.0
    trail     = { time = 6.0, gap = 0.35, life = 6.0, radius = 70.0, speed = 1.25, slow = 0.75, tick = 0.25,
                  colors = ["255 70 70", "255 255 255"] }
})

DungeonCartoon.Models.human_magical <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_magical.mdl"
    unlock         = "starstruck"
    s7             = true
    skins          = 4
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Magical Girl"
    pushBack       = 260.0
    chatColor      = "FF8FD8"
    attackName     = "Star Bolt"
    attackDesc     = "a little star from her wand where you aim"
    attackAnim     = "ranged_magic_shoot"
    attackType     = "projectile"
    attackDamage   = 11.0
    attackCooldown = 0.6
    attackRadius   = 26.0
    attackRange    = 1400.0
    projectileSpeed       = 1900.0
    projectileLifetime    = 1.0
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.2
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "255 150 230"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxHealth      = 90.0
    maxCount       = 3
    passiveName    = "Starlight Mark"
    passiveDesc    = "zombies caught by your Prism Bind or Prismatic Beam are marked: your next Star Bolt on one x2"
    passive        = { type = "starlight_mark" }
    starMark       = { time = 4.0, mult = 2.0, color = "255 200 245" }
    movementName   = "Sparkle Step"
    movementDesc   = "Space in the air: blink a short way forward (5s)"
    movement       = { type = "sparkle_step", cooldown = 5.0, dist = 230.0, color = "255 170 235" }

    // Right click: Prism Bind - a beam of light down her aim: the first zombie on it held `root` s, the second `root2` s
    // (Special_prism_bind)
    secondaryType     = "prism_bind"
    secondaryName     = "Prism Bind"
    secondaryDesc     = "a beam of light where you aim - the first zombie it meets is held 1.5s, the one behind it 0.75s"
    secondaryCooldown = 12.0
    secondaryAnim     = "ranged_magic_shoot"
    special = { range = 1100.0, width = 40.0, damage = 12.0, root = 1.5, root2 = 0.75, color = "255 150 230" }

    // Shift + E: Whimsy - the zombie in her sights turned into a rat for `time` s: slower, no bite, no powers (MagicalWhimsy)
    commandKey     = "MagicalWhimsy"
    modeHint       = "Shift + E: Whimsy - the zombie in your sights becomes a harmless rat for 2.5s (22s)"
    whimsy         = { cooldown = 22.0, time = 2.5, range = 900.0, width = 40.0, slow = 0.7,
                       model = "models/dungeon_cartoon_models/npcs/npc_rat.mdl", scale = 1.6, color = "255 180 240" }

    // R: Prismatic Beam - a moment's charge, then a beam straight down her aim: every zombie on it hurt and thrown back
    // (RAbility_prismatic_beam)
    rAbility  = "prismatic_beam"
    rName     = "Prismatic Beam"
    rDesc     = "a moment's charge, then a beam straight where you aim - every zombie on it hurt and thrown back"
    rCooldown = 28.0
    beam      = { windup = 0.6, range = 1500.0, width = 60.0, damage = 40.0, push = 520.0, color = "255 230 255" }
})

DungeonCartoon.RoleSounds.human_elf_a <- { attack = DC_Sfx("hit_punch", 3), hit = DC_Sfx("hit_punch", 3), secondary = DC_Sfx("glass_toss"),
                                           pop = DC_Sfx("pop", 2), wrap = DC_Sfx("chime") }
DungeonCartoon.RoleSounds.human_elf_b <- { attack = DC_Sfx("swing_light", 3), hit = DC_Sfx("hit_slice", 2), secondary = DC_Sfx("glass_toss"),
                                           smash = DC_Sfx("glass_break", 2), heal = DC_Sfx("heal_chime"), trail = DC_Sfx("whoosh_long") }
DungeonCartoon.RoleSounds.human_magical <- { attack = DC_Sfx("cast_holy"), hit = DC_Sfx("magic_hit", 2), secondary = DC_Sfx("laser_fire"),
                                             whimsy = DC_Sfx("pop", 2), step = DC_Sfx("teleport_portal"), charge = DC_Sfx("chime"),
                                             beam = DC_Sfx("charge_release") }
foreach (r in ["human_elf_a", "human_elf_b", "human_magical"])
{
    if (DungeonCartoon.HumanRoles.find(r) == null)
        DungeonCartoon.HumanRoles.append(r)   // (last: every other class keeps its place - the menu's class_h<n>)
    PrecacheModel(DungeonCartoon.Models[r].model)
    DungeonCartoon.Models[r].sounds <- DungeonCartoon.RoleSounds[r]
    foreach (k, v in DungeonCartoon.RoleSounds[r])
        DungeonCartoon.PrecacheSoundEntry(v, true)
}
foreach (m in [DungeonCartoon.Models.human_elf_a.special.model, DungeonCartoon.Models.human_elf_a.wrap.model,
               DungeonCartoon.Models.human_elf_b.special.model, DungeonCartoon.Models.human_magical.whimsy.model])
    PrecacheModel(m)
DungeonCartoon.ClassRoleTags.human_elf_a <- "Support"
DungeonCartoon.ClassRoleTags.human_elf_b <- "Healer"
DungeonCartoon.ClassRoleTags.human_magical <- "Ranged"
foreach (k in ["toymaker", "elf", "elfa", "helper", "helpera"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_elf_a"
foreach (k in ["cocoa", "cocoaelf", "elfb", "helperb"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_elf_b"
foreach (k in ["magical", "magicalgirl", "magic", "star"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_magical"

// ---- shared: held, gift-wrapped or a rat (2026-12-10). `Hexed`: no bite (its knife held off), no class powers (core.nut's
// `powers`), `slow` (0.1: can't move - and no jumping) for `time` s.
function DungeonCartoon::Hex(z, time, slow, msg)
{
    if (!z.IsValid() || !z.IsAlive())
        return
    local zd = DungeonCartoon.RecordOf(z)
    local until = Time() + time
    if (zd != null)
        zd.hexedUntil <- (("hexedUntil" in zd) && zd.hexedUntil > until) ? zd.hexedUntil : until
    DungeonCartoon.SetWeaponsNextAttack(z, until)
    DungeonCartoon.ApplySlow(z, slow, time)
    if (slow <= 0.15)
        DungeonCartoon.NoJump(z, time)
    DungeonCartoon.CenterMsg(z, msg, time)
}
function DungeonCartoon::Unhex(z)
{
    local zd = DungeonCartoon.RecordOf(z)
    if (zd != null && ("hexedUntil" in zd))
        zd.hexedUntil = 0.0
    DungeonCartoon.SetWeaponsNextAttack(z, Time())
    DungeonCartoon.Cleanse(z)
}

// The first zombie (or a dummy / a boss) down her aim within `width` of the line, out to `range` (a wall stops it):
// { e, isP, t (how far), len (the line), eye, fwd }; e null: nobody. `skip`: a list of ones to pass by.
function DungeonCartoon::LineFirst(h, range, width, skip = null)
{
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local len = range * DC_TraceLine(eye, eye + fwd * range, h)
    local out = { e = null, isP = true, t = len + 1.0, len = len, eye = eye, fwd = fwd }
    foreach (z in DungeonCartoon.EnemiesNear(h, eye + fwd * (len * 0.5), len * 0.5 + width, len * 0.5 + width))
    {
        if (skip != null && skip.find(z) != null)
            continue
        local p = z.GetCenter() - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        if (t < 0.0 || t > len || (p - fwd * t).Length() > width + 20.0 || t >= out.t)
            continue
        out.e = z
        out.t = t
        out.isP = z.GetClassname() == "player"
    }
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local s = entry.prop
        if (s == null || !s.IsValid() || (skip != null && skip.find(s) != null))
            continue
        local p = DungeonCartoon.SummonHitCenter(entry) - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        local pad = ("pad" in entry) ? entry.pad : 0.0
        if (t < 0.0 || t > len || (p - fwd * t).Length() > width + pad + 20.0 || t >= out.t)
            continue
        out.e = s
        out.t = t
        out.isP = false
    }
    return out
}

// A beam's look: glows down the line
function DungeonCartoon::LineGlow(eye, fwd, reach, color, scale, life)
{
    for (local d = 60.0; d < reach; d += 120.0)
        DungeonCartoon.BossGlow(eye + fwd * d, color, scale, life, 230)
}

// A speed buff - the stronger one stays (a Haste, a song) - as the songs' (2026-12-10)
function DungeonCartoon::ElfHaste(d, mult, time)
{
    local now = Time()
    DungeonCartoon.HeroBuffInit(d)
    if (!(now < d.heroSpeedUntil && d.heroSpeedMult > mult))
        d.heroSpeedMult = mult
    if (d.heroSpeedUntil < now + time)
        d.heroSpeedUntil = now + time
    DungeonCartoon.RefreshBaseSpeed(d)
}

// ---- the Toymaker
DungeonCartoon.ElfWrapped <- {}   // zombie -> { by, until }

// Right click: Wind-up Present - it waddles off along the ground where she aims; pops at a zombie, a wall, or its time
function DungeonCartoon::Special_windup_toy(data, cfg, sp)
{
    local h = data.player
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() < 0.1)
        flat = Vector(1, 0, 0)
    flat.Norm()
    local pos = h.GetOrigin() + flat * 30.0 + Vector(0, 0, 4)
    local key = "elftoy_" + h.entindex()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = pos, model = sp.model, solid = 0, disableshadows = 1 })
    if (e == null)
        return false
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.ReuseMove(e, pos)
    try { e.SetModelScale(sp.scale, 0.0) } catch (x) {}
    e.AcceptInput("TurnOn", "", null, null)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    local yaw = atan2(flat.y, flat.x) * 57.29578
    DungeonCartoon.RunOverTime(pos, sp.life + 0.2, { e = e, o = h, pos = pos, dir = flat, yaw = yaw, last = Time(), key = key, gen = gen }, function(v) {
        local t = Time()
        local dt = t - v.last
        v.last = t
        if (!v.e.IsValid() || !v.o.IsValid())
            return false
        local nxt = v.pos + v.dir * (sp.speed * dt)
        local wall = DC_TraceLine(v.pos + Vector(0, 0, 20), nxt + Vector(0, 0, 20), v.e) < 1.0
        // (along the ground: down onto it, up a step)
        local down = DC_TraceLine(nxt + Vector(0, 0, 24), nxt - Vector(0, 0, 200), v.e)
        nxt = nxt + Vector(0, 0, 24) - Vector(0, 0, 224) * down + Vector(0, 0, 2)
        local near = DungeonCartoon.EnemiesNear(v.o, nxt + Vector(0, 0, 30), sp.reach, 60.0).len() > 0
        if (wall || near || t - v.started >= sp.life)
        {
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            DungeonCartoon.ElfToyPop(v.o, v.pos, sp)
            return false
        }
        v.pos = nxt
        v.e.SetAbsOrigin(v.pos)
        v.e.SetLocalAngles(QAngle(0, v.yaw, sin(t * 14.0) * 12.0))   // (a waddle - the Snowbeast's presents' MobFace)
        return true
    })
    DungeonCartoon.CenterMsg(h, "Wind-up Present - off it goes", 1.0)
    return true
}

function DungeonCartoon::ElfToyPop(h, at, sp)
{
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_elf_a.pop, null, at)
    DungeonCartoon.Fx(at + Vector(0, 0, 10), "dc_dust_burst", 0.8)
    DungeonCartoon.AoeFlash(h, at, sp.radius, sp)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, at + Vector(0, 0, 36), sp.radius, 90.0))
    {
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, sp.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        DungeonCartoon.Stun(z, sp.stun, "STUNNED by a present!")
        n++
    }
    n += DungeonCartoon.ClownHitObjects(h, at + Vector(0, 0, 36), sp.radius, 90.0, sp.damage)
    DungeonCartoon.CenterMsg(h, (n > 0) ? "POP! " + n + " stunned" : "Pop!", 1.2)
}

// R: Gift Wrap
function DungeonCartoon::RAbility_gift_wrap(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.wrap
    if (!DungeonCartoon.S7Check(data, "r", cfg.rName))
        return
    local L = DungeonCartoon.LineFirst(h, c.range, c.width)
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.ForceAnimation(h, "throw", 0.5)
    DungeonCartoon.PlayRoleSound(cfg, "wrap", h)
    DungeonCartoon.LineGlow(L.eye, L.fwd, (L.e != null) ? L.t : L.len, c.color, 0.15, 0.25)
    if (L.e == null)
    {
        DungeonCartoon.CenterMsg(h, "Gift Wrap - missed", 1.0)
        return
    }
    DungeonCartoon.NotALeftClick++
    if (!L.isP)
    {
        DungeonCartoon.DamageSummon(L.e, c.damage, h)   // (a dummy, a boss: no wrapping those)
        DungeonCartoon.NotALeftClick--
        return
    }
    local z = L.e
    local ok = DungeonCartoon.DamageIfEnemy(z, c.damage, h)
    DungeonCartoon.NotALeftClick--
    if (!ok || !z.IsAlive())
        return
    DungeonCartoon.Hex(z, c.time, 0.1, "GIFT WRAPPED!")
    DungeonCartoon.ElfWrapped[z] <- { by = h, until = Time() + c.time }
    DungeonCartoon.CenterMsg(h, "WRAPPED: " + DungeonCartoon.PlayerName(z) + " - hit it to unwrap it (x" + c.unwrap + ")", 1.5)
    local key = "elfwrap_" + z.entindex()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = z.GetOrigin(), model = c.model, solid = 0, disableshadows = 1 })
    if (e == null)
        return
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.ReuseMove(e, z.GetOrigin())
    try { e.SetModelScale(c.scale, 0.0) } catch (x) {}
    e.AcceptInput("TurnOn", "", null, null)
    DungeonCartoon.RunOverTime(z.GetOrigin(), c.time + 0.3, { e = e, z = z, key = key, gen = gen }, function(v) {
        local w = (v.z.IsValid() && (v.z in DungeonCartoon.ElfWrapped)) ? DungeonCartoon.ElfWrapped[v.z] : null
        if (w == null || !v.z.IsAlive() || Time() >= w.until || !v.e.IsValid())
        {
            if (v.z.IsValid() && (v.z in DungeonCartoon.ElfWrapped) && Time() >= DungeonCartoon.ElfWrapped[v.z].until)
                delete DungeonCartoon.ElfWrapped[v.z]
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            return false
        }
        v.e.SetAbsOrigin(v.z.GetOrigin())
        return true
    })
}

// (HeroTargetMult) a hit on a wrapped zombie: unwrapped - x`unwrap` this once, freed, and Stocking Stuffer heals the one who
// did it. 1.0: not wrapped.
function DungeonCartoon::ElfUnwrap(attacker, target)
{
    if (!(target in DungeonCartoon.ElfWrapped))
        return 1.0
    local w = DungeonCartoon.ElfWrapped[target]
    delete DungeonCartoon.ElfWrapped[target]
    if (Time() >= w.until)
        return 1.0
    DungeonCartoon.Unhex(target)
    DungeonCartoon.Fx(target.GetCenter() + Vector(0, 0, 20), "dc_dust_burst", 0.6)
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_elf_a.pop, null, target.GetCenter())
    local c = DungeonCartoon.Models.human_elf_a
    if (w.by != null && w.by.IsValid() && attacker != null && attacker.IsValid() && attacker.GetClassname() == "player"
        && attacker.GetTeam() == DC_HUMAN_TEAM)
    {
        local amt = DungeonCartoon.HealPlayer(attacker, c.passive.heal)
        if (amt > 0 && attacker != w.by)
            DungeonCartoon.StatHealBy(w.by, amt, attacker)
        DungeonCartoon.CenterMsg(attacker, "UNWRAPPED! x" + c.wrap.unwrap + ((amt > 0) ? "  +" + amt + " health" : ""), 1.2)
    }
    return c.wrap.unwrap
}

// ---- the Cocoa Elf
// Right click: Cocoa Toss - lobbed (the Spy's martini's way)
function DungeonCartoon::Special_cocoa_toss(data, cfg, sp)
{
    local h = data.player
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() < 0.1)
        flat = Vector(1, 0, 0)
    flat.Norm()
    local pos = h.EyePosition() + flat * 24.0 - Vector(0, 0, 12.0)
    local key = "elfcocoa_" + h.entindex()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = pos, model = sp.model, solid = 0, disableshadows = 1, rendercolor = sp.tint })
    if (e == null)
        return false
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.ReuseMove(e, pos)
    e.AcceptInput("TurnOn", "", null, null)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.RunOverTime(pos, sp.life, { e = e, o = h, pos = pos, vel = flat * sp.speed + Vector(0, 0, sp.up + fwd.z * sp.speed * 0.6),
                                              last = Time(), spin = 0.0, key = key, gen = gen }, function(v) {
        local t = Time()
        local dt = t - v.last
        v.last = t
        if (!v.e.IsValid())
            return false
        v.vel.z -= sp.gravity * dt
        local nxt = v.pos + v.vel * dt
        local f = DC_TraceLine(v.pos, nxt, v.e)
        if (f < 1.0 || t - v.started >= sp.life - 0.1)
        {
            local at = (f < 1.0) ? v.pos + (nxt - v.pos) * f : nxt
            DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            if (v.o.IsValid())
                DungeonCartoon.ElfCocoaSplash(v.o, at, sp)
            return false
        }
        v.pos = nxt
        v.spin = (v.spin + 540.0 * dt) % 360.0
        v.e.SetAbsOrigin(v.pos)
        v.e.SetLocalAngles(QAngle(v.spin, 0, 0))
        return true
    })
    return true
}

function DungeonCartoon::ElfCocoaSplash(h, at, sp)
{
    DungeonCartoon.ClassSound(DungeonCartoon.RoleSounds.human_elf_b.smash, null, at)
    DungeonCartoon.AoeFlash(h, at, sp.radius, sp)
    local n = 0, others = 0
    for (local o = null; o = Entities.FindByClassnameWithin(o, "player", at, DungeonCartoon.ZoneSearch(sp.radius)); )
    {
        if (!o.IsAlive() || o.GetTeam() != DC_HUMAN_TEAM || !DungeonCartoon.ZoneHas(o.GetOrigin(), at, sp.radius))
            continue
        local od = DungeonCartoon.RecordOf(o)
        if (od != null && od.dying)
            continue
        DungeonCartoon.Cleanse(o)
        local amt = DungeonCartoon.HealPlayer(o, sp.heal)
        if (amt > 0 && o != h)
        {
            DungeonCartoon.StatHealBy(h, amt, o)
            others++
        }
        if (n < 6)
            DungeonCartoon.Fx(o.GetCenter() + Vector(0, 0, 30), "tsunade_heal_icon", 0.6)
        n++
    }
    foreach (d in (("DummiesNear" in DungeonCartoon) ? DungeonCartoon.DummiesNear(at, sp.radius) : []))
        if ("DummyHealed" in DungeonCartoon)
            DungeonCartoon.DummyHealed(d, sp.heal, h)
    if (others > 0)
        DungeonCartoon.ElfSugarRush(h)
    DungeonCartoon.CenterMsg(h, (n > 0) ? "COCOA! " + n + " warmed up" : "Cocoa - nobody there", 1.2)
}

// Sugar Rush (her passive): a heal of hers on someone else - she's faster a moment
function DungeonCartoon::ElfSugarRush(h)
{
    local d = DungeonCartoon.RecordOf(h)
    if (d == null || !("passive" in d.cfg) || d.cfg.passive.type != "sugar_rush")
        return
    DungeonCartoon.ElfHaste(d, d.cfg.passive.speed, d.cfg.passive.time)
}

// R: Candy Cane Trail - points dropped at her feet every `gap` s for `time` s, each lasting `life` s; every `tick` s the
// humans on one (within `radius`) are faster, the zombies on one slowed
function DungeonCartoon::RAbility_candy_trail(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.trail
    if (!DungeonCartoon.S7Check(data, "r", cfg.rName))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.PlayRoleSound(cfg, "trail", h)
    DungeonCartoon.CenterMsg(h, "CANDY CANE TRAIL - lead the way!", 1.5)
    DungeonCartoon.RunOverTime(h.GetOrigin(), c.time + c.life + 0.2, { o = h, pts = [], dropAt = 0.0, tickAt = 0.0, k = 0 }, function(v) {
        local t = Time()
        local age = t - v.started
        if (!v.o.IsValid())
            return false
        if (age < c.time && t >= v.dropAt && v.o.IsAlive() && v.o.GetTeam() == DC_HUMAN_TEAM)
        {
            v.dropAt = t + c.gap
            local p = v.o.GetOrigin() + Vector(0, 0, 6)
            v.pts.append([p, t + c.life])
            DungeonCartoon.BossGlow(p, c.colors[v.k % c.colors.len()], 0.35, c.life, 220)
            v.k++
        }
        while (v.pts.len() > 0 && v.pts[0][1] <= t)
            v.pts.remove(0)
        if (t >= v.tickAt && v.pts.len() > 0)
        {
            v.tickAt = t + c.tick
            local seen = {}
            foreach (pt in v.pts)
            {
                for (local o = null; o = Entities.FindByClassnameWithin(o, "player", pt[0], c.radius); )
                {
                    if (o in seen || !o.IsAlive())
                        continue
                    seen[o] <- true
                    if (o.GetTeam() == DC_HUMAN_TEAM)
                    {
                        local od = DungeonCartoon.RecordOf(o)
                        if (od != null && !od.dying)
                            DungeonCartoon.ElfHaste(od, c.speed, c.tick + 0.3)
                    }
                    else if (o.GetTeam() == DC_ZOMBIE_TEAM)
                        DungeonCartoon.ApplySlow(o, c.slow, c.tick + 0.3)
                }
            }
        }
        return age < c.time || v.pts.len() > 0
    })
}

// ---- the Magical Girl
DungeonCartoon.MagicalMarks <- {}   // zombie -> { by, until }

function DungeonCartoon::MagicalMark(h, z)
{
    local d = DungeonCartoon.RecordOf(h)
    if (d == null || !("starMark" in d.cfg) || z == null || !z.IsValid() || z.GetClassname() != "player")
        return
    DungeonCartoon.MagicalMarks[z] <- { by = h, until = Time() + d.cfg.starMark.time }
    DungeonCartoon.BossGlow(z.GetCenter() + Vector(0, 0, 40), d.cfg.starMark.color, 0.3, d.cfg.starMark.time, 200)
}

// (HeroTargetMult) her own Star Bolt (a left click) on a zombie she marked: x`mult`, the mark used up. 1.0: not.
function DungeonCartoon::MagicalMarkMult(attacker, target)
{
    if (!(target in DungeonCartoon.MagicalMarks) || DungeonCartoon.NotALeftClick != 0)
        return 1.0
    local mk = DungeonCartoon.MagicalMarks[target]
    if (mk.by != attacker)
        return 1.0
    delete DungeonCartoon.MagicalMarks[target]
    if (Time() >= mk.until)
        return 1.0
    local d = DungeonCartoon.RecordOf(attacker)
    if (d == null || !("starMark" in d.cfg))
        return 1.0
    DungeonCartoon.CenterMsg(attacker, "STARLIGHT! x" + d.cfg.starMark.mult, 0.8)
    return d.cfg.starMark.mult
}

// Right click: Prism Bind - the first two down the beam
function DungeonCartoon::Special_prism_bind(data, cfg, sp)
{
    local h = data.player
    local a = DungeonCartoon.LineFirst(h, sp.range, sp.width)
    local b = (a.e != null) ? DungeonCartoon.LineFirst(h, sp.range, sp.width, [a.e]) : null
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    local reach = (b != null && b.e != null) ? b.t : ((a.e != null) ? a.t : a.len)
    DungeonCartoon.LineGlow(a.eye, a.fwd, reach, sp.color, 0.2, 0.35)
    if (a.e == null)
    {
        DungeonCartoon.CenterMsg(h, "Prism Bind - missed", 1.0)
        return true
    }
    local n = 0
    foreach (i, L in [a, b])
    {
        if (L == null || L.e == null)
            continue
        local hold = (i == 0) ? sp.root : sp.root2
        DungeonCartoon.NotALeftClick++
        if (L.isP)
        {
            if (DungeonCartoon.DamageIfEnemy(L.e, sp.damage, h) && L.e.IsAlive())
            {
                DungeonCartoon.ApplySlow(L.e, 0.05, hold)
                DungeonCartoon.NoJump(L.e, hold)
                DungeonCartoon.CenterMsg(L.e, "BOUND by light!", hold)
                DungeonCartoon.MagicalMark(h, L.e)
                n++
            }
        }
        else
        {
            DungeonCartoon.DamageSummon(L.e, sp.damage, h)
            n++
        }
        DungeonCartoon.NotALeftClick--
        DungeonCartoon.BossGlow(L.e.GetCenter(), sp.color, 0.5, hold, 230)
    }
    DungeonCartoon.CenterMsg(h, "PRISM BIND - " + n + " held", 1.2)
    return true
}

// Shift + E: Whimsy - a rat for a moment: her own prop hidden, a rat in its place; no bite, no powers, slower
function DungeonCartoon::MagicalWhimsy(data)
{
    local h = data.player
    local c = data.cfg.whimsy
    local now = Time()
    if (("whimsyAt" in data) && now < data.whimsyAt)
    {
        DungeonCartoon.CenterMsg(h, format("Whimsy: %ds", (data.whimsyAt - now + 0.99).tointeger()), 1.0)
        return
    }
    local L = DungeonCartoon.LineFirst(h, c.range, c.width)
    if (L.e == null || !L.isP)
    {
        DungeonCartoon.CenterMsg(h, (L.e == null) ? "Whimsy - no zombie in your sights" : "Whimsy - that one's too big to turn", 1.0)
        return   // (no cooldown for a miss - nothing happened)
    }
    local z = L.e
    data.whimsyAt <- now + c.cooldown
    DungeonCartoon.ForceAnimation(h, "ranged_magic_shoot", 0.6)
    DungeonCartoon.PlayRoleSound(data.cfg, "whimsy", h)
    DungeonCartoon.LineGlow(L.eye, L.fwd, L.t, c.color, 0.15, 0.25)
    DungeonCartoon.Fx(z.GetCenter(), "dc_dust_burst", 0.6)
    DungeonCartoon.Hex(z, c.time, c.slow, "WHIMSY! You're a rat!")
    DungeonCartoon.CenterMsg(h, "WHIMSY: " + DungeonCartoon.PlayerName(z) + " is a rat", 1.5)
    local zd = DungeonCartoon.RecordOf(z)
    if (zd != null && ("prop" in zd) && zd.prop != null && zd.prop.IsValid())
        zd.prop.AcceptInput("TurnOff", "", null, null)
    local key = "whimsy_" + z.entindex()
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = z.GetOrigin(), model = c.model, solid = 0, disableshadows = 1 })
    local gen = (e != null) ? DungeonCartoon.ReuseStamp(key) : 0
    if (e != null)
    {
        DungeonCartoon.ReuseMove(e, z.GetOrigin())
        try { e.SetModelScale(c.scale, 0.0) } catch (x) {}
        e.AcceptInput("TurnOn", "", null, null)
        e.AcceptInput("SetAnimation", "walk", null, null)
    }
    DungeonCartoon.RunOverTime(z.GetOrigin(), c.time + 0.2, { e = e, z = z, zd = zd, key = key, gen = gen }, function(v) {
        local done = !v.z.IsValid() || !v.z.IsAlive() || v.z.GetTeam() != DC_ZOMBIE_TEAM || Time() - v.started >= c.time
        if (done)
        {
            if (v.e != null)
                DungeonCartoon.ReuseHide(v.key, v.gen, "TurnOff")
            if (v.zd != null && ("prop" in v.zd) && v.zd.prop != null && v.zd.prop.IsValid())
                v.zd.prop.AcceptInput("TurnOn", "", null, null)
            return false
        }
        if (v.e != null && v.e.IsValid())
        {
            v.e.SetAbsOrigin(v.z.GetOrigin())
            v.e.SetLocalAngles(QAngle(0, v.z.EyeAngles().y, 0))
        }
        return true
    })
}

// R: Prismatic Beam - a charge (`windup` s), then everything down her aim (as it is then)
function DungeonCartoon::RAbility_prismatic_beam(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.beam
    if (!DungeonCartoon.S7Check(data, "r", cfg.rName))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.ForceAnimation(h, "ranged_magic_spellcasting", c.windup + 0.3)
    DungeonCartoon.PlayRoleSound(cfg, "charge", h)
    DungeonCartoon.BossGlow(h.GetCenter() + h.EyeAngles().Forward() * 30.0, c.color, 0.6, c.windup, 240)
    DungeonCartoon.RunOverTime(h.GetOrigin(), c.windup + 0.3, { o = h, d = data }, function(v) {
        if (Time() - v.started < c.windup)
            return true
        if (v.o.IsValid() && v.o.IsAlive() && v.o.GetTeam() == DC_HUMAN_TEAM)
            DungeonCartoon.MagicalBeamFire(v.d, c)
        return false
    })
}

function DungeonCartoon::MagicalBeamFire(data, c)
{
    local h = data.player
    local eye = h.EyePosition()
    local fwd = h.EyeAngles().Forward()
    local len = c.range * DC_TraceLine(eye, eye + fwd * c.range, h)
    DungeonCartoon.PlayRoleSound(data.cfg, "beam", h)
    DungeonCartoon.LineGlow(eye, fwd, len, c.color, 0.45, 0.5)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, eye + fwd * (len * 0.5), len * 0.5 + c.width, len * 0.5 + c.width))
    {
        local p = z.GetCenter() - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        if (t < 0.0 || t > len || (p - fwd * t).Length() > c.width + 20.0)
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        DungeonCartoon.ApplyKnockback(h, z, c.push, eye)
        DungeonCartoon.MagicalMark(h, z)
        n++
    }
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local s = entry.prop
        if (s == null || !s.IsValid())
            continue
        local p = DungeonCartoon.SummonHitCenter(entry) - eye
        local t = p.x * fwd.x + p.y * fwd.y + p.z * fwd.z
        local pad = ("pad" in entry) ? entry.pad : 0.0
        if (t < 0.0 || t > len || (p - fwd * t).Length() > c.width + pad + 20.0)
            continue
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageSummon(s, c.damage, h)
        DungeonCartoon.NotALeftClick--
        n++
    }
    DungeonCartoon.CenterMsg(h, "PRISMATIC BEAM - " + n + " hit", 1.2)
}

// (movement.nut "sparkle_step") Space in the air: a blink forward - as far as there's room for her (a hull trace)
function DungeonCartoon::MagicalStep(data, m)
{
    local h = data.player
    local now = Time()
    if (("stepAt" in data) && now < data.stepAt)
    {
        DungeonCartoon.CenterMsg(h, format("Sparkle Step: %ds", (data.stepAt - now + 0.99).tointeger()), 1.0)
        return
    }
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() < 0.1)
        return
    flat.Norm()
    local from = h.GetOrigin() + Vector(0, 0, 2)
    local tr = DC_TraceRun(from, from + flat * m.dist, 16395, h, Vector(-16, -16, 0), Vector(16, 16, 72))
    local f = (("startsolid" in tr) && tr.startsolid) ? 0.0 : (("fraction" in tr) ? tr.fraction : 1.0)
    if (m.dist * f < 48.0)
    {
        DungeonCartoon.CenterMsg(h, "Sparkle Step: no room", 0.8)
        return
    }
    data.stepAt <- now + m.cooldown
    DungeonCartoon.BossGlow(h.GetCenter(), m.color, 0.4, 0.4, 220)
    h.SetAbsOrigin(from + flat * (m.dist * f - 4.0))
    local v = h.GetAbsVelocity()
    h.SetAbsVelocity(Vector(v.x * 0.5, v.y * 0.5, (v.z > 0.0) ? v.z : 0.0))
    DungeonCartoon.BossGlow(h.GetCenter(), m.color, 0.4, 0.4, 220)
    DungeonCartoon.PlayRoleSound(data.cfg, "step", h)
}

// ------------------------------------------------------------------------------------------------- THE COMBAT MECH (TANK)
// (2026-12-20 - the user: "get started with the mech") Clockstopper's reward: Tock of the Clockwork Duet, built into a
// suit. KayKit Series 4's Robot 01 on the medium rig (claude_tools newchars_s7_build.py: adventurer_mech, 82 tall,
// orange / blue + the six boss sets). A corridor-holder: heavy punches that throw, plating, a slam that clears the
// space round him, a rocket dash, and Siege Mode - planted, shockwaves pouring out down his aim.
DungeonCartoon.Models.human_mech <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_mech.mdl"
    unlock         = "knightboss"   // Clockstopper: Tock's fall - the Clockwork Duet, a secret boss (bosses4.nut)
    s7             = true
    skins          = 2
    jumpVelocity   = 280.0
    speedMultiplier = 0.92
    displayName    = "Combat Mech"
    pushBack       = 520.0
    chatColor      = "FF9A3C"
    attackName     = "Piston Fist"
    attackDesc     = "a heavy punch that throws zombies far back"
    attackAnim     = "melee_unarmed_attack_punch_a"
    passiveName    = "Reinforced Plating"
    passiveDesc    = "25% less damage from zombie abilities, skeletons and bosses; their pushes move you 40% less"
    abilityDamageTaken = 0.75
    knockbackTaken = 0.6
    passiveFx      = { sparks = true, gap = 0.2 }
    movementName   = "Thrusters"
    movementDesc   = "hold jump in the air to hover on your thrusters for 1.5s"
    movement       = { type = "hover", time = 1.5, cooldown = 6.0, particle = "dc_dust_puff" }
    attackType     = "melee"
    attackDamage   = 32.0
    attackCooldown = 1.8
    attackDistance = 300.0
    attackRadius   = 56.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 140.0
    maxCount       = 3

    // Right click: Shockwave Slam - both fists into the floor: every zombie round him hurt, thrown out and slowed
    secondaryType     = "mech_slam"
    secondaryName     = "Shockwave Slam"
    secondaryDesc     = "slam the floor - zombies all round you hurt, thrown back and slowed"
    secondaryCooldown = 14.0
    secondaryAnim     = "melee_2h_attack_chop"
    special = { radius = 260.0, damage = 24.0, push = 600.0, slow = 0.6, slowTime = 1.5, color = "255 150 60" }

    // Shift + E: Rocket Dash - a burst forward on his thrusters, bowling zombies aside
    commandKey     = "MechDash"
    modeHint       = "Shift + E: Rocket Dash - a thruster burst where you face, bowling zombies aside (7s)"
    rocketDash     = { cooldown = 7.0,
                       dash = { speed = 1000.0, time = 0.3, maxPitch = 0.0, radius = 60.0, damage = 10.0, knockback = 420.0, keep = 0.4,
                                particle = "dc_dust_puff", hitParticle = "sword_impact" } }

    // R: Siege Mode - planted (slowed hard) for `time` s: a shockwave down his aim every `every` s - each zombie in the
    // cone hurt and thrown back. Holds a corridor shut.
    rAbility  = "mech_siege"
    rName     = "Siege Mode"
    rDesc     = "plant yourself for 6s - shockwaves pour down your aim, throwing back every zombie in front"
    rCooldown = 30.0
    siege     = { time = 6.0, every = 0.4, range = 480.0, cone = 40.0, damage = 6.0, push = 450.0, selfSlow = 0.35, color = "255 150 60" }
})
// (2026-12-21 - the user: "The combat mech is missing sound effects on this attacks": the slam, Siege and its shockwaves asked for
// ground_slam / servo / blast_electric .wav - there are only _1 / _2 of each: silent. And the Thrusters had none)
DungeonCartoon.RoleSounds.human_mech <- { attack = DC_Sfx("swing_heavy", 3), hit = DC_Sfx("hit_heavy", 3), secondary = DC_Sfx("ground_slam", 2),
                                          dash = DC_Sfx("missile"), siege = DC_Sfx("servo", 2), pulse = DC_Sfx("blast_electric", 2),
                                          movement = DC_Sfx("hover", 2), passive = DC_Sfx("block_clang") }
if (DungeonCartoon.HumanRoles.find("human_mech") == null)
    DungeonCartoon.HumanRoles.append("human_mech")   // (last: every other class keeps its place - the menu's class_h<n>)
PrecacheModel(DungeonCartoon.Models.human_mech.model)
DungeonCartoon.Models.human_mech.sounds <- DungeonCartoon.RoleSounds.human_mech
foreach (k, v in DungeonCartoon.RoleSounds.human_mech)
    DungeonCartoon.PrecacheSoundEntry(v, true)
DungeonCartoon.ClassRoleTags.human_mech <- "Tank"
foreach (k in ["mech", "combatmech", "combat", "tock"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_mech"

// Right click: Shockwave Slam
function DungeonCartoon::Special_mech_slam(data, cfg, sp)
{
    local h = data.player
    local o = h.GetOrigin()
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.Fx(o + Vector(0, 0, 8), "shockwave", 1.2)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, o + Vector(0, 0, 36), sp.radius, 80.0))
    {
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, sp.damage, h)
        DungeonCartoon.NotALeftClick--
        if (!hit)
            continue
        DungeonCartoon.ApplyKnockback(h, z, sp.push, o)
        DungeonCartoon.ApplySlow(z, sp.slow, sp.slowTime)
        n++
    }
    DungeonCartoon.NotALeftClick++
    DungeonCartoon.DamageSummonsInRadius(o + Vector(0, 0, 36), sp.radius, 80.0, sp.damage, h)   // (dummies, bosses)
    DungeonCartoon.NotALeftClick--
    if (n > 0)
        DungeonCartoon.CenterMsg(h, "SHOCKWAVE SLAM - " + n + " thrown", 0.8)
    return true
}

// Shift + E: Rocket Dash
function DungeonCartoon::MechDash(data)
{
    local c = data.cfg.rocketDash
    if (!DungeonCartoon.S7Check(data, "e", "Rocket Dash"))
        return
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    DungeonCartoon.ForceAnimation(data.player, "dodge_forward", 0.4)
    DungeonCartoon.PlayRoleSound(data.cfg, "dash", data.player)
    DungeonCartoon.GaleDash(data, data.cfg, c.dash)
}

// R: Siege Mode
function DungeonCartoon::RAbility_mech_siege(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.siege
    if (!DungeonCartoon.S7Check(data, "r", "Siege Mode"))
        return
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown + c.time)   // (its cooldown runs from when it ends)
    DungeonCartoon.ApplySlow(h, c.selfSlow, c.time)
    DungeonCartoon.PlayRoleSound(cfg, "siege", h)
    DungeonCartoon.CenterMsg(h, "SIEGE MODE - aim down the corridor!", 1.5)
    data.siegeUntil <- Time() + c.time
    DungeonCartoon.RunOverTime(h.GetOrigin(), c.time + 0.3, { data = data, h = h, next = 0.0 }, function(v) {
        local h = v.h
        if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != DC_HUMAN_TEAM || !("siegeUntil" in v.data) || Time() >= v.data.siegeUntil)
            return false
        local t = Time() - v.started
        if (t < v.next)
            return true
        v.next = t + c.every
        DungeonCartoon.MechSiegePulse(v.data, h, c)
        return true
    })
}

// One of Siege Mode's shockwaves: down his aim, `cone` degrees either side, `range` far. true: it threw someone.
function DungeonCartoon::MechSiegePulse(data, h, c)
{
    local fwd = h.EyeAngles().Forward()
    local flat = Vector(fwd.x, fwd.y, 0)
    if (flat.Length() < 0.1)
        return false
    flat.Norm()
    local o = h.GetOrigin()
    local cosC = cos(c.cone * 0.01745329)
    DungeonCartoon.PlayRoleSound(data.cfg, "pulse", h)
    for (local d = 90.0; d <= c.range; d += 130.0)
        DungeonCartoon.BossGlow(o + flat * d + Vector(0, 0, 40), c.color, 0.25 + d / c.range * 0.35, 0.25, 220)
    local n = 0
    foreach (z in DungeonCartoon.EnemiesNear(h, o + flat * (c.range * 0.5) + Vector(0, 0, 36), c.range * 0.5 + 40.0, 80.0))
    {
        local dz = z.GetOrigin() - o
        dz.z = 0.0
        local l = dz.Length()
        if (l > c.range || (l > 1.0 && (dz.x * flat.x + dz.y * flat.y) / l < cosC))
            continue
        DungeonCartoon.NotALeftClick++
        local hit = DungeonCartoon.DamageIfEnemy(z, c.damage, h)
        DungeonCartoon.NotALeftClick--
        if (hit)
        {
            DungeonCartoon.ApplyKnockback(h, z, c.push, o)
            n++
        }
    }
    return n > 0
}

// ------------------------------------------------------------------------------------------------- THE LOREKEEPER (SUPPORT)
// (2026-12-21 - the user: "The lorekeeper is a guy who gives inspiration and not much to himself just buffs no healing like
// more dps, more movement speed think about him as zenyatta ... with like the aura with ying and yang stuff"; "An ability
// ... so it can make a specific player CDs go super low for a minimum time"; bought at the Tavern's shop, 1000 gold -
// achievements.nut ShopCfg / GoldDrop). The Tavern's Lorekeeper himself (npc_build.py's npc_lorekeeper, staff in hand) on the
// classes' animations (newchars_s7_build.py: adventurer_lorekeeper). No heals: an aura of harmony (more damage, more speed)
// with a yin and a yang orb circling him, a mark that makes a zombie take more, a word that sends everyone running, and
// Insight - one human's cooldowns all but gone for a few seconds.
DungeonCartoon.Models.human_lorekeeper <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_lorekeeper.mdl"
    unlock         = "shop"     // (bought - achievements.nut ShopTalk: their record's keep)
    s7             = true
    skins          = 1
    jumpVelocity   = 290.0
    displayName    = "Lorekeeper"
    pushBack       = 340.0
    chatColor      = "F4D58D"
    attackName     = "Orb of Lore"
    attackDesc     = "a golden orb where you aim"
    attackAnim     = "throw"
    passiveName    = "Harmony"
    passiveDesc    = "humans near you deal 15% more damage and run 10% faster (not you) - a yin and a yang orb circle you"
    passive        = { type = "harmony", radius = 420.0, damage = 1.15, speed = 1.10, hold = 0.6, orbit = 46.0, spin = 3.2,
                       yin = "60 40 110", yang = "255 240 200" }
    movementName   = "Levitate"
    movementDesc   = "hold Space in the air to drift down slowly"
    movement       = { type = "feather_fall", maxFall = 110.0, particle = "fulgor2" }
    attackType     = "projectile"
    attackDamage   = 16.0
    attackCooldown = 1.3
    attackRadius   = 32.0
    attackRange    = 1100.0
    projectileSpeed       = 1100.0
    projectileLifetime    = 2.5
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.4
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "255 210 120"
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    maxCount       = 2

    // Right click: Orb of Discord - the zombie in his sights takes more from every human for a while
    secondaryType     = "lore_discord"
    secondaryName     = "Orb of Discord"
    secondaryDesc     = "the zombie you aim at takes 25% more damage from every human for 8s"
    secondaryCooldown = 12.0
    secondaryAnim     = "use_item"
    special = { range = 1400.0, time = 8.0, mult = 1.25, color = "150 60 220" }

    // Shift + E: Inspiring Word - every human near him runs faster for a few seconds
    commandKey     = "LoreWord"
    modeHint       = "Shift + E: Inspiring Word - every human near you runs 30% faster for 4s (20s)"
    word           = { cooldown = 20.0, radius = 520.0, speed = 1.30, time = 4.0, color = "255 225 150" }

    // R: Transcendent Insight - the human in his sights: their cooldowns all but gone for `time` s (never himself - as Zenyatta's)
    rAbility  = "lore_insight"
    rName     = "Transcendent Insight"
    rDesc     = "the human you aim at: every cooldown of theirs down to 1s, attacks twice as fast, for 6s"
    rCooldown = 45.0
    insight   = { range = 1400.0, time = 6.0, cap = 1.0, haste = 0.5, color = "255 240 200" }
})
DungeonCartoon.RoleSounds.human_lorekeeper <- { attack = DC_Sfx("cast_holy"), hit = DC_Sfx("holy_hit", 2), secondary = DC_Sfx("cast_dark"),   // (holy_hit: _1 / _2 - was silent)
                                                word = DC_Sfx("bell_ding"), insight = DC_Sfx("cine_power"), passive = DC_Sfx("chime") }
if (DungeonCartoon.HumanRoles.find("human_lorekeeper") == null)
    DungeonCartoon.HumanRoles.append("human_lorekeeper")   // (last: every other class keeps its place - the menu's class_h<n>)
PrecacheModel(DungeonCartoon.Models.human_lorekeeper.model)
DungeonCartoon.Models.human_lorekeeper.sounds <- DungeonCartoon.RoleSounds.human_lorekeeper
foreach (k, v in DungeonCartoon.RoleSounds.human_lorekeeper)
    DungeonCartoon.PrecacheSoundEntry(v, true)
DungeonCartoon.ClassRoleTags.human_lorekeeper <- "Support"
foreach (k in ["lorekeeper", "lore", "keeper", "sage", "monk"])
    DungeonCartoon.ClassCfg.aliases[k] <- "human_lorekeeper"
DC_Keep("LoreInsight", {})   // userid -> until (Transcendent Insight on them)

// Passive: Harmony (passives.nut UpdatePassives - every 0.25s) - the humans near him (not him) hit harder and run faster;
// two orbs, a dark and a light, circle him
function DungeonCartoon::LoreHarmony(data, now, p)
{
    local h = data.player
    if (!h.IsAlive() || h.GetTeam() != DC_HUMAN_TEAM)
        return
    local o = h.GetOrigin()
    local a = now * p.spin
    local c = cos(a) * p.orbit, s = sin(a) * p.orbit
    DungeonCartoon.BossGlow(o + Vector(c, s, 52), p.yang, 0.28, 0.3, 230)
    DungeonCartoon.BossGlow(o + Vector(-c, -s, 52), p.yin, 0.28, 0.3, 255)
    local till = now + p.hold
    for (local q = null; q = Entities.FindByClassnameWithin(q, "player", o, DungeonCartoon.ZoneSearch(p.radius)); )
    {
        if (q == h || !q.IsAlive() || q.GetTeam() != DC_HUMAN_TEAM || !DungeonCartoon.ZoneHas(q.GetOrigin(), o, p.radius))
            continue
        local d = DungeonCartoon.RecordOf(q)
        if (d == null || d.dying)
            continue
        DungeonCartoon.HeroBuffInit(d)
        // (a stronger Might / Haste already on them stays as strong; only a new or a stronger one asks for the speed again)
        d.heroMight = (now < d.heroMightUntil && d.heroMight > p.damage) ? d.heroMight : p.damage
        if (d.heroMightUntil < till)
            d.heroMightUntil = till
        local had = now < d.heroSpeedUntil && d.heroSpeedMult >= p.speed
        if (!had)
            d.heroSpeedMult = p.speed
        if (d.heroSpeedUntil < till)
            d.heroSpeedUntil = till
        if (!had)
            DungeonCartoon.RefreshBaseSpeed(d)
    }
}

// Right click: Orb of Discord (the Spy's marks: HeroTargetMult - the stronger one stays)
function DungeonCartoon::Special_lore_discord(data, cfg, sp)
{
    local h = data.player
    local z = DungeonCartoon.FindAimTarget(h, sp.range)
    if (z == null || !z.IsValid() || z.GetClassname() != "player" || z.GetTeam() != DC_ZOMBIE_TEAM || !z.IsAlive())
    {
        DungeonCartoon.CenterMsg(h, "Orb of Discord: aim at a zombie", 1.0)
        return false   // (refunded)
    }
    local now = Time()
    local old = (z in DungeonCartoon.SpyMarks) ? DungeonCartoon.SpyMarks[z] : null
    local mult = (old != null && now < old.until && old.mult > sp.mult) ? old.mult : sp.mult
    DungeonCartoon.SpyMarks[z] <- { until = now + sp.time, mult = mult }
    DungeonCartoon.GlowOn(z, "sprites/light_glow02_add.vmt", sp.color, 0.7, sp.time)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    local a = h.EyePosition(), b = z.GetCenter()
    for (local i = 1; i <= 5; i++)
        DungeonCartoon.BossGlow(a + (b - a) * (i / 6.0), sp.color, 0.3, 0.35, 220)
    DungeonCartoon.CenterMsg(h, "ORB OF DISCORD - it takes 25% more", 1.2)
    DungeonCartoon.CenterMsg(z, "DISCORD - you take 25% more damage", 1.5)
    return true
}

// Shift + E: Inspiring Word
function DungeonCartoon::LoreWord(data)
{
    local h = data.player
    local c = data.cfg.word
    if (!DungeonCartoon.S7Check(data, "e", "Inspiring Word"))
        return
    DungeonCartoon.S7Ready(data, "e", c.cooldown)
    DungeonCartoon.ForceAnimation(h, "use_item", 0.6)
    DungeonCartoon.PlayRoleSound(data.cfg, "word", h)
    local o = h.GetOrigin()
    DungeonCartoon.Fx(o + Vector(0, 0, 8), "fulgor", 1.0)
    for (local i = 0; i < 8; i++)
        DungeonCartoon.BossGlow(o + Vector(cos(i * 0.785398) * c.radius * 0.5, sin(i * 0.785398) * c.radius * 0.5, 30), c.color, 0.4, 0.6, 200)
    local n = 0
    for (local q = null; q = Entities.FindByClassnameWithin(q, "player", o, DungeonCartoon.ZoneSearch(c.radius)); )
    {
        if (!q.IsAlive() || q.GetTeam() != DC_HUMAN_TEAM || !DungeonCartoon.ZoneHas(q.GetOrigin(), o, c.radius))
            continue
        local d = DungeonCartoon.RecordOf(q)
        if (d == null || d.dying)
            continue
        DungeonCartoon.ElfHaste(d, c.speed, c.time)
        if (q != h)
            DungeonCartoon.CenterMsg(q, "INSPIRED - run!", 1.5)
        n++
    }
    DungeonCartoon.CenterMsg(h, "INSPIRING WORD - " + n + " inspired", 1.2)
}

// R: Transcendent Insight - the human in his sights
function DungeonCartoon::RAbility_lore_insight(data)
{
    local h = data.player
    local cfg = data.cfg
    local c = cfg.insight
    if (!DungeonCartoon.S7Check(data, "r", "Transcendent Insight"))
        return
    local t = DungeonCartoon.WitchAimAlly(h, c.range)
    local td = (t != null && t.IsValid() && t != h && t.IsAlive() && t.GetTeam() == DC_HUMAN_TEAM) ? DungeonCartoon.RecordOf(t) : null
    if (td == null || td.dying)
    {
        DungeonCartoon.CenterMsg(h, "Transcendent Insight: aim at a human", 1.0)
        return
    }
    DungeonCartoon.S7Ready(data, "r", cfg.rCooldown)
    DungeonCartoon.ForceAnimation(h, "use_item", 0.6)
    DungeonCartoon.PlayRoleSound(cfg, "insight", h)
    local now = Time()
    DungeonCartoon.LoreInsight[td.userid] <- now + c.time
    td.hasteUntil = now + c.time
    td.hasteMult = c.haste
    DungeonCartoon.GlowOn(t, "sprites/light_glow02_add.vmt", c.color, 0.8, c.time)
    local a = h.EyePosition(), b = t.GetCenter()
    for (local i = 1; i <= 5; i++)
        DungeonCartoon.BossGlow(a + (b - a) * (i / 6.0), c.color, 0.3, 0.4, 220)
    DungeonCartoon.CenterMsg(h, "TRANSCENDENT INSIGHT - " + DungeonCartoon.PlayerName(t), 1.5)
    DungeonCartoon.CenterMsg(t, "TRANSCENDENT INSIGHT - your cooldowns are 1s for " + c.time.tointeger() + "s!", 2.0)
    DungeonCartoon.LoreCapCooldowns(td, c.cap)
    local uid = td.userid
    DungeonCartoon.RunOverTime(t.GetOrigin(), c.time + 0.3, { uid = uid, cap = c.cap, next = 0.0 }, function(v) {
        if (!(v.uid in DungeonCartoon.LoreInsight) || Time() >= DungeonCartoon.LoreInsight[v.uid])
            return false
        local t = Time() - v.started
        if (t < v.next)
            return true
        v.next = t + 0.1
        local p = GetPlayerFromUserID(v.uid)
        local d = (p != null && p.IsValid() && p.IsAlive()) ? DungeonCartoon.RecordOf(p) : null
        if (d == null)
            return false
        DungeonCartoon.LoreCapCooldowns(d, v.cap)
        return true
    })
}

// Every cooldown of theirs that's further off than `cap` s comes down to `cap` - their record's own, and the classes'
// tables kept by userid (a number, or a table of them: { e, r } and the like). Only what is still ahead (and not a
// "never" far off): durations and other times are left alone.
DungeonCartoon.LoreCdFields <- ["nextAttackTime", "nextSecondaryTime", "chargesBackAt", "moveReadyAt", "hoverReadyAt", "grappleReadyAt",
                                "fontReadyAt", "firebombAt", "eagleReadyAt", "stepAt", "whimsyAt", "druidAt"]
DungeonCartoon.LoreCdTables <- ["WitchAt", "SpiderWebAt", "SephLaserAt"]
function DungeonCartoon::LoreCapCooldowns(d, cap)
{
    local now = Time()
    local most = now + cap
    local far = now + 600.0
    foreach (k in DungeonCartoon.LoreCdFields)
        if ((k in d) && typeof d[k] == "float" && d[k] > most && d[k] < far)
            d[k] = most
    local u = d.userid
    local names = clone DungeonCartoon.LoreCdTables
    if ("RoundCooldownTables" in DungeonCartoon)
        names.extend(DungeonCartoon.RoundCooldownTables)
    local lore = ("rAbility" in d.cfg) && d.cfg.rAbility == "lore_insight"   // (another Lorekeeper: his own Insight stays - no chains)
    foreach (n in names)
    {
        if (!(n in DungeonCartoon) || typeof DungeonCartoon[n] != "table" || !(u in DungeonCartoon[n]))
            continue
        local v = DungeonCartoon[n][u]
        if (typeof v == "float" && v > most && v < far)
            DungeonCartoon[n][u] = most
        else if (typeof v == "table")
            foreach (kk, vv in v)
                if (typeof vv == "float" && vv > most && vv < far && !(lore && n == "S7At" && kk == "r"))
                    v[kk] = most
    }
}
