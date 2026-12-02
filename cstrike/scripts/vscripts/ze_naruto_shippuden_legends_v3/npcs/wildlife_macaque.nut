if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

local ANIM_STAND = "stand"; // Idle stand animation used while the macaque is not throwing.
local ANIM_THROW_START = "throwStart"; // Startup animation for the rock throw attack.
local ANIM_THROW_LOOP = "throwLoop"; // Loop animation used while winding up the throw.
local ANIM_THROW_END = "throwEnd"; // Recovery animation played after the throw releases.
local ANIM_DEATH = "death"; // Death animation played once when the macaque dies.
local ANIM_DEAD = "dead"; // Final static death pose after the death animation completes.
local PROFILE_MACAQUE = "Macaque"; // Profile key used by map scripts to identify macaque NPCs.
local STATE_STAND = 0; // Standing/idle state id.
local STATE_THROW = 1; // Active throw attack state id.
local STATE_DEATH = 2; // Death cleanup state id.

local state = STATE_STAND; // Current high-level state for the macaque controller.
local profileName = PROFILE_MACAQUE; // Current profile identifier for this macaque NPC.
local npcName = "Macaque"; // Display name used by the macaque healthbar.
local markerName = ""; // Optional marker entity name cleaned up on death.
local target = null; // Current target player selected for throwing.
local thinkIntervalActive = 0.10; // Think interval used while the macaque has an active target.
local thinkIntervalIdle = 0.25; // Think interval used while the macaque is idle.
local currentThinkInterval = 0.10; // Current scheduled think interval.
local targetRefreshInterval = 0.7; // Target refresh cadence while the macaque has a target.
local idleTargetRefreshInterval = 1.2; // Target refresh cadence while the macaque is idle.
local targetRefreshLeft = 0.0; // Remaining time until the next target refresh.
local throwRange = 1500.0; // Maximum throw range for selecting targets.
local throwMinRange = 50.0; // Minimum throw range to avoid self-near targets.
local throwCooldown = 1.5; // Cooldown between throw attacks.
local throwCooldownLeft = 0.0; // Remaining cooldown time until another throw can start.
local throwStartTime = 0.35; // Duration of the throw startup phase.
local throwLoopTime = 0.45; // Duration of the throw loop phase.
local throwEndTime = 0.25; // Duration of the throw recovery phase.
local throwPhase = 0; // Current phase in the throw attack state machine.
local throwTimeLeft = 0.0; // Remaining time in the current throw phase.
local throwLaunched = false; // Tracks whether the rock has already launched this throw.
local throwStartSound = NARUTO_CONST.SOUND_GORILLA_AGGRO; // Sound played when the throw animation starts.
local throwEndSound = NARUTO_CONST.SOUND_GORILLA_ATTACK; // Sound played when the throw releases.
local deathSound = NARUTO_CONST.SOUND_GORILLA_DEATH; // Sound played when the macaque dies.
local rockModel = NARUTO_CONST.MODEL_MACAQUE_ROCK; // Model used for the held and thrown rock prop.
local heldRock = null; // Active held rock entity parented to the macaque during windup.
local rockAttachName = "attachment"; // Attachment name used to parent the held rock to the model.
local projectileGravity = 950.0; // Gravity applied to active rock projectiles.
local projectileLifetime = 4.0; // Maximum lifetime of an active rock projectile.
local projectileHitRadius = 60.0; // Direct hit radius used for rock/player checks.
local projectileSplashRadius = 80.0; // Splash radius used when the rock impacts.
local projectileDamage = 10.0; // Damage dealt by a rock impact.
local projectileForceXy = 320.0; // Horizontal force applied by a rock impact.
local projectileForceZ = 240.0; // Vertical force applied by a rock impact.
local projectileSpeedXy = 900.0; // Horizontal launch speed used for projectile arc calculation.
local projectileArcBonus = 65.0; // Extra upward bias added to the projectile arc.
local projectilePlayerCheckInterval = 0.20; // Interval for repeated player collision checks during flight.
local activeProjectiles = []; // Stores all currently active rock projectiles.
local throwRangeSqr = 0.0; // Cached squared maximum throw range.
local throwMinRangeSqr = 0.0; // Cached squared minimum throw range.
local started = false; // True once the macaque controller has started.
local deathHandled = false; // True after death handling has started.
local healthInitialized = false; // True once health proxy outputs have been connected.
local healthbarInterval = 0.10; // Interval used by the scripted healthbar helper.
local healthbarShowDuration = 1.00; // Duration the healthbar remains visible after damage.
local healthbarShowLeft = 0.0; // Remaining healthbar visibility time.
local healthbarActive = false; // Tracks whether the healthbar helper is active.
local healthScaleByAliveCt = true; // Enables health scaling from alive CT count.
local hpPerAliveCt = 50; // Additional HP granted per alive CT.
local baseHealth = 600; // Base scripted health before CT scaling.
local maxHealth = 7000; // Maximum scripted health value.
local currentHealth = 600; // Current scripted health value.
local engineHealthProxy = 100000; // Engine health proxy used to prevent model breakage.
local lastEngineHealth = 100000; // Cached previous engine health used by sync logic.
local deathCleanupDelay = 6.0; // Delay before the dead macaque entity is removed.
local deathCleanupLeft = 0.0; // Remaining time until the dead macaque entity is removed.

