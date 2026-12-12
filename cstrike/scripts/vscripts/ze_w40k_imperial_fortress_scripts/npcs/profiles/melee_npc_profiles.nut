IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Melee NPC profiles (npcs/melee_npc.nut).
//
// Every profile starts from DEFAULT and only lists what it changes.
// attackAnims is the list of attack animations the NPC picks from at random
// for each swing — a model with one attack animation lists one name, a model
// with three lists all three. All of them share attackHitTime/attackTotalTime.
//
// Not guarded, so a script reload always picks up edited values.
// -----------------------------------------------------------------------

::WARCRAFT_MELEE_NPC_PROFILE_DEFAULT <- {
    attackAnims     = ["attack"],
    attackSound     = WARCRAFT_CONST.SOUND_CHOPPABOY_ATTACK,
    hitSound        = WARCRAFT_CONST.SOUND_DAGGER_HIT_FLESH,
    deathSound      = WARCRAFT_CONST.SOUND_CHOPPABOY_DEATH,
    moveSpeed       = 350.0,
    baseHealth      = 400,
    maxHealth       = 9000,
    currentHealth   = 400,
    attackDamage    = 12.0,
    attackCooldown  = 0.8,
    attackHitTime   = 0.35,
    attackTotalTime = 0.80,
    // Melee reach: the NPC starts swinging when its target is within attackRange,
    // and hits CTs within attackRadius of a point attackReach in front of it.
    // Big models need larger values, since their body keeps players further away.
    attackRange     = 90.0,
    attackReach     = 85.0,
    attackRadius    = 80.0,
    // "melee" swings attackAnims; "flame" is a flamethrower: the NPC keeps its run
    // animation while it has a target and sprays fire from flameAttachment at every
    // CT within attackRange inside the flame cone (attackAnims/reach are unused).
    attackType        = "melee",
    flameAttachment   = "firestart",
    flameConeDot      = 0.85,  // ~32 deg half-angle
    flameDamage       = 4.0,   // per flame tick, to every CT in the flame
    flameTick         = 0.25,  // seconds between flame ticks
    flameIgniteTime   = 3.0,   // seconds a CT keeps burning after leaving the flame
    flameStopDistance = 60.0,  // stops walking this close to its target
    flameSound        = "",

    // Leap attack: jumps at a target leapMinRange..leapMaxRange away (leapAnim),
    // then damages and knocks back every CT within leapRadius of the landing spot.
    leapEnabled     = false,
    leapAnim        = "leap",
    leapMinRange    = 200.0,
    leapMaxRange    = 650.0,
    leapDuration    = 0.8,     // seconds in the air
    leapHeight      = 140.0,   // peak height of the jump
    leapCooldown    = 7.0,
    leapDamage      = 25.0,
    leapRadius      = 130.0,
    leapKnockbackXy = 500.0,
    leapKnockbackZ  = 280.0,
    leapSound       = "",
    leapRecoveryTime = 0.0,    // after landing: holds still this long while leapAnim finishes

    // Ranged mode: the NPC switches between melee and ranged every
    // modeSwitchMin..modeSwitchMax seconds. In ranged mode it stands and shoots
    // beams from laserAttachment (shootAnim) at targets within shootRange.
    rangedEnabled   = false,
    modeSwitchMin   = 6.0,
    modeSwitchMax   = 10.0,
    shootAnim       = "shoot",
    laserAttachment = "laserstart",
    shootRange      = 1200.0,
    shootDamage     = 10.0,
    shootCooldown   = 1.5,
    shootDelay      = 0.3,     // time into shootAnim when the beam fires
    shootAnimTime   = 0.8,     // shootAnim length
    shootBeam       = { color = "255 40 20", alpha = 255, width = 6, noise = 0 },
    shootBeamLife   = 0.15,
    shootSounds     = []       // one picked at random per shot
};

