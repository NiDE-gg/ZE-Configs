if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

// ─── Tuning constants ──────────────────────────────────────────────────────────
local KAMUI_LOOP_START_DELAY = 1.6; // Delay before the Kamui capture loop begins after activation.
local KAMUI_LOOP_DURATION = 2.0; // Total time that the repeated Kamui capture loop stays active.
local KAMUI_LOOP_TICK_INTERVAL = 0.1; // Interval between each Kamui capture scan while the loop is active.
local KAMUI_RETURN_AFTER_LOOP_START = 12.0; // Time after loop start before captured players are returned.
local KAMUI_HIT_RADIUS = 1500.0; // Maximum distance from the aim source where Kamui can capture targets.
local KAMUI_DOT_THRESHOLD = 0.95; // Minimum forward dot product required for a target to count as aimed at.
local KAMUI_SPRITE_MODEL = NARUTO_CONST.MATERIAL_KAKASHI_MS; // Material used for the return marker sprite.
local KAMUI_SPRITE_SCALE = 0.5; // Visual scale of the Kamui return marker sprite.
local KAMUI_SOUND_START = NARUTO_CONST.SOUND_MANGEKYO_SHARINGAN_START; // Sound played when Kamui starts.
local KAMUI_SOUND_END = NARUTO_CONST.SOUND_MANGEKYO_SHARINGAN_END; // Sound played when Kamui ends.

// ─── State ─────────────────────────────────────────────────────────────────────
local kamuiActive = false; // Tracks whether Kamui is currently active to prevent overlapping casts.
local kamuiTargets = []; // Stores captured targets and their return data.
local kakashiModel = null; // Cached Kakashi model entity used for animation control and aim fallback.
local kamuiCaster = null; // Player who activated Kamui, used for eye-position aiming when available.
local kamuiDestPos = Vector(0, 0, 0); // Destination position inside the Kamui dimension.
local kamuiLoopTicksLeft = 0; // Remaining number of loop ticks for the active Kamui scan.
local kamuiReturnAtTime = 0.0; // Absolute game time when captured targets should return.

if (!("kakashi_model" in getroottable())) {
    ::kakashi_model <- "kakashi_model";
}

// ─── Target validation ─────────────────────────────────────────────────────────
// Returns true when the candidate is a valid zombie player for the current Kamui cast.
function IsValidKamuiTarget(candidate) {
    if (!NarutoIsValidEntity(candidate)) return false;
    if (candidate.GetClassname() != "player") return false;
    if (!candidate.IsAlive()) return false;
    if (candidate.GetTeam() != NARUTO_TEAM.TERRORIST) return false;
    if (!NarutoIsValidEntity(kakashiModel)) return false;

    local aimOrigin = kakashiModel.GetOrigin();
    local aimForward = kakashiModel.GetForwardVector();
    if (NarutoIsAlivePlayer(kamuiCaster)) {
        aimOrigin = kamuiCaster.EyePosition();
        aimForward = kamuiCaster.EyeAngles().Forward();
    }

    local toPlayer = candidate.EyePosition() - aimOrigin;
    local distSqr = toPlayer.LengthSqr();

    if (distSqr > KAMUI_HIT_RADIUS * KAMUI_HIT_RADIUS) return false;
    if (distSqr < 1.0) return false;

    toPlayer.Norm();
    if (toPlayer.Dot(aimForward) < KAMUI_DOT_THRESHOLD) return false;

    return true;
}

// ─── Marker sprite ─────────────────────────────────────────────────────────────
// Spawns the marker used to remember where a captured target should return.
function SpawnKamuiMarker(pos) {
    local sprite = Entities.CreateByClassname("env_sprite_oriented");
    if (!NarutoIsValidEntity(sprite)) return null;

    sprite.SetAbsOrigin(pos + Vector(0, 0, 48));
    sprite.KeyValueFromString("model", KAMUI_SPRITE_MODEL);
    sprite.KeyValueFromFloat("scale", KAMUI_SPRITE_SCALE);
    sprite.KeyValueFromInt("spawnflags", 1);    // Start On
    sprite.KeyValueFromInt("rendermode", 1);    // Normal translucency, fixed world-size behavior
    sprite.KeyValueFromInt("renderamt", 255);
    sprite.DispatchSpawn();

    return sprite;
}

// Removes all active Kamui return marker sprites.
function KamuiCleanupMarkers() {
    foreach (entry in kamuiTargets) {
        if (NarutoIsValidEntity(entry.sprite_ent)) {
            EntFireByHandle(entry.sprite_ent, "Kill", "", 0.0, null, null);
        }
    }
}

function IsAlreadyKamuiTarget(player) {
    foreach (entry in kamuiTargets) {
        if (entry.victim == player)
            return true;
    }

    return false;
}

// Schedules one captured target to return to its saved position and eye angles.
function ScheduleKamuiReturnForTarget(victim, returnPos, returnAngles, spriteEnt = null) {
    if (!NarutoIsValidEntity(victim))
        return;

    local delay = kamuiReturnAtTime - Time();
    if (delay < 0.0)
        delay = 0.0;

    local returnCode = format("if (self.IsValid() && self.IsAlive()) { self.SetAbsOrigin(Vector(%f,%f,%f)); self.SnapEyeAngles(QAngle(%f,%f,%f)); }", returnPos.x, returnPos.y, returnPos.z, returnAngles.x, returnAngles.y, returnAngles.z);
    EntFireByHandle(victim, "RunScriptCode", returnCode, delay, null, null);

    if (NarutoIsValidEntity(spriteEnt)) {
        EntFireByHandle(spriteEnt, "Kill", "", delay, null, null);
    }
}

