// =============================================================================
// HumanCharacters.nut - Dungeon Cartoon
//
// Human role/class definitions for DungeonCartoon.Models, split out of
// MapManager.nut for easier editing (same structure as ZombieCharacters.nut -
// see its header comment for the maxCount/fallback-role explanation, and
// MapManager.nut's for what every field does). Included from MapManager.nut
// via IncludeScript("ze_cartoon_dungeon/humancharacters.nut") -
// DungeonCartoon and DungeonCartoon.Models must already exist by the time
// this runs.
//
// Models are the adventurer_* set (adventurer_mage/rogue/rogue_hooded/
// barbarian/knight/ranger.mdl, all already compiled), sharing the exact
// same anim set as the zombie skeleton_* models (confirmed against
// adventurer_mage.qc - identical sequence list: idle_a, walking_a,
// running_a, jump_idle/land/start, throw, etc).
//
// Two mechanics beyond what zombies use, both applied/reset in
// SetupPlayer()/TeardownPlayer() in MapManager.nut:
//   - maxHealth: overrides starting health (barbarian/knight are tankier).
//   - speedMultiplier: scales move speed via m_flLaggedMovementValue
//     (rogues slightly faster, barbarian slightly slower). Absent = 1.0.
// Plus two on-hit extras only the melee cone (SpawnAttackHitbox) reads:
//   - slowMultiplier + slowDuration (barbarian): temporarily slows the
//     zombie hit, via ApplySlow().
//   - pushBack: how hard EVERY one of the class's hits throws a zombie back
//     (there are no guns - this is what holds zombies off; see PushCfg).
// And attackType "linear_projectile" (rogue/ranger's crossbow): straight
// line in the aimed direction, not homing like the mage - see
// SpawnLinearProjectile() in MapManager.nut. projectileModel is the arrow.
//
// Controls (every class, both teams): LEFT click = the basic attack
// (attackType / attackCooldown), RIGHT click = the class's special
// (secondaryType / secondaryCooldown, the numbers in its `special` table - see
// Abilities.nut). displayName / attackName / secondaryName are what the player
// is told when they get the class. Sounds are in Sounds.nut.
// =============================================================================

// 1:1 with zombie_mage - same numbers, same particles (already precached/
// listed in the per-map manifest), just the human model and human team's
// enemy targeting (DamageIfEnemy/FindNearestEnemy handle that automatically
// based on the caster's own team, nothing role-specific needed here).
DungeonCartoon.Models.human_mage <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_mage.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    cameraExtraDistance = 35.0 // pushes the third-person camera further back so the wizard hat isn't in the way - see Camera.nut
    displayName    = "Mage"
    pushBack       = 400.0 // every hit on a zombie throws it back this fast (slow, heavy fireball) - see PushCfg in MapManager.nut
    chatColor      = "4DA6FF" // blue - its name in chat (the infection announcement)
    attackName     = "Fireball"
    attackDesc     = "a fireball where you aim"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Kindling"
    passiveDesc    = "each Fireball hit takes 2s off Fire Nova"
    passive        = { type = "kindling", seconds = 2.0 }
    passiveFx      = { particle = "fireball_impact", time = 0.5 } // a flare on the mage when it procs
    movementName   = "Hover"
    movementDesc   = "hold Space in the air to float (up to 2.5s, then 5s to recharge)"
    movement       = { type = "hover", time = 2.5, cooldown = 5.0, particle = "vorti3" } // seconds of floating per jump (was 1.2); a swirl while hovering
    attackType     = "projectile"
    attackDamage   = 22.0
    attackCooldown = 2.0 // (was 3.0 - with no guns a slower shot couldn't hold a zombie off)
    attackRadius   = 32.0
    projectileParticle  = "fireball"
    projectileSpeed     = 900.0
    projectileLifetime  = 3.0
    attackRange         = 1200.0
    hitEffectParticle   = "fireball_impact"
    hitEffectDuration   = 0.15
    maxCount            = 2 // same reasoning as zombie_mage - a horde of these would be miserable

    // Right click: a ring of fire bursts out around the mage.
    secondaryType     = "fire_nova"
    secondaryName     = "Fire Nova"
    secondaryDesc     = "a ring of fire bursts out round you - zombies in it are burned and blown back"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 25.0
    secondaryAnim     = "use_item"
    special = {
        radius       = 380.0 // reach around the mage - the SAME size as the fire_Lv3 ring (its flames sit on a 380 circle), so what burns is what you see
        height       = 120.0 // vertical reach (centred on the mage)
        damage       = 25.0
        knockback    = 280.0 // blown outward
        burnTime     = 2.0   // seconds zombies hit are set on fire
        particle     = "fire_Lv3"        // the ring of flames
        ringTime     = 0.6               // seconds the ring keeps flaring before it dies down
        coreParticle = "fireball_impact" // flare at the mage's feet
    }
}

