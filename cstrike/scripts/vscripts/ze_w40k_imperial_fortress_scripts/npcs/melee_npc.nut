IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");
IncludeScript("ze_w40k_imperial_fortress_scripts/npcs/profiles/melee_npc_profiles.nut");

// Simple melee NPC controller.
// Attach this script to the NPC model entity. Tuning, sounds and the list of
// attack animations come from the profile (npcs/profiles/melee_npc_profiles.nut).

local ANIM_STAND = "stand"; // Idle animation used while the NPC has no immediate action.
local ANIM_RUN = "run"; // Run animation used while the NPC is chasing a target.
local ANIM_DEATH = "death"; // Death animation played once when the NPC dies.
local ANIM_DEAD = "dead"; // Final static animation used after the death animation completes.
local PROFILE_DEFAULT = "Default"; // Profile used when none is given (DEFAULT settings only).
local profileName = PROFILE_DEFAULT; // Current profile identifier used to load tuning and sound settings.
local attackAnims = ["attack"]; // Attack animations from the profile; one is picked at random per swing.
local attackSound = WARCRAFT_CONST.SOUND_CHOPPABOY_ATTACK;
local hitSound = WARCRAFT_CONST.SOUND_DAGGER_HIT_FLESH;
local deathSound = WARCRAFT_CONST.SOUND_CHOPPABOY_DEATH;
local attackSoundOverride = ""; // Set by SetAttackSound() before Start(); survives SetProfile().
local deathSoundOverride  = ""; // Set by SetDeathSound()  before Start(); survives SetProfile().
local markerName = ""; // Optional marker entity name that should be cleaned up on death.
local npcName = "Melee NPC"; // Display name shown on the NPC healthbar UI.
local STATE_STAND = 0; // State id for the idle standing state.
local STATE_RUN = 1; // State id for the chasing/running state.
local STATE_ATTACK = 2; // State id for any active attack state.
local STATE_DEATH = 3; // State id for the death/death-cleanup state.
local STATE_LEAP = 4; // State id for the leap attack (in the air).
local STATE_SHOOT = 5; // State id for a ranged shot.
local state = STATE_STAND; // Current high-level state of the NPC state machine.
local target = null; // Current player target being chased or attacked.
local thinkIntervalActive = 0.1; // Think interval used while the NPC is active or in combat.
local thinkIntervalIdle = 0.2; // Think interval used while the NPC is idle.
local currentThinkInterval = 0.1; // Most recently scheduled think interval.
local targetRefreshInterval = 5.0; // Refresh cadence used while the NPC already has a target.
local idleTargetRefreshInterval = 1.0; // Refresh cadence used while the NPC is idle.
local targetRefreshLeft = 0.0; // Remaining time until the next target refresh.
local tauntActive = false; // True while a forced taunt target is in effect.
local lastAttacker = null; // Last CT player who dealt damage to this NPC.
local stunnedUntil = 0.0; // Time until which the NPC is stunned (no movement or attacks).
local slowMult = 1.0; // Movement speed multiplier while slowed.
local slowUntil = 0.0; // Time until which slowMult applies.

// Movement tuning
local aggroRange = 1500.0; // Maximum aggro range used for target acquisition.
local moveSpeed = 350.0; // Movement speed used while the NPC is chasing.
local turnLerp = 0.80; // Interpolation factor used when turning toward a target.
local moveResumeRangeScale = 0.85; // Fraction of attack range at which the NPC resumes moving.
local groundSnapInterval = 0.10; // Interval used for expensive ground snapping traces.
local groundTraceUp = 48.0; // Upward offset used when starting ground traces.
local groundTraceDown = 196.0; // Downward trace depth used when snapping movement to ground.
local groundStepUpMax = 45.0; // Maximum step-up height allowed during ground snapping.
local groundDropMax = 88.0; // Maximum drop height allowed during ground snapping.
local groundSnapLeft = 0.0; // Remaining time until the next ground snap trace.

// Attack tuning
local attackRange = 90.0; // Distance at which the NPC can start an attack.
local attackReach = 85.0; // Forward reach of the melee attack hit test.
local attackRadius = 80.0; // Radius of the melee attack hit sphere.
local attackDotMin = 0.45; // Minimum forward dot product required for a melee hit.
local attackDamage = 10.0; // Damage dealt by the normal melee attack.
local attackCooldown = 0.8; // Cooldown after completing an attack.
local attackCooldownLeft = 0.0; // Remaining cooldown time until another attack can start.
local attackHitTime = 0.35; // Time after attack start when the melee hit is applied.
local attackTotalTime = 0.80; // Total duration of the normal melee attack animation.
local attackTimeLeft = 0.0; // Remaining time in the current attack state.
local attackDidHit = false; // Tracks whether the current attack has already applied damage.

// Flamethrower attack type (attackType = "flame"): the NPC keeps its run animation
// while it has a target and sprays fire whenever the target is within attackRange.
local attackType = "melee"; // "melee" (swing animations) or "flame" (flamethrower)
local flameAttachment = "firestart"; // Attachment the fire comes out of.
local flameConeDot = 0.85; // Minimum forward dot product for a CT to be inside the flame (~32 deg half-angle).
local flameDamage = 4.0; // Damage per flame tick to every CT in the flame.
local flameTick = 0.25; // Seconds between flame damage ticks.
local flameIgniteTime = 3.0; // Seconds a CT keeps burning after leaving the flame.
local flameStopDistance = 60.0; // The NPC stops walking this close to its target (still in run animation).
local flameSound = ""; // Sound played while flaming, roughly once per second.
local flameTickLeft = 0.0; // Remaining time until the next flame tick.
local flameSoundLeft = 0.0; // Remaining time until the flame sound is played again.
// The flame stream is drawn as layered beams, outer to inner: a wide, wavy dark
// orange flame, an orange body and a thin hot core. Each layer is redrawn every
// flame tick with a jittered end point, so the stream flickers like napalm.
local FLAME_BEAM_TEXTURE = "sprites/laserbeam.vmt";
local FLAME_BEAM_LAYERS = [
    { color = "200 40 0",    alpha = 160, width = 26, noise = 7 },
    { color = "255 120 10",  alpha = 210, width = 15, noise = 4 },
    { color = "255 230 140", alpha = 255, width = 5,  noise = 2 }
];
local FLAME_BEAM_JITTER = 30.0; // random offset of the stream's end point each tick

