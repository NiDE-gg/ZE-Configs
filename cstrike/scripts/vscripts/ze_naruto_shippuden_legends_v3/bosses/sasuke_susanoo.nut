if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

const BOSS_NAME = "sasuke_susanoo"; // Script identifier used by debug output.
const ATTACK_INTERVAL = 8.0; // Delay between each boss attack tick.
const BOSS_START_DELAY = 4.0; // Intro delay before first attack and enrage timer starts.
const TOTAL_ATTACK_CASES = 6; // Total number of selectable attack cases.
const FOCUS_TICK_INTERVAL = 0.1; // Think interval while rotating toward a focused target.
const SUPERATTACK_LOCKOUT_MOVES = 2; // Number of moves to lock out super attacks after one is used.
const ENRAGE_ATTACK_MOVE_INDEX = 22; // Attack count index where slash enrage phase begins.
local ENRAGE_DURATION = (ENRAGE_ATTACK_MOVE_INDEX * ATTACK_INTERVAL) + BOSS_START_DELAY; // Total time before timeout enrage resolves the fight.

const BLADE_HURT_TARGETNAME = "l4_susano_blade_hurt"; // Blade damage trigger entity name.
const MIRROR_RELAY_TARGETNAME = "l4_mirror_relay"; // Reflect relay entity name used by guard.

local CASE3_SPRITE_MATERIAL = NARUTO_CONST.MATERIAL_SASUKE_MS; // Material used for Mangekyo warning sprites.
const CASE3_SPRITE_SCALE = 0.5; // Visual scale for Mangekyo warning sprites.
const CASE3_LOOP_TICK_INTERVAL = 0.1; // Tick rate for Mangekyo gaze damage loop.
const CASE3_LOOP_DURATION = 3.0; // Total duration of the Mangekyo active phase.
const CASE3_DAMAGE = 1000; // Damage per tick to CTs looking at the boss.
const CASE3_DOT_THRESHOLD = 0.8; // Dot threshold for deciding whether a player is looking at boss.
const CASE3_HIT_RADIUS = 5000.0; // Maximum range for Mangekyo gaze checks.
const CASE4_LOOP_DURATION = 4.0; // Duration of active Amaterasu area damage.
const CASE4_INIT_X = -5429.0; // Default X reset position for Amaterasu map entities.
const CASE4_INIT_Y = 5095.0; // Default Y reset position for Amaterasu map entities.
const AMATERASU_PARTICLE_TARGETNAME = "l4_amaterasu_particle"; // Particle entity name for Amaterasu effect.
const AMATERASU_MODEL_TARGETNAME = "l4_amaterasu_model"; // Visual model entity name for Amaterasu marker.
const AMATERASU_HURT_TARGETNAME = "l4_amaterasu_hurt"; // Hurt trigger entity name for Amaterasu area.
const CASE5_INIT_X = -5440.0; // Default X reset position for arrow target/arrow models.
const CASE5_INIT_Y = 4064.0; // Default Y reset position for arrow target/arrow models.
const CASE5_IMPACT_RADIUS = 550.0; // Arrow explosion radius used for CT hit checks.
const CASE5_IMPACT_DAMAGE = 350; // Base arrow impact damage at center.
const CASE5_IMPACT_FORCE_XY = 800.0; // Max horizontal push at edge of arrow impact.
const CASE5_IMPACT_FORCE_Z = 550.0; // Vertical push at edge of arrow impact.
const CASE5_IMPACT_FORCE_Z_CENTER = 1000.0; // Vertical launch at center of arrow impact.
const CASE6_HIT_RADIUS = 5000.0; // Radius for slam shockwave victim checks.
const CASE6_DAMAGE = 25; // Damage dealt by slam shockwave.
const CASE6_KNOCKBACK_XY = 500.0; // Horizontal knockback applied by slam.
const CASE6_KNOCKBACK_Z = 700.0; // Vertical knockback applied by slam.
const ARROWTARGET_MODEL_TARGETNAME = "l4_arrowtarget_model"; // Entity name of arrow target marker model.
const ARROW_MODEL_TARGETNAME = "l4_arrow_model"; // Entity name of fired arrow model.

local bossRunning = false; // True while the boss controller is actively cycling attacks.
local attackCycleId = 0; // Monotonic token used to invalidate previous scheduled attack loops.
local nextAttackCase = 1; // Next deterministic attack case index for the non-random opener cycle.
local focusedTarget = null; // Current target entity used by rotate/focus based attacks.
local focusTracking = false; // True while focus tracking think loop is active.
local focusTrackingEndTime = 0.0; // Absolute time when current focus tracking should stop.
local focusTrackingId = 0; // Token used to invalidate old focus tracking loops.
local case3LoopActive = false; // True while Mangekyo gaze loop is running.
local case3LoopTicksLeft = 0; // Remaining ticks for the Mangekyo gaze loop.
local case3SpawnedPlayers = {}; // Player handle cache to avoid duplicate case 3 warning sprite spawns.
local case3SpawnedSprites = []; // Sprite entity list for case 3 cleanup.
local case4LoopActive = false; // True while Amaterasu area damage loop is active.
local case5Target = null; // Locked player target for the arrow attack sequence.
local case5LockedX = CASE5_INIT_X; // Stored X coordinate for current arrow target marker.
local case5LockedY = CASE5_INIT_Y; // Stored Y coordinate for current arrow target marker.
local superAttackMovesRemaining = 0; // Number of upcoming moves where super attacks are locked out.
local lastExecutedCase = 0; // Last executed case index to prevent undesirable repeat patterns.
local enragePhaseActive = false; // True once timeout enrage logic has entered active phase.
local enrageTimeoutReached = false; // True after the enrage timer reaches its hard timeout.
local elapsedAttackMoves = 0; // Number of attack moves completed since start.
local enrageHurtInterval = 1.0; // Tick interval for enrage damage-over-time pulses.
local enrageHurtDurationSeconds = 30; // Total duration of enrage damage-over-time pulses.
local enrageHurtLoopId = 0; // Token used to invalidate stale enrage hurt loops.
local endingTickInterval = 0.2; // Tick interval for ending-state enforcement loop.
local endingActive = false; // True while ending-state combat restrictions are active.
local endingLoopId = 0; // Token used to invalidate stale ending-state loops.