// Fast melee, double jump, slightly faster than baseline. Right click drops
// the smoke bomb - see SpawnSmokeBomb()/TrySecondaryAbility() in
// MapManager.nut: slows nearby zombies for the bomb's lifetime, on its own
// (very long) cooldown separate from attackCooldown.
DungeonCartoon.Models.human_rogue_hooded <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_rogue_hooded.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 340.0 // a little higher than everyone else (300) - normal jump and double jump
    doubleJump     = true
    speedMultiplier = 1.1 // slightly faster
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Rogue"        // (the hooded one - class id human_rogue_hooded)
    firebombs      = 2              // (FirebombCfg.carry: 1 for most)
    pushBack       = 300.0 // every hit on a zombie throws it back this fast (fast little dagger hits) - see PushCfg in MapManager.nut
    chatColor      = "B388FF" // purple - its name in chat (the infection announcement)
    attackName     = "Dagger"
    attackDesc     = "quick dagger stabs"   // (round 28: what it does - the class menu and the intro)
    movementName   = "Double Jump"
    movementDesc   = "jump again in the air"
    passiveName    = "Slippery"
    passiveDesc    = "zombie slows don't affect you"
    slowImmune     = true // Ground Slam, Hex Bolts and any other slow just don't apply to her - see ApplySlow
    passiveFx      = { particle = "vorti1", time = 0.4, gap = 1.0 } // a blue flash when she shrugs a slow off
    attackType     = "melee"
    attackDamage   = 18.0
    attackCooldown = 0.9
    attackDistance = 315.0 // (+95 over the original: the humans' melee holds zombies off)   // (round 48: +15% - was 275)
    attackRadius   = 40.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxCount       = 4
    secondaryType     = "smoke_bomb"
    secondaryName     = "Smoke Bomb"
    secondaryDesc     = "a smoke bomb at your feet - zombies are thrown back, and slowed while they're in the cloud"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 45.0 // very high, per the ask
    smokeBombModel          = "models/dungeon_cartoon_models/characters/adventurer_smokebomb.mdl"
    smokeBombRadius         = 220.0 // was 150 - widened to roughly the size of the visible cloud
    smokeBombPush           = 300.0 // zombies near it when it goes off are thrown back from it...
    smokeBombSlowMultiplier = 0.5 // ...and zombies in the cloud move at 50% speed...
    smokeBombSlowDuration   = 3.0 // ...refreshed to this many seconds every 0.5s they stay in it
    smokeBombLifetime       = 8.0 // how long the bomb itself lasts
    smokeBombBurstParticle  = "dc_dust_burst" // the "poof" when it goes off
    smokeBombParticle       = "shockwave"   // the lingering cloud (grey smoke-grenade puffs that swell and drift, ~4s each)...
    smokeBombParticleEvery  = 2.5           // ...set off again this often so the cloud lasts the bomb's lifetime
}