// Leap attack (leapEnabled): jumps at a target that is leapMinRange..leapMaxRange
// away and damages/knocks back every CT around the landing spot.
local leapEnabled = false;
local leapAnim = "leap";
local leapMinRange = 200.0;
local leapMaxRange = 650.0;
local leapDuration = 0.8; // seconds in the air
local leapHeight = 140.0; // peak height of the arc
local leapCooldown = 7.0;
local leapDamage = 25.0;
local leapRadius = 130.0; // CTs this close to the landing spot are hit
local leapKnockbackXy = 500.0;
local leapKnockbackZ = 280.0;
local leapSound = "";
local leapRecoveryTime = 0.0; // after landing: stays put this long while the leap animation finishes
local leapLanded = false;
local leapRecoveryLeft = 0.0;
local leapCooldownLeft = 0.0;
local leapStart = null; // leap arc start and end
local leapEnd = null;
local leapTime = 0.0;

// Ranged mode (rangedEnabled): the NPC switches between melee mode and ranged
// mode every modeSwitchMin..modeSwitchMax seconds. In ranged mode it stands and
// shoots beams from laserAttachment instead of closing in.
local rangedEnabled = false;
local rangedMode = false;
local modeSwitchMin = 6.0;
local modeSwitchMax = 10.0;
local modeSwitchLeft = 0.0;
local shootAnim = "shoot";
local laserAttachment = "laserstart";
local shootRange = 1200.0;
local shootDamage = 10.0;
local shootCooldown = 1.5;
local shootDelay = 0.3; // time into the shoot animation when the beam fires
local shootAnimTime = 0.8; // shoot animation length
local shootBeam = { color = "255 40 20", alpha = 255, width = 6, noise = 0 };
local shootBeamLife = 0.15;
local shootSounds = []; // one picked at random per shot
local shootCooldownLeft = 0.0;
local shootTimeLeft = 0.0;
local pendingShotTarget = null;
local aggroRangeSqr = 0.0; // Cached squared aggro range for cheaper distance checks.
local attackRangeSqr = 0.0; // Cached squared attack range for cheaper distance checks.
local moveResumeRangeSqr = 0.0; // Cached squared movement resume range for cheaper distance checks.
local started = false; // True once the NPC has been started and think scheduling is active.
local deathHandled = false; // True after death handling has begun.
local healthInitialized = false; // True once health proxy outputs and script health have been initialized.
local healthScaleByAliveCt = true; // Controls whether spawn health scales by the number of alive CT players.
local hpPerAliveCt = 100; // Extra HP granted per alive CT when scaling is enabled.
local baseHealth = 400; // Base HP used before alive-CT scaling is applied.
local maxHealth = 7000; // Maximum HP cap used by the scripted health system.
local currentHealth = 400; // Current scripted health value.
local engineHealthProxy = 100000; // Large engine HP proxy value used to prevent prop breakage.
local lastEngineHealth = 100000; // Cached last engine health value used by sync logic.

// Shared registry used to ensure each alive CT can only be targeted by one NPC at a time.
function GetMeleeNPCTargetRegistry() {
    local root = getroottable();
    if (!("MeleeNPCTargetRegistry" in root)) {
        root.MeleeNPCTargetRegistry <- {};
    }
    return root.MeleeNPCTargetRegistry;
}

function GetPlayerTargetOwners(player) {
    local registry = GetMeleeNPCTargetRegistry();
    local key = player.entindex().tostring();
    if (!(key in registry)) {
        return null;
    }

    local owners = registry[key];
    if (owners == null) {
        return null;
    }

    local validCount = 0;
    foreach (ownerKey, ownerValue in owners) {
        if (!WARCRAFTIsValidEntity(ownerValue) || ownerValue == null) {
            owners[ownerKey] = null;
            continue;
        }
        validCount++;
    }

    if (validCount <= 0) {
        registry[key] = null;
        return null;
    }

    return owners;
}

function HasNearbyOtherAliveCT(player, radius) {
    for (local other = null; other = Entities.FindByClassnameWithin(other, "player", player.GetOrigin(), radius); ) {
        if (other != player && IsAliveCT(other)) {
            return true;
        }
    }
    return false;
}

function IsTargetAvailable(player) {
    if (!IsAliveCT(player)) {
        return false;
    }

    local owners = GetPlayerTargetOwners(player);
    if (owners == null) {
        return true;
    }

    local selfKey = self.entindex().tostring();
    if (selfKey in owners && owners[selfKey] == self) {
        return true;
    }

    if (!HasNearbyOtherAliveCT(player, aggroRange)) {
        return true;
    }

    return false;
}

function CountTargetOwners(owners) {
    local count = 0;
    foreach (ownerKey, ownerValue in owners) {
        if (ownerValue != null) {
            count++;
        }
    }
    return count;
}

function ClaimTarget(player) {
    if (player == null || !player.IsValid()) {
        return false;
    }

    local selfKey = self.entindex().tostring();
    local key = player.entindex().tostring();
    local registry = GetMeleeNPCTargetRegistry();
    local owners = GetPlayerTargetOwners(player);

    if (owners == null) {
        owners = {};
        registry[key] <- owners;
    }

    if (selfKey in owners && owners[selfKey] == self) {
        return true;
    }

    if (!HasNearbyOtherAliveCT(player, aggroRange)) {
        owners[selfKey] <- self;
        return true;
    }

    if (CountTargetOwners(owners) == 0) {
        owners[selfKey] <- self;
        return true;
    }

    return false;
}

