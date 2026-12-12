IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");
IncludeScript("ze_w40k_imperial_fortress_scripts/npcs/profiles/ranged_npc_profiles.nut");

// -----------------------------------------------------------------------
// Stationary ranged NPC (Necron Tomb Spider, Ork Nobz, ...).
// Spawned through the WARCRAFTSpawn* functions in main.nut, which use the
// shared NPC spawner (health proxy, marker sprite, lifetime), call
// SetProfile(name) and then Start(). Tuning, sounds and the look of the beam
// come from the profile (npcs/profiles/ranged_npc_profiles.nut).
//
// It never moves. While a CT is in range and in sight it turns toward them and
// shoots a beam from its laser attachment (shoot animation).
// Uses the same health/healthbar/death/EXP handling as the melee NPCs and can be
// stunned (WARCRAFTApplyStun) and taunted (SetTauntTarget).
// -----------------------------------------------------------------------

local ANIM_STAND          = "stand";
local ANIM_DEATH          = "death";
local ANIM_DEAD           = "dead";
local SHOOT_AIM_ANGLE     = 15.0;  // only fires when facing the target within this many degrees
local TURN_LERP           = 0.5;   // how quickly it turns toward the target each think
local TARGET_REFRESH      = 1.0;   // seconds between target re-checks
local EYE_HEIGHT          = 32.0;  // line-of-sight origin if the laser attachment is missing
local THINK_INTERVAL      = 0.1;
local DEATH_CLEANUP_DELAY = 6.0;

// Profile-driven settings (see ApplyProfile)
local profileName         = "Default";
local shootAnim           = "shoot";
local laserAttachment     = "laserstart";
local shootRange          = 1200.0;
local shootDamage         = 15;
local shootCooldown       = 1.5;
local shootDelay          = 0.3;
local beamTexture         = "sprites/laserbeam.vmt";
local beamColor           = "255 40 20";
local beamWidth           = 6;
local beamNoise           = 0;
local beamLife            = 0.15;
local shootSound          = "";
local deathSound          = "";

// Health (same proxy system as the melee NPCs)
local healthScaleByAliveCt = true;
local hpPerAliveCt        = 100;
local baseHealth          = 800;
local maxHealth           = 12000;
local currentHealth       = 800;
local engineHealthProxy   = 100000;
local lastEngineHealth    = 100000;

local npcName             = "Ranged NPC";
local markerName          = "";
local started             = false;
local deathHandled        = false;
local healthInitialized   = false;
local deathCleanupLeft    = 0.0;
local lastAttacker        = null;  // last CT that damaged it, credited for the kill

local target              = null;
local targetRefreshLeft   = 0.0;
local tauntUntil          = 0.0;   // forced target from SetTauntTarget until this time
local nextShotTime        = 0.0;
local stunnedUntil        = 0.0;
local pendingShotTarget   = null;  // shot waiting for shootDelay

// -----------------------------------------------------------------------
// Setup hooks used by the spawner and other scripts
// -----------------------------------------------------------------------

function ApplyProfile(settings) {
    shootAnim       = settings.shootAnim;
    laserAttachment = settings.laserAttachment;
    shootRange      = settings.shootRange;
    shootDamage     = settings.shootDamage;
    shootCooldown   = settings.shootCooldown;
    shootDelay      = settings.shootDelay;
    baseHealth      = settings.baseHealth;
    maxHealth       = settings.maxHealth;
    beamTexture     = settings.beamTexture;
    beamColor       = settings.beamColor;
    beamWidth       = settings.beamWidth;
    beamNoise       = settings.beamNoise;
    beamLife        = settings.beamLife;
    shootSound      = settings.shootSound;
    deathSound      = settings.deathSound;
}

function SetProfile(nextProfileName) {
    profileName = (nextProfileName == null || nextProfileName == "") ? "Default" : nextProfileName;
    ApplyProfile(WARCRAFTGetRangedNPCProfile(profileName));
}

function SetNpcName(nextNpcName) {
    npcName = (nextNpcName == null || nextNpcName == "") ? "Ranged NPC" : nextNpcName;
}

function SetMarkerName(nextMarkerName) {
    markerName = nextMarkerName == null ? "" : nextMarkerName;
}

function SetMaxHealth(nextMaxHealth) {
    baseHealth = WARCRAFTMaxValue(1, nextMaxHealth.tointeger());
    maxHealth = baseHealth;
    currentHealth = maxHealth;
    if (started)
        ApplyEntityHealth();
}

function IsNpcDead() {
    return currentHealth <= 0;
}

// Called by ::WARCRAFTApplyStun: no turning or shooting while stunned.
function ApplyStun(duration) {
    stunnedUntil = WARCRAFTMaxValue(stunnedUntil, Time() + duration);
}