// Crossbow: straight-line (non-homing) projectile fired wherever the player
// is aiming, double jump, slightly faster.
DungeonCartoon.Models.human_rogue <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_rogue.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 340.0 // a little higher than everyone else (300) - normal jump and double jump
    doubleJump     = true
    speedMultiplier = 1.1
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Scout"        // (the crossbow one - class id human_rogue)
    firebombs      = 2
    pushBack       = 280.0 // every hit on a zombie throws it back this fast (crossbow bolt) - see PushCfg in MapManager.nut
    chatColor      = "FFB74D" // orange - its name in chat (the infection announcement)
    attackName     = "Crossbow"
    attackDesc     = "a crossbow bolt, straight where you aim"   // (round 28: what it does - the class menu and the intro)
    movementName   = "Double Jump"
    movementDesc   = "jump again in the air"
    passiveName    = "Steady Aim"
    passiveDesc    = "every 3rd crossbow bolt deals double damage"
    passive        = { type = "steady_aim", every = 3, multiplier = 2.0 }
    passiveFx      = { particle = "frostbolt_impact", time = 0.5 } // blue burst on the target of the doubled bolt
    attackType     = "linear_projectile"
    attackDamage   = 20.0
    attackCooldown = 1.5
    attackRadius   = 24.0   // hit tolerance - tighter than the mage's homing radius since this isn't aim-assisted
    projectileModel     = "models/dungeon_cartoon_models/characters/adventurer_arrow.mdl"
    projectileSpeed     = 1500.0
    projectileLifetime  = 2.5
    impactParticle      = "arrow_impact" // where an arrow hits
    maxCount       = 4

    // Right click: a fan of arrows.
    secondaryType     = "arrow_fan"
    secondaryName     = "Arrow Fan"
    secondaryDesc     = "two fans of 5 arrows where you aim"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 18.0
    special = {
        count          = 5     // arrows per volley
        spread         = 40.0  // degrees, edge to edge
        damage         = 14.0  // per arrow
        volleys        = 2     // fans fired per use
        volleyInterval = 0.3   // seconds between them (each is aimed where you look at that moment)
    }
}

// Tanky heavy hitter: more health, big melee damage, slows the zombie it
// hits, and is itself a little slower than the other classes.
DungeonCartoon.Models.human_barbarian <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_barbarian.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    speedMultiplier = 0.9 // a little slower than everyone else
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Barbarian"
    pushBack       = 440.0 // every hit on a zombie throws it back this fast (axe - hits everything in front of him, so it's kept modest) - see PushCfg in MapManager.nut
    chatColor      = "FF8A65" // coral - its name in chat (the infection announcement)
    attackName     = "Axe"
    attackDesc     = "a heavy axe swing that hits everything in front of you"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Rage"
    passiveDesc    = "below half health: +15% speed, 25% faster swings"
    passive        = { type = "rage", below = 0.5, speed = 1.15, attackRate = 0.75,
                       tint = "255 90 90",                    // model turns red while raging
                       glowSprite = "sprites/redglow1.vmt",   // + a small red glow at his chest (base game sprite)
                       glowScale = 0.35, glowColor = "255 40 40" }
    movementName   = "Ground Pound"
    movementDesc   = "crouch while falling to dive down and shove zombies away"
    movement       = { type = "ground_pound", cooldown = 6.0,
                       minHeight = 96.0,   // must be at least this high up - a normal crouch-jump onto a ledge never triggers it
                       diveSpeed = 900.0,  // straight down...
                       safeSpeed = 500.0,  // ...braking to this just before the floor, under CS's fall-damage speed
                       radius = 180.0, push = 250.0, // zombies within radius are shoved away (no damage)
                       particle = "shockwave" }
    attackType     = "melee"
    attackDamage   = 40.0
    attackCooldown = 2.2
    attackDistance = 340.0 // (+95 over the original: the humans' melee holds zombies off)   // (round 48: +15% - was 295)
    attackRadius   = 56.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 125.0 // higher than the 100 default
    slowMultiplier = 0.7   // zombie hit moves at 70% speed...
    slowDuration   = 2.0   // ...for this many seconds
    maxCount       = 3

    // Right click: leap toward where you aim and slam down on landing.
    secondaryType     = "leap_slam"
    secondaryName     = "Leap Slam"
    secondaryDesc     = "leap where you aim and slam down - zombies round you are hurt and thrown; no damage to you for 5s"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 22.0
    special = {
        forwardSpeed   = 520.0 // leap speed toward the aim
        upSpeed        = 540.0 // and upward (was 420)
        minAir         = 0.2   // the ground taken off from doesn't count as landing before this
        maxAir         = 3.0   // slams here at the latest
        immuneTime     = 5.0   // takes no damage from anything for this long after leaping (countdown shown on screen)
        radius         = 230.0
        height         = 120.0
        damage         = 35.0
        slowMultiplier = 0.5   // zombies caught move at 50%...
        slowDuration   = 2.5   // ...for this long
        pop            = 280.0 // and are launched up
        particle       = "shockwave"
    }
}