function ReleaseTarget(player) {
    if (player == null || !player.IsValid()) {
        return;
    }

    local selfKey = self.entindex().tostring();
    local registry = GetMeleeNPCTargetRegistry();
    local key = player.entindex().tostring();
    local owners = GetPlayerTargetOwners(player);
    if (owners == null) {
        return;
    }

    if (selfKey in owners) {
        owners[selfKey] = null;
    }

    if (CountTargetOwners(owners) == 0) {
        registry[key] = null;
    }
}

function SetTarget(nextTarget) {
    if (target != null && target.IsValid() && target != nextTarget) {
        ReleaseTarget(target);
    }

    if (nextTarget == null) {
        target = null;
        return;
    }

    if (!ClaimTarget(nextTarget)) {
        target = null;
        return;
    }

    target = nextTarget;
}

// Forces this NPC to target newTarget for ~4 seconds, bypassing ownership restrictions.
// Called externally via ::WARCRAFTApplyStun(npc, seconds).
function ApplyStun(duration) {
    stunnedUntil = WARCRAFTMaxValue(stunnedUntil, Time() + duration);
}

// Called externally via ::WARCRAFTApplySlow(npc, mult, seconds). Re-applying refreshes.
function ApplySlow(mult, duration) {
    slowMult = mult;
    slowUntil = Time() + duration;
}

function GetSpeedMultiplier() {
    return Time() < slowUntil ? slowMult : 1.0;
}

// Called externally via GetScriptScope().SetTauntTarget(player).
function SetTauntTarget(newTarget) {
    if (!IsAliveCT(newTarget)) { return; }

    if (target != null && target.IsValid()) {
        ReleaseTarget(target);
    }

    local selfKey = self.entindex().tostring();
    local key = newTarget.entindex().tostring();
    local registry = GetMeleeNPCTargetRegistry();
    local owners = GetPlayerTargetOwners(newTarget);
    if (owners == null) {
        owners = {};
        registry[key] <- owners;
    }
    owners[selfKey] <- self;

    target = newTarget;
    targetRefreshLeft = 4.0;
    tauntActive = true;

    if (state != STATE_ATTACK) {
        SetState(STATE_RUN);
    }
}

local deathCleanupDelay = 6.0; // Delay before the dead NPC entity is cleaned up.
local deathCleanupLeft = 0.0; // Remaining time until the dead NPC entity is removed.

// Applies profile-driven sound, health, and attack tuning to this NPC instance.
function ApplyProfileSettings(settings) {
    attackAnims = settings.attackAnims;
    attackSound = settings.attackSound;
    hitSound = settings.hitSound;
    deathSound = settings.deathSound;
    moveSpeed = settings.moveSpeed;
    baseHealth = settings.baseHealth;
    maxHealth = settings.maxHealth;
    currentHealth = settings.currentHealth;
    attackDamage = settings.attackDamage;
    attackRange = settings.attackRange;
    attackReach = settings.attackReach;
    attackRadius = settings.attackRadius;
    attackCooldown = settings.attackCooldown;
    attackHitTime = settings.attackHitTime;
    attackTotalTime = settings.attackTotalTime;
    attackType = settings.attackType;
    flameAttachment = settings.flameAttachment;
    flameConeDot = settings.flameConeDot;
    flameDamage = settings.flameDamage;
    flameTick = settings.flameTick;
    flameIgniteTime = settings.flameIgniteTime;
    flameStopDistance = settings.flameStopDistance;
    flameSound = settings.flameSound;
    leapEnabled = settings.leapEnabled;
    leapAnim = settings.leapAnim;
    leapMinRange = settings.leapMinRange;
    leapMaxRange = settings.leapMaxRange;
    leapDuration = settings.leapDuration;
    leapHeight = settings.leapHeight;
    leapCooldown = settings.leapCooldown;
    leapDamage = settings.leapDamage;
    leapRadius = settings.leapRadius;
    leapKnockbackXy = settings.leapKnockbackXy;
    leapKnockbackZ = settings.leapKnockbackZ;
    leapSound = settings.leapSound;
    leapRecoveryTime = settings.leapRecoveryTime;
    rangedEnabled = settings.rangedEnabled;
    modeSwitchMin = settings.modeSwitchMin;
    modeSwitchMax = settings.modeSwitchMax;
    // Random starting mode and timer so several of them don't switch in sync.
    rangedMode = RandomInt(0, 1) == 1;
    modeSwitchLeft = RandomFloat(modeSwitchMin * 0.5, modeSwitchMax);
    shootAnim = settings.shootAnim;
    laserAttachment = settings.laserAttachment;
    shootRange = settings.shootRange;
    shootDamage = settings.shootDamage;
    shootCooldown = settings.shootCooldown;
    shootDelay = settings.shootDelay;
    shootAnimTime = settings.shootAnimTime;
    shootBeam = settings.shootBeam;
    shootBeamLife = settings.shootBeamLife;
    shootSounds = settings.shootSounds;
}

// Reapplies the currently selected NPC profile settings.
function ApplySoundProfile() {
    ApplyProfileSettings(WARCRAFTGetMeleeNPCProfile(profileName));
}

// Sets the current profile identifier and reapplies the matching settings.
function SetProfile(nextProfileName) {
    if (nextProfileName == null || nextProfileName == "") {
        profileName = PROFILE_DEFAULT;
    }
    else {
        profileName = nextProfileName;
    }

    ApplySoundProfile();
}

