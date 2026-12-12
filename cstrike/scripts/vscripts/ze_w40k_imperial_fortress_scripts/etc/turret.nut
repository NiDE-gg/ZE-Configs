IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Stationary twin-linked lascannon turret (CT side).
// Attach to the turret's prop_dynamic (vscripts keyvalue). The model needs the
// attachments "laserp1" / "laserp2" and a "fire" animation.
//
// Behaviour:
//   - Targets T players and warcraft NPCs in range. With TURRET_RADAR on it
//     needs no line of sight and shoots through walls.
//   - Turns (yaw only) toward its target and fires both barrels when lined up.
//   - Re-picks a target every few seconds, preferring a different enemy and
//     ones fewer other turrets are already shooting, so it doesn't lock onto
//     one T forever.
//   - With nothing to shoot it idles, sweeping left and right as if searching.
//
// Starts on its own after spawning. Map inputs (RunScriptCode on the turret):
//   Stop()   -> turret goes dormant (no turning, no firing)
//   Start()  -> turret is active again
// Set TURRET_AUTO_START to false to keep it dormant until Start() is called.
// -----------------------------------------------------------------------

local TURRET_AUTO_START      = true;
local TURRET_RANGE           = 3000.0;
// Damage per volley (both beams together): TURRET_DAMAGE + TURRET_DAMAGE_PER_T
// per alive zombie, so it keeps up when the zombies outnumber the humans.
local TURRET_DAMAGE          = 50;
local TURRET_DAMAGE_PER_T    = 2;
local TURRET_FIRE_INTERVAL   = 1.0;    // seconds between volleys
local TURRET_FIRE_ANGLE      = 8.0;    // fires once the turret is within this many degrees of the target
local TURRET_TURN_SPEED      = 180.0;  // degrees per second while tracking
local TURRET_SWITCH_MIN      = 3.0;    // target is re-picked every 3-5 seconds
local TURRET_SWITCH_MAX      = 5.0;
local TURRET_RADAR           = true;   // true: detects and shoots enemies through walls (no line-of-sight check)
local TURRET_LOST_TIME       = 1.0;    // without radar: drops a target that stays out of sight this long
local TURRET_BEAM_DELAY      = 0.05;   // lets "fire" start before the barrel attachments are read
local TURRET_BEAM_LIFE       = 0.1;
local TURRET_BEAM_COLOR      = "255 40 20";
local TURRET_BEAM_WIDTH      = 15;
local TURRET_EYE_HEIGHT      = 48.0;   // line-of-sight origin if the attachments are missing
// Sound level in dB: 75 is a normal gunshot, 100+ carries across a large area,
// 0 plays everywhere at full volume.
local TURRET_SOUND_LEVEL     = 110;

local IDLE_TURN_SPEED        = 45.0;   // degrees per second while searching
local IDLE_SWEEP_MIN         = 30.0;   // each sweep turns 30-120 degrees left or right
local IDLE_SWEEP_MAX         = 120.0;
local IDLE_PAUSE_MIN         = 0.8;    // pause between sweeps
local IDLE_PAUSE_MAX         = 2.5;

local THINK_INTERVAL         = 0.05;
local ATTACHMENT_LEFT        = "laserp1";
local ATTACHMENT_RIGHT       = "laserp2";
local ANIM_FIRE              = "fire";
local BEAM_TEXTURE           = "sprites/laserbeam.vmt";
local FIRE_SOUNDS = [
    "twin_linked_las_cannon_1.mp3", "twin_linked_las_cannon_2.mp3", "twin_linked_las_cannon_3.mp3",
    "twin_linked_las_cannon_4.mp3", "twin_linked_las_cannon_5.mp3", "twin_linked_las_cannon_6.mp3"
];

// Shared across turrets: turret entity index -> { turret, target } it is shooting.
if (!("WARCRAFT_TURRET_CLAIMS" in getroottable())) {
    ::WARCRAFT_TURRET_CLAIMS <- {};
}

local active = false;
local thinkToken = 0;
local baseAngles = null;        // Hammer pitch/roll are kept; only yaw changes
local yaw = 0.0;
local target = null;
local nextSwitchTime = 0.0;
local lostSince = 0.0;          // > 0 while the target is out of sight
local nextFireTime = 0.0;
local idleYaw = 0.0;            // current sweep goal
local idlePauseUntil = 0.0;
local pendingBeamTarget = null; // volley waiting for TURRET_BEAM_DELAY
local pendingBeamEnd = null;

function Precache() {
    foreach (snd in FIRE_SOUNDS)
        PrecacheSound(snd);
    PrecacheModel(BEAM_TEXTURE);
}

// -----------------------------------------------------------------------
// Start / stop
// -----------------------------------------------------------------------

function Start() {
    if (baseAngles == null) {
        baseAngles = self.GetAbsAngles();
        yaw = baseAngles.y;
        idleYaw = yaw;
    }
    active = true;
    thinkToken++;
    Think(thinkToken);
}