// Returns one random alive CT player, or null when no valid CTs are alive.
function PickRandomAliveCT() {
    local candidates = [];

    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        candidates.append(player);
    }

    if (candidates.len() == 0) {
        return null;
    }

    return candidates[RandomInt(0, candidates.len() - 1)];
}

function IsTerroristPlayer(player) {
    return NarutoIsValidEntity(player) && player.GetTeam() == NARUTO_TEAM.TERRORIST;
}

// Toggles direct damage reception for a player by writing m_takedamage.
function SetPlayerDamageImmune(player, immune) {
    if (!NarutoIsValidEntity(player)) {
        return;
    }

    NetProps.SetPropInt(player, "m_takedamage", immune ? 0 : 2);
}

// Blocks or restores player attacks by pushing next-attack timestamps.
function SetPlayerAttackBlocked(player, blocked) {
    if (!NarutoIsAlivePlayer(player)) {
        return;
    }

    local attackTime = blocked ? (Time() + endingTickInterval + 0.2) : Time();
    NetProps.SetPropFloat(player, "m_flNextAttack", attackTime);

    local weapon = NetProps.GetPropEntity(player, "m_hActiveWeapon");
    if (NarutoIsValidEntity(weapon)) {
        NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", attackTime);
        NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", attackTime);
    }
}

// Clears all temporary ending combat locks from every player.
function ReleaseEndingControl() {
    endingActive = false;
    endingLoopId += 1;

    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!NarutoIsValidEntity(player)) {
            continue;
        }

        SetPlayerAttackBlocked(player, false);
        SetPlayerDamageImmune(player, false);
    }
}

// Applies the ending state where Ts are vulnerable and CTs are damage immune.
function ApplySusanooEndingCombatState() {
    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!NarutoIsAlivePlayer(player)) {
            continue;
        }

        if (IsTerroristPlayer(player)) {
            player.SetHealth(10);
            SetPlayerAttackBlocked(player, true);
            SetPlayerDamageImmune(player, false);
            continue;
        }

        if (NarutoIsCT(player)) {
            SetPlayerAttackBlocked(player, false);
            SetPlayerDamageImmune(player, true);
        }
    }
}

// Keeps the ending combat state enforced until the ending loop is cancelled.
function SusanooEndingThink(loopId) {
    if (!endingActive || loopId != endingLoopId) {
        return;
    }

    ApplySusanooEndingCombatState();

    EntFireByHandle(self, "RunScriptCode", format("SusanooEndingThink(%d)", loopId), endingTickInterval, null, null);
}

// Stops the boss and starts the ending combat-state loop.
function SusanooEnding() {
    StopBoss();

    endingActive = true;
    endingLoopId += 1;

    EntFireByHandle(self, "Disable", "", 0.0, null, null);

    ApplySusanooEndingCombatState();
    EntFireByHandle(self, "RunScriptCode", format("SusanooEndingThink(%d)", endingLoopId), endingTickInterval, null, null);
}

// Sets the current target used by focus-based boss attacks.
function SetFocusTarget(target) {
    focusedTarget = target;
}

// Returns the currently selected focus target entity.
function GetFocusTarget() {
    return focusedTarget;
}

// Rotates the boss to face the currently selected focus target.
function FaceFocusTarget() {
    local target = focusedTarget;
    if (!NarutoIsValidEntity(target) || !target.IsAlive() || !NarutoIsValidEntity(self)) {
        return;
    }

    local faceDir = target.GetOrigin() - self.GetOrigin();
    faceDir.z = 0.0;
    if (faceDir.LengthSqr() <= 0.01) {
        return;
    }

    faceDir.Norm();
    local yaw = atan2(faceDir.y, faceDir.x) * (180.0 / PI);
    local oldAngles = self.GetAbsAngles();
    self.SetAbsAngles(QAngle(oldAngles.x, yaw, oldAngles.z));
}

// Cancels the active focus tracking loop and invalidates pending callbacks.
function StopFocusTracking() {
    focusTracking = false;
    focusTrackingId += 1;
}

