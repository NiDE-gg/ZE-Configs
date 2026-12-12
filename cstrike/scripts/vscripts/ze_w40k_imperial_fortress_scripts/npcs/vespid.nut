IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Tau Vespid — flying ranged NPC.
// Spawned through WARCRAFTSpawnVespid (main.nut) exactly at an info_target in
// the air.
//   - Without a target it flies to random spots around its spawn.
//   - When it spots a CT (or one shoots it) it hunts them: it leaves its spawn
//     area and circles above them, facing them and shooting green laser beams
//     from "laserstart" ("attack" animation) whenever it has line of sight.
//     Unlike the Gun Drone it doesn't dash away when hit.
//   - When the target dies or gets too far away it flies back to its spawn area.
//   - When killed it plays its death animation and sinks to the ground.
// Uses the same health/healthbar/EXP handling as the other NPCs and can be
// stunned (hovers in place) and taunted.
// -----------------------------------------------------------------------

local ANIM_FLY            = "stand";
local ANIM_ATTACK         = "attack";
local ANIM_DEATH          = "death";
local ANIM_DEAD           = "dead";
local ATTACHMENT_LASER    = "laserstart";

// Flight
local LEASH_RADIUS        = 800.0;  // never wanders further than this from its spawn
local LEASH_HEIGHT        = 120.0;  // ...or this much above/below it
local WANDER_SPEED        = 200.0;
local WANDER_PAUSE_MIN    = 0.5;    // hovers this long at each spot
local WANDER_PAUSE_MAX    = 1.5;

// Hunting
local DETECT_RANGE        = 1800.0;
local LOSE_RANGE          = 2400.0; // gives up a target further away than this
local ORBIT_RADIUS_MIN    = 300.0;  // circles its target at this distance...
local ORBIT_RADIUS_MAX    = 550.0;
local ORBIT_HEIGHT_MIN    = 120.0;  // ...this high above it
local ORBIT_HEIGHT_MAX    = 280.0;
local ORBIT_SPEED         = 220.0;  // units per second along the orbit
local ORBIT_REROLL_MIN    = 3.0;    // the orbit's size/height changes every few seconds
local ORBIT_REROLL_MAX    = 6.0;
local FOLLOW_SPEED        = 450.0;  // max speed while keeping up with its orbit point

local ACCELERATION        = 4.0;    // how quickly velocity follows the wanted velocity
local ARRIVE_DISTANCE     = 24.0;
local BOB_HEIGHT          = 10.0;   // gentle up/down bob while hovering
local MAX_ROLL            = 25.0;   // leans into sideways movement
local FALL_SPEED          = 1500.0;  // sinking speed once dead

// Combat
local SHOOT_RANGE         = 1500.0; // only fires at a target this close and in sight
local SHOOT_DAMAGE        = 10;
local SHOOT_COOLDOWN      = 1.2;
local SHOOT_DELAY         = 0.25;   // time into "attack" when the beam fires
local TARGET_REFRESH      = 1.0;

local BEAM_TEXTURE        = "sprites/laserbeam.vmt";
local BEAM_COLOR          = "60 255 80"; // green
local BEAM_WIDTH          = 5;
local BEAM_LIFE           = 0.15;

local SHOOT_SOUNDS        = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE;
local SOUND_DEATH         = WARCRAFT_CONST.SOUND_VESPID_DEATH;

local THINK_INTERVAL      = 0.1;
local DEATH_CLEANUP_DELAY = 6.0;    // after landing

// Health (same proxy system as the other NPCs)
local healthScaleByAliveCt = true;
local hpPerAliveCt        = 50;
local baseHealth          = 300;
local maxHealth           = 4000;
local currentHealth       = 300;
local engineHealthProxy   = 100000;
local lastEngineHealth    = 100000;
local healthInitialized   = false;

local npcName             = "Vespid";
local markerName          = "";
local started             = false;
local deathHandled        = false;
local landed              = false;
local deathCleanupLeft    = 0.0;
local lastAttacker        = null;

local spawnPos            = null;
local goal                = null;   // where it is flying to
local hoverUntil          = 0.0;    // waiting at the current goal until this time
local velocity            = Vector(0, 0, 0);
local clock               = 0.0;

local target              = null;
local targetRefreshLeft   = 0.0;
local tauntUntil          = 0.0;
local nextShotTime        = 0.0;
local stunnedUntil        = 0.0;
local pendingShotTarget   = null;

local orbitAngle          = 0.0;
local orbitDir            = 1.0;
local orbitRadius         = 400.0;
local orbitHeight         = 200.0;
local nextOrbitReroll     = 0.0;

// -----------------------------------------------------------------------
// Setup hooks used by the spawner and other scripts
// -----------------------------------------------------------------------

function SetProfile(_profileName) {}