function Stop() {
    active = false;
    thinkToken++;
    SetTarget(null);
}

function Think(token) {
    if (token != thinkToken || !active || !self.IsValid())
        return;

    local now = Time();
    UpdateTarget(now);
    if (target != null)
        TickCombat(now);
    else
        TickIdle(now);

    EntFireByHandle(self, "RunScriptCode", "Think(" + token + ")", THINK_INTERVAL, null, null);
}

// -----------------------------------------------------------------------
// Turning (yaw only)
// -----------------------------------------------------------------------

// Signed difference b - a in degrees, wrapped to [-180, 180].
function AngleDelta(a, b) {
    local d = (b - a) % 360.0;
    if (d > 180.0) d -= 360.0;
    if (d < -180.0) d += 360.0;
    return d;
}

function YawTo(pos) {
    local d = pos - self.GetOrigin();
    return atan2(d.y, d.x) * 180.0 / PI;
}

// Turns toward goalYaw at `speed` deg/s; returns the remaining difference.
function TurnToward(goalYaw, speed) {
    local delta = AngleDelta(yaw, goalYaw);
    local step = speed * THINK_INTERVAL;
    if (delta > step) delta = step;
    else if (delta < -step) delta = -step;
    yaw += delta;
    self.SetAbsAngles(QAngle(baseAngles.x, yaw, baseAngles.z));
    return AngleDelta(yaw, goalYaw);
}

// -----------------------------------------------------------------------
// Targeting
// -----------------------------------------------------------------------

function GetAttachmentPos(name) {
    try {
        local idx = self.LookupAttachment(name);
        if (idx > 0)
            return self.GetAttachmentOrigin(idx);
    } catch (e) {}
    return null;
}

// Line-of-sight origin: between the two barrels, or above the turret's origin.
function GetEyePos() {
    local p1 = GetAttachmentPos(ATTACHMENT_LEFT);
    local p2 = GetAttachmentPos(ATTACHMENT_RIGHT);
    if (p1 != null && p2 != null)
        return (p1 + p2) * 0.5;
    return self.GetOrigin() + Vector(0, 0, TURRET_EYE_HEIGHT);
}

// With radar on, every enemy in range counts as visible and is shot through walls.
function CanSee(ent) {
    if (TURRET_RADAR)
        return true;
    local pc = ent.GetCenter();
    local los = { start = GetEyePos(), end = pc, mask = 16513, ignore = self };
    TraceLineEx(los);
    if (!los.hit)
        return true;
    local tol = ent.IsPlayer() ? 2500.0 : 40000.0;
    return (los.endpos - pc).LengthSqr() <= tol;
}

function InRange(ent) {
    return (ent.GetCenter() - self.GetOrigin()).LengthSqr() <= TURRET_RANGE * TURRET_RANGE;
}

// Alive T players and live warcraft NPCs in range and in sight.
function GetCandidates() {
    local list = [];
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", self.GetOrigin(), TURRET_RANGE); ) {
        if (p.IsAlive() && p.GetTeam() == WARCRAFT_TEAM.TERRORIST && CanSee(p))
            list.append(p);
    }
    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        if (InRange(e) && CanSee(e))
            list.append(e);
    }
    return list;
}

// How many other (still existing) turrets are shooting this enemy.
function CountClaims(ent) {
    local count = 0;
    foreach (idx, claim in ::WARCRAFT_TURRET_CLAIMS) {
        if (claim.turret != self && WARCRAFTIsValidEntity(claim.turret) && claim.target == ent)
            count++;
    }
    return count;
}

function SetTarget(next) {
    target = next;
    lostSince = 0.0;
    local myIdx = self.GetEntityIndex();
    if (next != null) {
        local claim = { turret = self, target = next };
        ::WARCRAFT_TURRET_CLAIMS[myIdx] <- claim;
    } else if (myIdx in ::WARCRAFT_TURRET_CLAIMS) {
        delete ::WARCRAFT_TURRET_CLAIMS[myIdx];
    }
}

// Picks the enemy fewest other turrets are shooting, nearest first. When there
// is a choice, the current target is skipped so fire gets spread around.
function PickTarget() {
    local candidates = GetCandidates();
    if (candidates.len() > 1 && target != null) {
        local idx = candidates.find(target);
        if (idx != null)
            candidates.remove(idx);
    }

    local best = null;
    local bestClaims = 999;
    local bestDistSqr = 0.0;
    foreach (c in candidates) {
        local claims = CountClaims(c);
        local distSqr = (c.GetCenter() - self.GetOrigin()).LengthSqr();
        if (best == null || claims < bestClaims || (claims == bestClaims && distSqr < bestDistSqr)) {
            best = c;
            bestClaims = claims;
            bestDistSqr = distSqr;
        }
    }
    return best;
}