// Called externally via GetScriptScope().SetTauntTarget(player): focus that CT for 4s.
function SetTauntTarget(newTarget) {
    if (!IsAliveCt(newTarget))
        return;
    target = newTarget;
    tauntUntil = Time() + 4.0;
}

function Start() {
    if (started)
        return;
    started = true;
    deathHandled = false;
    WARCRAFTRegisterNpc(self);

    // Health scales with the number of alive CTs, capped by the profile's maxHealth.
    if (healthScaleByAliveCt)
        maxHealth = WARCRAFTMinValue(baseHealth + WARCRAFTCountAliveCTPlayers() * hpPerAliveCt, maxHealth);
    else
        maxHealth = baseHealth;
    maxHealth = WARCRAFTMaxValue(1, (maxHealth * WARCRAFT_CONST.NPC_HEALTH_MULT).tointeger());
    currentHealth = maxHealth;
    InitializeHealth();

    WARCRAFTSetAnimation(self, ANIM_STAND, ANIM_STAND);
    targetRefreshLeft = RandomFloat(0.0, TARGET_REFRESH);
    EntFireByHandle(self, "CallScriptFunction", "Think", RandomFloat(0.0, THINK_INTERVAL), null, null);
}

function Stop() {
    started = false;
}

// -----------------------------------------------------------------------
// Health (proxy health on the engine side, real health in currentHealth)
// -----------------------------------------------------------------------

function ApplyEntityHealth() {
    if (!self.IsValid())
        return;
    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
}

function InitializeHealth() {
    if (healthInitialized)
        return;
    healthInitialized = true;
    ApplyEntityHealth();
    self.ConnectOutput("OnDamaged", "OnDamaged");
    self.ConnectOutput("OnHealthChanged", "OnDamaged");
}

function OnDamaged() {
    if (!started || deathHandled || !self.IsValid())
        return;
    if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer() && activator.GetTeam() == WARCRAFT_TEAM.CT)
        lastAttacker = activator;
    SyncHealthFromEntity(true);
}

function SyncHealthFromEntity(showBar) {
    local result = WARCRAFTSyncProxyHealth(self, deathHandled, engineHealthProxy, lastEngineHealth, currentHealth);
    if (result == null)
        return;
    lastEngineHealth = result.lastEngineHealth;
    currentHealth = result.currentHealth;
    if (showBar && WARCRAFTIsValidEntity(activator) && activator.IsPlayer()) {
        ClientPrint(activator, WARCRAFT_CONST.HUD_PRINTCENTER,
            format("%s - %d/%d\n%s", npcName, currentHealth, maxHealth, WARCRAFTHpBarString(currentHealth, maxHealth)));
    }
}

function HandleDeath() {
    deathHandled = true;
    target = null;
    pendingShotTarget = null;
    if ("WARCRAFTOnNPCKill" in getroottable())
        ::WARCRAFTOnNPCKill(lastAttacker);
    ::WARCRAFTMakeCorpse(self);
    WARCRAFTPlayEntitySound(deathSound, self, WARCRAFTGetSoundLevel());
    WARCRAFTSetAnimation(self, ANIM_DEATH, ANIM_DEAD);
    deathCleanupLeft = DEATH_CLEANUP_DELAY;

    if (markerName != "") {
        local marker = Entities.FindByName(null, markerName);
        if (WARCRAFTIsValidEntity(marker))
            marker.AcceptInput("Kill", "", null, null);
        markerName = "";
    }
}

// -----------------------------------------------------------------------
// Think
// -----------------------------------------------------------------------

function Think() {
    if (!self.IsValid() || !started)
        return;

    // Fallback for entities that do not reliably fire damage outputs.
    SyncHealthFromEntity(false);

    if (deathHandled) {
        deathCleanupLeft -= THINK_INTERVAL;
        if (deathCleanupLeft <= 0.0) {
            started = false;
            self.AcceptInput("Kill", "", null, null);
            return;
        }
    } else if (IsNpcDead()) {
        HandleDeath();
    } else if (Time() >= stunnedUntil) {
        TickAlive();
    }

    EntFireByHandle(self, "CallScriptFunction", "Think", THINK_INTERVAL, null, null);
}

function TickAlive() {
    local now = Time();

    targetRefreshLeft -= THINK_INTERVAL;
    if (target == null || !IsValidTarget(target) || (targetRefreshLeft <= 0.0 && now >= tauntUntil)) {
        targetRefreshLeft = TARGET_REFRESH;
        target = FindTarget();
    }

    // The shoot animation falls back to "stand" on its own (default animation).
    if (target == null)
        return;

    local facing = TurnToward(target.GetCenter());
    if (now >= nextShotTime && facing <= SHOOT_AIM_ANGLE)
        Shoot(now);
}

