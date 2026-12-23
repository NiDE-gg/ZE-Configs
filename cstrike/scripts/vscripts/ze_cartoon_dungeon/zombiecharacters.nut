// =============================================================================
// ZombieCharacters.nut - Dungeon Cartoon
//
// Zombie role/class definitions for DungeonCartoon.Models, split out of
// MapManager.nut for easier editing. Included from MapManager.nut via
// IncludeScript("ze_cartoon_dungeon/zombiecharacters.nut") - DungeonCartoon
// and DungeonCartoon.Models must already exist by the time this runs.
//
// Sequence names come straight out of the shared skeleton_*.qc files
// (idle_a, walking_a, running_a, throw - all four variants share the same
// anim set). Ability numbers (damage/cooldown/range) are first-pass ZE
// balance, not final - the archetypes: warrior = slow heavy hitter,
// rogue = fast low damage, minion = weak filler, mage = safe ranged poke.
// All of them are melee (attackType "melee") except the mage, which is a
// homing projectile (attackType "projectile") - see TryAttack()/
// SpawnAttackHitbox()/SpawnHomingProjectile() in MapManager.nut. Every
// ability only damages the caster's actual enemy team, enforced centrally
// in DamageIfEnemy()/GetEnemyTeam() rather than per-role, so adding a role
// here can't accidentally bypass it.
//
// maxCount caps how many zombies can be this role at once (tune to your
// server's typical zombie team size - these are first-pass numbers, not
// measured against real player counts). zombie_minion has no maxCount and
// is DungeonCartoon.ZombieDefaultRole - it's the fallback every other role
// overflows into once full, picked in DungeonCartoon.PickRole() (see
// MapManager.nut), which every zombie spawn/respawn goes through.
//
// Controls: LEFT click = basic attack, RIGHT click = the class's special
// (secondaryType, numbers in its `special` table - see Abilities.nut; sounds
// in Sounds.nut). Zombie specials hurt humans without infecting them - see
// DamageIfEnemy.
// =============================================================================

// Bruiser: hits hard, slow and short-ranged.
DungeonCartoon.Models.zombie_warrior <- {
    model          = "models/dungeon_cartoon_models/characters/skeleton_warrior.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle" // looping pose held while airborne
    landAnim       = "jump_land" // one-shot pose played on touching ground
    jumpVelocity   = 300.0 // vertical velocity applied on leaving the ground - tune per role for jump height
    duckOffset     = 0.0   // local Z offset applied while the player is crouched (0 = the model stays exactly on the player)
    viewOffset     = 0.0   // pulls the model back along facing (0 = the model sits exactly on the player)
    attackAnim     = "throw"
    displayName    = "Skeleton Warrior"
    attackName     = "Cleave"
    attackDesc     = "a heavy cleave"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Bone Armor"
    passiveDesc    = "20% less damage from human abilities, and they push you back a bit less (not during War Cry)"
    abilityDamageTaken = 0.8  // x this on human ability damage
    knockbackTaken     = 0.65 // x this on every push from human abilities (NOT immune - with no guns, pushes are all humans have) - full pushes while War Cry runs
    passiveFx          = { sparks = true, gap = 0.2 } // sparks off the bones when an ability hits it
    movementName       = "War Cry"
    movementDesc       = "press R: you and the zombies around you run 10% faster for 3s"
    movement           = { type = "war_cry", cooldown = 20.0,
                           radius = 300.0,     // zombies this close are rallied (him included)
                           duration = 3.0,
                           speed = 1.1,        // x their speed - does NOT stack with Swarm (they get whichever is bigger)
                           particle = "dc_dust_burst",             // dust kicked up by the roar
                           glowSprite = "sprites/redglow1.vmt",    // each rallied zombie glows...
                           glowColor = "255 130 40", glowScale = 0.3 } // ...orange, for as long as it lasts
    attackType     = "melee"
    attackDamage   = 35.0
    attackCooldown = 2.0   // seconds between attacks
    attackDistance = 216.0 // how far in front of the player the hitbox spawns
    attackRadius   = 56.0  // hitbox horizontal reach
    attackHeight   = 80.0  // hitbox vertical extent, centered on body height
    attackDuration = 0.2   // how long the hitbox stays alive checking for hits
    maxCount       = 4     // at most this many warriors at once

    // Right click: slam the ground - a shockwave that hurts and slows humans around.
    secondaryType     = "ground_slam"
    secondaryName     = "Ground Slam"
    secondaryDesc     = "slam the ground - humans round you are hurt, thrown up and slowed"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 18.0
    secondaryAnim     = "throw"
    special = {
        radius         = 220.0
        height         = 120.0
        damage         = 15.0
        slowMultiplier = 0.6
        slowDuration   = 2.5
        pop            = 220.0
        particle       = "shockwave_b"
    }
}