// Sets the current profile identifier for this macaque NPC.
function SetProfile(nextProfileName) {
    if (nextProfileName == null || nextProfileName == "") {
        profileName = PROFILE_MACAQUE;
        return;
    }

    profileName = nextProfileName;
}

// Sets the display name used by the macaque healthbar.
function SetNpcName(nextNpcName) {
    if (nextNpcName == null || nextNpcName == "") {
        npcName = "Macaque";
        return;
    }

    npcName = nextNpcName;
}

// Sets the optional marker entity name cleaned up on death.
function SetMarkerName(nextMarkerName) {
    if (nextMarkerName == null || nextMarkerName == "") {
        markerName = "";
        return;
    }

    markerName = nextMarkerName;
}

// Removes the assigned marker entity when it exists.
function CleanupMarker() {
    if (markerName == null || markerName == "") {
        return;
    }

    local marker = Entities.FindByName(null, markerName);
    if (NarutoIsValidEntity(marker)) {
        marker.AcceptInput("Kill", null, null, null);
    }

    markerName = "";
}

// Overrides the macaque base and maximum scripted health.
function SetMaxHealth(nextMaxHealth) {
    local parsedMaxHealth = nextMaxHealth.tointeger();
    if (parsedMaxHealth <= 0) {
        parsedMaxHealth = 1;
    }

    baseHealth = parsedMaxHealth;
    maxHealth = parsedMaxHealth;
    currentHealth = parsedMaxHealth;

    if (started) {
        ApplyEntityHealth();
    }
}

// Scales spawn health using the alive CT count when enabled.
function ApplySpawnHealthScale() {
    local scaledHealth = baseHealth;

    if (healthScaleByAliveCt) {
        scaledHealth = baseHealth + (NarutoCountAliveCTPlayers() * hpPerAliveCt);
    }

    if (scaledHealth <= 0) {
        scaledHealth = 1;
    }

    maxHealth = scaledHealth;
    currentHealth = scaledHealth;
}

// Pushes the script-side health proxy value onto the entity.
function ApplyEntityHealth() {
    if (!NarutoIsValidEntity(self)) {
        return;
    }

    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
}

// Updates the macaque healthbar HUD state.
function DisplayHealth() {
    local hpState = NarutoHealthbarTick(self, started, deathHandled, healthbarShowLeft, healthbarInterval, npcName, currentHealth, maxHealth, "DisplayHealth");
    healthbarActive = hpState.active;
    healthbarShowLeft = hpState.showLeft;
}

// Synchronizes script health from the engine proxy and reveals the healthbar on damage.
function SyncHealthFromEntity(showBarOnDamage = false) {
    local syncResult = NarutoSyncProxyHealth(self, deathHandled, engineHealthProxy, lastEngineHealth, currentHealth);
    if (syncResult == null) {
        return;
    }

    lastEngineHealth = syncResult.lastEngineHealth;
    currentHealth = syncResult.currentHealth;

    if (showBarOnDamage && syncResult.damageTaken > 0) {
        healthbarShowLeft = healthbarShowDuration;

        if (!healthbarActive) {
            healthbarActive = true;
            DisplayHealth();
        }
    }
}

// Initializes health proxy state and damage output hooks.
function InitializeHealth() {
    if (healthInitialized) {
        return;
    }

    healthInitialized = true;
    currentHealth = NarutoMinValue(NarutoMaxValue(currentHealth, 0), maxHealth);
    ApplyEntityHealth();
    self.ConnectOutput("OnDamaged", "OnDamaged");
    self.ConnectOutput("OnHealthChanged", "OnDamaged");
}