// Overrides the attack sound; persists even after SetProfile() is called inside Start().
function SetAttackSound(snd) { attackSoundOverride = snd; attackSound = snd; }

// Overrides the death sound; persists even after SetProfile() is called inside Start().
function SetDeathSound(snd) { deathSoundOverride = snd; deathSound = snd; }

// Overrides the melee attack damage; call after Start() so it wins over the profile.
function SetAttackDamage(damage) { attackDamage = damage.tofloat(); }

// Sets the display name used by the NPC healthbar UI.
function SetNpcName(nextNpcName) {
    if (nextNpcName == null || nextNpcName == "") {
        npcName = "Melee NPC";
        return;
    }

    npcName = nextNpcName;
}

// Sets the optional marker entity name used by this NPC.
function SetMarkerName(nextMarkerName) {
    if (nextMarkerName == null || nextMarkerName == "") {
        markerName = "";
        return;
    }

    markerName = nextMarkerName;
}

// Kills the linked marker entity when it exists.
function CleanupMarker() {
    if (markerName == null || markerName == "") {
        return;
    }

    local marker = Entities.FindByName(null, markerName);
    if (marker != null && marker.IsValid()) {
        marker.AcceptInput("Kill", null, null, null);
    }

    markerName = "";
}

// Overrides the NPC base and maximum health values.
function SetMaxHealth(nextMaxHealth) {
    local parsedMaxHealth = nextMaxHealth.tointeger();
    if (parsedMaxHealth <= 0) {
        parsedMaxHealth = 1;
    }

    baseHealth = parsedMaxHealth;
    maxHealth = parsedMaxHealth;
    currentHealth = maxHealth;

    if (started) {
        ApplyEntityHealth();
    }
}

// Applies alive-CT health scaling before the NPC becomes active.
function ApplySpawnHealthScale() {
    local scaledHealth = baseHealth;

    if (healthScaleByAliveCt) {
        local ctAlive = WARCRAFTCountAliveCTPlayers();
        scaledHealth = baseHealth + (ctAlive * hpPerAliveCt);
    }
    scaledHealth = (scaledHealth * WARCRAFT_CONST.NPC_HEALTH_MULT).tointeger();

    if (scaledHealth <= 0) {
        scaledHealth = 1;
    }

    maxHealth = scaledHealth;
    currentHealth = scaledHealth;
}

function SetCurrentHealth(nextCurrentHealth) {
// Sets the current scripted health value and reapplies proxy health if needed.
    local parsedCurrentHealth = nextCurrentHealth.tointeger();
    if (parsedCurrentHealth < 0) {
        parsedCurrentHealth = 0;
    }

    currentHealth = WARCRAFTMinValue(parsedCurrentHealth, maxHealth);

    if (started) {
        ApplyEntityHealth();
    }
}

// Pushes the high engine HP proxy value back onto the prop entity.
function ApplyEntityHealth() {
    if (!self.IsValid()) {
        return;
    }

    // Keep entity health high so prop does not break; script tracks real HP in currentHealth.
    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
}

// Handles incoming entity damage outputs by syncing scripted health.
function OnDamaged() {
    if (!started || deathHandled || !self.IsValid()) { return; }
    if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer() && activator.GetTeam() == WARCRAFT_TEAM.CT) {
        lastAttacker = activator;
    }
    SyncHealthFromEntity(true);
}

// Synchronizes script health from the engine proxy health value.
function SyncHealthFromEntity(showBarOnDamage) {
    local syncResult = WARCRAFTSyncProxyHealth(self, deathHandled, engineHealthProxy, lastEngineHealth, currentHealth);
    if (syncResult == null) { return; }
    lastEngineHealth = syncResult.lastEngineHealth;
    currentHealth    = syncResult.currentHealth;
    if (showBarOnDamage && WARCRAFTIsValidEntity(activator) && activator.IsPlayer()) {
        ClientPrint(activator, WARCRAFT_CONST.HUD_PRINTCENTER,
            format("%s - %d/%d\n%s", npcName, currentHealth, maxHealth, WARCRAFTHpBarString(currentHealth, maxHealth)));
    }
}

// Initializes health proxy state and damage output hooks.
function InitializeHealth() {
    if (healthInitialized) {
        return;
    }

    healthInitialized = true;
    currentHealth = WARCRAFTMinValue(WARCRAFTMaxValue(currentHealth, 0), maxHealth);
    ApplyEntityHealth();
    self.ConnectOutput("OnDamaged", "OnDamaged");
    self.ConnectOutput("OnHealthChanged", "OnDamaged");
}

// Counts down death cleanup and removes the NPC entity when the timer ends.
function TickDeath(dt) {
    deathCleanupLeft -= dt;

    if (deathCleanupLeft <= 0.0) {
        started = false;

        if (self.IsValid()) {
            self.AcceptInput("Kill", null, null, null);
        }
    }
}

// Refreshes cached squared tuning values after live tuning changes.
function UpdateCachedTuning() {
    aggroRangeSqr = aggroRange * aggroRange;
    attackRangeSqr = attackRange * attackRange;
    moveResumeRangeSqr = (attackRange * moveResumeRangeScale) * (attackRange * moveResumeRangeScale);
}

function ScheduleThink(delay) {
    currentThinkInterval = delay;
    EntFireByHandle(self, "CallScriptFunction", "Think", delay, null, null);
}