// ─── Phase 3: return players (t = loopStart + returnAfterLoopStart) ───────────
// Returns all currently tracked Kamui targets to their saved positions.
function KamuiReturnPlayers() {
    foreach (entry in kamuiTargets) {
        if (!NarutoIsValidEntity(entry.victim)) continue;
        if (entry.victim.GetClassname() != "player") continue;
        if (!entry.victim.IsAlive()) continue;

        entry.victim.SetAbsOrigin(entry.return_pos);
        if ("return_ang" in entry) {
            entry.victim.SnapEyeAngles(entry.return_ang);
        }
    }

    KamuiCleanupMarkers();
    kamuiTargets = [];
    kamuiActive  = false;
    kamuiLoopTicksLeft = 0;
}

// ─── Phase 2: dimension ends (t = loopStart + loopDuration) ──────────────────
// Plays the global sound that indicates the Kamui dimension effect has ended.
function KamuiDimensionEnd() {
    EmitSoundEx({
        sound_name = KAMUI_SOUND_END,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });
}

// Performs one Kamui scan tick and teleports newly found valid targets.
function KamuiLoopTick() {
    if (!kamuiActive || kamuiLoopTicksLeft <= 0)
        return;

    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!IsValidKamuiTarget(player)) continue;
        if (IsAlreadyKamuiTarget(player)) continue;

        local returnPos = player.GetOrigin();
        local returnAng = player.EyeAngles();
        local sprite    = SpawnKamuiMarker(returnPos);

        kamuiTargets.append({
            victim     = player,
            return_pos = returnPos,
            return_ang = returnAng,
            sprite_ent = sprite
        });

        if ("NarutoInterruptTobiAttack" in getroottable()) {
            NarutoInterruptTobiAttack(player);
        }
        if ("NarutoInterruptPainAttack" in getroottable()) {
            NarutoInterruptPainAttack(player);
        }
        if ("NarutoInterruptSasukeAttack" in getroottable()) {
            NarutoInterruptSasukeAttack(player);
        }

        ScheduleKamuiReturnForTarget(player, returnPos, returnAng, sprite);
        player.SetAbsOrigin(kamuiDestPos);
    }

    kamuiLoopTicksLeft -= 1;
    if (kamuiLoopTicksLeft > 0) {
        EntFireByHandle(self, "RunScriptCode", "KamuiLoopTick()", KAMUI_LOOP_TICK_INTERVAL, null, null);
    }
}

// ─── Phase 1: hyperLoop starts, begin repeated captures during loop ───────────
    // Resolves the Kamui destination and starts the repeated capture loop.
function KamuiChannelComplete() {
    local destEnt = Entities.FindByName(null, "kamuiDimension");
    if (!NarutoIsValidEntity(destEnt)) {
        printl("[KAKASHI] ERROR: kamuiDimension entity not found, aborting Kamui");
        kamuiActive = false;
        return;
    }

    kamuiDestPos = destEnt.GetOrigin();
    kamuiLoopTicksLeft = (KAMUI_LOOP_DURATION / KAMUI_LOOP_TICK_INTERVAL).tointeger();
    if (kamuiLoopTicksLeft <= 0)
        kamuiLoopTicksLeft = 1;

    KamuiLoopTick();
}

// ─── Animation steps (scheduled separately from game logic) ──────────────────
// Plays the ending animation sequence for Kakashi after Kamui finishes.
function KamuiPlayEnd() {
    EntFireByHandle(kakashiModel, "SetBodyGroup", "2", 0.0, null, null);
    NarutoSetAnimation(kakashiModel, "hyperEnd", "hyperEnd");
    EntFireByHandle(kakashiModel, "RunScriptCode", "ResumeAnimationTransition()", 1.3, null, null);
}

// ─── Entry point ───────────────────────────────────────────────────────────────
// Activates Kakashi's Mangekyo Sharingan Kamui ability.
function ActivateMsKamui(modelRef = null) {
    if (kamuiActive) return;

    kamuiActive   = true;
    kamuiTargets  = [];
    kamuiCaster   = NarutoIsAlivePlayer(activator) ? activator : null;
    kakashiModel  = NarutoResolveModelEntity(activator, modelRef, "kakashi_model");

    if (!NarutoIsValidEntity(kakashiModel)) {
        kamuiActive = false;
        printl("[KAKASHI] ERROR: could not resolve Kakashi model (expected targetname kakashi_model)");
        return;
    }

    EntFireByHandle(kakashiModel, "RunScriptCode", "StopAnimationTransition()", 0.0, null, null);
    EntFireByHandle(kakashiModel, "SetBodyGroup", "1", 0.0, null, null);
    NarutoSetAnimation(kakashiModel, "hyperStart", "hyperLoop");

    EmitSoundEx({
        sound_name = KAMUI_SOUND_START,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });
    

    local kamuiEndSoundDelay = KAMUI_LOOP_START_DELAY + KAMUI_RETURN_AFTER_LOOP_START - 1.0;
    if (kamuiEndSoundDelay < 0.0)
        kamuiEndSoundDelay = 0.0;

    kamuiReturnAtTime = Time() + KAMUI_LOOP_START_DELAY + KAMUI_RETURN_AFTER_LOOP_START;

    EntFireByHandle(self, "RunScriptCode", "KamuiPlayEnd()", KAMUI_LOOP_START_DELAY + KAMUI_LOOP_DURATION, null, null);
    EntFireByHandle(self, "RunScriptCode", "KamuiDimensionEnd()", kamuiEndSoundDelay, null, null);
    EntFireByHandle(self, "RunScriptCode", "KamuiChannelComplete()", KAMUI_LOOP_START_DELAY, null, null);
    EntFireByHandle(self, "RunScriptCode", "KamuiReturnPlayers()", KAMUI_LOOP_START_DELAY + KAMUI_RETURN_AFTER_LOOP_START, null, null);
}