// Tracks focus rotation at a fixed interval while the tracking window is active.
function FocusThink(trackingId) {
    if (!focusTracking || trackingId != focusTrackingId) {
        return;
    }

    if (Time() >= focusTrackingEndTime) {
        StopFocusTracking();
        return;
    }

    FaceFocusTarget();
    EntFireByHandle(self, "RunScriptCode", format("FocusThink(%d)", trackingId), FOCUS_TICK_INTERVAL, null, null);
}

// Starts focus tracking for the provided duration.
function StartFocusTracking(duration) {
    if (!NarutoIsValidEntity(focusedTarget) || !focusedTarget.IsAlive()) {
        return false;
    }

    focusTrackingId += 1;
    focusTracking = true;
    focusTrackingEndTime = Time() + duration;

    // Rotate immediately on start, then keep updating while tracking.
    FaceFocusTarget();
    EntFireByHandle(self, "RunScriptCode", format("FocusThink(%d)", focusTrackingId), FOCUS_TICK_INTERVAL, null, null);
    return true;
}

// Enables or disables only the Susanoo blade hurt show prop.
function SetBladeShowEnabled(enabled) {
    local bladeShow = Entities.FindByName(null, "l4_susano_blade_hurt_show");
    if (!NarutoIsValidEntity(bladeShow)) {
        return;
    }

    EntFireByHandle(bladeShow, enabled ? "Enable" : "Disable", "", 0.0, null, null);
}

// Enables or disables the Susanoo blade hurt trigger and the visible blade prop.
function SetBladeHurtEnabled(enabled) {
    local bladeHurt = Entities.FindByName(null, BLADE_HURT_TARGETNAME);
    if (NarutoIsValidEntity(bladeHurt)) {
        EntFireByHandle(bladeHurt, enabled ? "Enable" : "Disable", "", 0.0, null, null);
    }

    SetBladeShowEnabled(enabled);
}

// Returns true when a CT is looking toward the boss within the Sharingan cone/range.
function IsPlayerWatchingBoss(player) {
    if (!NarutoIsValidEntity(player) || !NarutoIsValidEntity(self)) return false;
    if (!player.IsAlive() || !NarutoIsCT(player)) return false;

    local toBoss = self.GetOrigin() - player.GetOrigin();
    toBoss.z = 0.0;
    local distSqr = toBoss.LengthSqr();

    if (distSqr > CASE3_HIT_RADIUS * CASE3_HIT_RADIUS) return false;
    if (distSqr < 1.0) return false;

    local lookDir = player.EyeAngles().Forward();
    lookDir.z = 0.0;
    if (lookDir.LengthSqr() < 0.0001) return false;

    toBoss.Norm();
    lookDir.Norm();
    if (toBoss.Dot(lookDir) < CASE3_DOT_THRESHOLD) return false;

    return true;
}

// Spawns the temporary Mangekyo hit sprite above a player's position.
function SpawnCase3Sprite(pos) {
    local sprite = Entities.CreateByClassname("env_sprite_oriented");
    if (!NarutoIsValidEntity(sprite)) return null;

    sprite.SetAbsOrigin(pos + Vector(0, 0, 48));
    sprite.KeyValueFromString("model", CASE3_SPRITE_MATERIAL);
    sprite.KeyValueFromFloat("scale", CASE3_SPRITE_SCALE);
    sprite.KeyValueFromInt("spawnflags", 1);
    sprite.KeyValueFromInt("rendermode", 1);
    sprite.KeyValueFromInt("renderamt", 255);
    sprite.DispatchSpawn();

    // Schedule cleanup after 6 seconds
    case3SpawnedSprites.append(sprite);
    EntFireByHandle(sprite, "Kill", "", 6.0, null, null);

    return sprite;
}

// Updates the visual skin index for the Amaterasu map model.
function SetAmaterasuModelSkin(skinId) {
    local model = Entities.FindByName(null, AMATERASU_MODEL_TARGETNAME);
    if (!NarutoIsValidEntity(model)) {
        return;
    }

    EntFireByHandle(model, "Skin", "" + skinId, 0.0, null, null);
}

// Enables or disables the Amaterasu hurt trigger.
function SetAmaterasuHurtEnabled(enabled) {
    local hurt = Entities.FindByName(null, AMATERASU_HURT_TARGETNAME);
    if (!NarutoIsValidEntity(hurt)) {
        return;
    }

    EntFireByHandle(hurt, enabled ? "Enable" : "Disable", "", 0.0, null, null);
}

// Starts or stops the Amaterasu particle effect entity.
function SetAmaterasuParticleEnabled(enabled) {
    local particle = Entities.FindByName(null, AMATERASU_PARTICLE_TARGETNAME);
    if (!NarutoIsValidEntity(particle)) {
        return;
    }

    EntFireByHandle(particle, enabled ? "Start" : "Stop", "", 0.0, null, null);
}

// Moves the Amaterasu particle entity in XY while preserving its Z value.
function SetAmaterasuParticleXY(x, y) {
    local particle = Entities.FindByName(null, AMATERASU_PARTICLE_TARGETNAME);
    if (!NarutoIsValidEntity(particle)) {
        return;
    }

    local origin = particle.GetOrigin();
    particle.SetAbsOrigin(Vector(x, y, origin.z));
}

