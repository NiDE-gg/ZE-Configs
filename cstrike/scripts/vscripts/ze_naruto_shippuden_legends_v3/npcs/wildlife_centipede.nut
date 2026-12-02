if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

// Animation names used by the centipede state machine.

local ANIM_STAND = "stand"; // Idle stand animation used after emerging.
local ANIM_DIG_UP = "digUp"; // Emerge animation used when bursting out of the ground.
local ANIM_DIG_DOWN = "digDown"; // Burrow animation used when returning underground.
local ANIM_HIDDEN = "hidden"; // Hidden idle animation used while underground.

local DIG_UP_SOUND = NARUTO_CONST.SOUND_BURROW_WORM_PRECAST; // Burrow audio cue reused for emerge, burrow, and death cleanup.
local PROFILE_CENTIPEDE = "Centipede"; // Profile key used by map scripts to identify centipede NPCs.

// State machine order for the underground ambush loop.
local STATE_HIDDEN = 0; // Hidden underground waiting state.
local STATE_DIG_UP = 1; // Dig-up transition state before the burst attack.
local STATE_STAND = 2; // Above-ground idle state between burrow cycles.
local STATE_DIG_DOWN = 3; // Dig-down transition state when returning underground.
local STATE_DEATH = 4; // Death cleanup state.

local state = STATE_HIDDEN; // Current centipede state-machine state.
local profileName = PROFILE_CENTIPEDE; // Current profile identifier for this centipede NPC.
local npcName = "Centipede"; // Display name used by the centipede healthbar.
local markerName = ""; // Optional marker entity name cleaned up on death.
local thinkInterval = 0.1; // Fixed think interval for the centipede controller.
local hiddenWaitMin = 1.5; // Minimum hidden wait time before trying another emerge cycle.
local hiddenWaitMax = 3.0; // Maximum hidden wait time before trying another emerge cycle.
local digUpTime = 0.9; // Duration of the dig-up animation/state.
local digUpHitTime = 0.35; // Time during dig-up when the burst hit should fire.
local standTime = 6.0; // Duration spent above ground before burrowing again.
local digDownTime = 0.8; // Duration of the dig-down animation/state.
local deathCleanupDelay = 1.0; // Delay before the dead centipede entity is removed.
local burstRadius = 150.0; // Radius used by the emerge burst attack.
local burstDamage = 10.0; // Damage dealt by the emerge burst attack.
local burstForceXY = 220.0; // Horizontal push strength applied by the emerge burst.
local burstForceZ = 350.0; // Vertical push strength applied by the emerge burst.
local aggroRange = 2500.0; // Search radius used to find emerge targets.
local healthScaleByAliveCt = true; // Enables health scaling from alive CT count.
local hpPerAliveCt = 50; // Additional HP granted per alive CT.
local baseHealth = 600; // Base scripted health before CT scaling.
local maxHealth = 8000; // Maximum scripted health value.
local currentHealth = 600; // Current scripted health value.
local engineHealthProxy = 100000; // Engine health proxy used to prevent model breakage.
local lastEngineHealth = 100000; // Cached previous engine health used by sync logic.
local healthbarInterval = 0.10; // Interval used by the healthbar helper.
local healthbarShowDuration = 1.00; // Duration the healthbar remains visible after damage.
local healthbarShowLeft = 0.0; // Remaining healthbar visibility time.
local healthbarActive = false; // Tracks whether the scripted healthbar is active.
local started = false; // True once the NPC controller has started.
local deathHandled = false; // True after death handling has started.
local healthInitialized = false; // True once health proxy outputs have been connected.
local stateTimeLeft = 0.0; // Remaining time in the current centipede state.
local burstFired = false; // Tracks whether the current emerge burst has already fired.

// Sets the profile key used to resolve NPC behavior tuning.
function SetProfile(nextProfileName) {
    if (nextProfileName == null || nextProfileName == "") {
        profileName = PROFILE_CENTIPEDE;
        return;
    }

    profileName = nextProfileName;
}

// Sets the displayed NPC name for health bar updates.
function SetNpcName(nextNpcName) {
    if (nextNpcName == null || nextNpcName == "") {
        npcName = "Centipede";
        return;
    }

    npcName = nextNpcName;
}

// Sets the optional marker entity name to clean up on death.
function SetMarkerName(nextMarkerName) {
    if (nextMarkerName == null || nextMarkerName == "") {
        markerName = "";
        return;
    }

    markerName = nextMarkerName;
}

// Removes an assigned marker entity to avoid leaving stray helper props.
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

// Updates max health baseline and reapplies proxy health if already active.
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

// Scales spawn health from current alive CT count when enabled.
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

// Applies the script-side health proxy onto the entity.
function ApplyEntityHealth() {
    if (!NarutoIsValidEntity(self)) {
        return;
    }

    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
}