// Handles engine damage callbacks by syncing scripted health.
function OnDamaged() {
    if (!started || deathHandled || !NarutoIsValidEntity(self)) {
        return;
    }

    SyncHealthFromEntity(true);
}

function IsNpcDead() {
    return currentHealth <= 0;
}

// Kills the currently held rock entity if one exists.
function CleanupHeldRock() {
    if (!NarutoIsValidEntity(heldRock)) {
        heldRock = null;
        return;
    }

    EntFireByHandle(heldRock, "Kill", "", 0.0, null, null);
    heldRock = null;
}

// Spawns and parents a held rock prop for the throw windup.
function SpawnHeldRock() {
    CleanupHeldRock();

    local rock = Entities.CreateByClassname("prop_dynamic_override");
    if (!NarutoIsValidEntity(rock)) {
        return;
    }

    rock.KeyValueFromString("model", rockModel);
    rock.KeyValueFromInt("solid", 0);
    rock.KeyValueFromInt("disablereceiveshadows", 1);
    rock.KeyValueFromInt("disableshadows", 1);
    rock.DispatchSpawn();

    rock.SetAbsOrigin(self.GetCenter());

    local selfName = self.GetName();
    if (selfName != null && selfName != "") {
        EntFireByHandle(rock, "SetParent", selfName, 0.0, self, self);
        EntFireByHandle(rock, "SetParentAttachment", rockAttachName, 0.01, self, self);
    }

    heldRock = rock;
}

// Builds a projectile velocity that arcs from the start position toward the target.
function MakeProjectileVelocity(startPos, targetPos) {
    local toTarget = targetPos - startPos;
    local toTargetFlat = Vector(toTarget.x, toTarget.y, 0);
    local distFlat = toTargetFlat.Length();
    local dirFlat = Vector(1, 0, 0);
    if (distFlat > 0.01) {
        dirFlat = Vector(toTargetFlat.x, toTargetFlat.y, 0);
        dirFlat.Norm();
    }

    local timeEstimate = distFlat / projectileSpeedXy;
    if (timeEstimate < 0.12) {
        timeEstimate = 0.12;
    }

    local velZ = (toTarget.z / timeEstimate) + (0.5 * projectileGravity * timeEstimate) + projectileArcBonus;
    local velXy = Vector(dirFlat.x * projectileSpeedXy, dirFlat.y * projectileSpeedXy, 0);
    return Vector(velXy.x, velXy.y, velZ);
}

// Launches the held rock toward the current or fallback target.
function LaunchRock() {
    if (!NarutoIsValidEntity(heldRock)) {
        return;
    }

    local launchOrigin = self.GetCenter() + self.GetForwardVector() * 24 + Vector(0, 0, 46);
    local aimTarget = target;
    if (!NarutoIsValidEntity(aimTarget) || !NarutoIsCT(aimTarget) || !aimTarget.IsAlive()) {
        aimTarget = PickRandomAliveCTInThrowRange(self.GetOrigin());
    }

    local targetPos = NarutoIsValidEntity(aimTarget) ? aimTarget.GetCenter() : (launchOrigin + self.GetForwardVector() * 480 + Vector(0, 0, 20));
    local projectileVelocity = MakeProjectileVelocity(launchOrigin, targetPos);

    EntFireByHandle(heldRock, "ClearParent", "", 0.0, null, null);
    heldRock.SetAbsOrigin(launchOrigin);
    // Fallback cleanup: if this NPC is removed externally and Think() stops,
    // the rock still auto-kills instead of hanging in the air.
    EntFireByHandle(heldRock, "Kill", "", projectileLifetime + 0.25, null, null);

    local projectileEntry = {
        ent = heldRock,
        vel = projectileVelocity,
        lifeLeft = projectileLifetime,
        playerCheckLeft = 0.0
    };
    activeProjectiles.append(projectileEntry);

    heldRock = null;
}

// Applies rock impact damage, force, and dust FX, then destroys the projectile.
function ImpactProjectile(projectileEntry, impactPos) {
    if (!NarutoIsValidEntity(projectileEntry.ent)) {
        return;
    }

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", impactPos, projectileSplashRadius); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        local toPlayer = player.GetCenter() - impactPos;
        NarutoDealDamageWithImpact(self, player, projectileDamage, NARUTO_CONST.DMG_GENERIC, toPlayer, projectileForceXy, projectileForceZ);
    }

    local dust = Entities.CreateByClassname("env_dustpuff");
    if (NarutoIsValidEntity(dust)) {
        dust.SetAbsOrigin(impactPos);
        dust.DispatchSpawn();
        EntFireByHandle(dust, "Kill", "", 0.6, null, null);
    }

    EntFireByHandle(projectileEntry.ent, "Kill", "", 0.0, null, null);
}