// Returns all Amaterasu entities/state back to their idle defaults.
function ResetAmaterasuState() {
    case4LoopActive = false;
    SetAmaterasuParticleEnabled(false);
    SetAmaterasuHurtEnabled(false);
    SetAmaterasuModelSkin(1);
    SetAmaterasuParticleXY(CASE4_INIT_X, CASE4_INIT_Y);
}

// Moves the arrow target indicator model in XY while preserving its Z value.
function SetArrowTargetXY(x, y) {
    local model = Entities.FindByName(null, ARROWTARGET_MODEL_TARGETNAME);
    if (!NarutoIsValidEntity(model)) {
        return;
    }

    local origin = model.GetOrigin();
    model.SetAbsOrigin(Vector(x, y, origin.z));
}

// Moves the fired arrow model in XY while preserving its Z value.
function SetArrowXY(x, y) {
    local model = Entities.FindByName(null, ARROW_MODEL_TARGETNAME);
    if (!NarutoIsValidEntity(model)) {
        return;
    }

    local origin = model.GetOrigin();
    model.SetAbsOrigin(Vector(x, y, origin.z));
}

// Rotates the arrow model yaw while preserving current pitch/roll.
function SetArrowYaw(yaw) {
    local model = Entities.FindByName(null, ARROW_MODEL_TARGETNAME);
    if (!NarutoIsValidEntity(model)) {
        return;
    }

    local angles = model.GetAbsAngles();
    model.SetAbsAngles(QAngle(angles.x, yaw, angles.z));
}

// Restores arrow targeting state and models to their idle map positions.
function ResetArrowState() {
    case5Target = null;
    case5LockedX = CASE5_INIT_X;
    case5LockedY = CASE5_INIT_Y;
    SetArrowTargetXY(CASE5_INIT_X, CASE5_INIT_Y);
    SetArrowXY(CASE5_INIT_X, CASE5_INIT_Y);
}

// Applies radial damage and knockback to CTs at the locked arrow impact point.
function DealArrowImpactDamage() {
    local arrow = Entities.FindByName(null, ARROW_MODEL_TARGETNAME);
    local impactOrigin = NarutoIsValidEntity(arrow) ? arrow.GetOrigin() : Vector(case5LockedX, case5LockedY, self.GetOrigin().z);
    local impactDir = self.GetForwardVector();

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", impactOrigin, CASE5_IMPACT_RADIUS); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        // Flat 2D distance from impact centre (0 = direct hit, 1 = at the radius edge)
        local toPlayer = player.GetOrigin() - impactOrigin;
        local dist2d = Vector(toPlayer.x, toPlayer.y, 0.0).Length();
        local distRatio = dist2d / CASE5_IMPACT_RADIUS;
        if (distRatio > 1.0) distRatio = 1.0;

        // Damage: 2x steeper falloff than before; center stays lethal, edge drops to near-zero.
        local damageScale = 1.0 - distRatio * (0.8 * 2.0);
        if (damageScale < 0.0) {
            damageScale = 0.0;
        }
        local actualDamage = (CASE5_IMPACT_DAMAGE * damageScale).tointeger();

        // XY force: zero at centre (pure vertical launch), full at edge
        local actualForceXy = CASE5_IMPACT_FORCE_XY * distRatio;

        // Z force: maximum at centre (launched straight up), blends to base value at edge
        local actualForceZ = CASE5_IMPACT_FORCE_Z_CENTER + (CASE5_IMPACT_FORCE_Z - CASE5_IMPACT_FORCE_Z_CENTER) * distRatio;

        local pushDir = Vector(toPlayer.x, toPlayer.y, 0.0);
        if (pushDir.LengthSqr() > 0.01) {
            pushDir.Norm();
        } else {
            pushDir = impactDir;
        }

        player.TakeDamage(actualDamage, NARUTO_CONST.DMG_GENERIC, self);
        player.SetAbsVelocity(Vector(pushDir.x * actualForceXy, pushDir.y * actualForceXy, actualForceZ));
    }
}

// Executes slam damage, random launch direction, and forced view turn on nearby CTs.
function AttackCaseSlamSlam(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_EARTH_WOUND);

    local slamOrigin = self.GetOrigin();
    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", slamOrigin, CASE6_HIT_RADIUS); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        local pushDir = Vector(RandomFloat(-1.0, 1.0), RandomFloat(-1.0, 1.0), 0.0);
        if (pushDir.LengthSqr() <= 0.01) {
            pushDir = Vector(1.0, 0.0, 0.0);
        }
        else {
            pushDir.Norm();
        }

        local yaw = atan2(pushDir.y, pushDir.x) * (180.0 / PI);
        local eyeAngles = player.EyeAngles();
        player.SnapEyeAngles(QAngle(eyeAngles.x, yaw, eyeAngles.z));
        player.SetAbsVelocity(Vector(pushDir.x * CASE6_KNOCKBACK_XY, pushDir.y * CASE6_KNOCKBACK_XY, CASE6_KNOCKBACK_Z));
        player.TakeDamage(CASE6_DAMAGE, NARUTO_CONST.DMG_GENERIC, self);
    }
}