// -----------------------------------------------------------------------
// Targeting
// -----------------------------------------------------------------------

function IsAliveCt(ent) {
    return WARCRAFTIsAlivePlayer(ent) && ent.GetTeam() == WARCRAFT_TEAM.CT;
}

function GetLaserPos() {
    try {
        local idx = self.LookupAttachment(laserAttachment);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return self.GetOrigin() + Vector(0, 0, EYE_HEIGHT);
}

function CanSee(ent) {
    local pc = ent.GetCenter();
    local los = { start = GetLaserPos(), end = pc, mask = 16513, ignore = self };
    TraceLineEx(los);
    return !los.hit || (los.endpos - pc).LengthSqr() <= 2500.0;
}

function IsValidTarget(ent) {
    if (!IsAliveCt(ent))
        return false;
    if ((ent.GetCenter() - self.GetOrigin()).LengthSqr() > shootRange * shootRange)
        return false;
    // A taunt keeps the target even without line of sight; otherwise it must be visible.
    return Time() < tauntUntil || CanSee(ent);
}

// Closest visible alive CT in range, or null.
function FindTarget() {
    local best = null;
    local bestDistSqr = shootRange * shootRange + 1.0;
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", self.GetOrigin(), shootRange); ) {
        if (!IsAliveCt(p) || !CanSee(p))
            continue;
        local distSqr = (p.GetCenter() - self.GetOrigin()).LengthSqr();
        if (distSqr < bestDistSqr) {
            best = p;
            bestDistSqr = distSqr;
        }
    }
    return best;
}

// Turns (yaw only) toward pos; returns the remaining angle to it in degrees.
function TurnToward(pos) {
    local toTarget = pos - self.GetOrigin();
    toTarget.z = 0;
    if (toTarget.LengthSqr() <= 0.01)
        return 0.0;
    toTarget.Norm();

    local forward = self.GetForwardVector();
    forward.z = 0;
    if (forward.LengthSqr() <= 0.01) forward = toTarget; else forward.Norm();

    local blended = Vector(
        forward.x + (toTarget.x - forward.x) * TURN_LERP,
        forward.y + (toTarget.y - forward.y) * TURN_LERP,
        0
    );
    if (blended.LengthSqr() > 0.01) {
        blended.Norm();
        self.SetForwardVector(blended);
        forward = blended;
    }

    local dot = WARCRAFTMaxValue(-1.0, WARCRAFTMinValue(1.0, forward.Dot(toTarget)));
    return acos(dot) * 180.0 / PI;
}

// -----------------------------------------------------------------------
// Shooting
// -----------------------------------------------------------------------

function Shoot(now) {
    nextShotTime = now + shootCooldown;
    WARCRAFTSetAnimation(self, shootAnim, ANIM_STAND);
    // shootSound is either one sound or a list to pick from at random.
    local sound = typeof shootSound == "array" ? shootSound[RandomInt(0, shootSound.len() - 1)] : shootSound;
    WARCRAFTPlayEntitySound(sound, self, WARCRAFT_CONST.SOUND_LEVEL_LASER);

    // The beam leaves the laser attachment partway into the animation.
    pendingShotTarget = target;
    EntFireByHandle(self, "CallScriptFunction", "FireBeam", shootDelay, null, null);
}

function FireBeam() {
    local victim = pendingShotTarget;
    pendingShotTarget = null;
    if (!started || deathHandled || !IsAliveCt(victim))
        return;

    SpawnBeam(GetLaserPos(), victim.GetCenter());
    WARCRAFTDealDamageWithImpact(self, victim, shootDamage * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_ENERGYBEAM, Vector(0, 0, 0), 0.0, 0.0);
}

// Single-strike env_beam between two points, removed after beamLife.
function SpawnBeam(startPos, endPos) {
    try {
        local uid   = UniqueString();
        local sName = "rnps_" + uid;
        local eName = "rnpe_" + uid;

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
        beam.KeyValueFromString("texture",        beamTexture);
        beam.KeyValueFromString("rendercolor",    beamColor);
        beam.KeyValueFromString("renderamt",      "255");
        beam.KeyValueFromString("life",           beamLife.tostring());
        beam.KeyValueFromString("BoltWidth",      beamWidth.tostring());
        beam.KeyValueFromString("NoiseAmplitude", beamNoise.tostring());
        // One strike only: the client keeps each strike for `life`, so a restrike would double it.
        beam.KeyValueFromString("StrikeTime",     "999");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        local killAfter = beamLife + 0.05;
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
    } catch (e) {}
}