// Profile name (as passed to SetProfile / the spawners) -> overrides.
::WARCRAFT_MELEE_NPC_PROFILES <- {
    // Ork Choppa Boy — balanced brawler swinging with three different attacks.
    ChoppaBoy = {
        attackAnims     = ["attack1", "attack2", "attack3"],
        attackSound     = WARCRAFT_CONST.SOUND_CHOPPABOY_ATTACK,
        hitSound        = WARCRAFT_CONST.SOUND_CHOPPABOY_HIT,
        deathSound      = WARCRAFT_CONST.SOUND_CHOPPABOY_DEATH,
        moveSpeed       = 300.0,
        baseHealth      = 500,
        maxHealth       = 9000,
        currentHealth   = 500,
        attackDamage    = 15.0,
        attackCooldown  = 1.1,
        attackHitTime   = 0.40,
        attackTotalTime = 1.0
    },

    // Necron Flayed One — fast and fragile, quick slashes with two attacks.
    Flayed = {
        attackAnims     = ["attack1", "attack2"],
        attackSound     = WARCRAFT_CONST.SOUND_FLAYED_ATTACK,
        hitSound        = WARCRAFT_CONST.SOUND_FLAYED_HIT,
        deathSound      = WARCRAFT_CONST.SOUND_FLAYED_DEATH,
        moveSpeed       = 380.0,
        baseHealth      = 350,
        maxHealth       = 7000,
        currentHealth   = 350,
        attackDamage    = 12.0,
        attackCooldown  = 0.8,
        attackHitTime   = 0.30,
        attackTotalTime = 0.8
    },

    // Necron Canoptek Wraith — fast and tough, heavy claw strikes with three attacks.
    Wraith = {
        attackAnims     = ["attack1", "attack2", "attack3"],
        attackSound     = WARCRAFT_CONST.SOUND_WRAITH_ATTACK,
        hitSound        = WARCRAFT_CONST.SOUND_WRAITH_HIT,
        deathSound      = WARCRAFT_CONST.SOUND_WRAITH_DEATH,
        moveSpeed       = 400.0,
        baseHealth      = 600,
        maxHealth       = 10000,
        currentHealth   = 600,
        attackDamage    = 18.0,
        attackCooldown  = 1.0,
        attackHitTime   = 0.35,
        attackTotalTime = 0.9
    },

    // Tau Knarloc — huge beast: lots of HP, slow, hits hard with a long reach.
    Knarloc = {
        attackAnims     = ["attack1", "attack2", "attack3"],
        attackSound     = WARCRAFT_CONST.SOUND_KNARLOC_ATTACK,
        hitSound        = WARCRAFT_CONST.SOUND_KNARLOC_HIT,
        deathSound      = WARCRAFT_CONST.SOUND_KNARLOC_DEATH,
        moveSpeed       = 200.0,
        baseHealth      = 1500,
        maxHealth       = 25000,
        currentHealth   = 2500,
        attackDamage    = 30.0,
        attackCooldown  = 1.6,
        attackHitTime   = 0.55,
        attackTotalTime = 1.4,
        attackRange     = 180.0,
        attackReach     = 150.0,
        attackRadius    = 140.0
    },

    // Tau Kroot — switches between melee (leaps in, then three swings) and
    // ranged (stands and fires red lasers).
    Kroot = {
        attackAnims     = ["attack1", "attack2", "attack3"],
        attackSound     = WARCRAFT_CONST.SOUND_KROOT_ATTACK,
        hitSound        = WARCRAFT_CONST.SOUND_KROOT_HIT,
        deathSound      = WARCRAFT_CONST.SOUND_KROOT_DEATH,
        moveSpeed       = 330.0,
        baseHealth      = 500,
        maxHealth       = 9000,
        currentHealth   = 500,
        attackDamage    = 14.0,
        attackCooldown  = 0.9,
        attackHitTime   = 0.35,
        attackTotalTime = 0.85,
        attackRange     = 140.0,
        attackReach     = 120.0,
        attackRadius    = 110.0,

        leapEnabled     = true,
        leapSound       = WARCRAFT_CONST.SOUND_KROOT_LEAP,
        leapMinRange    = 250.0,
        leapMaxRange    = 1000.0,
        leapDuration    = 1.0,     // longer jumps get a bit more air time
        leapHeight      = 180.0,
        leapDamage      = 25.0,
        leapRadius      = 160.0,
        leapKnockbackXy = 950.0,
        leapKnockbackZ  = 450.0,
        leapRecoveryTime = 0.5,

        rangedEnabled   = true,
        shootDamage     = 10.0,
        shootCooldown   = 1.5,
        shootBeam       = { color = "255 40 20", alpha = 255, width = 6, noise = 0 },
        shootSounds     = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE
    },

    // Ork Burna Boy — walks slowly at its target and burns every CT in front of it.
    Burnaboy = {
        attackType      = "flame",
        attackSound     = WARCRAFT_CONST.SOUND_BURNABOY_FLAME,
        hitSound        = WARCRAFT_CONST.SOUND_BURNABOY_FLAME,
        deathSound      = WARCRAFT_CONST.SOUND_BURNABOY_DEATH,
        flameSound      = WARCRAFT_CONST.SOUND_BURNABOY_FLAME,
        moveSpeed       = 170.0,
        baseHealth      = 600,
        maxHealth       = 10000,
        currentHealth   = 600,
        attackRange     = 250.0,   // flame reach
        flameConeDot    = 0.85,
        flameDamage     = 4.0,     // 16 damage per second, plus the burn
        flameTick       = 0.25,
        flameIgniteTime = 3.0,
        flameStopDistance = 60.0
    }
};

// Returns DEFAULT merged with the named profile (unknown names get DEFAULT).
::WARCRAFTGetMeleeNPCProfile <- function(profileName) {
    local merged = clone ::WARCRAFT_MELEE_NPC_PROFILE_DEFAULT;
    if (profileName != null && profileName in ::WARCRAFT_MELEE_NPC_PROFILES) {
        foreach (key, value in ::WARCRAFT_MELEE_NPC_PROFILES[profileName])
            merged[key] <- value;
    }
    return merged;
};
