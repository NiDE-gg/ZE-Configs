// mimic.nut - Mimic: NPC settings

DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "mimic_";
HULL_MINS            = Vector(-20, -20, 24);
HULL_MAXS            = Vector(20, 20, 80);
RADIUS               = 20.0;
BODY_HALF            = 0.0;
CHASE_SPEED          = 210.0;
STOP_RADIUS          = 27.0;
RESUME_RADIUS        = 41.0;
AGGRO_RADIUS         = 1200.0;
ENCIRCLE_RADIUS      = 27.0;
ANIM_IDLE            = "Idle";
ANIM_RUN             = "RunF";
ANIM_WALK            = "WalkF";
ANIM_DEATH           = "Death";
STUN_ANIM            = "";
SPAWN_ANIM           = "WakeUp";
SPAWN_TIME           = 4.5;
DEATH_SOUND          = "m4dara/npc/mimic_die_sound.mp3";