// Plays slash animation flow and times blade-enable/bodygroup transitions.
function AttackCaseSlashPlayAnimation(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    local curAngles = self.GetAbsAngles();
    self.SetAbsAngles(QAngle(curAngles.x, curAngles.y - 2.0, curAngles.z));

    EntFireByHandle(self, "SetBodyGroup", "1", 0.0, null, null);
    NarutoSetAnimation(self, "attack", "stand");
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseSlashEnableBlade(%d)", cycleId), 0.65, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseSlashResetBodygroup(%d)", cycleId), 2.1, null, null);
}

function AttackCaseSlashEnableBlade(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    SetBladeHurtEnabled(true);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseSlashDisableBlade(%d)", cycleId), 1.0, null, null);
}

function AttackCaseSlashDisableBlade(cycleId) {
    if (cycleId != attackCycleId) {
        return;
    }

    SetBladeHurtEnabled(false);
}

function AttackCaseSlashResetBodygroup(cycleId) {
    if (cycleId != attackCycleId) {
        return;
    }

    EntFireByHandle(self, "SetBodyGroup", "2", 0.0, null, null);
}

// Triggers the guard reflect relay and schedules guard exit animation.
function AttackCaseGuardStartReflect(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    local mirrorRelay = Entities.FindByName(null, MIRROR_RELAY_TARGETNAME);
    if (NarutoIsValidEntity(mirrorRelay)) {
        EntFireByHandle(mirrorRelay, "Trigger", "", 0.0, null, null);
    }
    else {
        BossDebug("AttackCaseGuard: mirror relay not found: " + MIRROR_RELAY_TARGETNAME);
    }

    EntFireByHandle(self, "RunScriptCode", format("AttackCaseGuardEndReflect(%d)", cycleId), 4.0, null, null);
}

function AttackCaseGuardEndReflect(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    NarutoSetAnimation(self, "guardEnd", "stand");
}

// Repeatedly damages CTs who keep looking at Susanoo during Mangekyo phase.
function AttackCaseMangekyoSharinganLoopTick(cycleId) {
    if (!bossRunning || !case3LoopActive || cycleId != attackCycleId) {
        case3LoopActive = false;
        case3LoopTicksLeft = 0;
        return;
    }

    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!IsPlayerWatchingBoss(player)) continue;

        // Deal damage
        player.TakeDamage(CASE3_DAMAGE, NARUTO_CONST.DMG_GENERIC, self);

        // Spawn sprite only once per player per attack
        if (!(player.GetEntityIndex() in case3SpawnedPlayers)) {
            SpawnCase3Sprite(player.GetOrigin());
            case3SpawnedPlayers[player.GetEntityIndex()] <- true;
        }
    }

    case3LoopTicksLeft -= 1;
    if (case3LoopTicksLeft > 0) {
        EntFireByHandle(self, "RunScriptCode", format("AttackCaseMangekyoSharinganLoopTick(%d)", cycleId), CASE3_LOOP_TICK_INTERVAL, null, null);
    } else {
        case3LoopActive = false;
        case3SpawnedPlayers.clear();  // Reset player tracking
        case3SpawnedSprites.clear();  // Clear sprite list
        EntFireByHandle(self, "RunScriptCode", format("AttackCaseMangekyoSharinganPlayEnd(%d)", cycleId), 0.0, null, null);
    }
}

// Plays the Mangekyo startup animation before the gaze damage window opens.
function AttackCaseMangekyoSharinganPlayAnimation(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    NarutoSetAnimation(self, "hyperStart", "hyperLoop");
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseMangekyoSharinganStartLoop(%d)", cycleId), 1.0, null, null);
}

// Starts the active Mangekyo loop and computes tick count from duration.
function AttackCaseMangekyoSharinganStartLoop(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    ClientPrintSafe(null, "^FF0000[ Susanoo ] Mangekyo Sharingan is active. ^00FF00Look away now.");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_S_EFFECT);

    case3LoopActive = true;
    case3LoopTicksLeft = (CASE3_LOOP_DURATION / CASE3_LOOP_TICK_INTERVAL).tointeger();
    if (case3LoopTicksLeft <= 0) {
        case3LoopTicksLeft = 1;
    }

    AttackCaseMangekyoSharinganLoopTick(cycleId);
}

// Ends the Mangekyo phase, clears loop state, and restores idle animation.
function AttackCaseMangekyoSharinganPlayEnd(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    case3LoopActive = false;
    ClientPrintSafe(null, "^00FF00[ Susanoo ] Mangekyo Sharingan ended. You can look back at the boss.");
    NarutoSetAnimation(self, "hyperEnd", "stand");
}

// Starts Amaterasu casting animation before the active damage loop begins.
function AttackCaseAmaterasuPlayAnimation(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    NarutoSetAnimation(self, "hyperStart", "hyperLoop");
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseAmaterasuStartLoop(%d)", cycleId), 1.0, null, null);
}

// Enables Amaterasu hurt/particle entities for the configured loop duration.
function AttackCaseAmaterasuStartLoop(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    case4LoopActive = true;
    SetAmaterasuParticleEnabled(true);
    SetAmaterasuModelSkin(0);
    SetAmaterasuHurtEnabled(true);
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_S_EFFECT);

    EntFireByHandle(self, "RunScriptCode", format("AttackCaseAmaterasuEndLoop(%d)", cycleId), CASE4_LOOP_DURATION, null, null);
}