// Tanky, moderate-heavy melee that knocks zombies back on hit. A more
// generous cap than the specialty roles above - this and human_ranger are
// the two "standard" picks PickRole() falls back to once those fill up
// (human_ranger, with no maxCount at all, is DungeonCartoon.HumanDefaultRole
// - the true last-resort; this one's just a bigger, but still finite, pool).
DungeonCartoon.Models.human_knight <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_knight.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Knight"
    pushBack       = 450.0 // every hit on a zombie throws it back this fast (sword - the line holder) - see PushCfg in MapManager.nut
    chatColor      = "CFD8DC" // steel - its name in chat (the infection announcement)
    attackName     = "Sword"
    attackDesc     = "a sword swing"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Plate Armor"
    passiveDesc    = "25% less damage from zombie abilities, skeletons and bosses"
    abilityDamageTaken = 0.75 // x this on zombie ability / skeleton / boss damage (never affects knife infection)
    passiveFx      = { sparks = true, gap = 0.2 } // sparks off the armour when it takes a hit
    movementName   = "Momentum"
    movementDesc   = "keep running to build up to +12% speed"
    movement       = { type = "momentum", rampTime = 3.0, max = 0.12, minSpeed = 150.0, sparks = true } // resets when you stop or swing; sparks off the armour at full speed
    attackType     = "melee"
    attackDamage   = 30.0
    attackCooldown = 1.8
    attackDistance = 315.0 // (+95 over the original: the humans' melee holds zombies off)   // (round 48: +15% - was 275)
    attackRadius   = 48.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 125.0
    maxCount       = 6

    // Right click: charge forward behind the shield, bowling zombies over.
    secondaryType     = "shield_charge"
    secondaryName     = "Shield Charge"
    secondaryDesc     = "charge forward behind your shield, bowling zombies over; no damage to you for 5s"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 16.0
    special = {
        speed         = 780.0 // charge speed
        duration      = 0.45  // seconds (so ~350 units)
        reach         = 80.0  // how far in front of the knight it hits
        width         = 44.0  // to each side
        height        = 100.0
        damage        = 20.0
        knockback     = 420.0
        immuneTime    = 9.0   // takes no damage from anything for this long after charging (countdown shown on screen)
                              // (round 47 - the user: "upgrade the knight immunity for their charge ... 4 seconds extra": was 5)
        startParticle = "dc_dust_puff"  // dust kicked up as he sets off
        hitParticle   = "sword_impact"
    }
}

// A lighter, weaker Knight (Light Armour instead of Plate). A default class like the
// Ranger (no maxCount): what everyone gets once the other classes are full.
DungeonCartoon.Models.human_soldier <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_soldier.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Soldier"
    pushBack       = 380.0 // every hit on a zombie throws it back this fast (short sword) - see PushCfg in MapManager.nut
    chatColor      = "BCAAA4" // leather brown - its name in chat (the infection announcement)
    attackName     = "Sword"
    attackDesc     = "a sword swing"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Light Armour"
    passiveDesc    = "10% less damage from zombie abilities, skeletons and bosses"
    abilityDamageTaken = 0.9 // x this on zombie ability / skeleton / boss damage (never affects knife infection) - the Knight's is 0.75
    passiveFx      = { sparks = true, gap = 0.4 }
    movementName   = "Forced March"
    movementDesc   = "+10% speed while no zombie is within 600 units"
    movement       = { type = "forced_march", radius = 600.0, speed = 1.1, check = 0.25, particle = "dc_dust_puff" }
    attackType     = "melee"
    attackDamage   = 24.0  // ~180 a second to a zombie - about the Ranger's (round 45 balance: was 22 - 165, the lowest of the melee classes)
    attackCooldown = 1.6
    attackDistance = 295.0 // (+95 over the original: the humans' melee holds zombies off)   // (round 48: +15% - was 255)
    attackRadius   = 44.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 100.0 // no armour

    // Right click: Bola - an aimed throw (not homing - a bad aim misses). The
    // first zombie it hits is slowed and can't jump for a moment.
    secondaryType     = "bola"
    secondaryName     = "Bola"
    secondaryDesc     = "throw a bola where you aim - the zombie it hits is slowed and can't jump"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 16.0
    secondaryAnim     = "throw"
    special = {
        speed          = 1300.0
        range          = 900.0
        radius         = 28.0  // how close it has to pass
        damage         = 8.0
        slowMultiplier = 0.4   // 60% slower...
        slowDuration   = 2.0   // ...for this long
        noJump         = 2.0   // and can't jump for this long
        projectileSprite      = "sprites/light_glow02_add.vmt"
        projectileSpriteScale = 0.25
        projectileTrail       = "sprites/laserbeam.vmt"
        projectileColor       = "170 140 100"
        hitParticle    = "sword_impact"
    }
}

