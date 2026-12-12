// WARCRAFT_CONST: every constant of the map, (re)written on every load so
// edits take effect without a full map reload.
if (!("WARCRAFT_CONST" in getroottable()))
    ::WARCRAFT_CONST <- {};

foreach (key, value in {
        // ########################
        // ### WARCRAFT constants ###
        // ########################

        // Animation states
        ANIM_JUMP = "jump",
        ANIM_FALL = "fall",
        ANIM_RUN = "run",
        ANIM_WALK = "walk",
        ANIM_CROUCH = "crouch",
        ANIM_STAND = "stand",

        // Animation velocities
        WALK_VEL = 50.0,
        RUN_VEL = 150.0,
        WALK_VEL_SQR = 2500.0,
        RUN_VEL_SQR = 22500.0,

        // Intervals
        TIME_5S = 5.0,
        TIME_100MS = 0.1,
        TIME_10MS = 0.01,

        // Sound
        SOUND_VOLUME_DEFAULT = 1.0,
        SOUND_PITCH_DEFAULT = 100,
        SOUND_LEVEL_DEFAULT = 75,
        SOUND_LEVEL_GLOBAL = 0,
        SOUND_RADIUS_DEFAULT = 1024.0,

        // Asset paths
        MODEL_ITEM = "models/naruto/item.mdl",
        MODEL_CT_WARRIOR = "models/warhammer40k/kasrkin.mdl",

        PARTICLE_EXPLOSION_HUGE_G = "explosion_huge_g",
        PARTICLE_EXPLOSION_HUGE_H = "explosion_huge_h",
        PARTICLE_EXPLOSION_HUGE_J = "explosion_huge_j",

        // NPC settings
        NPC_LIFETIME_SECONDS = 120.0,
        // Map NPCs only (melee, ranged, Vespid, Drone, Grot Bomb); the cathedral
        // defense and endless NPCs/swarms keep their own values.
        NPC_HEALTH_MULT      = 0.5,   // -50% HP
        NPC_DAMAGE_MULT      = 0.7,   // -30% damage
        DRONE_DAMAGE_MULT    = 0.2,   // Gun Drones: -80% damage

        // Sprites
        MATERIAL_NPC_LOGO        = "dow/enemy_logo.vmt",

        // Generic hit sounds
        SOUND_DAGGER_HIT_FLESH    = "daggerhitflesh.mp3",

        // #########################
        // ### Experience system ###
        // #########################
        SOUND_LEVELUP = "levelup.mp3",

        // #########################
        // ### Engine constants  ###
        // #########################

        // Sound Recipient
        RECIPIENT_FILTER_DEFAULT           = 0,
        RECIPIENT_FILTER_PAS_ATTENUATION   = 1,
        RECIPIENT_FILTER_PAS               = 2,
        RECIPIENT_FILTER_PVS               = 3,
        RECIPIENT_FILTER_SINGLE_PLAYER     = 4,
        RECIPIENT_FILTER_GLOBAL            = 5,
        RECIPIENT_FILTER_TEAM              = 6,

        // HUD Notify
        HUD_PRINTNOTIFY  = 1,
        HUD_PRINTCONSOLE = 2,
        HUD_PRINTTALK    = 3,
        HUD_PRINTCENTER  = 4,

        // Keymaps / Buttons
        BTN_ATTACK1    = (1 << 0),
        BTN_ATTACK2    = (1 << 11),
        BTN_ATTACK3    = (1 << 25),
        BTN_JUMP       = (1 << 1),
        BTN_DUCK       = (1 << 2),
        BTN_FORWARD    = (1 << 3),
        BTN_BACK       = (1 << 4),
        BTN_LEFT       = (1 << 7),
        BTN_RIGHT      = (1 << 8),
        BTN_USE        = (1 << 5),
        BTN_CANCEL     = (1 << 6),
        BTN_MOVELEFT   = (1 << 9),
        BTN_MOVERIGHT  = (1 << 10),
        BTN_RUN        = (1 << 12),
        BTN_RELOAD     = (1 << 13),
        BTN_ALT1       = (1 << 14),
        BTN_ALT2       = (1 << 15),
        BTN_SCORE      = (1 << 16),
        BTN_SPEED      = (1 << 17),
        BTN_WALK       = (1 << 18),
        BTN_ZOOM       = (1 << 19),
        BTN_WEAPON1    = (1 << 20),
        BTN_WEAPON2    = (1 << 21),
        BTN_BULLRUSH   = (1 << 22),
        BTN_GRENADE1   = (1 << 23),
        BTN_GRENADE2   = (1 << 24),

        // Damage Types
        DMG_GENERIC                = 0,
        DMG_CRUSH                  = (1 << 0),
        DMG_BULLET                 = (1 << 1),
        DMG_SLASH                  = (1 << 2),
        DMG_BURN                   = (1 << 3),
        DMG_VEHICLE                = (1 << 4),
        DMG_FALL                   = (1 << 5),
        DMG_BLAST                  = (1 << 6),
        DMG_CLUB                   = (1 << 7),
        DMG_SHOCK                  = (1 << 8),
        DMG_SONIC                  = (1 << 9),
        DMG_ENERGYBEAM             = (1 << 10),
        DMG_PREVENT_PHYSICS_FORCE  = (1 << 11),
        DMG_NEVERGIB               = (1 << 12),
        DMG_ALWAYSGIB              = (1 << 13),
        DMG_DROWN                  = (1 << 14),
        DMG_PARALYZE               = (1 << 15),
        DMG_NERVEGAS               = (1 << 16),
        DMG_POISON                 = (1 << 17),
        DMG_RADIATION              = (1 << 18),
        DMG_DROWNRECOVER           = (1 << 19),
        DMG_ACID                   = (1 << 20),
        DMG_SLOWBURN               = (1 << 21),
        DMG_REMOVENORAGDOLL        = (1 << 22),
        DMG_PHYSGUN                = (1 << 23),
        DMG_PLASMA                 = (1 << 24),
        DMG_AIRBOAT                = (1 << 25),
        DMG_DISSOLVE               = (1 << 26),
        DMG_BLAST_SURFACE          = (1 << 27),
        DMG_DIRECT                 = (1 << 28),
        DMG_BUCKSHOT               = (1 << 29),

        // Entity Flags
        FL_ONGROUND                = (1 << 0),
        FL_DUCKING                 = (1 << 1),
        FL_ANIMDUCKING             = (1 << 2),
        FL_WATERJUMP               = (1 << 3),
        FL_ONTRAIN                 = (1 << 4),
        FL_INRAIN                  = (1 << 5),
        FL_FROZEN                  = (1 << 6),
        FL_ATCONTROLS              = (1 << 7),
        FL_CLIENT                  = (1 << 8),
        FL_FAKECLIENT              = (1 << 9),
        FL_INWATER                 = (1 << 10),
        FL_FLY                     = (1 << 11),
        FL_SWIM                    = (1 << 12),
        FL_CONVEYOR                = (1 << 13),
        FL_NPC                     = (1 << 14),
        FL_GODMODE                 = (1 << 15),
        FL_NOTARGET                = (1 << 16),
        FL_AIMTARGET               = (1 << 17),
        FL_PARTIALGROUND           = (1 << 18),
        FL_STATICPROP              = (1 << 19),
        FL_GRAPHED                 = (1 << 20),
        FL_GRENADE                 = (1 << 21),
        FL_STEPMOVEMENT            = (1 << 22),
        FL_DONTTOUCH               = (1 << 23),
        FL_BASEVELOCITY            = (1 << 24),
        FL_WORLDBRUSH              = (1 << 25),
        FL_OBJECT                  = (1 << 26),
        FL_KILLME                  = (1 << 27),
        FL_ONFIRE                  = (1 << 28),
        FL_DISSOLVING              = (1 << 29),
        FL_TRANSRAGDOLL            = (1 << 30),

        // FFade
        FFADE_IN         = (1 << 0),
        FFADE_OUT        = (1 << 1),
        FFADE_MODULATE   = (1 << 2),
        FFADE_STAYOUT    = (1 << 3),
        FFADE_PURGE      = (1 << 4),
}) {
    ::WARCRAFT_CONST[key] <- value;
}