// Ranged poke: safe, long cooldown, homes in on the nearest human.
DungeonCartoon.Models.zombie_mage <- {
    model          = "models/dungeon_cartoon_models/characters/skeleton_mage.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    cameraExtraDistance = 35.0 // pushes the third-person camera further back so the hat isn't in the way - see Camera.nut
    displayName    = "Skeleton Mage"
    attackName     = "Fire Bolt"
    attackDesc     = "a fire bolt where you aim"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Arcane Echo"
    passiveDesc    = "each Fire Bolt hit takes 1s off its cooldown"
    passive        = { type = "arcane_echo", seconds = 1.0 }
    passiveFx      = { particle = "vorti3", time = 0.6 } // a swirl on the mage when it procs
    movementName   = "Hover"
    movementDesc   = "hold Space in the air to float (up to 2.5s, then 5s to recharge)"
    movement       = { type = "hover", time = 2.5, cooldown = 5.0, particle = "vorti3" }
    attackType     = "projectile"
    attackDamage   = 22.0
    attackCooldown = 3.0
    attackRadius   = 32.0    // impact tolerance - how close the projectile needs to get to hit
    // "fireball" and "fireball_impact" both live in particles/warcraft.pcf,
    // listed in cstrike/maps/ze_cartoon_dungeon_b1_particles.txt (the
    // per-map manifest, named after the compiled .bsp).
    projectileParticle  = "fireball"
    projectileSpeed     = 900.0  // units/sec
    projectileLifetime  = 3.0    // seconds before it despawns if it never reaches the target
    attackRange         = 1200.0 // max distance to acquire a target at cast time
    hitEffectParticle   = "fireball_impact" // brief flash on the target when it actually hits
    hitEffectDuration   = 0.15
    maxCount            = 2 // kept tight - a horde of homing-projectile mages would be miserable to fight

    // Right click: homing poison bolts at up to `count` different humans.
    secondaryType     = "hex_bolts"
    secondaryName     = "Hex Bolts"
    secondaryDesc     = "homing poison bolts at up to 3 humans - they're hurt and slowed"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 20.0
    secondaryAnim     = "use_item"
    special = {
        count          = 3
        range          = 1200.0
        damage         = 12.0 // per bolt
        speed          = 800.0
        slowMultiplier = 0.7
        slowDuration   = 2.0
        particle       = "felball"
        impactParticle = "poison_impact"
    }
}

// Support: keeps the horde alive. Its Grave Bolt damages humans, or (Shift + E)
// heals the zombie it's aimed at; Unholy Mending heals every zombie around it;
// zombies next to it regenerate. Frail - human abilities hit it 35% harder,
// so humans have a reason to go for it first.
DungeonCartoon.Models.zombie_heal_mage <- {
    model          = "models/dungeon_cartoon_models/characters/skeleton_heal_mage.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    displayName    = "Skeleton Heal Mage"
    soundJitter    = 5 // (a caster - see the Lightbinder)
    attackName     = "Grave Bolt"
    attackDesc     = "a grave bolt: heals the zombie you aim at (Shift + E: hurt humans instead)"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Grave Aura"
    passiveDesc    = "zombies right next to you regenerate 60 HP a second - but human abilities hit you 35% harder"
    passive        = { type = "blessed_aura", radius = 200.0, amount = 60, interval = 1.0 }
    passiveFx      = { particle = "tsunade_heal_icon", time = 0.2 }
    abilityDamageTaken = 1.35 // frail: x this on human ability damage
    movementName   = "Hover"
    movementDesc   = "hold Space in the air to float (up to 2.5s, then 5s to recharge)"
    movement       = { type = "hover", time = 2.5, cooldown = 5.0, particle = "vorti3" }
    attackType     = "projectile" // aimed (see AimCfg in MapManager.nut)
    attackDamage   = 6.0    // (round 22 - the user: was 10, too much)
    attackCooldown = 1.5
    attackRadius   = 24.0   // (round 22: was 32)
    attackRange    = 1000.0
    projectileSpeed       = 900.0
    homingTurn            = 70.0   // (round 22 - the user: it nearly always hit - it turns at most this many degrees a second: strafe and it misses)
    projectileLifetime    = 2.5
    projectileSprite      = "sprites/light_glow02_add.vmt"
    projectileSpriteScale = 0.35
    projectileTrail       = "sprites/laserbeam.vmt"
    projectileColor       = "170 90 255"  // a purple bolt at humans...
    projectileIgnites     = false
    impactSprite          = "sprites/light_glow02_add.vmt"
    healBolt              = { amount = 300.0, color = "90 255 120", particle = "tsunade_heal_icon" } // ...HEAL mode: green, +300 to the zombie it's aimed at (zombies have ~10k)
    modeHint              = "Shift + E (or !dc mode): Grave Bolt heals zombies / damages humans"
    maxCount       = 2

    // Right click: a big heal on every zombie around it.
    secondaryType      = "heal"
    secondaryName      = "Unholy Mending"
    secondaryDesc     = "every zombie near you healed back up"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown  = 40.0
    secondaryAnim      = "use_item"
    healAmount         = 1500.0 // capped at each zombie's max health
    healRadius         = 600.0
    healEffectParticle = "gnoll_spell"
    healEffectDuration = 1.5
    healPillarParticle = "druid_tranquility"
    healTargetParticle = "tsunade_heal_icon"
}

