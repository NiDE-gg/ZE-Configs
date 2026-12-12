IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Tau Gun Drone — fast flying ranged NPC.
// Spawned through WARCRAFTSpawnDrone (main.nut) exactly at an info_target in
// the air.
//   - Without a target it zips between random spots near its spawn ("hover").
//   - When it spots a CT it hunts them ("idle"): it circles high above them
//     in a wide orbit and fires fast red lasers, alternating "laserp1" and
//     "laserp2". There is no shooting animation.
//   - 0.5s after every hit it dashes to a completely different spot on its
//     orbit (still in range of its target), so it is hard to keep shooting.
//   - When it loses its target it flies back to its spawn area.
//   - When killed it drops to the ground.
// Uses the same health/healthbar/EXP handling as the other NPCs and can be
// stunned (hovers in place) and taunted.
// -----------------------------------------------------------------------

local ANIM_HOVER          = "hover"; // no target
local ANIM_AGGRO          = "idle";  // hunting / shooting
local ATTACHMENTS_LASER   = ["laserp1", "laserp2"];

// Wandering near the spawn
local LEASH_RADIUS        = 450.0;
local LEASH_HEIGHT        = 150.0;
local WANDER_SPEED        = 450.0;
local WANDER_PAUSE_MIN    = 0.3;
local WANDER_PAUSE_MAX    = 1.0;

// Hunting
local DETECT_RANGE        = 1800.0;
local LOSE_RANGE          = 2400.0; // gives up a target further away than this
local ORBIT_RADIUS_MIN    = 350.0;  // circles its target at this distance...
local ORBIT_RADIUS_MAX    = 650.0;
local ORBIT_HEIGHT_MIN    = 220.0;  // ...this high above it
local ORBIT_HEIGHT_MAX    = 420.0;
local ORBIT_SPEED         = 300.0;  // units per second along the orbit (was 450)
local ORBIT_REROLL_MIN    = 3.0;    // the orbit's size/height changes every few seconds
local ORBIT_REROLL_MAX    = 6.0;
local FOLLOW_SPEED        = 500.0;  // max speed while keeping up with its orbit point (was 750)
local EVADE_DELAY         = 0.5;    // seconds after being hit before it dashes away
local EVADE_SPEED         = 400.0;  // (was 1500)

// Hitbox: the bullet-hittable box is scaled up around the model. Props get no lag
// compensation (only players do), so in multiplayer a small fast drone is
// almost impossible to hit without it.
local HITBOX_SCALE        = 8.0;
local EVADE_TIME          = 0.6;    // dash lasts this long

local ACCELERATION        = 8.0;
local ARRIVE_DISTANCE     = 24.0;
local BOB_HEIGHT          = 8.0;
local MAX_ROLL            = 35.0;
local MAX_PITCH           = 40.0;   // tilts toward its target when it is below
local FALL_SPEED          = 1500.0;

// Shooting
local SHOOT_DAMAGE        = 5;
local SHOOT_COOLDOWN      = 0.3;    // fast fire, alternating barrels
local BEAM_TEXTURE        = "sprites/laserbeam.vmt";
local BEAM_COLOR          = "255 40 20";
local BEAM_WIDTH          = 3;
local BEAM_LIFE           = 0.08;

local SHOOT_SOUNDS        = WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE;
local SOUND_DEATH         = WARCRAFT_CONST.SOUND_DRONE_DEATH;

local THINK_INTERVAL      = 0.05;
local DEATH_CLEANUP_DELAY = 3.0;    // after landing
local TARGET_REFRESH      = 1.0;

// Health (same proxy system as the other NPCs)
local healthScaleByAliveCt = true;
local hpPerAliveCt        = 20;
local baseHealth          = 120;
local maxHealth           = 1500;
local currentHealth       = 120;
local engineHealthProxy   = 100000;
local lastEngineHealth    = 100000;
local healthInitialized   = false;

local npcName             = "Gun Drone";
local markerName          = "";
local started             = false;
local deathHandled        = false;
local landed              = false;
local deathCleanupLeft    = 0.0;
local lastAttacker        = null;

local spawnPos            = null;
local goal                = null;
local hoverUntil          = 0.0;
local velocity            = Vector(0, 0, 0);
local clock               = 0.0;
local currentAnim         = "";