function SetNpcName(nextNpcName) {
    npcName = (nextNpcName == null || nextNpcName == "") ? "Vespid" : nextNpcName;
}

function SetMarkerName(nextMarkerName) {
    markerName = nextMarkerName == null ? "" : nextMarkerName;
}

function SetMaxHealth(nextMaxHealth) {
    baseHealth = WARCRAFTMaxValue(1, nextMaxHealth.tointeger());
    maxHealth = baseHealth;
    currentHealth = maxHealth;
}

function IsNpcDead() {
    return deathHandled;
}

// Called by ::WARCRAFTApplyStun: hovers in place without shooting.
function ApplyStun(duration) {
    stunnedUntil = WARCRAFTMaxValue(stunnedUntil, Time() + duration);
}

// Called externally via GetScriptScope().SetTauntTarget(player): hunt that CT for 4s.
function SetTauntTarget(newTarget) {
    if (!IsAliveCt(newTarget))
        return;
    StartHunting(newTarget);
    tauntUntil = Time() + 4.0;
}

function Start() {
    if (started)
        return;
    started = true;
    WARCRAFTRegisterNpc(self);

    if (healthScaleByAliveCt)
        maxHealth = WARCRAFTMinValue(baseHealth + WARCRAFTCountAliveCTPlayers() * hpPerAliveCt, maxHealth);
    else
        maxHealth = baseHealth;
    maxHealth = WARCRAFTMaxValue(1, (maxHealth * WARCRAFT_CONST.NPC_HEALTH_MULT).tointeger());
    currentHealth = maxHealth;
    InitializeHealth();

    spawnPos = self.GetOrigin();
    goal = spawnPos;
    clock = RandomFloat(0.0, 10.0);
    targetRefreshLeft = RandomFloat(0.0, TARGET_REFRESH);

    WARCRAFTSetAnimation(self, ANIM_FLY, ANIM_FLY);
    EntFireByHandle(self, "CallScriptFunction", "Think", THINK_INTERVAL, null, null);
}

function Stop() {
    started = false;
}

// -----------------------------------------------------------------------
// Health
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
    if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer() && activator.GetTeam() == WARCRAFT_TEAM.CT) {
        lastAttacker = activator;
        // Whoever shoots it while it is idle becomes its target.
        if (target == null)
            StartHunting(activator);
    }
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
    WARCRAFTPlayEntitySound(SOUND_DEATH, self, WARCRAFTGetSoundLevel());
    WARCRAFTSetAnimation(self, ANIM_DEATH, ANIM_DEAD);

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

    local dt = THINK_INTERVAL;
    clock += dt;

    if (!deathHandled) {
        SyncHealthFromEntity(false);
        if (currentHealth <= 0)
            HandleDeath();
    }

    if (deathHandled) {
        if (TickFalling(dt))
            return; // removed
    } else if (Time() < stunnedUntil) {
        velocity = Vector(0, 0, 0);
    } else {
        TickAlive(dt);
    }
    ::WARCRAFTFollowEnemyLogo(self); // keep the logo (and mark) straight above while it tilts

    EntFireByHandle(self, "CallScriptFunction", "Think", THINK_INTERVAL, null, null);
}

function TickAlive(dt) {
    local now = Time();

    // Keep or drop the current target; look for a new one now and then.
    if (target != null && !IsValidTarget(target))
        StopHunting();
    targetRefreshLeft -= dt;
    if (target == null && targetRefreshLeft <= 0.0) {
        targetRefreshLeft = TARGET_REFRESH;
        local found = FindTarget();
        if (found != null)
            StartHunting(found);
    }

    if (target != null)
        TickHunting(dt, now);
    else
        TickWandering(dt, now);
}

// -----------------------------------------------------------------------
// Hunting: circle above the target and shoot it
// -----------------------------------------------------------------------

function StartHunting(ent) {
    target = ent;
    // Join the orbit on the side the Vespid is already on.
    local d = self.GetOrigin() - ent.GetOrigin();
    orbitAngle = atan2(d.y, d.x);
    orbitDir = RandomInt(0, 1) == 0 ? 1.0 : -1.0;
    RerollOrbit();
}

function StopHunting() {
    target = null;
    goal = PickSpotNear(spawnPos, 0.0, LEASH_RADIUS);
    hoverUntil = 0.0;
}

function RerollOrbit() {
    orbitRadius = RandomFloat(ORBIT_RADIUS_MIN, ORBIT_RADIUS_MAX);
    orbitHeight = RandomFloat(ORBIT_HEIGHT_MIN, ORBIT_HEIGHT_MAX);
    nextOrbitReroll = Time() + RandomFloat(ORBIT_REROLL_MIN, ORBIT_REROLL_MAX);
}