// Fast attacker: low per-hit damage, short cooldown for higher sustained DPS.
// Also the only role with a double jump - see UpdateAnimation in
// MapManager.nut, gated on cfg.doubleJump (absent/false for every other role).
DungeonCartoon.Models.zombie_rogue <- {
    model          = "models/dungeon_cartoon_models/characters/skeleton_rogue.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 340.0 // a little higher than everyone else (300) - normal jump and double jump
    doubleJump     = true
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    displayName    = "Skeleton Rogue"
    attackName     = "Claws"
    attackDesc     = "quick claws"   // (round 28: what it does - the class menu and the intro)
    movementName   = "Double Jump"
    movementDesc   = "jump again in the air"
    passiveName    = "Ambush"
    passiveDesc    = "your first swing after 5s without attacking deals double damage"
    passive        = { type = "ambush", idle = 5.0, multiplier = 2.0 }
    passiveFx      = { particle = "sword_impact", time = 0.5 } // on the human hit
    attackType     = "melee"
    attackDamage   = 18.0
    attackCooldown = 0.9
    attackDistance = 180.0
    attackRadius   = 40.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxCount       = 2     // at most this many rogues at once (round 46 - the user: max 2)

    // Right click: pounce forward, striking the first human reached.
    secondaryType     = "pounce"
    secondaryName     = "Pounce"
    secondaryDesc     = "pounce forward and strike the first human you reach"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 12.0   // (round 45 balance - the user: was 10, half every other zombie special - a gap-closer)
    special = {
        forwardSpeed = 450.0   // (round 47 - the user: "lower the right click height and speed ... too strong": 650 / 320 ->
        upSpeed      = 160.0   //  520 / 240; then "too strong, make it a lot less strong with lower jump height": half the height)
        duration     = 0.8   // longest it can strike for
        minAir       = 0.15
        radius       = 56.0  // how close a human must come
        damage       = 20.0
        particle     = "dc_dust_puff"  // dust kicked up as it leaps
        hitParticle  = "sword_impact"
    }
}