local target              = null;
local targetRefreshLeft   = 0.0;
local tauntUntil          = 0.0;
local stunnedUntil        = 0.0;
local nextShotTime        = 0.0;
local barrel              = 0;

local orbitAngle          = 0.0;
local orbitDir            = 1.0;
local orbitRadius         = 500.0;
local orbitHeight         = 300.0;
local nextOrbitReroll     = 0.0;
local evadeAt             = 0.0;    // > 0 while a dash is scheduled
local evadeUntil          = 0.0;    // dashing until this time
local thinkInterval       = THINK_INTERVAL;
local shootDamage         = SHOOT_DAMAGE * WARCRAFT_CONST.DRONE_DAMAGE_MULT; // map drones; swarms set their own (SetShootDamage)
local detectRange         = DETECT_RANGE;
local loseRange           = LOSE_RANGE;
local arrivalPos          = null;   // flying here before it starts hunting (SetArrival)...
local arrivalPath         = [];     // ...then through these
local arrivalBlocked      = 0.0;    // seconds the way to arrivalPos has been blocked
local ARRIVE_RADIUS       = 64.0;
local ARRIVE_GIVE_UP      = 1.5;    // blocked this long (wall, or other drones not moving away): skip the point

// -----------------------------------------------------------------------
// Setup hooks used by the spawner and other scripts
// -----------------------------------------------------------------------

function SetProfile(_profileName) {}

function SetNpcName(nextNpcName) {
    npcName = (nextNpcName == null || nextNpcName == "") ? "Gun Drone" : nextNpcName;
}

function SetMarkerName(nextMarkerName) {
    markerName = nextMarkerName == null ? "" : nextMarkerName;
}

function SetMaxHealth(nextMaxHealth) {
    baseHealth = WARCRAFTMaxValue(1, nextMaxHealth.tointeger());
    maxHealth = baseHealth;
    currentHealth = maxHealth;
}

// Multiplies how far it spots CTs (DETECT_RANGE) and chases them (LOSE_RANGE).
function SetRangeMultiplier(mult) {
    detectRange = DETECT_RANGE * mult;
    loseRange = LOSE_RANGE * mult;
}

// Damage per laser (default SHOOT_DAMAGE); cathedral swarms scale it per wave.
function SetShootDamage(damage) {
    shootDamage = WARCRAFTMaxValue(1, damage.tointeger());
}

// Exact health, without the per-CT scaling and its cap (cathedral drone swarms).
function SetFixedHealth(hp) {
    healthScaleByAliveCt = false;
    SetMaxHealth(hp);
}

// Seconds between thinks (default THINK_INTERVAL). Swarms use a slower one,
// since dozens of drones thinking every 0.05s is a lot of script work.
function SetThinkInterval(seconds) {
    thinkInterval = WARCRAFTMaxValue(0.02, seconds);
}

// Flies through `points` (a Vector or an array of them) first, ignoring CTs,
// and makes the last one its new home spot, then hunts as usual. Used by the
// cathedral drone swarms.
function SetArrival(points) {
    arrivalPath = typeof points == "array" ? points : [points];
    arrivalPos = arrivalPath.len() > 0 ? arrivalPath.remove(0) : null;
    arrivalBlocked = 0.0;
}

function GetLastAttacker() {
    return lastAttacker;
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

    // Map drones scale with the CTs and get the map NPC HP cut; cathedral swarm
    // drones use their exact SetFixedHealth value.
    if (healthScaleByAliveCt) {
        maxHealth = WARCRAFTMinValue(baseHealth + WARCRAFTCountAliveCTPlayers() * hpPerAliveCt, maxHealth);
        maxHealth = WARCRAFTMaxValue(1, (maxHealth * WARCRAFT_CONST.NPC_HEALTH_MULT).tointeger());
    } else {
        maxHealth = baseHealth;
    }
    currentHealth = maxHealth;
    InitializeHealth();
    EnlargeHitbox();

    spawnPos = self.GetOrigin();
    goal = spawnPos;
    clock = RandomFloat(0.0, 10.0);
    targetRefreshLeft = RandomFloat(0.0, TARGET_REFRESH);

    PlayAnim(ANIM_HOVER);
    EntFireByHandle(self, "CallScriptFunction", "Think", thinkInterval, null, null);
}

function Stop() {
    started = false;
}