// Starts the NPC controller and schedules the first think.
function Start() {
    if (started) {
        return;
    }

    started = true;
    deathHandled = false;
    WARCRAFTRegisterNpc(self);
    deathCleanupLeft = deathCleanupDelay;
    SetProfile(profileName);
    // Re-apply any sounds set before Start() — SetProfile() would have overwritten them.
    if (attackSoundOverride != "") { attackSound = attackSoundOverride; }
    if (deathSoundOverride  != "") { deathSound  = deathSoundOverride; }
    ApplySpawnHealthScale();
    UpdateCachedTuning();
    InitializeHealth();
    SetState(STATE_STAND);
    targetRefreshLeft = RandomFloat(0.0, idleTargetRefreshInterval);
    groundSnapLeft = 0.0;
    ScheduleThink(RandomFloat(0.0, thinkIntervalIdle));
}

function OnPostSpawn() {
}

function Stop() {
    SetTarget(null);
    started = false;
}

// Changes the high-level NPC state and updates the active animation.
function SetState(nextState) {
    if (state == nextState) {
        return;
    }

    state = nextState;

    switch (state) {
        case STATE_STAND: {
            WARCRAFTSetAnimation(self, ANIM_STAND, ANIM_STAND);
            break;
        }
        case STATE_RUN: {
            WARCRAFTSetAnimation(self, ANIM_RUN, ANIM_RUN);
            break;
        }
        case STATE_ATTACK: {
            local attackAnim = attackAnims[RandomInt(0, attackAnims.len() - 1)];
            WARCRAFTSetAnimation(self, attackAnim, ANIM_STAND);
            break;
        }
        case STATE_DEATH: {
            CleanupMarker();
            WARCRAFTSetAnimation(self, ANIM_DEATH, ANIM_DEAD);
            break;
        }
        case STATE_LEAP: {
            WARCRAFTSetAnimation(self, leapAnim, ANIM_STAND);
            break;
        }
        case STATE_SHOOT: {
            WARCRAFTSetAnimation(self, shootAnim, ANIM_STAND);
            break;
        }
    }
}

function IsAliveCT(ent) {
    return WARCRAFTIsCT(ent) && ent.IsAlive();
}

function IsNpcDead() {
    return currentHealth <= 0;
}

function GetTargetOwnerCount(player) {
    if (player == null || !player.IsValid()) {
        return 0;
    }

    local owners = GetPlayerTargetOwners(player);
    if (owners == null) {
        return 0;
    }

    return CountTargetOwners(owners);
}

// Finds the nearest alive CT target within aggro range.
// Prefers less-occupied CTs when multiple options exist.
function RefreshTarget() {
    local closest = null;
    local closestDistSqr = aggroRangeSqr + 1.0;
    local closestOwnerCount = 999;
    local selfOrigin = self.GetOrigin();
    local fallback = null;
    local fallbackDistSqr = aggroRangeSqr + 1.0;

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", selfOrigin, aggroRange); ) {
        if (!IsAliveCT(player)) {
            continue;
        }

        local toPlayer = player.GetOrigin() - selfOrigin;
        local distSqr = toPlayer.LengthSqr();

        if (IsTargetAvailable(player)) {
            local ownerCount = GetTargetOwnerCount(player);
            if (ownerCount < closestOwnerCount || (ownerCount == closestOwnerCount && distSqr < closestDistSqr)) {
                closest = player;
                closestDistSqr = distSqr;
                closestOwnerCount = ownerCount;
            }
        }

        if (distSqr < fallbackDistSqr) {
            fallback = player;
            fallbackDistSqr = distSqr;
        }
    }

    if (closest != null) {
        SetTarget(closest);
        return;
    }

    SetTarget(fallback);
}

function IsValidTarget(ent) {
    if (!IsAliveCT(ent)) {
        return false;
    }

    local toTarget = ent.GetOrigin() - self.GetOrigin();
    return toTarget.LengthSqr() <= aggroRangeSqr;
}

// Smoothly turns the NPC toward the requested world position.
function TurnToward(vecTarget) {
    local toTarget = vecTarget - self.GetOrigin();
    toTarget.z = 0;

    if (toTarget.LengthSqr() <= 0.01) {
        return;
    }

    toTarget.Norm();

    local forward = self.GetForwardVector();
    forward.z = 0;
    if (forward.LengthSqr() <= 0.01) {
        forward = toTarget;
    } else {
        forward.Norm();
    }

    local blended = Vector(
        forward.x + (toTarget.x - forward.x) * turnLerp,
        forward.y + (toTarget.y - forward.y) * turnLerp,
        0
    );

    if (blended.LengthSqr() <= 0.01) {
        return;
    }

    blended.Norm();
    self.SetForwardVector(blended);
}

// Moves the NPC forward while keeping it snapped to valid ground.
function MoveForward() {
    local move = self.GetForwardVector();
    move.z = 0;

    if (move.LengthSqr() <= 0.01) {
        return false;
    }

    move.Norm();

    local oldOrigin = self.GetOrigin();
    local nextOrigin = oldOrigin + (move * moveSpeed * GetSpeedMultiplier() * currentThinkInterval);

    groundSnapLeft -= currentThinkInterval;
    if (groundSnapLeft <= 0.0) {
        groundSnapLeft = groundSnapInterval;

        local groundTrace = {
            start = Vector(nextOrigin.x, nextOrigin.y, nextOrigin.z + groundTraceUp)
            end = Vector(nextOrigin.x, nextOrigin.y, nextOrigin.z - groundTraceDown)
            mask = 16513
        };

        TraceLineEx(groundTrace);

        if (!groundTrace.hit) {
            return false;
        }

        local groundedZ = groundTrace.endpos.z + 2.0;
        local deltaZ = groundedZ - oldOrigin.z;

        // Do not snap over steep edges in one update.
        if (deltaZ > groundStepUpMax || deltaZ < -groundDropMax) {
            return false;
        }

        nextOrigin.z = groundedZ;
    }

    self.SetAbsOrigin(nextOrigin);
    return true;
}

// Starts the correct attack type for the active profile.
function BeginAttack() {
    attackTimeLeft = attackTotalTime;
    attackDidHit = false;
    WARCRAFTPlayEntitySound(attackSound, self, WARCRAFTGetSoundLevel());
    SetState(STATE_ATTACK);
}