// Summoner: left-click is a plain melee swing, right-click summons a group
// of skeleton NPCs that chase down the nearest humans on their own - see
// Summons.nut for how they move, fight and die.
//
// The "summon" table is everything about the skeletons themselves; the
// values are first-pass balance, not final. Summoned skeletons are shot,
// slashed and shot-at like any zombie: guns hurt them, and human melee/
// arrow abilities are hooked in too (the homing mage fireball is not - it
// only ever targets players).
DungeonCartoon.Models.zombie_necromancer <- {
    model          = "models/dungeon_cartoon_models/characters/necromancer.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    displayName    = "Necromancer"
    attackName     = "Bone Staff"
    attackDesc     = "a bone staff swing"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Soul Harvest"
    passiveDesc    = "heal 10 HP whenever one of your skeletons dies"
    passive        = { type = "soul_harvest", heal = 10 }
    passiveFx      = { particle = "poison_impact", time = 0.8 } // on the necromancer as the soul returns
    movementName   = "Bone Swap"
    movementDesc   = "press R to swap places with your skeleton nearest your crosshair"
    movement       = { type = "bone_swap", cooldown = 12.0,
                       range = 1200.0,     // furthest skeleton he can swap with
                       aimCone = 35.0,     // must be within this many degrees of his crosshair
                       channel = 0.6,      // rooted this long first - dark magic on him AND the skeleton warns the humans
                       safeRadius = 200.0, // never to a skeleton with a human this close (checked at the start and at the swap)
                       daze = 1.0,         // knife and abilities locked this long after arriving - no instant infection
                       particle = "gnoll_spell" }
    attackType     = "melee"
    attackDamage   = 15.0
    attackCooldown = 1.2
    attackDistance = 180.0
    attackRadius   = 48.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxCount       = 2 // kept tight - each one fields a whole squad of skeletons

    secondaryType     = "summon_skeletons"
    secondaryName     = "Raise Skeletons"
    secondaryDesc     = "raise skeletons that fight for you (Shift + E gives them orders)"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 25.0
    secondaryAnim     = "use_item" // cast pose played on a successful summon - swap for "interact" if it reads better

    // Commanding the skeletons (see CommandSkeletons in Summons.nut).
    modeHint       = "Shift + E = command skeletons: on a human = ATTACK him, on a spot = GUARD it, at your feet = FOLLOW you (again = HUNT freely)" // (or !dc follow / !dc hunt / !dc guard)

    summon = {
        model           = "models/dungeon_cartoon_models/characters/skeleton_minion.mdl"
        count           = 3     // skeletons per cast
        maxAlive        = 6     // alive at once per necromancer - a cast that would exceed this is trimmed, or refused (and the cooldown refunded) if already full
        lifetime        = 30.0  // seconds they last once they start moving
        health          = 40.0  // with 1 human alive...
        healthPerHuman  = 0.12  // ...+12% for every other human alive... (round 42 - the user: they melted in big
        healthMax       = 6.0   // ...up to x6 (40 humans: ~227)          fights - tougher, but not deadlier)
        speed           = 230.0 // units/sec - a touch under a running player's ~250, so a human can outrun them
        aggroRange      = 1500.0 // how far away they'll pick a human to chase
        spawnRadius     = 96.0  // how far from the necromancer they appear
        spawnDelay      = 0.6   // seconds they stand idle after appearing before they start moving
        attackDamage    = 8.0   // (round 42 - the user: "not meant to kill but meant to annoy" - the same however many
        damagePerHuman  = 0.0   //  humans there are, and each hit slows a little: hitSlow)
        damageMax       = 1.0
        hitSlow         = [0.8, 0.8]   // a hit: 80% speed for 0.8s (npcs.nut MobSlow - never stacking)
        attackCooldown  = 1.2
        attackRange     = 64.0  // horizontal distance at which they stop and swing
        attackHitDelay  = 0.3   // swing start -> damage lands, so it syncs with the animation
        attackLockTime  = 0.7   // how long they stand still through a swing
        idleAnim        = "idle_a"
        runAnim         = "running_a"
        attackAnim      = "throw"
        deathAnim       = "death_a"
        deathPoseAnim   = "death_a_pose" // looping pose held after deathAnim so the corpse stays down
        deathLingerTime = 1.5   // seconds the fallen skeleton stays before being removed
        spawnParticle   = "gnoll_spell" // purple magic burst where each skeleton rises

        // His orders (Shift + E). They start out hunting freely.
        orders = {
            range        = 2000.0 // how far away he can send them at a human or a spot
            pickRadius   = 90.0   // how close to a human his crosshair line must pass to pick him
            selfRadius   = 160.0  // pointing at the ground this close to himself = "follow me"
            followDist   = 80.0   // how far around him they stand while following
            followRadius = 450.0  // FOLLOW: they go for humans this close to him...
            followLeash  = 700.0  // ...and come back once a chase takes the human this far from him
            guardRadius  = 400.0  // GUARD: humans this close to the spot...
            guardLeash   = 650.0  // ...and back to it past this
            attackTime   = 15.0   // an ATTACK order gives up after this long (then back to what they did before)
            cooldown     = 0.4    // between orders
            markSprite   = "sprites/light_glow02_add.vmt" // on the human they're sent after - the humans see it too, fair warning
            markColor    = "170 60 255"
            markScale    = 0.5
            markTime     = 2.0
            particle     = "gnoll_spell" // where he sends them

            // His skeletons' health and time left, at the bottom of his
            // screen while he has any (centre text - never game_text).
            statusHud    = true
            statusEvery  = 0.5    // re-sent this often (centre text fades after a few seconds)
            statusLines  = 2      // blank lines between his normal messages and it - more = lower on the screen (DC_SkeletonHudLower / DC_SkeletonHudHigher to try it live)
                                  // (round 47 - the user: "lets go with A" - 8 was cut off below 1920x1080)
        }
    }
}