// Advances active rock projectiles and resolves impacts or expiry.
function TickProjectiles(dt) {
    local survivors = [];

    foreach (projectileEntry in activeProjectiles) {
        if (!NarutoIsValidEntity(projectileEntry.ent)) {
            continue;
        }

        local startPos = projectileEntry.ent.GetOrigin();
        projectileEntry.vel.z -= projectileGravity * dt;
        local nextPos = startPos + projectileEntry.vel * dt;

        local trace = {
            start = startPos,
            end = nextPos,
            mask = 16513,
            ignore = projectileEntry.ent
        };
        TraceLineEx(trace);

        local didImpact = false;
        local impactPos = nextPos;

        if (trace.hit) {
            didImpact = true;
            impactPos = trace.endpos;
        }
        else {
            projectileEntry.playerCheckLeft -= dt;
            if (projectileEntry.playerCheckLeft <= 0.0) {
                projectileEntry.playerCheckLeft = projectilePlayerCheckInterval;

                for (local player = null; player = Entities.FindByClassnameWithin(player, "player", nextPos, projectileHitRadius); ) {
                    if (!NarutoIsCT(player) || !player.IsAlive()) {
                        continue;
                    }

                    didImpact = true;
                    impactPos = player.GetCenter();
                    break;
                }
            }
        }

        if (didImpact) {
            ImpactProjectile(projectileEntry, impactPos);
            continue;
        }

        projectileEntry.ent.SetAbsOrigin(nextPos);
        projectileEntry.lifeLeft -= dt;
        if (projectileEntry.lifeLeft <= 0.0) {
            EntFireByHandle(projectileEntry.ent, "Kill", "", 0.0, null, null);
            continue;
        }

        survivors.append(projectileEntry);
    }

    activeProjectiles = survivors;
}

// Destroys any active rock projectiles that still exist.
function CleanupProjectiles() {
    foreach (projectileEntry in activeProjectiles) {
        if (NarutoIsValidEntity(projectileEntry.ent)) {
            EntFireByHandle(projectileEntry.ent, "Kill", "", 0.0, null, null);
        }
    }

    activeProjectiles.clear();
}

function IsValidCombatTarget(player) {
    return NarutoIsCT(player) && player.IsAlive();
}

// Picks a random alive CT target within valid throw range.
function PickRandomAliveCTInThrowRange(origin) {
    local candidates = [];

    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!IsValidCombatTarget(player)) {
            continue;
        }

        local delta = player.GetOrigin() - origin;
        local distSqr = delta.LengthSqr();
        if (distSqr < throwMinRangeSqr || distSqr > throwRangeSqr) {
            continue;
        }

        candidates.append(player);
    }

    if (candidates.len() == 0) {
        return null;
    }

    return candidates[RandomInt(0, candidates.len() - 1)];
}

// Turns the macaque to face the supplied target entity.
function FaceTarget(faceTarget) {
    if (!NarutoIsValidEntity(faceTarget) || !NarutoIsValidEntity(self)) {
        return;
    }

    local faceDir = faceTarget.GetOrigin() - self.GetOrigin();
    faceDir.z = 0;
    if (faceDir.LengthSqr() <= 0.01) {
        return;
    }

    faceDir.Norm();
    local yaw = atan2(faceDir.y, faceDir.x) * (180.0 / PI);
    local oldAngles = self.GetAbsAngles();
    self.SetAbsAngles(QAngle(oldAngles.x, yaw, oldAngles.z));
}

// Starts the throw state machine and spawns the held rock prop.
function BeginThrow() {
    FaceTarget(target);

    throwPhase = 0;
    throwTimeLeft = throwStartTime;
    throwLaunched = false;

    SpawnHeldRock();

    NarutoPlayEntitySound(throwStartSound, self, NarutoGetSoundLevel());
    NarutoSetAnimation(self, ANIM_THROW_START, ANIM_THROW_START);
}