// Applies the normal melee hit against valid CT victims in front of the NPC.
function DoAttackHit() {
    local npcOrigin = self.GetOrigin();
    local forward = self.GetForwardVector();
    forward.z = 0;

    if (forward.LengthSqr() <= 0.01) {
        forward = Vector(1, 0, 0);
    } else {
        forward.Norm();
    }

    local hitOrigin = npcOrigin + (forward * attackReach);

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", hitOrigin, attackRadius); ) {
        if (!IsAliveCT(player)) {
            continue;
        }

        local toPlayer = player.GetOrigin() - npcOrigin;
        toPlayer.z = 0;

        if (toPlayer.LengthSqr() <= 0.01) {
            continue;
        }

        toPlayer.Norm();
        if (forward.Dot(toPlayer) < attackDotMin) {
            continue;
        }

        WARCRAFTPlayEntitySound(hitSound, player, WARCRAFTGetSoundLevel());
        WARCRAFTDealDamageWithImpact(self, player, attackDamage * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_GENERIC, forward, 220.0, 48.0);
    }
}

// Advances the currently active attack state.
function TickAttack(dt) {
    attackTimeLeft -= dt;

    if (!attackDidHit && (attackTotalTime - attackTimeLeft) >= attackHitTime) {
        attackDidHit = true;
        DoAttackHit();
    }

    if (attackTimeLeft <= 0.0) {
        attackCooldownLeft = attackCooldown;
        if (target != null && target.IsValid()) {
            SetState(STATE_RUN);
        } else {
            SetState(STATE_STAND);
        }
    }
}

// -----------------------------------------------------------------------
// Flamethrower attack type
// -----------------------------------------------------------------------

// Walks toward the target in the run animation (also when it has caught up)
// and sprays fire while the target is within attackRange.
function TickFlamethrower(distSqr, dt) {
    SetState(STATE_RUN);

    if (distSqr > flameStopDistance * flameStopDistance) {
        if (!MoveForward()) {
            // Unreachable/blocked path: stop and wait for a new target.
            SetTarget(null);
            targetRefreshLeft = 0.0;
            SetState(STATE_STAND);
            return;
        }
    }

    if (distSqr > attackRangeSqr) {
        flameTickLeft = 0.0;
        flameSoundLeft = 0.0;
        return;
    }

    flameSoundLeft -= dt;
    if (flameSoundLeft <= 0.0) {
        flameSoundLeft = 1.0;
        WARCRAFTPlayEntitySound(flameSound, self, WARCRAFTGetSoundLevel());
    }

    flameTickLeft -= dt;
    if (flameTickLeft <= 0.0) {
        flameTickLeft = flameTick;
        FlameBurst();
    }
}

function GetFlameOrigin() {
    try {
        local idx = self.LookupAttachment(flameAttachment);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return self.GetCenter();
}

// One flame tick: redraw the flame stream, then damage and ignite every alive CT
// inside the flame cone.
function FlameBurst() {
    local origin = GetFlameOrigin();
    local forward = self.GetForwardVector();
    forward.z = 0;
    if (forward.LengthSqr() <= 0.01) { forward = Vector(1, 0, 0); } else { forward.Norm(); }

    // Each layer lasts a bit longer than a tick so the stream never has gaps.
    local endPos = origin + forward * attackRange
        + Vector(RandomFloat(-FLAME_BEAM_JITTER, FLAME_BEAM_JITTER),
                 RandomFloat(-FLAME_BEAM_JITTER, FLAME_BEAM_JITTER),
                 RandomFloat(-FLAME_BEAM_JITTER * 0.5, FLAME_BEAM_JITTER * 0.5));
    foreach (layer in FLAME_BEAM_LAYERS)
        SpawnFlameBeam(origin, endPos, layer, flameTick + 0.1);

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", origin, attackRange + 32.0); ) {
        if (!IsAliveCT(player)) { continue; }

        local toPlayer = player.GetCenter() - origin;
        local flatTo = Vector(toPlayer.x, toPlayer.y, 0);
        if (flatTo.LengthSqr() > 0.01) {
            flatTo.Norm();
            if (forward.Dot(flatTo) < flameConeDot) { continue; }
        }

        // The flame doesn't go through walls.
        local los = { start = origin, end = player.GetCenter(), mask = 16513, ignore = self };
        TraceLineEx(los);
        if (los.hit && (los.endpos - player.GetCenter()).LengthSqr() > 2500.0) { continue; }

        WARCRAFTDealDamageWithImpact(self, player, flameDamage * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_BURN, forward, 0.0, 0.0);
        ::WARCRAFTIgnite(player, flameIgniteTime);
    }
}

// One layer of the flame stream: a single-strike env_beam that lasts `life`.
function SpawnFlameBeam(startPos, endPos, layer, life) {
    try {
        local uid   = UniqueString();
        local sName = "flms_" + uid;
        local eName = "flme_" + uid;

        local sEnt = Entities.CreateByClassname("info_target");
        sEnt.KeyValueFromString("targetname", sName);
        sEnt.DispatchSpawn();
        sEnt.SetAbsOrigin(startPos);

        local eEnt = Entities.CreateByClassname("info_target");
        eEnt.KeyValueFromString("targetname", eName);
        eEnt.DispatchSpawn();
        eEnt.SetAbsOrigin(endPos);

        local beam = Entities.CreateByClassname("env_beam");
        beam.KeyValueFromString("LightningStart", sName);
        beam.KeyValueFromString("LightningEnd",   eName);
        beam.KeyValueFromString("texture",        FLAME_BEAM_TEXTURE);
        beam.KeyValueFromString("rendercolor",    layer.color);
        beam.KeyValueFromString("renderamt",      layer.alpha.tostring());
        beam.KeyValueFromString("life",           life.tostring());
        beam.KeyValueFromString("BoltWidth",      layer.width.tostring());
        beam.KeyValueFromString("NoiseAmplitude", layer.noise.tostring());
        // One strike only: the client keeps each strike for `life`, so a restrike would double it.
        beam.KeyValueFromString("StrikeTime",     "999");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        local killAfter = life + 0.05;
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
    } catch (e) {}
}