// Scales the collision box (what bullets hit) by HITBOX_SCALE around its center.
function EnlargeHitbox() {
    local mins = self.GetBoundingMins();
    local maxs = self.GetBoundingMaxs();
    local center = (mins + maxs) * 0.5;
    local half = (maxs - mins) * (0.5 * HITBOX_SCALE);
    try { self.SetSize(center - half, center + half); } catch (e) {}
}

function PlayAnim(name) {
    if (currentAnim == name)
        return;
    currentAnim = name;
    WARCRAFTSetAnimation(self, name, name);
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

    // Every hit makes it dash away half a second later.
    if (evadeAt == 0.0)
        evadeAt = Time() + EVADE_DELAY;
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
    if ("WARCRAFTOnNPCKill" in getroottable())
        ::WARCRAFTOnNPCKill(lastAttacker);
    if ("CathedralDroneKilled" in getroottable())
        ::CathedralDroneKilled(self, lastAttacker); // ignores drones that aren't from a swarm
    ::WARCRAFTMakeCorpse(self);
    WARCRAFTPlayEntitySound(SOUND_DEATH, self, WARCRAFTGetSoundLevel());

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

    local dt = thinkInterval;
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

    EntFireByHandle(self, "CallScriptFunction", "Think", thinkInterval, null, null);
}