// Point on the orbit for the current angle, pulled in front of any wall or
// ceiling between the target and that point.
function OrbitPoint() {
    local center = target.GetOrigin();
    local point = center + Vector(cos(orbitAngle) * orbitRadius, sin(orbitAngle) * orbitRadius, orbitHeight);
    local from = target.EyePosition();
    local trace = { start = from, end = point, mask = 16513, ignore = target };
    TraceLineEx(trace);
    if (trace.hit) {
        local back = trace.endpos - from;
        local len = back.Length();
        point = len > 48.0 ? from + back * ((len - 48.0) / len) : from;
    }
    return point;
}

function TickHunting(dt, now) {
    if (now >= nextOrbitReroll)
        RerollOrbit();

    orbitAngle += orbitDir * (ORBIT_SPEED / orbitRadius) * dt;
    if (!MoveToward(OrbitPoint(), FOLLOW_SPEED, dt)) {
        // Blocked: try another part of the orbit.
        orbitAngle += PI * 0.5;
        RerollOrbit();
    }
    Face(target.GetCenter());

    if (now >= nextShotTime && InShootRange(target) && CanSee(target))
        Shoot(now);
}

// -----------------------------------------------------------------------
// Wandering near the spawn
// -----------------------------------------------------------------------

// Flies to random spots around the spawn, pausing at each.
function TickWandering(dt, now) {
    local arrived = (goal - self.GetOrigin()).Length() <= ARRIVE_DISTANCE;
    if (arrived && hoverUntil == 0.0)
        hoverUntil = now + RandomFloat(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX);
    if (hoverUntil > 0.0 && now >= hoverUntil) {
        hoverUntil = 0.0;
        goal = PickSpotNear(spawnPos, 0.0, LEASH_RADIUS);
    }
    if (!MoveToward(goal, WANDER_SPEED, dt))
        goal = PickSpotNear(spawnPos, 0.0, LEASH_RADIUS);
    if (velocity.LengthSqr() > 400.0)
        Face(self.GetOrigin() + velocity);
}

// -----------------------------------------------------------------------
// Flight helpers
// -----------------------------------------------------------------------

// A random reachable spot minDist..maxDist from `from`, kept inside the leash
// around the spawn. Falls back to the spawn point if nothing is clear.
function PickSpotNear(from, minDist, maxDist) {
    local origin = self.GetOrigin();
    for (local i = 0; i < 8; i++) {
        local yaw = RandomFloat(0.0, 2.0 * PI);
        local dist = RandomFloat(minDist, maxDist);
        local spot = from + Vector(cos(yaw) * dist, sin(yaw) * dist, RandomFloat(-LEASH_HEIGHT, LEASH_HEIGHT) * 0.5);

        // Stay on the leash.
        local fromSpawn = spot - spawnPos;
        local flat = Vector(fromSpawn.x, fromSpawn.y, 0);
        if (flat.Length() > LEASH_RADIUS) {
            flat.Norm();
            spot = Vector(spawnPos.x + flat.x * LEASH_RADIUS, spawnPos.y + flat.y * LEASH_RADIUS, spot.z);
        }
        spot.z = WARCRAFTMaxValue(spawnPos.z - LEASH_HEIGHT, WARCRAFTMinValue(spawnPos.z + LEASH_HEIGHT, spot.z));

        local trace = { start = origin, end = spot, mask = 16513, ignore = self };
        TraceLineEx(trace);
        if (!trace.hit)
            return spot;
    }
    return spawnPos;
}

// Accelerates toward `dest` at up to `speed`, bobbing gently. Returns false
// (and stops) if a wall is in the way.
function MoveToward(dest, speed, dt) {
    local origin = self.GetOrigin();
    local toDest = dest - origin;
    local dist = toDest.Length();

    local wanted = Vector(0, 0, 0);
    if (dist > 1.0) {
        // Slow down on approach so it settles instead of overshooting.
        local s = WARCRAFTMinValue(speed, dist * 3.0);
        wanted = toDest * (s / dist);
    }
    velocity = velocity + (wanted - velocity) * WARCRAFTMinValue(1.0, ACCELERATION * dt);

    local bob = Vector(0, 0, cos(clock * 2.0) * BOB_HEIGHT * 2.0 * dt);
    local next = origin + velocity * dt + bob;

    local trace = { start = origin, end = next, mask = 16513, ignore = self };
    TraceLineEx(trace);
    if (trace.hit) {
        velocity = Vector(0, 0, 0);
        return false;
    }
    self.SetAbsOrigin(next);
    return true;
}

// Turns (yaw) toward `pos` and leans into sideways movement.
function Face(pos) {
    local d = pos - self.GetOrigin();
    if (d.x * d.x + d.y * d.y < 1.0)
        return;
    local yaw = atan2(d.y, d.x) * 180.0 / PI;

    // Sideways speed relative to the facing direction -> roll.
    local rightX = sin(yaw * PI / 180.0);
    local rightY = -cos(yaw * PI / 180.0);
    local side = velocity.x * rightX + velocity.y * rightY;
    local roll = WARCRAFTMaxValue(-MAX_ROLL, WARCRAFTMinValue(MAX_ROLL, side / FOLLOW_SPEED * MAX_ROLL));

    self.SetAbsAngles(QAngle(0, yaw, roll));
}