// Filler/swarm: weak, mostly a numbers/chip-damage threat. No maxCount -
// this is DungeonCartoon.ZombieDefaultRole below, the uncapped fallback
// every other role overflows into once full - so usually the most common
// zombie, which is why it has NO speed boosts at all (it used to stack
// Swarm + Frenzy + Scurry: a horde of them outran every human). Its tricks
// are about being expendable instead.
DungeonCartoon.Models.zombie_minion <- {
    model          = "models/dungeon_cartoon_models/characters/skeleton_minion.mdl"
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 300.0
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    displayName    = "Skeleton Minion"
    attackName     = "Scratch"
    attackDesc     = "a weak scratch - but any hit infects"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Bone Shards"
    passiveDesc    = "when you die you burst apart, hurting humans close by"
    passive        = { type = "bone_shards", radius = 160.0, damage = 10.0, particle = "sword_impact" } // the damage never infects (no knife)
    movementName   = "Play Dead"
    movementDesc   = "press R to collapse into a pile of bones - R again to get up"
    movement       = { type = "play_dead", cooldown = 12.0,
                       time   = 4.0,  // gets back up by itself after this long
                       minTime = 0.5, // can't pop straight back up
                       getUp  = 0.4 } // knife and abilities locked this long after standing up - no instant ambush infection
    attackType     = "melee"
    attackDamage   = 8.0
    attackCooldown = 1.2
    attackDistance = 180.0
    attackRadius   = 48.0
    attackHeight   = 80.0
    attackDuration = 0.15

    // Right click: frenzy - attacks twice as fast for a few seconds (no
    // extra movement speed - see above).
    secondaryType     = "frenzy"
    secondaryName     = "Frenzy"
    secondaryDesc     = "attack twice as fast for a few seconds"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 20.0
    special = {
        duration             = 4.0
        attackRateMultiplier = 0.5 // attack cooldown x this (so twice as often)
        particle             = "gnoll_spell"
    }
}

// (round 40) Slow and sturdy - he grabs and holds (the Wraith's opposite). The user's Mummy pack on the KayKit medium
// rig (the shared animations): the dark-faced mummy - its eyes glow the zombies' red / blue (skins mummy / mummy_b).
DungeonCartoon.Models.zombie_mummy <- {
    model          = "models/dungeon_cartoon_models/characters/mummy.mdl"
    unlock         = "grandtour"   // (the user: Grand Tour - survive all four stages - unlocks him)
    idleAnim       = "idle_a"
    walkAnim       = "walking_a"
    runAnim        = "running_a"
    airAnim        = "jump_idle"
    landAnim       = "jump_land"
    jumpVelocity   = 290.0
    duckOffset     = 0.0
    viewOffset     = 0.0
    attackAnim     = "throw"
    displayName    = "Mummy"
    attackName     = "Wrap Lash"
    attackDesc     = "a bandage whip with a long reach"
    passiveName    = "The Ankh"
    passiveDesc    = "once a life, a killing blow leaves you at 1 health instead - and 2s untouchable"
    passive        = { type = "ankh", immune = 2.0, time = 1.6, color = "255 215 90",
                       model = "models/dungeon_cartoon_models/characters/mummy_ankh.mdl" }   // (passives.nut AnkhDamage)
    movementName   = "Shamble"
    movementDesc   = "5% slower, but pushes move you 35% less"
    movement       = { type = "shamble" }   // (nothing to press - speedMultiplier / knockbackTaken below; the hotbar's slot)
    speedMultiplier = 0.95
    knockbackTaken = 0.65
    attackType     = "melee"
    attackDamage   = 18.0
    attackCooldown = 1.2
    attackDistance = 225.0
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.18
    maxCount       = 3

    // Right click: a roll of bandages down the crosshair - the first human it reaches is wrapped.
    secondaryType     = "bandage_snare"
    secondaryName     = "Bandage Snare"
    secondaryDesc     = "throw a roll of bandages - the first human it hits is wrapped: slowed hard, no jumping, pulled toward you"
    secondaryCooldown = 18.0
    secondaryAnim     = "throw"
    special = { speed = 1100.0, maxTime = 0.9, radius = 46.0, damage = 5.0,
                time = 2.0, slow = 0.3,                        // wrapped: x this speed, no jumping, this long
                pull = 520.0, pullTime = 0.35, pullStop = 150.0, // pulled toward him this fast, this long - never closer than pullStop
                color = "235 222 190", particle = "dc_dust_puff",
                model = "models/dungeon_cartoon_models/characters/mummy_toiletpaper.mdl" }

    // Shift + E: the Sarcophagus.
    commandKey = "MummyTomb"
    modeHint   = "Shift + E: Sarcophagus - 3s shut in (untouchable, +40% health), then a sand blast throws humans back (30s)"
    tomb       = { time = 3.0, cooldown = 30.0, heal = 0.4, radius = 260.0, push = 480.0, slow = 0.6, slowTime = 1.5,
                   scale = 0.85, color = "230 200 140", particle = "dc_dust_burst",
                   model = "models/dungeon_cartoon_models/characters/mummy_sarcophagus.mdl" }
}
PrecacheModel(DungeonCartoon.Models.zombie_mummy.special.model)
PrecacheModel(DungeonCartoon.Models.zombie_mummy.tomb.model)
PrecacheModel(DungeonCartoon.Models.zombie_mummy.passive.model)

