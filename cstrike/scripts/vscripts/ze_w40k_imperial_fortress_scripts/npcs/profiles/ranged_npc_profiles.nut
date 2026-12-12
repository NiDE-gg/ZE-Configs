IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Stationary ranged NPC profiles (npcs/ranged_npc.nut).
//
// Every profile starts from DEFAULT and only lists what it changes.
// The beam settings decide the look of each shot: a straight laser uses
// sprites/laserbeam.vmt with no noise, a lightning arc uses sprites/lgtning.vmt
// with some noise so it jitters. shootSound can be one sound or a list of sounds
// to pick from at random.
//
// Not guarded, so a script reload always picks up edited values.
// -----------------------------------------------------------------------

::WARCRAFT_RANGED_NPC_PROFILE_DEFAULT <- {
    shootAnim       = "shoot",
    laserAttachment = "laserstart",
    shootRange      = 1200.0,
    shootDamage     = 15,
    shootCooldown   = 1.5,   // seconds between shots
    shootDelay      = 0.3,   // time into the shoot animation when the beam fires
    baseHealth      = 800,
    maxHealth       = 12000,
    beamTexture     = "sprites/laserbeam.vmt",
    beamColor       = "255 40 20",
    beamWidth       = 6,
    beamNoise       = 0,
    beamLife        = 0.15,
    shootSound      = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE,
    deathSound      = WARCRAFT_CONST.SOUND_TOMB_SPIDER_DEATH
};

// Profile name (as passed to SetProfile / the spawners) -> overrides.
::WARCRAFT_RANGED_NPC_PROFILES <- {
    // Necron Tomb Spider — green gauss lightning arcs.
    TombSpider = {
        beamTexture = "sprites/lgtning.vmt",
        beamColor   = "80 255 80",
        beamWidth   = 8,
        beamNoise   = 8,
        beamLife    = 0.2,
        shootSound  = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE,
        deathSound  = WARCRAFT_CONST.SOUND_TOMB_SPIDER_DEATH
    },

    // Ork Nobz — straight red lasers.
    Nobz = {
        beamTexture = "sprites/laserbeam.vmt",
        beamColor   = "255 40 20",
        beamWidth   = 6,
        beamNoise   = 0,
        beamLife    = 0.15,
        shootSound  = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE,
        deathSound  = WARCRAFT_CONST.SOUND_NOBZ_DEATH
    }
};

// Returns DEFAULT merged with the named profile (unknown names get DEFAULT).
::WARCRAFTGetRangedNPCProfile <- function(profileName) {
    local merged = clone ::WARCRAFT_RANGED_NPC_PROFILE_DEFAULT;
    if (profileName != null && profileName in ::WARCRAFT_RANGED_NPC_PROFILES) {
        foreach (key, value in ::WARCRAFT_RANGED_NPC_PROFILES[profileName])
            merged[key] <- value;
    }
    return merged;
};