// Sinks to the ground after death; returns true once the entity was removed.
function TickFalling(dt) {
    if (landed) {
        deathCleanupLeft -= dt;
        if (deathCleanupLeft <= 0.0) {
            started = false;
            self.AcceptInput("Kill", "", null, null);
            return true;
        }
        return false;
    }

    // Keep a little of the last movement, then sink straight down.
    velocity = Vector(velocity.x * 0.95, velocity.y * 0.95, -FALL_SPEED);
    local origin = self.GetOrigin();
    local next = origin + velocity * dt;

    local trace = { start = origin, end = next, mask = 16513, ignore = self };
    TraceLineEx(trace);
    if (trace.hit) {
        self.SetAbsOrigin(trace.endpos);
        landed = true;
        deathCleanupLeft = DEATH_CLEANUP_DELAY;
        return false;
    }
    self.SetAbsOrigin(next);
    return false;
}

// -----------------------------------------------------------------------
// Targeting
// -----------------------------------------------------------------------

function IsAliveCt(ent) {
    return WARCRAFTIsAlivePlayer(ent) && ent.GetTeam() == WARCRAFT_TEAM.CT;
}

function GetLaserPos() {
    try {
        local idx = self.LookupAttachment(ATTACHMENT_LASER);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return self.GetCenter();
}

function CanSee(ent) {
    local pc = ent.GetCenter();
    local los = { start = GetLaserPos(), end = pc, mask = 16513, ignore = self };
    TraceLineEx(los);
    return !los.hit || (los.endpos - pc).LengthSqr() <= 2500.0;
}

// Keeps hunting a CT until they die or get far away (a short loss of sight is fine).
function IsValidTarget(ent) {
    if (!IsAliveCt(ent))
        return false;
    if (Time() < tauntUntil)
        return true;
    return (ent.GetOrigin() - self.GetOrigin()).LengthSqr() <= LOSE_RANGE * LOSE_RANGE;
}

function InShootRange(ent) {
    return (ent.GetCenter() - self.GetOrigin()).LengthSqr() <= SHOOT_RANGE * SHOOT_RANGE;
}

// Closest visible alive CT in DETECT_RANGE, or null.
function FindTarget() {
    local best = null;
    local bestDistSqr = DETECT_RANGE * DETECT_RANGE + 1.0;
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", self.GetOrigin(), DETECT_RANGE); ) {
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

// -----------------------------------------------------------------------
// Shooting
// -----------------------------------------------------------------------

function Shoot(now) {
    nextShotTime = now + SHOOT_COOLDOWN;
    WARCRAFTSetAnimation(self, ANIM_ATTACK, ANIM_FLY);
    WARCRAFTPlayEntitySound(SHOOT_SOUNDS[RandomInt(0, SHOOT_SOUNDS.len() - 1)], self, WARCRAFT_CONST.SOUND_LEVEL_LASER);

    pendingShotTarget = target;
    EntFireByHandle(self, "CallScriptFunction", "FireBeam", SHOOT_DELAY, null, null);
}

function FireBeam() {
    local victim = pendingShotTarget;
    pendingShotTarget = null;
    if (!started || deathHandled || !IsAliveCt(victim))
        return;

    SpawnBeam(GetLaserPos(), victim.GetCenter());
    WARCRAFTDealDamageWithImpact(self, victim, SHOOT_DAMAGE * WARCRAFT_CONST.NPC_DAMAGE_MULT, WARCRAFT_CONST.DMG_ENERGYBEAM, Vector(0, 0, 0), 0.0, 0.0);
}

// Single-strike env_beam between two points, removed after BEAM_LIFE.
function SpawnBeam(startPos, endPos) {
    try {
        local uid   = UniqueString();
        local sName = "vsps_" + uid;
        local eName = "vspe_" + uid;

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
        beam.KeyValueFromString("texture",        BEAM_TEXTURE);
        beam.KeyValueFromString("rendercolor",    BEAM_COLOR);
        beam.KeyValueFromString("renderamt",      "255");
        beam.KeyValueFromString("life",           BEAM_LIFE.tostring());
        beam.KeyValueFromString("BoltWidth",      BEAM_WIDTH.tostring());
        beam.KeyValueFromString("NoiseAmplitude", "0");
        // One strike only: the client keeps each strike for `life`, so a restrike would double it.
        beam.KeyValueFromString("StrikeTime",     "999");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        local killAfter = BEAM_LIFE + 0.05;
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
    } catch (e) {}
}