// Advances the throw phase machine and launches the rock at the correct time.
function TickThrow(dt) {
    throwTimeLeft -= dt;

    if (throwPhase == 0 && throwTimeLeft <= 0.0) {
        throwPhase = 1;
        throwTimeLeft = throwLoopTime;
        NarutoSetAnimation(self, ANIM_THROW_LOOP, ANIM_THROW_LOOP);
        return;
    }

    if (throwPhase == 1 && throwTimeLeft <= 0.0) {
        throwPhase = 2;
        throwTimeLeft = throwEndTime;
        NarutoSetAnimation(self, ANIM_THROW_END, ANIM_STAND);
        return;
    }

    if (throwPhase == 2 && !throwLaunched) {
        throwLaunched = true;
        NarutoPlayEntitySound(throwEndSound, self, NarutoGetSoundLevel());
        LaunchRock();
    }

    if (throwPhase == 2 && throwTimeLeft <= 0.0) {
        throwPhase = 0;
        throwTimeLeft = 0.0;
        state = STATE_STAND;
        NarutoSetAnimation(self, ANIM_STAND, ANIM_STAND);
    }
}

// Runs idle targeting logic and begins a throw when possible.
function TickStand(dt) {
    if (state != STATE_STAND) {
        state = STATE_STAND;
        NarutoSetAnimation(self, ANIM_STAND, ANIM_STAND);
    }

    if (throwCooldownLeft > 0.0) {
        throwCooldownLeft -= dt;
    }

    if (targetRefreshLeft <= 0.0) {
        target = PickRandomAliveCTInThrowRange(self.GetOrigin());
        targetRefreshLeft = target == null ? idleTargetRefreshInterval : targetRefreshInterval;
    }
    else {
        targetRefreshLeft -= dt;
    }

    local canThrow = NarutoIsValidEntity(target) && throwCooldownLeft <= 0.0;
    if (canThrow) {
        state = STATE_THROW;
        throwCooldownLeft = throwCooldown;
        BeginThrow();
        return;
    }

    currentThinkInterval = NarutoIsValidEntity(target) ? thinkIntervalActive : thinkIntervalIdle;
}

// Performs one-time death cleanup for held props, projectiles, and state.
function HandleDeath() {
    if (deathHandled) {
        return;
    }

    deathHandled = true;
    target = null;
    CleanupMarker();
    CleanupHeldRock();
    CleanupProjectiles();

    NarutoPlayEntitySound(deathSound, self, NarutoGetSoundLevel());
    NarutoSetAnimation(self, ANIM_DEATH, ANIM_DEAD);
    deathCleanupLeft = deathCleanupDelay;
}

// Counts down death cleanup and removes the macaque entity when the timer ends.
function TickDeath(dt) {
    deathCleanupLeft -= dt;
    if (deathCleanupLeft <= 0.0) {
        EntFireByHandle(self, "Kill", "", 0.0, null, null);
    }
}

// Main think loop that updates health, projectile simulation, and throw behavior.
function Think() {
    if (!started || !NarutoIsValidEntity(self)) {
        return;
    }

    SyncHealthFromEntity(true);
    if (activeProjectiles.len() > 0) {
        TickProjectiles(currentThinkInterval);
    }

    if (deathHandled || IsNpcDead()) {
        if (!deathHandled) {
            HandleDeath();
        }

        TickDeath(currentThinkInterval);
        EntFireByHandle(self, "CallScriptFunction", "NIDE_Macaque_Think", currentThinkInterval, null, null);
        return;
    }

    if (state == STATE_THROW) {
        TickThrow(currentThinkInterval);
    }
    else {
        TickStand(currentThinkInterval);
    }

    EntFireByHandle(self, "CallScriptFunction", "NIDE_Macaque_Think", currentThinkInterval, null, null);
}

function Start() {
    if (started || !NarutoIsValidEntity(self)) {
        return;
    }

    started = true;

    throwRangeSqr = throwRange * throwRange;
    throwMinRangeSqr = throwMinRange * throwMinRange;

    ApplySpawnHealthScale();
    InitializeHealth();

    state = STATE_STAND;
    NarutoSetAnimation(self, ANIM_STAND, ANIM_STAND);

    currentThinkInterval = thinkIntervalActive;
    targetRefreshLeft = 0.0;
    throwCooldownLeft = 0.4;

    EntFireByHandle(self, "CallScriptFunction", "NIDE_Macaque_Think", currentThinkInterval, null, null);
}

// NiDE: scheduled with CallScriptFunction instead of RunScriptCode "Think()", so no code string is
// compiled on every think and a slow think shows as "NIDE_Macaque_Think" in SCRIPT PERF warnings instead of
// "main". CallScriptFunction does not set activator/caller: they are set to null here, as the
// RunScriptCode call (null activator/caller) did, because DisplayHealth -> NarutoHealthbarTick
// reads activator.
function NIDE_Macaque_Think() {
    activator <- null;
    caller <- null;
    Think();
}