// Ends the Amaterasu loop, resets map state, and returns to idle animation.
function AttackCaseAmaterasuEndLoop(cycleId) {
    if (cycleId != attackCycleId) {
        return;
    }

    ResetAmaterasuState();
    if (!bossRunning) {
        return;
    }

    NarutoSetAnimation(self, "hyperEnd", "stand");
}

// Picks a CT focus target to drive the arrow aim phase.
function AttackCaseShootStartFocus(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    local target = PickRandomAliveCT();
    if (!NarutoIsValidEntity(target)) {
        BossDebug("AttackCaseShoot skipped focus: no CT target");
        return;
    }

    case5Target = target;
    local targetOrigin = target.GetOrigin();
    case5LockedX = targetOrigin.x;
    case5LockedY = targetOrigin.y;

    SetFocusTarget(target);
    StartFocusTracking(2.0);
}

// Freezes the arrow target location after the focus lock window ends.
function AttackCaseShootLockTarget(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    StopFocusTracking();

    if (NarutoIsValidEntity(case5Target) && case5Target.IsAlive()) {
        local targetOrigin = case5Target.GetOrigin();
        case5LockedX = targetOrigin.x;
        case5LockedY = targetOrigin.y;
    }

    SetArrowTargetXY(case5LockedX, case5LockedY);
}

// Fires the arrow at the locked coordinates and applies impact damage.
function AttackCaseShootFireArrow(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    NarutoSetAnimation(self, "shootEnd", "stand");
    SetArrowXY(case5LockedX, case5LockedY);
    SetArrowYaw(self.GetAbsAngles().y);
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_IMPACT_EFFECT);
    DealArrowImpactDamage();
}

// Restores the arrow target indicator model to its idle map position.
function AttackCaseShootResetArrowTarget(cycleId) {
    if (cycleId != attackCycleId) {
        return;
    }

    SetArrowTargetXY(CASE5_INIT_X, CASE5_INIT_Y);
}

// Restores the fired arrow model to idle state after the arrow sequence completes.
function AttackCaseShootResetArrow(cycleId) {
    if (cycleId != attackCycleId) {
        return;
    }

    SetArrowXY(CASE5_INIT_X, CASE5_INIT_Y);
    case5Target = null;
}

// Prints the boss warning and counterplay hint for the next mechanic.
function AnnounceAttackHint(attackName, warningText, counterText) {
    ClientPrintSafe(null, "^FF0000[ Susanoo ] " + attackName + ": " + warningText);
    ClientPrintSafe(null, "^00FF00[ Counter ] " + counterText);
}

// Announces enrage countdown warnings and plays the raid warning cue.
function AnnounceEnrageWarning(secondsLeft) {
    local suffix = (secondsLeft == 1) ? " second" : " seconds";
    ClientPrintSafe(null, "^FF0000[ RAID WARNING ] ^FF6666Susanoo enrage in " + secondsLeft + suffix + "!");
    PlayBossSound(NARUTO_CONST.SOUND_RAID_WARNING);
}

// Instantly kills every alive CT, used by the enrage execution loop.
function KillAllAliveCTs() {
    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        player.TakeDamage(999999, NARUTO_CONST.DMG_GENERIC, self);
    }
}

// Plays one timed enrage countdown warning if the current cycle is still valid.
function EnrageWarningAt(cycleId, secondsLeft) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    AnnounceEnrageWarning(secondsLeft);
}

// Switches Susanoo into the enrage slash loop animation state.
function StartEnrageAttack(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    enragePhaseActive = true;
    NarutoSetAnimation(self, "slashStart", "slashLoop");
}

// Marks enrage timeout completion and forces immediate boss shutdown flow.
function EnrageTimeout(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    enrageTimeoutReached = true;
    StopBoss();
}

// Applies repeated enrage kill ticks for a fixed number of iterations.
function EnrageHurtTick(loopId, ticksLeft) {
    if (loopId != enrageHurtLoopId || ticksLeft <= 0) {
        return;
    }

    KillAllAliveCTs();

    if (ticksLeft > 1) {
        EntFireByHandle(self, "RunScriptCode", format("EnrageHurtTick(%d, %d)", loopId, ticksLeft - 1), enrageHurtInterval, null, null);
    }
}

// Schedules all timed enrage warning messages and the final timeout callback.
function StartEnrageTimer(cycleId) {
    if (!bossRunning || cycleId != attackCycleId) {
        return;
    }

    // Countdown starts after the 4-second intro delay.
    AnnounceEnrageWarning(180);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 120)", cycleId), 60.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 60)", cycleId), 120.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 30)", cycleId), 150.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 15)", cycleId), 165.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 10)", cycleId), 170.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 5)", cycleId), 175.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 4)", cycleId), 176.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 3)", cycleId), 177.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 2)", cycleId), 178.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EnrageWarningAt(%d, 1)", cycleId), 179.0, null, null);

    EntFireByHandle(self, "RunScriptCode", format("EnrageTimeout(%d)", cycleId), ENRAGE_DURATION, null, null);
}

// Returns true when the supplied case id is one of the super attacks.
function IsSuperAttackCase(caseId) {
    return caseId == 3 || caseId == 4;
}

// Returns true when the supplied case id should not repeat back-to-back.
function IsRepeatLockedCase(caseId) {
    return caseId == 2 || caseId == 6;
}