// -----------------------------------------------------------------------
// Leap attack and ranged mode
// -----------------------------------------------------------------------

// Handles mode switching, shooting and leap entry. Returns true when it took
// care of this think, false to continue with the normal melee behaviour.
function TickLeapAndRanged(distSqr, dt) {
    if (leapCooldownLeft > 0.0) { leapCooldownLeft -= dt; }
    if (shootCooldownLeft > 0.0) { shootCooldownLeft -= dt; }

    // A shot in progress plays out before anything else happens.
    if (state == STATE_SHOOT) {
        shootTimeLeft -= dt;
        if (shootTimeLeft <= 0.0) {
            SetState(STATE_STAND);
        }
        return true;
    }

    if (rangedEnabled) {
        modeSwitchLeft -= dt;
        if (modeSwitchLeft <= 0.0) {
            rangedMode = !rangedMode;
            modeSwitchLeft = RandomFloat(modeSwitchMin, modeSwitchMax);
        }
    }

    if (rangedEnabled && rangedMode) {
        // Ranged: stop and shoot when in range and in sight, otherwise walk closer.
        if (distSqr <= shootRange * shootRange && CanShoot(target)) {
            SetState(STATE_STAND);
            if (shootCooldownLeft <= 0.0) {
                BeginShoot();
            }
        }
        else {
            SetState(STATE_RUN);
            if (!MoveForward()) {
                SetTarget(null);
                targetRefreshLeft = 0.0;
                SetState(STATE_STAND);
            }
        }
        return true;
    }

    // Melee: leap at targets that are too far for a swing but close enough to jump.
    if (leapEnabled && leapCooldownLeft <= 0.0 && state != STATE_ATTACK
        && distSqr >= leapMinRange * leapMinRange && distSqr <= leapMaxRange * leapMaxRange
        && CanShoot(target)) {
        BeginLeap();
        return true;
    }

    return false;
}

// Floor position under `pos`, or `pos` if there is no floor within reach.
function GroundBelow(pos) {
    local trace = {
        start = pos + Vector(0, 0, groundTraceUp),
        end = pos - Vector(0, 0, 2048),
        mask = 16513,
        ignore = self
    };
    TraceLineEx(trace);
    return trace.hit ? trace.endpos + Vector(0, 0, 2.0) : pos;
}

function SnapToGround() {
    self.SetAbsOrigin(GroundBelow(self.GetOrigin()));
}

// Jumps to the floor just in front of the target (where it stands right now).
function BeginLeap() {
    leapCooldownLeft = leapCooldown;
    leapStart = self.GetOrigin();

    local toTarget = target.GetOrigin() - leapStart;
    toTarget.z = 0;
    local flatDist = toTarget.Length();
    if (flatDist > 0.01) {
        toTarget.Norm();
    }
    // Land a little short so the NPC ends up next to the target, not inside it.
    local landDist = WARCRAFTMaxValue(0.0, flatDist - 40.0);
    leapEnd = GroundBelow(leapStart + toTarget * landDist + Vector(0, 0, 32.0));
    leapTime = 0.0;
    leapLanded = false;

    WARCRAFTPlayEntitySound(leapSound, self, WARCRAFTGetSoundLevel());
    SetState(STATE_LEAP);
}

// Moves along the leap arc; lands when the arc ends or something is in the way,
// then holds still for leapRecoveryTime while the leap animation finishes.
function TickLeap(dt) {
    if (leapLanded) {
        leapRecoveryLeft -= dt;
        if (leapRecoveryLeft <= 0.0) {
            FinishLeap();
        }
        return;
    }

    leapTime += dt;
    local t = WARCRAFTMinValue(1.0, leapTime / leapDuration);

    local oldPos = self.GetOrigin();
    local newPos = leapStart + (leapEnd - leapStart) * t + Vector(0, 0, 4.0 * leapHeight * t * (1.0 - t));

    local trace = { start = oldPos, end = newPos, mask = 16513, ignore = self };
    TraceLineEx(trace);
    if (trace.hit) {
        self.SetAbsOrigin(GroundBelow(trace.endpos));
        LandLeap();
        return;
    }

    self.SetAbsOrigin(newPos);
    local flight = leapEnd - leapStart;
    flight.z = 0;
    if (flight.LengthSqr() > 0.01) {
        flight.Norm();
        self.SetForwardVector(flight);
    }

    if (t >= 1.0) {
        LandLeap();
    }
}

// Damages and knocks back every CT around the landing spot.
function LandLeap() {
    local landPos = self.GetOrigin();
    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", landPos, leapRadius); ) {
        if (!IsAliveCT(player)) { continue; }

        local away = player.GetOrigin() - landPos;
        away.z = 0;
        if (away.LengthSqr() < 0.01) { away = self.GetForwardVector(); away.z = 0; }
        if (away.LengthSqr() < 0.01) { away = Vector(1, 0, 0); } else { away.Norm(); }

        WARCRAFTPlayEntitySound(hitSound, player, WARCRAFTGetSoundLevel());
        WARCRAFTDealDamageWithImpact(self, player, leapDamage * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_CLUB, away, 0.0, 0.0);
        // Set directly; damage force doesn't reliably move CS:S players.
        player.SetAbsVelocity(Vector(away.x * leapKnockbackXy, away.y * leapKnockbackXy, leapKnockbackZ));
    }

    groundSnapLeft = 0.0;
    leapLanded = true;
    leapRecoveryLeft = leapRecoveryTime;
    if (leapRecoveryLeft <= 0.0) {
        FinishLeap();
    }
}