// Crossbow, weaker than human_rogue across the board - no maxCount, this is
// DungeonCartoon.HumanDefaultRole, the true uncapped overflow every other
// human role falls back to once full (same role zombie_minion plays for
// zombies). Same arrow model as human_rogue.
DungeonCartoon.Models.human_ranger <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_ranger.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Ranger"
    pushBack       = 400.0 // every hit on a zombie throws it back this fast (arrow) - see PushCfg in MapManager.nut
    chatColor      = "81C784" // green - its name in chat (the infection announcement)
    attackName     = "Bow"
    attackDesc     = "an arrow, straight where you aim"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Eagle Eye"
    passiveDesc    = "arrows that fly 800+ units deal +50% damage"
    passive        = { type = "eagle_eye", range = 800.0, multiplier = 1.5 }
    passiveFx      = { particle = "vorti1", time = 0.4 } // blue glow on the target of a long shot
    movementName   = "Disengage"
    movementDesc   = "jump while holding S to leap backwards"
    movement       = { type = "disengage", cooldown = 6.0, backSpeed = 550.0, upSpeed = 320.0, particle = "dc_dust_puff" }
    attackType     = "linear_projectile"
    attackDamage   = 14.0
    attackCooldown = 2.0
    attackRadius   = 24.0
    projectileModel     = "models/dungeon_cartoon_models/characters/adventurer_arrow.mdl"
    projectileSpeed     = 1200.0
    projectileLifetime  = 2.5
    impactParticle      = "arrow_impact"

    // Right click: arrows rain down on the spot you aim at.
    secondaryType     = "arrow_rain"
    secondaryName     = "Arrow Rain"
    secondaryDesc     = "three volleys of arrows rain down where you aim"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 20.0
    secondaryAnim     = "use_item"
    special = {
        range           = 1400.0 // furthest spot it can be aimed at
        radius          = 170.0
        height          = 140.0
        delay           = 0.6    // first volley lands after this
        volleys         = 3
        interval        = 0.45   // between volleys
        fallTime        = 0.25   // how long the visible arrows take to fall
        damage          = 12.0   // per volley
        arrowsPerVolley = 5      // visible arrows per volley
        markerParticle  = "fulgor"       // on the target spot until it's over
        impactParticle  = "arrow_impact" // where each arrow lands
    }
}