function TickAlive(dt) {
    local now = Time();

    // Swarm drones first fly their arrival route; the last point becomes home.
    // Being blocked (often just by another drone of the swarm) is retried for
    // ARRIVE_GIVE_UP seconds before the point is skipped.
    if (arrivalPos != null) {
        if (MoveToward(arrivalPos, FOLLOW_SPEED, dt))
            arrivalBlocked = 0.0;
        else
            arrivalBlocked += dt;
        if (velocity.LengthSqr() > 400.0)
            Face(self.GetOrigin() + velocity);
        if (arrivalBlocked >= ARRIVE_GIVE_UP || (arrivalPos - self.GetOrigin()).Length() <= ARRIVE_RADIUS) {
            arrivalBlocked = 0.0;
            arrivalPos = arrivalPath.len() > 0 ? arrivalPath.remove(0) : null;
            if (arrivalPos == null) {
                spawnPos = self.GetOrigin();
                goal = spawnPos;
            }
        }
        return;
    }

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
// Hunting: orbit high above the target, shoot, dash away when hit
// -----------------------------------------------------------------------

function StartHunting(ent) {
    target = ent;
    PlayAnim(ANIM_AGGRO);
    // Join the orbit on the side the drone is already on.
    local d = self.GetOrigin() - ent.GetOrigin();
    orbitAngle = atan2(d.y, d.x);
    orbitDir = RandomInt(0, 1) == 0 ? 1.0 : -1.0;
    RerollOrbit();
}

function StopHunting() {
    target = null;
    evadeAt = 0.0;
    PlayAnim(ANIM_HOVER);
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
    // Dash 0.5s after being hit: jump to a far part of the orbit with a new size.
    if (evadeAt > 0.0 && now >= evadeAt) {
        evadeAt = 0.0;
        orbitAngle += RandomFloat(PI * 0.5, PI * 1.5);
        if (RandomInt(0, 2) == 0)
            orbitDir = -orbitDir;
        RerollOrbit();
        evadeUntil = now + EVADE_TIME;
    } else if (now >= nextOrbitReroll) {
        RerollOrbit();
    }

    orbitAngle += orbitDir * (ORBIT_SPEED / orbitRadius) * dt;
    local speed = now < evadeUntil ? EVADE_SPEED : FOLLOW_SPEED;
    if (!MoveToward(OrbitPoint(), speed, dt)) {
        // Blocked: try another part of the orbit.
        orbitAngle += PI * 0.5;
        RerollOrbit();
    }
    Face(target.GetCenter());

    if (now >= nextShotTime && CanSee(target)) {
        nextShotTime = now + SHOOT_COOLDOWN;
        FireLaser();
    }
}

// -----------------------------------------------------------------------
// Wandering near the spawn
// -----------------------------------------------------------------------

function TickWandering(dt, now) {
    PlayAnim(ANIM_HOVER);

    // A hit while idle (without a CT to hunt) still makes it dart away.
    if (evadeAt > 0.0 && now >= evadeAt) {
        evadeAt = 0.0;
        goal = PickSpotNear(spawnPos, 0.0, LEASH_RADIUS);
        hoverUntil = 0.0;
    }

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

// A random reachable spot minDist..maxDist from `from` inside the spawn leash.
function PickSpotNear(from, minDist, maxDist) {
    local origin = self.GetOrigin();
    for (local i = 0; i < 8; i++) {
        local yaw = RandomFloat(0.0, 2.0 * PI);
        local dist = RandomFloat(minDist, maxDist);
        local spot = from + Vector(cos(yaw) * dist, sin(yaw) * dist, RandomFloat(-LEASH_HEIGHT, LEASH_HEIGHT) * 0.5);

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

// Accelerates toward `dest` at up to `speed`. Returns false (and stops) if a
// wall is in the way.
function MoveToward(dest, speed, dt) {
    local origin = self.GetOrigin();
    local toDest = dest - origin;
    local dist = toDest.Length();

    local wanted = Vector(0, 0, 0);
    if (dist > 1.0) {
        local s = WARCRAFTMinValue(speed, dist * 4.0);
        wanted = toDest * (s / dist);
    }
    velocity = velocity + (wanted - velocity) * WARCRAFTMinValue(1.0, ACCELERATION * dt);

    local bob = Vector(0, 0, cos(clock * 3.0) * BOB_HEIGHT * 3.0 * dt);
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

// Turns toward `pos` (tilting down toward it) and leans into sideways movement.
function Face(pos) {
    local d = pos - self.GetOrigin();
    local horiz = sqrt(d.x * d.x + d.y * d.y);
    if (horiz < 1.0)
        return;
    local yaw = atan2(d.y, d.x) * 180.0 / PI;
    local pitch = WARCRAFTMaxValue(-MAX_PITCH, WARCRAFTMinValue(MAX_PITCH, -atan2(d.z, horiz) * 180.0 / PI));

    local rightX = sin(yaw * PI / 180.0);
    local rightY = -cos(yaw * PI / 180.0);
    local side = velocity.x * rightX + velocity.y * rightY;
    local roll = WARCRAFTMaxValue(-MAX_ROLL, WARCRAFTMinValue(MAX_ROLL, side / FOLLOW_SPEED * MAX_ROLL));

    self.SetAbsAngles(QAngle(pitch, yaw, roll));
}

// Drops to the ground after death; returns true once the entity was removed.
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
// Targeting and shooting
// -----------------------------------------------------------------------

function IsAliveCt(ent) {
    return WARCRAFTIsAlivePlayer(ent) && ent.GetTeam() == WARCRAFT_TEAM.CT;
}

function GetLaserPos(index) {
    try {
        local idx = self.LookupAttachment(ATTACHMENTS_LASER[index]);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return self.GetCenter();
}

function CanSee(ent) {
    local pc = ent.GetCenter();
    local los = { start = self.GetCenter(), end = pc, mask = 16513, ignore = self };
    TraceLineEx(los);
    return !los.hit || (los.endpos - pc).LengthSqr() <= 2500.0;
}

// Keeps hunting a CT until they die or get far away (a short loss of sight is fine).
function IsValidTarget(ent) {
    if (!IsAliveCt(ent))
        return false;
    if (Time() < tauntUntil)
        return true;
    return (ent.GetOrigin() - self.GetOrigin()).LengthSqr() <= loseRange * loseRange;
}

// Closest visible alive CT in detectRange, or null.
function FindTarget() {
    local best = null;
    local bestDistSqr = detectRange * detectRange + 1.0;
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", self.GetOrigin(), detectRange); ) {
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

// One quick laser from the next barrel.
function FireLaser() {
    local start = GetLaserPos(barrel);
    barrel = (barrel + 1) % ATTACHMENTS_LASER.len();

    SpawnBeam(start, target.GetCenter());
    WARCRAFTPlayEntitySound(SHOOT_SOUNDS[RandomInt(0, SHOOT_SOUNDS.len() - 1)], self, WARCRAFT_CONST.SOUND_LEVEL_LASER);
    WARCRAFTDealDamageWithImpact(self, target, shootDamage, WARCRAFT_CONST.DMG_ENERGYBEAM, Vector(0, 0, 0), 0.0, 0.0);
}

// Single-strike env_beam between two points, removed after BEAM_LIFE.
function SpawnBeam(startPos, endPos) {
    try {
        local uid   = UniqueString();
        local sName = "drns_" + uid;
        local eName = "drne_" + uid;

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