// Back to normal behaviour; follows up with a swing right away if the target is in reach.
function FinishLeap() {
    leapLanded = false;
    attackCooldownLeft = 0.0;
    SetState(STATE_STAND);
}

function GetLaserPos() {
    try {
        local idx = self.LookupAttachment(laserAttachment);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return self.GetCenter() + Vector(0, 0, 16.0);
}

// Clear line from the laser attachment to the target's center.
function CanShoot(ent) {
    local pc = ent.GetCenter();
    local los = { start = GetLaserPos(), end = pc, mask = 16513, ignore = self };
    TraceLineEx(los);
    return !los.hit || (los.endpos - pc).LengthSqr() <= 2500.0;
}

function BeginShoot() {
    shootCooldownLeft = shootCooldown;
    shootTimeLeft = shootAnimTime;
    SetState(STATE_SHOOT);
    if (shootSounds.len() > 0) {
        WARCRAFTPlayEntitySound(shootSounds[RandomInt(0, shootSounds.len() - 1)], self, WARCRAFT_CONST.SOUND_LEVEL_LASER);
    }

    // The beam leaves the laser attachment partway into the animation.
    pendingShotTarget = target;
    EntFireByHandle(self, "CallScriptFunction", "FireShot", shootDelay, null, null);
}

function FireShot() {
    local victim = pendingShotTarget;
    pendingShotTarget = null;
    if (!started || deathHandled || !IsAliveCT(victim)) {
        return;
    }

    SpawnFlameBeam(GetLaserPos(), victim.GetCenter(), shootBeam, shootBeamLife);
    WARCRAFTDealDamageWithImpact(self, victim, shootDamage * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_ENERGYBEAM, Vector(0, 0, 0), 0.0, 0.0);
    WARCRAFTPlayEntitySound(hitSound, victim, WARCRAFTGetSoundLevel());
}

// Runs target selection, turning, movement, and attack entry while alive.
function TickAlive() {
    local dt = currentThinkInterval;

    if (attackCooldownLeft > 0.0) {
        attackCooldownLeft -= dt;
    }

    targetRefreshLeft -= dt;
    if (targetRefreshLeft <= 0.0) {
        targetRefreshLeft = target == null ? idleTargetRefreshInterval : targetRefreshInterval;
        tauntActive = false;
        RefreshTarget();
    }

    if (target == null || !IsValidTarget(target) || (!tauntActive && !IsTargetAvailable(target))) {
        SetTarget(null);
        targetRefreshLeft = 0.0;
        SetState(STATE_STAND);
        return;
    }

    TurnToward(target.GetCenter());

    local distSqr = (target.GetCenter() - self.GetCenter()).LengthSqr();
    if (attackType == "flame") {
        TickFlamethrower(distSqr, dt);
        return;
    }

    // Leap and ranged mode; falls through to the normal melee chase/swing.
    if ((leapEnabled || rangedEnabled) && TickLeapAndRanged(distSqr, dt)) {
        return;
    }

    if (distSqr <= attackRangeSqr && attackCooldownLeft <= 0.0 && state != STATE_ATTACK) {
        BeginAttack();
        return;
    }

    if (state != STATE_ATTACK) {
        if (distSqr > moveResumeRangeSqr) {
            SetState(STATE_RUN);
            local moved = MoveForward();
            if (!moved) {
                // Unreachable/blocked path: stop and wait for a new target.
                SetTarget(null);
                targetRefreshLeft = 0.0;
                SetState(STATE_STAND);
            }
        }
        else {
            SetState(STATE_STAND);
        }
    }
}

function GetNextThinkInterval() {
    // Smooth arc while leaping.
    if (state == STATE_LEAP) {
        return 0.03;
    }

    if (state == STATE_ATTACK) {
        return thinkIntervalActive;
    }

    if (target != null) {
        return thinkIntervalActive;
    }

    return thinkIntervalIdle;
}

// Main NPC think loop that updates health, state transitions, and behavior.
function Think() {
    if (!self.IsValid() || !started) {
        return;
    }

    // Fallback for entities that do not reliably fire damage outputs.
    SyncHealthFromEntity(true);

    if (state != STATE_DEATH && IsNpcDead()) {
        if ("WARCRAFTOnNPCKill" in getroottable()) { ::WARCRAFTOnNPCKill(lastAttacker); }
        SetTarget(null);
        deathHandled = true;
        pendingShotTarget = null;
        ::WARCRAFTMakeCorpse(self);
        WARCRAFTPlayEntitySound(deathSound, self, WARCRAFTGetSoundLevel());
        // Killed mid-leap: drop to the ground instead of dying in the air.
        if (state == STATE_LEAP) {
            SnapToGround();
        }
        SetState(STATE_DEATH);
    }

    // Stunned: drop any attack in progress and stand still until it wears off.
    // A leap already in the air still lands.
    local stunned = state != STATE_DEATH && state != STATE_LEAP && Time() < stunnedUntil;
    if (stunned && state != STATE_STAND) {
        SetState(STATE_STAND);
    }

    switch (stunned ? -1 : state) {
        case -1: {
            break;
        }
        case STATE_ATTACK: {
            TickAttack(currentThinkInterval);
            break;
        }
        case STATE_LEAP: {
            TickLeap(currentThinkInterval);
            break;
        }
        case STATE_DEATH: {
            TickDeath(currentThinkInterval);
            break;
        }
        default: {
            TickAlive();
            break;
        }
    }

    ScheduleThink(GetNextThinkInterval());
}