// Advances and displays the NPC health bar HUD state.
function DisplayHealth() {
    local hpState = NarutoHealthbarTick(self, started, deathHandled, healthbarShowLeft, healthbarInterval, npcName, currentHealth, maxHealth, "DisplayHealth");
    healthbarActive = hpState.active;
    healthbarShowLeft = hpState.showLeft;
}

// Pulls damage from the engine health proxy and optionally reveals health bar on hit.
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

// Connects damage outputs once and clamps current health into the legal range.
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

// Refreshes proxy health after damage callbacks.
function OnDamaged() {
    if (!started || deathHandled || !NarutoIsValidEntity(self)) {
        return;
    }

    SyncHealthFromEntity(true);
}

function IsNpcDead() {
    return currentHealth <= 0;
}

// Projects an origin onto nearby ground to avoid underground/airborne spawn offsets.
function ResolveGroundOrigin(origin) {
    local trace = {
        start = Vector(origin.x, origin.y, origin.z + 96.0)
        end = Vector(origin.x, origin.y, origin.z - 2048.0)
        mask = 16513
    };

    TraceLineEx(trace);
    if (trace.hit) {
        return trace.endpos + Vector(0, 0, 2.0);
    }

    return origin;
}

// Spawns a short dirt puff effect at the provided origin.
function SpawnDirtBurst(origin) {
    local dust = Entities.CreateByClassname("env_dustpuff");
    if (!NarutoIsValidEntity(dust)) {
        return;
    }

    dust.SetAbsOrigin(origin);
    dust.DispatchSpawn();
    EntFireByHandle(dust, "Kill", "", 0.5, null, null);
}