// Returns true when an attack case is currently eligible for selection.
function IsAttackCaseEligible(caseId) {
    if (caseId < 1 || caseId > TOTAL_ATTACK_CASES) {
        return false;
    }

    if (superAttackMovesRemaining > 0 && IsSuperAttackCase(caseId)) {
        return false;
    }

    if (lastExecutedCase == caseId && IsRepeatLockedCase(caseId)) {
        return false;
    }

    return true;
}

// Chooses an eligible attack, honoring preferred case when possible.
function PickRandomEligibleAttackCase(preferredCase = 0) {
    if (IsAttackCaseEligible(preferredCase)) {
        return preferredCase;
    }

    local eligibleCases = [];
    for (local caseId = 1; caseId <= TOTAL_ATTACK_CASES; caseId += 1) {
        if (IsAttackCaseEligible(caseId)) {
            eligibleCases.append(caseId);
        }
    }

    if (eligibleCases.len() == 0) {
        return 0;
    }

    return eligibleCases[RandomInt(0, eligibleCases.len() - 1)];
}

// Updates repeat-lock and super-attack lockout state after an executed attack.
function UpdateSuperAttackLockout(executedCase) {
    lastExecutedCase = executedCase;

    if (IsSuperAttackCase(executedCase)) {
        superAttackMovesRemaining = SUPERATTACK_LOCKOUT_MOVES;
        return;
    }

    if (superAttackMovesRemaining > 0) {
        superAttackMovesRemaining -= 1;
    }
}

// Plays boss voice lines on two channels to improve reliability in ZE chaos.
function PlayBossSound(soundName) {
    if (soundName == null || soundName == "")
        return;

    EmitSoundEx({
        sound_name = soundName,
        channel = 0,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    EmitSoundEx({
        sound_name = soundName,
        channel = 1,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });
}

// Writes a prefixed debug line for boss script events.
function BossDebug(msg) {
    printl("[" + BOSS_NAME + "] " + msg);
}

// Schedules the next boss attack tick for the current cycle id.
function ScheduleBossTick(delay) {
    EntFireByHandle(self, "RunScriptCode", format("BossAttackTick(%d)", attackCycleId), delay, null, null);
}

// Dispatches one concrete attack function by attack-case id.
function ExecuteAttackCase(caseId) {
    switch (caseId) {
        case 1: {
            AttackCaseSlash();
            break;
        }
        case 2: {
            AttackCaseGuard();
            break;
        }
        case 3: {
            AttackCaseMangekyoSharingan();
            break;
        }
        case 4: {
            AttackCaseAmaterasu();
            break;
        }
        case 5: {
            AttackCaseShoot();
            break;
        }
        case 6: {
            AttackCaseSlam();
            break;
        }
        default: {
            BossDebug("unknown attack case: " + caseId);
            break;
        }
    }
}

// Core boss loop that picks and executes attacks while handling enrage state.
// Runs the main boss cycle: handle enrage state, pick an attack, and schedule the next tick.
function BossAttackTick(cycleId) {
    if (!bossRunning)
        return;

    if (cycleId != attackCycleId)
        return;

    self.SetAbsAngles(QAngle(0, 0, 0));

    if (!enragePhaseActive && elapsedAttackMoves >= ENRAGE_ATTACK_MOVE_INDEX) {
        StartEnrageAttack(cycleId);
        ScheduleBossTick(ATTACK_INTERVAL);
        return;
    }

    if (enragePhaseActive) {
        ScheduleBossTick(ATTACK_INTERVAL);
        return;
    }

    local caseId = PickRandomEligibleAttackCase(nextAttackCase);
    nextAttackCase = 0;

    if (caseId == 0) {
        BossDebug("no eligible attack case available");
        ScheduleBossTick(ATTACK_INTERVAL);
        return;
    }

    ExecuteAttackCase(caseId);
    UpdateSuperAttackLockout(caseId);
    elapsedAttackMoves += 1;

    ScheduleBossTick(ATTACK_INTERVAL);
}

// Starts the boss attack cycle and initializes enrage timing.
// Starts the boss loop, resets attack-selection state, and arms the enrage timer.
function StartBoss(startCase = 0) {
    if (startCase < 1 || startCase > TOTAL_ATTACK_CASES) {
        startCase = 0;
    }

    attackCycleId += 1;
    bossRunning = true;
    nextAttackCase = startCase;
    superAttackMovesRemaining = 0;
    lastExecutedCase = 0;
    enragePhaseActive = false;
    enrageTimeoutReached = false;
    elapsedAttackMoves = 0;

    NarutoSetBossFightZombieItemDisabled(true);
    BossDebug("started");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_SUSANOO_START);
    ScheduleBossTick(BOSS_START_DELAY);
    EntFireByHandle(self, "RunScriptCode", format("StartEnrageTimer(%d)", attackCycleId), BOSS_START_DELAY, null, null);
}

// Stops all running boss systems and resolves normal or enrage stop behavior.
// Stops all active boss systems and resolves either normal or enrage-stop cleanup.
function StopBoss() {
    if (!bossRunning)
        return;

    bossRunning = false;
    attackCycleId += 1;
    StopFocusTracking();
    SetBladeHurtEnabled(false);
    case3LoopActive = false;
    case3LoopTicksLeft = 0;
    ResetAmaterasuState();
    ResetArrowState();
    superAttackMovesRemaining = 0;
    NarutoSetBossFightZombieItemDisabled(false);

    if (enrageTimeoutReached) {
        EntFireByHandle(self, "SetBodyGroup", "1", 0.0, null, null);
        NarutoSetAnimation(self, "slashEnd", "stand");
        enrageHurtLoopId += 1;
        EnrageHurtTick(enrageHurtLoopId, enrageHurtDurationSeconds);
        EntFireByHandle(self, "SetBodyGroup", "2", 1.5, null, null);
    }
    else {
        EntFireByHandle(self, "SetBodyGroup", "2", 0.0, null, null);
    }

    enragePhaseActive = false;
    enrageTimeoutReached = false;
    elapsedAttackMoves = 0;

    BossDebug("stopped");
}

function Start() {
    StartBoss();
}

function Stop() {
    StopBoss();
}

// Executes the slash attack timeline from target focus to blade swing.
function AttackCaseSlash() {
    BossDebug("AttackCaseSlash");
    AnnounceAttackHint("Slash", "Focused blade strike incoming.", "Bait the lock, then sidestep away from the blade.");
    ClientPrint(null, NARUTO_CONST.HUD_PRINTCENTER, "Keep moving!");

    local target = PickRandomAliveCT();
    if (!NarutoIsValidEntity(target)) {
        BossDebug("AttackCaseSlash skipped: no CT target");
        return;
    }

    SetFocusTarget(target);
    SetBladeShowEnabled(true);
    StartFocusTracking(3.0);
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_CM_MODE);

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", "StopFocusTracking()", 3.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseSlashPlayAnimation(%d)", cycleId), 4.0, null, null);
}