// Support: heals every living human within healRadius, including the
// caster itself, by healAmount, instantly, on a long cooldown - see
// SpawnHealPulse() in MapManager.nut (deliberately includes the caster;
// see that function's comment for why). healEffectParticle is deliberately
// left unset (not the usual "set to a placeholder" treatment) - add it here once a fitting
// area-heal particle exists; until then the heal still works, it just has
// no visual. Precache for it is automatic (same top-level loop as every
// other particle field) once it's added.
//
// No priority - picked randomly among the other roles with room, same as
// everyone else (PickRole() in MapManager.nut still supports an optional
// priority field, just unused here now).
DungeonCartoon.Models.human_heal_mage <- {
    model          = "models/dungeon_cartoon_models/characters/adventurer_heal_mage.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0 // the model hangs off the knife, which already drops when crouching - any extra offset pushes it into the floor (same as the zombies)
    viewOffset     = 10.0
    attackAnim     = "throw"
    displayName    = "Lightbinder" // (class id human_heal_mage)
    soundJitter    = 5 // her casts' pitch varies only a little (the swings' wide spread made spells sound off)
    pushBack       = 330.0 // every hit on a zombie throws it back this fast (bolt of light) - see PushCfg in MapManager.nut
    chatColor      = "FFF176" // gold - its name in chat (the infection announcement)
    attackName     = "Holy Bolt"
    attackDesc     = "a holy bolt: heals the human you aim at (Shift + E: hurt zombies instead)"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Blessed Aura"
    passiveDesc    = "humans standing right next to you regenerate 1 HP per second"
    passive        = { type = "blessed_aura", radius = 80.0, amount = 1, interval = 1.0 } // 80 = standing right next to / on top of her
    passiveFx      = { particle = "tsunade_heal_icon", time = 0.2 } // a few + icons rising off each human it heals (no sound - it ticks every second)
    movementName   = "Hover"
    movementDesc   = "hold Space in the air to float (up to 2.5s, then 5s to recharge)"
    movement       = { type = "hover", time = 2.5, cooldown = 5.0, particle = "fulgor2" } // same as the mage's; a soft light swirl around her while hovering
    attackType     = "projectile" // left click: a white bolt of light that homes in on the nearest zombie
    attackDamage   = 14.0
    attackCooldown = 1.5
    attackRadius   = 32.0
    attackRange    = 1000.0
    projectileSpeed       = 1000.0
    projectileLifetime    = 2.5
    projectileSprite      = "sprites/light_glow02_add.vmt" // white glow (base game - nothing to pack)
    projectileSpriteScale = 0.35
    projectileTrail       = "sprites/laserbeam.vmt"        // fading white trail behind it
    projectileColor       = "255 255 255"
    projectileIgnites     = false                          // light, not fire
    impactSprite          = "sprites/light_glow02_add.vmt" // white flash on the zombie it hits
    healBolt              = { amount = 15.0, color = "90 255 120", particle = "tsunade_heal_icon" } // HEAL mode: a green bolt that homes on the lowest-health hurt teammate in range, +15 HP
    modeHint              = "Shift + E (or !dc mode): Holy Bolt heals / damages" // the command key - see UpdateAnimation
    maxCount       = 4 // (2026-10-18 - the user: "Make it 4 light benders" - was 3; round 20: 3, was 2)

    // Right click: the ULTIMATE - a huge heal over a wide area.
    secondaryType      = "heal"
    secondaryName      = "Healing Wave"
    secondaryDesc     = "your ULTIMATE - every human near you healed 80"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown  = 30.0   // (round 48 - the user: "lightbinder healing instead of 45 sec make it 30 sec")
    secondaryAnim      = "use_item"
    healAmount         = 80.0  // capped at each human's max health
    healRadius         = 700.0
    healEffectParticle = "priest_heal"        // golden burst on the healer
    healEffectDuration = 1.5
    healPillarParticle = "druid_tranquility"  // a pillar of light rising from the healer
    healTargetParticle = "priest_heal_icon"   // on each human it heals
}

// One entry per human role. A role is picked from this list (respecting
// each role's maxCount, falling back to HumanDefaultRole once everything
// else is full) each time a player (re)spawns as a human - see
// DungeonCartoon.PickRole() in MapManager.nut, called from
// GetRoleForPlayer(). Add the new role name here too when adding a new
// human_* entry above, or it won't ever get picked.
DungeonCartoon.HumanRoles <- ["human_mage", "human_rogue_hooded", "human_rogue", "human_barbarian", "human_knight", "human_heal_mage", "human_ranger", "human_soldier"] // (the defaults last - !dc class marks them)

// The uncapped fallback - see the comment on DungeonCartoon.Models.human_ranger above.
DungeonCartoon.HumanDefaultRole <- "human_ranger"
// The default classes (no limit - everyone gets one of these once the others
// are full; whichever has fewer players).
DungeonCartoon.HumanDefaultRoles <- ["human_ranger", "human_soldier"]