// Picks a random alive CT in aggro range as the emerge target.
function PickRandomAliveCT() {
    local candidates = [];
    local selfOrigin = self.GetOrigin();

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", selfOrigin, aggroRange); ) {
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

// Deals emerge burst damage and applies a one-shot launch to CT targets.
function DealBurstDamage(player, burstOrigin) {
    local forceDir = player.GetCenter() - burstOrigin;
    forceDir.z = 0;

    NarutoDealDamageWithImpact(self, player, burstDamage, NARUTO_CONST.DMG_GENERIC, forceDir, burstForceXY, burstForceZ);

    try {
        local pushDir = Vector(forceDir.x, forceDir.y, 0);
        if (pushDir.LengthSqr() <= 0.01) {
            pushDir = Vector(1, 0, 0);
        }
        else {
            pushDir.Norm();
        }

        local force = Vector(pushDir.x * burstForceXY, pushDir.y * burstForceXY, burstForceZ);
        NetProps.SetPropVector(player, "m_vecBaseVelocity", force);
    }
    catch (e) {
        player.SetAbsOrigin(player.GetOrigin() + Vector(0, 0, 18.0));
    }
}

// Triggers the emerge AoE around current centipede position.
function DoEmergeBurst() {
    local burstOrigin = self.GetCenter();
    SpawnDirtBurst(burstOrigin);

    for (local player = null; player = Entities.FindByClassnameWithin(player, "player", burstOrigin, burstRadius); ) {
        if (!NarutoIsCT(player) || !player.IsAlive()) {
            continue;
        }

        DealBurstDamage(player, burstOrigin);
    }
}

// Applies state transitions, animation changes, and transition sounds.
function SetState(nextState) {
    if (state == nextState) {
        return;
    }

    state = nextState;
    local soundLevel = NarutoGetSoundLevel();

    switch (state) {
        case STATE_HIDDEN: {
            NarutoSetAnimation(self, ANIM_HIDDEN, ANIM_HIDDEN);
            break;
        }
        case STATE_DIG_UP: {
            NarutoPlayEntitySound(DIG_UP_SOUND, self, soundLevel);
            NarutoSetAnimation(self, ANIM_DIG_UP, ANIM_STAND);
            break;
        }
        case STATE_STAND: {
            NarutoSetAnimation(self, ANIM_STAND, ANIM_STAND);
            break;
        }
        case STATE_DIG_DOWN: {
            NarutoPlayEntitySound(DIG_UP_SOUND, self, soundLevel);
            NarutoSetAnimation(self, ANIM_DIG_DOWN, ANIM_HIDDEN);
            break;
        }
        case STATE_DEATH: {
            CleanupMarker();
            NarutoPlayEntitySound(DIG_UP_SOUND, self, soundLevel);
            NarutoSetAnimation(self, ANIM_DIG_DOWN, ANIM_HIDDEN);
            break;
        }
    }
}

// Moves the NPC into hidden wait state until next emerge attempt.
function EnterHidden(waitTime) {
    burstFired = false;
    stateTimeLeft = waitTime;
    SetState(STATE_HIDDEN);
}

// Teleports beneath a valid target and starts emerge animation timing.
function BeginEmergeOnPlayer(player) {
    if (!NarutoIsValidEntity(player) || !player.IsAlive()) {
        EnterHidden(RandomFloat(hiddenWaitMin, hiddenWaitMax));
        return;
    }

    local emergeOrigin = ResolveGroundOrigin(player.GetOrigin());
    self.SetAbsOrigin(emergeOrigin);
    burstFired = false;
    stateTimeLeft = digUpTime;
    SpawnDirtBurst(emergeOrigin);
    SetState(STATE_DIG_UP);
}

// Advances the hidden timer and starts a new emerge cycle when ready.
function TickHidden(dt) {
    stateTimeLeft -= dt;
    if (stateTimeLeft > 0.0) {
        return;
    }

    local player = PickRandomAliveCT();
    if (!NarutoIsValidEntity(player)) {
        EnterHidden(RandomFloat(hiddenWaitMin, hiddenWaitMax));
        return;
    }

    BeginEmergeOnPlayer(player);
}

// Advances the dig-up phase and triggers the burst hit at the configured time.
function TickDigUp(dt) {
    stateTimeLeft -= dt;

    if (!burstFired && (digUpTime - stateTimeLeft) >= digUpHitTime) {
        burstFired = true;
        DoEmergeBurst();
    }

    if (stateTimeLeft <= 0.0) {
        stateTimeLeft = standTime;
        SetState(STATE_STAND);
    }
}

// Advances the above-ground stand phase until the NPC burrows again.
function TickStand(dt) {
    stateTimeLeft -= dt;
    if (stateTimeLeft <= 0.0) {
        stateTimeLeft = digDownTime;
        SetState(STATE_DIG_DOWN);
    }
}

// Advances the dig-down phase until the NPC returns to hidden state.
function TickDigDown(dt) {
    stateTimeLeft -= dt;
    if (stateTimeLeft <= 0.0) {
        EnterHidden(RandomFloat(hiddenWaitMin, hiddenWaitMax));
    }
}

// Counts down death cleanup and removes the dead entity when the timer ends.
function TickDeath(dt) {
    stateTimeLeft -= dt;
    if (stateTimeLeft <= 0.0 && NarutoIsValidEntity(self)) {
        started = false;
        self.AcceptInput("Kill", null, null, null);
    }
}

// Schedules the next think callback for this controller.
function ScheduleThink(delay) {
    EntFireByHandle(self, "CallScriptFunction", "NIDE_Centipede_Think", delay, null, null);
}

// Starts the centipede controller and schedules the initial hidden cycle.
function Start() {
    if (started) {
        return;
    }

    started = true;
    deathHandled = false;
    healthbarActive = false;
    healthbarShowLeft = 0.0;
    ApplySpawnHealthScale();
    InitializeHealth();
    EnterHidden(RandomFloat(0.5, 1.5));
    ScheduleThink(thinkInterval);
}

// Stops the controller and hides the scripted healthbar.
function Stop() {
    started = false;
    healthbarActive = false;
    healthbarShowLeft = 0.0;
}

function OnPostSpawn() {
}

// Main think loop that updates health, state transitions, and ambush behavior.
function Think() {
    if (!started || !NarutoIsValidEntity(self)) {
        return;
    }

    SyncHealthFromEntity();

    if (state != STATE_DEATH && IsNpcDead()) {
        deathHandled = true;
        healthbarActive = false;
        healthbarShowLeft = 0.0;
        stateTimeLeft = deathCleanupDelay;
        NetProps.SetPropInt(self, "m_takedamage", 0);
        SetState(STATE_DEATH);
    }

    switch (state) {
        case STATE_HIDDEN: {
            TickHidden(thinkInterval);
            break;
        }
        case STATE_DIG_UP: {
            TickDigUp(thinkInterval);
            break;
        }
        case STATE_STAND: {
            TickStand(thinkInterval);
            break;
        }
        case STATE_DIG_DOWN: {
            TickDigDown(thinkInterval);
            break;
        }
        case STATE_DEATH: {
            TickDeath(thinkInterval);
            break;
        }
    }

    ScheduleThink(thinkInterval);
}

// NiDE: scheduled with CallScriptFunction instead of RunScriptCode "Think()", so no code string is
// compiled on every think and a slow think shows as "NIDE_Centipede_Think" in SCRIPT PERF warnings instead of
// "main". CallScriptFunction does not set activator/caller: they are set to null here, as the
// RunScriptCode call (null activator/caller) did, because DisplayHealth -> NarutoHealthbarTick
// reads activator.
function NIDE_Centipede_Think() {
    activator <- null;
    caller <- null;
    Think();
}
