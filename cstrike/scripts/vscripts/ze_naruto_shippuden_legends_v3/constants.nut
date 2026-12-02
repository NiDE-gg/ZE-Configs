if (!("NARUTO_CONST" in getroottable())) {
    ::NARUTO_CONST <- {
        // ########################
        // ### Naruto constants ###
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
        ATTACK_COOLDOWN_SECONDS = 60.0,

        // Sound
        SOUND_VOLUME_DEFAULT = 1.0,
        SOUND_PITCH_DEFAULT = 100,
        SOUND_LEVEL_DEFAULT = 75,
        SOUND_LEVEL_GLOBAL = 0,
        SOUND_RADIUS_DEFAULT = 1024.0,

        // Asset paths
        MODEL_ITEM = "models/naruto/item.mdl",
        MODEL_CARD = "models/naruto/card.mdl",
        MODEL_KUNAI = "models/naruto/kunai.mdl",
        MODEL_ANBU = "models/naruto/player/anbu.mdl",
        MODEL_PLAYER_ASUMA = "models/naruto/player/asuma.mdl",
        MODEL_PLAYER_IRUKA = "models/naruto/player/iruka.mdl",
        MODEL_PLAYER_MEI = "models/naruto/player/mei.mdl",
        MODEL_PLAYER_JIRAIYA = "models/naruto/player/jiraiya.mdl",
        MODEL_PLAYER_MINATO = "models/naruto/player/minato.mdl",
        MODEL_PLAYER_RAIKAGE = "models/naruto/player/raikage.mdl",
        MODEL_PLAYER_SAMURAI = "models/naruto/player/samurai.mdl",
        MODEL_NPC_NINJA1 = "models/naruto/npcninja1.mdl",
        MODEL_NPC_NINJA2 = "models/naruto/npcninja2.mdl",
        MODEL_NPC_NINJA3 = "models/naruto/npcninja3.mdl",
        MODEL_NPC_NINJA5 = "models/naruto/npcninja5.mdl",
        MODEL_NPC_BOAR = "models/naruto/npcboar.mdl",
        MODEL_NPC_CENTIPEDE = "models/naruto/npccentipede.mdl",
        MODEL_NPC_MACAQUE = "models/naruto/npcmacaque.mdl",
        MODEL_MACAQUE_ROCK = "models/naruto/macaquerock.mdl",
        MODEL_TENTEN_BOMB = "models/naruto/tentenbomb.mdl",
        MATERIAL_NPC_LOGO = "naruto/npcLogo.vmt",
        MATERIAL_KAKASHI_MS = "naruto/kakashims.vmt",
        MATERIAL_SASUKE_MS = "naruto/sasukems.vmt",

        SOUND_ATTACK_HINATA = "narutov3/hinataattack.mp3",
        SOUND_ATTACK_NEJI = "narutov3/nejiattack.mp3",
        SOUND_ATTACK_SHIKAMARU = "narutov3/shikamaruattack.mp3",
        SOUND_REND_TARGET = "narutov3/rendtarget.mp3",
        SOUND_PAIN_JUMP = "narutov3/painJump.mp3",
        SOUND_PAIN_ATTACK = "narutov3/painAttack.mp3",
        SOUND_SASUKE_ATTACK = "narutov3/sasukeattack.mp3",
        SOUND_CHIDORI_NAGASHI = "narutov3/chidorinagashi.mp3",
        SOUND_TOBI_KATON = "narutov3/tobiKaton.mp3",
        SOUND_KATON_FIREBALL = "narutov3/katonfireball.mp3",
        SOUND_NINJA1_DEATH = "narutov3/ninja1death.mp3",
        SOUND_DAGGER_HIT_FLESH = "narutov3/daggerhitflesh.mp3",
        SOUND_NINJA1_ATTACK = "narutov3/ninja1attack.mp3",
        SOUND_NINJA2_DEATH = "narutov3/ninja2death.mp3",
        SOUND_UNARMED_ATTACK_SMALL = "narutov3/unarmedattacksmall.mp3",
        SOUND_NINJA2_ATTACK = "narutov3/ninja2attack.mp3",
        SOUND_NINJA3_ATTACK = "narutov3/ninja3attack.mp3",
        SOUND_NINJA3_DEATH = "narutov3/ninja3death.mp3",
        SOUND_WILD_BOAR_AGGRO = "narutov3/mwildboaraggro1.mp3",
        SOUND_HEROIC_LEAP = "narutov3/heroricleap.mp3",
        SOUND_WILD_BOAR_ATTACK = "narutov3/mwildboarattack2.mp3",
        SOUND_WILD_BOAR_DEATH = "narutov3/mwildboardeath1.mp3",
        SOUND_GORILLA_AGGRO = "narutov3/gorillaaggroa.mp3",
        SOUND_GORILLA_ATTACK = "narutov3/gorillaattackb.mp3",
        SOUND_GORILLA_DEATH = "narutov3/gorilladeatha.mp3",
        SOUND_BURROW_WORM_PRECAST = "narutov3/burrowwormprecast2.mp3",
        SOUND_GENERIC_EXPLOSION = "narutov3/genericexplosion.mp3",
        SOUND_TENTEN_SCROLL = "narutov3/tentenScroll.mp3",
        SOUND_MANGEKYO_SHARINGAN_START = "narutov3/mangekyosharinganstart.mp3",
        SOUND_MANGEKYO_SHARINGAN_END = "narutov3/mangekyosharinganend.mp3",
        SOUND_TEMARI_JUTSU = "narutov3/temarijutsu.mp3",
        SOUND_ROCKLEE_WHIRLWIND = "narutov3/rockleewhirlwind.mp3",
        SOUND_WHIRLWIND_LOOP = "narutov3/whirlwindloop.mp3",
        SOUND_SASUKE_IMPACT_EFFECT = "narutov3/sasukeImpactEffect.mp3",
        SOUND_SASUKE_AMATERASU_FIRE_EFFECT = "narutov3/sasukeAmaterasuFireEffect.mp3",
        SOUND_SASUKE_S_EFFECT = "narutov3/sasukeSEffect.mp3",
        SOUND_SASUKE_KIRIN = "narutov3/sasukeKirin.mp3",
        SOUND_SASUKE_AMATERASU = "narutov3/sasukeAmaterasu.mp3",
        SOUND_SASUKE_CM_MODE = "narutov3/sasukeCMMode.mp3",
        SOUND_SASUKE_MS_MODE = "narutov3/sasukeMSMode.mp3",
        SOUND_SASUKE_SUSANOO_START = "narutov3/sasukeSusanooStart.mp3",
        SOUND_SASUKE_S = "narutov3/sasukeS.mp3",
        SOUND_SASUKE_MS = "narutov3/sasukeMS.mp3",
        SOUND_SASUKE_RAIKA = "narutov3/sasukeRaika.mp3",
        SOUND_SASUKE_PAIN1 = "narutov3/sasukePain1.mp3",
        SOUND_SASUKE_PAIN2 = "narutov3/sasukePain2.mp3",
        SOUND_SASUKE_PAIN3 = "narutov3/sasukePain3.mp3",
        SOUND_SASUKE_INFERNO_STYLE = "narutov3/sasukeInfernoStyle.mp3",
        SOUND_SASUKE_EARTH_WOUND = "narutov3/melementalearthwoundc.mp3",
        SOUND_RAID_WARNING = "narutov3/raidwarning.mp3",

        PARTICLE_EXPLOSION_HUGE_G = "explosion_huge_g",
        PARTICLE_EXPLOSION_HUGE_H = "explosion_huge_h",
        PARTICLE_EXPLOSION_HUGE_J = "explosion_huge_j",
        PARTICLE_TEMARI_WIND = "temari_wind",
        PARTICLE_ROCKLEE_WIND = "rocklee_wind",
        PARTICLE_CHIDORI = "chidori",

        // NPC settings
        NPC_LIFETIME_SECONDS = 100.0,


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
    };
}

if (!("NARUTO_TEAM" in getroottable())) {
    ::NARUTO_TEAM <- {
        TERRORIST = 2,
        CT = 3
    };
}

if (!("NARUTO_CHAT_CASE" in getroottable())) {
    ::NARUTO_CHAT_CASE <- {
        NARUTO = "Naruto",
        NEJI = "Neji",
        HINATA = "Hinata"
    };
}

if (!("NARUTO_CHAT_TRIGGER" in getroottable())) {
    ::NARUTO_CHAT_TRIGGER <- {
        LENNY_FACE = "( ͡° ͜ʖ ͡°)"
    };
}