// Starts guard stance and schedules temporary mirror reflect activation.
function AttackCaseGuard() {
    BossDebug("AttackCaseGuard");
    AnnounceAttackHint("Inferno Guard", "Damage reflect is being prepared.", "Stop shooting until the guard animation ends.");
    ClientPrint(null, NARUTO_CONST.HUD_PRINTCENTER, "Damage reflect");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_INFERNO_STYLE);

    NarutoSetAnimation(self, "guardStart", "guardLoop");

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseGuardStartReflect(%d)", cycleId), 2.1, null, null);
}

// Starts Mangekyo setup timing and schedules the active gaze-damage phase.
function AttackCaseMangekyoSharingan() {
    BossDebug("AttackCaseMangekyoSharingan");
    AnnounceAttackHint("Mangekyo Sharingan", "Anyone looking at Susanoo will be punished.", "Look away from the boss until the eye effect ends.");
    ClientPrint(null, NARUTO_CONST.HUD_PRINTCENTER, "Look away!!!");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_MS);

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseMangekyoSharinganPlayAnimation(%d)", cycleId), 2.0, null, null);
}

// Selects a random CT area and starts the Amaterasu cast timeline.
function AttackCaseAmaterasu() {
    BossDebug("AttackCaseAmaterasu");
    AnnounceAttackHint("Amaterasu", "Black flames will lock onto a target area.", "Watch the marked ground and leave the fire zone immediately.");
    ClientPrint(null, NARUTO_CONST.HUD_PRINTCENTER, "Leave the fire zone!");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_AMATERASU);

    local target = PickRandomAliveCT();
    if (!NarutoIsValidEntity(target)) {
        BossDebug("AttackCaseAmaterasu skipped: no CT target");
        return;
    }

    local targetOrigin = target.GetOrigin();
    SetAmaterasuParticleXY(targetOrigin.x, targetOrigin.y);

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseAmaterasuPlayAnimation(%d)", cycleId), 2.0, null, null);
}

// Starts target-lock arrow attack timeline from focus to fire to reset.
function AttackCaseShoot() {
    BossDebug("AttackCaseShoot");
    AnnounceAttackHint("Arrow Shot", "A focused arrow strike is being lined up.", "Keep moving and leave the marked impact spot before the shot lands.");
    ClientPrint(null, NARUTO_CONST.HUD_PRINTCENTER, "Keep moving!");
    PlayBossSound(NARUTO_CONST.SOUND_SASUKE_MS_MODE);

    NarutoSetAnimation(self, "shootStart", "shootLoop");

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseShootStartFocus(%d)", cycleId), 0.5, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseShootLockTarget(%d)", cycleId), 2.5, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseShootFireArrow(%d)", cycleId), 5.0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseShootResetArrowTarget(%d)", cycleId), 5.5, null, null);
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseShootResetArrow(%d)", cycleId), 7.0, null, null);
}

// Plays slam animation and schedules the nearby shockwave hit tick.
function AttackCaseSlam() {
    BossDebug("AttackCaseSlam");
    AnnounceAttackHint("Earth Slam", "A shockwave launch is about to hit nearby players.", "Keep your distance from the boss before the slam lands.");
    NarutoSetAnimation(self, "slam", "stand");

    local cycleId = attackCycleId;
    EntFireByHandle(self, "RunScriptCode", format("AttackCaseSlamSlam(%d)", cycleId), 0.5, null, null);
}