// One entry per zombie model variant that currently exists on disk. A role
// is picked from this list (respecting each role's maxCount, falling back
// to ZombieDefaultRole once everything else is full) each time a player
// (re)spawns as a zombie - see DungeonCartoon.PickRole() in MapManager.nut,
// called from GetRoleForPlayer(). Add the new role name here too when
// adding a new zombie_* entry above, or it won't ever get picked.
DungeonCartoon.ZombieRoles <- ["zombie_warrior", "zombie_mage", "zombie_rogue", "zombie_necromancer", "zombie_heal_mage", "zombie_mummy", "zombie_minion"] // (the default last - !dc class lists it on its own line)

// (round 47 - the user: "Zombies lowkey might need a HP increasement from what we give atm") a zombie player's health is
// Zombie Reloaded's (the server's class config: ~10k, a mother zombie 20k) - raised here once a life, right after ZR set it:
// a fresh zombie (infected, a mother zombie, a zombie respawn - SetupPlayer with no forced class), never a class switch in
// the pick window (that keeps its share of the health - classes.nut SwitchClass) nor a rebuild. Only ZR-sized health
// (minHealth up: no ZR, or a test's 100, untouched). Bosses and NPC creatures aren't players - not here.
DungeonCartoon.ZombieHealthCfg <- {
    scale     = 1.2                                     // +20%
    perClass  = { zombie_mummy = 1.1, zombie_hollow = 1.1 }   // (already the hardest to bring down: the Ankh / Sarcophagus, Hollow Plate / Soul Phase)
    minHealth = 1000                                    // (ZR's zombie health - below this it's not ZR's: left alone)
}

// hPlayer just set up as `role` - a fresh zombie: its ZR health raised (once: a second fresh set-up straight after - a
// respawn's player_spawn and player_team both come - finds the health it was given and leaves it)
function DungeonCartoon::ZombieHealthApply(hPlayer, role)
{
    if (hPlayer == null || !hPlayer.IsValid() || !hPlayer.IsAlive() || hPlayer.GetTeam() != DC_ZOMBIE_TEAM)
        return false
    local c = DungeonCartoon.ZombieHealthCfg
    local hp = hPlayer.GetHealth()
    if (hp < c.minHealth)
        return false
    hPlayer.ValidateScriptScope()
    local sc = hPlayer.GetScriptScope()
    if (("dcZHpGiven" in sc) && sc.dcZHpGiven == hp)
        return false   // (raised already - this life)
    local k = (role in c.perClass) ? c.perClass[role] : c.scale
    local nhp = (hp * k + 0.5).tointeger()
    hPlayer.SetHealth(nhp)
    sc.dcZHpGiven <- nhp
    return true
}

// The uncapped fallback - see the comment on DungeonCartoon.Models.zombie_minion above.
DungeonCartoon.ZombieDefaultRole <- "zombie_minion"