// Map content constants, also (re)applied on every load.
//
// Sounds are paths relative to dow/sound. A list plays a random entry each time
// (WARCRAFTPlayEntitySound).
local SOUNDS_SWORD_HIT  = ["m2hswordhitflesh1a.mp3", "m2hswordhitflesh1b.mp3", "m2hswordhitflesh1c.mp3"];
local SOUND_UI_BUTTON   = "g_buttonbigredcustom0.mp3";
local SOUND_ITEM_SWITCH = "fe_mmsfx_button_click.mp3"; // Shift+E ability switch on all items
local SOUND_ENERGY_HIT  = "fireballimpacta.mp3";
local SOUNDS_NECRON_ATTACK = ["skeletonmageattackb.mp3", "skeletonmageattackc.mp3"];
local SOUNDS_TWIN_LASCANNON = ["twin_linked_las_cannon_1.mp3", "twin_linked_las_cannon_2.mp3", "twin_linked_las_cannon_3.mp3",
                               "twin_linked_las_cannon_4.mp3", "twin_linked_las_cannon_5.mp3", "twin_linked_las_cannon_6.mp3"];

foreach (key, value in {
    // Terminator class sounds
    SOUND_TERMINATOR_LASER_FIRE   = SOUNDS_TWIN_LASCANNON,
    SOUND_TERMINATOR_LASER_IMPACT = SOUND_ENERGY_HIT,
    SOUND_TERMINATOR_AIM_CHARGE   = ["terminator_attack1.mp3", "terminator_attack2.mp3", "terminator_attack3.mp3"],
    SOUND_TERMINATOR_AIM_FIRE     = SOUNDS_TWIN_LASCANNON,
    SOUND_TERMINATOR_VOICE        = ["terminator_mark1.mp3", "terminator_mark2.mp3", "terminator_mark3.mp3"], // random line after a Lasercannon shot
    SOUND_TERMINATOR_SWITCH       = SOUND_ITEM_SWITCH,
    SOUND_TERMINATOR_PICKUP       = "terminator_pickup.mp3",

    // Terminator class materials
    MATERIAL_TERMINATOR_MARK      = "dow/mark_logo.vmt",   // shown above the target's enemy logo
    MATERIAL_TERMINATOR_BEAM      = "sprites/laserbeam.vmt",

    // Grey Knight class sounds
    SOUND_GREYKNIGHT_CHARGE        = "heroricleap.mp3",
    SOUND_GREYKNIGHT_CHARGE_VOICE  = ["grey_knight_charge1.mp3", "grey_knight_charge2.mp3", "grey_knight_charge3.mp3"],    // 50% after a Charge
    SOUND_GREYKNIGHT_CHARGE_HIT    = SOUNDS_SWORD_HIT,
    SOUND_GREYKNIGHT_MORTAL_STRIKE = "cleavetarget.mp3",
    SOUND_GREYKNIGHT_BATTLECRY     = ["grey_knight_battlecry1.mp3", "grey_knight_battlecry2.mp3", "grey_knight_battlecry3.mp3"], // 20% after a Mortal Strike
    SOUND_GREYKNIGHT_REND          = "rendtarget.mp3",
    SOUND_GREYKNIGHT_HIT           = SOUNDS_SWORD_HIT,
    SOUND_GREYKNIGHT_SWITCH        = SOUND_ITEM_SWITCH,
    SOUND_GREYKNIGHT_PICKUP        = "grey_knight_pickup.mp3",

    // Confessor class sounds
    SOUND_CONFESSOR_HOLY_NOVA      = "holycast.mp3",
    SOUND_CONFESSOR_HEAL           = "holylight_low_head.mp3",
    SOUND_CONFESSOR_BURN           = "immolate.mp3",
    SOUND_CONFESSOR_CHAIN_HEAL     = "greaterheal_low_base.mp3",
    SOUND_CONFESSOR_FORTITUDE      = "holyprotection.mp3",
    SOUND_CONFESSOR_HOLY_FIRE_CAST = "holycast.mp3",           // every Holy Fire cast
    SOUND_CONFESSOR_HOLY_FIRE      = "confessor_power1.mp3",   // voice line, 20% of Holy Fire casts
    SOUND_CONFESSOR_HOLY_FIRE_HIT  = SOUND_ENERGY_HIT,
    SOUND_CONFESSOR_SWITCH         = SOUND_ITEM_SWITCH,
    SOUND_CONFESSOR_PICKUP         = "confessor_pickup.mp3",

    // Confessor beam textures (stock CS:S sprites)
    MATERIAL_CONFESSOR_HEAL_BEAM   = "sprites/laserbeam.vmt",
    MATERIAL_CONFESSOR_HOLY_BEAM   = "sprites/laserbeam.vmt",
    MODEL_CONFESSOR_BUFF           = "models/dow/buff.mdl",   // "Idle", 75 frames @ 30 FPS (2.5s)

    // Khorne zombie item
    MODEL_KHORNE_AXE               = "models/dow/korn_axe.mdl",
    SOUND_KHORNE_SLASH             = "bloodlust_player_cast_head.mp3",
    SOUND_KHORNE_HIT               = SOUNDS_SWORD_HIT,
    SOUND_KHORNE_BLEED             = "rendtarget.mp3",
    SOUND_KHORNE_AXE_HIT           = "backstab_impact_chest.mp3",
    SOUND_KHORNE_AXE_FLIGHT        = "weaponloop.mp3",   // 0.25s spin loop, repeated on the axe while it flies
    SOUND_KHORNE_ENRAGE            = ["khorne_enrage1.mp3", "khorne_enrage2.mp3", "khorne_enrage3.mp3"],
    SOUND_KHORNE_SWITCH            = SOUND_ITEM_SWITCH,
    SOUND_KHORNE_PICKUP            = "khorne_pickup.mp3",

    // NPCs: hit sounds play on the CT that gets hit; attack/death sounds on the NPC.

    // Ork Choppa Boy melee NPC
    MODEL_NPC_CHOPPABOY            = "models/dow/choppaboy.mdl",
    SOUND_CHOPPABOY_ATTACK         = "felorcattackf.mp3",
    SOUND_CHOPPABOY_HIT            = SOUNDS_SWORD_HIT,
    SOUND_CHOPPABOY_DEATH          = "felorcdeathb.mp3",

    // Necron Flayed One melee NPC
    MODEL_NPC_FLAYED               = "models/dow/flayed.mdl",
    SOUND_FLAYED_ATTACK            = SOUNDS_NECRON_ATTACK,
    SOUND_FLAYED_HIT               = "daggerhitflesh.mp3",
    SOUND_FLAYED_DEATH             = "skeletonmagedeatha.mp3",

    // Necron Canoptek Wraith melee NPC
    MODEL_NPC_WRAITH               = "models/dow/wraith.mdl",
    SOUND_WRAITH_ATTACK            = SOUNDS_NECRON_ATTACK,
    SOUND_WRAITH_HIT               = "backstab_impact_chest.mp3",
    SOUND_WRAITH_DEATH             = "skeletonmagedeatha.mp3",

    // Tau Knarloc melee NPC
    MODEL_NPC_KNARLOC              = "models/dow/knarloc.mdl",
    SOUND_KNARLOC_ATTACK           = ["trexattacka.mp3", "trexattackb.mp3"],
    SOUND_KNARLOC_HIT              = SOUNDS_SWORD_HIT,
    SOUND_KNARLOC_DEATH            = "trexdeath.mp3",

    // Necron Tomb Spider ranged NPC
    MODEL_NPC_TOMB_SPIDER          = "models/dow/tomb_spider.mdl",
    SOUND_TOMB_SPIDER_DEATH        = "mtarantuladeath1a.mp3",

    // Sound level (dB) of NPC laser shots: Kroot, Nobz, Tomb Spider, Vespid, Gun Drone.
    // The default for other sounds is ~69 dB; raise this if the shots are still too quiet.
    SOUND_LEVEL_LASER              = 85,
    SOUND_LEVEL_ITEM               = 85,   // item ability sounds, as far-reaching as the NPC lasers

    // Laser shot sounds (dow/sound/plasma_rifle_1-8.mp3), one is picked at random per shot
    SOUNDS_PLASMA_RIFLE            = [
        "plasma_rifle_1.mp3", "plasma_rifle_2.mp3", "plasma_rifle_3.mp3", "plasma_rifle_4.mp3",
        "plasma_rifle_5.mp3", "plasma_rifle_6.mp3", "plasma_rifle_7.mp3", "plasma_rifle_8.mp3"
    ],

    // Ork Nobz ranged NPC (shots use SOUNDS_PLASMA_RIFLE)
    MODEL_NPC_NOBZ                 = "models/dow/nobz.mdl",
    SOUND_NOBZ_DEATH               = "felorcdeathb.mp3",

    // Ork Burna Boy flamethrower NPC
    MODEL_NPC_BURNABOY             = "models/dow/burnaboy.mdl",
    SOUND_BURNABOY_FLAME           = "immolate.mp3",
    SOUND_BURNABOY_DEATH           = "felorcdeathb.mp3",

    // Ork Grot Bomb flying kamikaze NPC (explosion must stay a single file:
    // it is played with EmitSoundEx directly)
    MODEL_NPC_GROTBOMB             = "models/dow/grotbomb.mdl",
    SOUND_GROTBOMB_ENGINE          = "fm_takeoff.mp3",
    SOUND_GROTBOMB_LOCK            = SOUND_UI_BUTTON,
    SOUND_GROTBOMB_DIVE            = "rocketmountjumpland2.mp3",  // launches into its dive
    SOUND_GROTBOMB_EXPLOSION       = "genericExplosion.mp3",

    // Tau Vespid flying ranged NPC (shots use SOUNDS_PLASMA_RIFLE)
    MODEL_NPC_VESPID               = "models/dow/vespid.mdl",
    SOUND_VESPID_DEATH             = "mtarantuladeath1a.mp3",

    // Tau Kroot melee/ranged NPC (shots use SOUNDS_PLASMA_RIFLE)
    MODEL_NPC_KROOT                = "models/dow/kroot.mdl",
    SOUND_KROOT_ATTACK             = "mgnollattack1.mp3",
    SOUND_KROOT_HIT                = "daggerhitflesh.mp3",
    SOUND_KROOT_LEAP               = "bullrush.mp3",
    SOUND_KROOT_DEATH              = "mgnolldeath1.mp3",

    // Tau Gun Drone flying ranged NPC (shots use SOUNDS_PLASMA_RIFLE)
    MODEL_NPC_DRONE                = "models/dow/drone.mdl",
    SOUND_DRONE_DEATH              = "bomb_explosionpumpkin2.mp3",

    // Cathedral defense ending (etc/cathedral_defense.nut). The door explosion
    // must stay a single file: it is played with EmitSoundEx directly.
    MODEL_BOSS_BLOODTHIRSTER       = "models/dow/bloodthirster.mdl",
    SOUND_BLOODTHIRSTER_ATTACK     = "decisivestrike.mp3",
    SOUND_BLOODTHIRSTER_DEATH      = "bloodthirster_death.mp3",
    SOUND_BLOODTHIRSTER_SPAWN      = "bloodthirster_spawn.mp3",
    SOUND_BLOODTHIRSTER_LOSE       = "bloodthirster_lose.mp3",   // follows its death
    SOUND_BLOODTHIRSTER_HP75       = "bloodthirster_75perc_hp.mp3",
    SOUND_BLOODTHIRSTER_HP50       = "bloodthirster_50perc_hp.mp3",
    SOUND_BLOODTHIRSTER_HP25       = "bloodthirster_25perc_hp.mp3",
    SOUND_CATHEDRAL_DOOR_EXPLOSION = "genericExplosion.mp3",
    SOUND_QUEST_START              = "iquestactivate.mp3",
    SOUND_PHASE1_START             = "phase1start.mp3",
    SOUND_VICTORY_HUMANS           = "pvpvictoryalliance.mp3",
    SOUND_VICTORY_ZOMBIES          = "pvpvictoryhorde.mp3",

    // Drop pods (etc/droppods.nut)
    MODEL_DROP_POD                 = "models/dow/drop_pod.mdl",
    SOUND_DROP_POD_INCOMING        = "drop_pod_land.mp3",
}) {
    ::WARCRAFT_CONST[key] <- value;
}

if (!("WARCRAFT_TEAM" in getroottable())) {
    ::WARCRAFT_TEAM <- {
        TERRORIST = 2,
        CT = 3
    };
}