function UpdateTarget(now) {
    local mustPick = target == null || now >= nextSwitchTime;

    if (target != null) {
        if (!WARCRAFTIsLiveEnemy(target) || !InRange(target)) {
            mustPick = true;
        } else if (!CanSee(target)) {
            if (lostSince == 0.0)
                lostSince = now;
            else if (now - lostSince >= TURRET_LOST_TIME)
                mustPick = true;
        } else {
            lostSince = 0.0;
        }
    }

    if (!mustPick)
        return;

    local previous = target;
    if (previous != null && !WARCRAFTIsLiveEnemy(previous))
        target = null; // don't let a dead target count as "current" in PickTarget
    SetTarget(PickTarget());
    nextSwitchTime = now + RandomFloat(TURRET_SWITCH_MIN, TURRET_SWITCH_MAX);

    // Coming out of idle: start the first sweep from wherever we ended up.
    if (target == null && previous != null) {
        idleYaw = yaw;
        idlePauseUntil = now + RandomFloat(IDLE_PAUSE_MIN, IDLE_PAUSE_MAX);
    }
}

// -----------------------------------------------------------------------
// Combat
// -----------------------------------------------------------------------

function TickCombat(now) {
    local remaining = TurnToward(YawTo(target.GetCenter()), TURRET_TURN_SPEED);
    if (fabs(remaining) > TURRET_FIRE_ANGLE || lostSince > 0.0 || now < nextFireTime)
        return;

    nextFireTime = now + TURRET_FIRE_INTERVAL;
    EntFireByHandle(self, "SetAnimation", ANIM_FIRE, 0.0, null, null);
    WARCRAFTPlayEntitySound(FIRE_SOUNDS[RandomInt(0, FIRE_SOUNDS.len() - 1)], self, TURRET_SOUND_LEVEL);

    // Both barrels hit; the beams are drawn a moment later so they start from
    // the barrels' positions in the "fire" animation.
    local baseDmg = TURRET_DAMAGE + TURRET_DAMAGE_PER_T * WARCRAFTCountAliveTPlayers();
    local dmg = (baseDmg.tofloat() * WARCRAFTGetMarkMultiplier(target)).tointeger();
    if (target.IsPlayer())
        WARCRAFTDealTeamSafeDamage(null, target, dmg, WARCRAFT_CONST.DMG_ENERGYBEAM);
    else
        target.TakeDamage(dmg, WARCRAFT_CONST.DMG_ENERGYBEAM, null);

    pendingBeamTarget = target;
    pendingBeamEnd = target.GetCenter();
    EntFireByHandle(self, "CallScriptFunction", "DrawVolley", TURRET_BEAM_DELAY, null, null);
}

function DrawVolley() {
    if (pendingBeamEnd == null)
        return;
    local endPos = WARCRAFTIsLiveEnemy(pendingBeamTarget) ? pendingBeamTarget.GetCenter() : pendingBeamEnd;
    pendingBeamTarget = null;
    pendingBeamEnd = null;

    local fallback = self.GetOrigin() + Vector(0, 0, TURRET_EYE_HEIGHT);
    foreach (name in [ATTACHMENT_LEFT, ATTACHMENT_RIGHT]) {
        local start = GetAttachmentPos(name);
        SpawnBeam(start != null ? start : fallback, endPos);
    }
}

// Short env_beam between two points; everything is removed shortly after.
function SpawnBeam(startPos, endPos) {
    try {
        local uid   = UniqueString();
        local sName = "trs_" + uid;
        local eName = "tre_" + uid;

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
        beam.KeyValueFromString("rendercolor",    TURRET_BEAM_COLOR);
        beam.KeyValueFromString("renderamt",      "255");
        beam.KeyValueFromString("life",           TURRET_BEAM_LIFE.tostring());
        beam.KeyValueFromString("BoltWidth",      TURRET_BEAM_WIDTH.tostring());
        beam.KeyValueFromString("NoiseAmplitude", "0");
        beam.KeyValueFromString("StrikeTime",     "0");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        local killAfter = TURRET_BEAM_LIFE + 0.05;
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
    } catch (e) {}
}

// -----------------------------------------------------------------------
// Idle — sweeps left and right as if searching for enemies
// -----------------------------------------------------------------------

function TickIdle(now) {
    if (now < idlePauseUntil)
        return;

    if (fabs(TurnToward(idleYaw, IDLE_TURN_SPEED)) > 0.5)
        return;

    // Reached the sweep goal: pause, then pick the next one left or right.
    local sweep = RandomFloat(IDLE_SWEEP_MIN, IDLE_SWEEP_MAX);
    idleYaw = yaw + (RandomInt(0, 1) == 0 ? sweep : -sweep);
    idlePauseUntil = now + RandomFloat(IDLE_PAUSE_MIN, IDLE_PAUSE_MAX);
}

if (TURRET_AUTO_START)
    EntFireByHandle(self, "CallScriptFunction", "Start", 0.1, null, null);
