IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Grey Knight — combined model animation + ability script (melee).
// Goes on the prop_dynamic that is parented to the owner's knife.
//   Knife pickup        -> this model: RunScriptCode "Update()"
// No button needed: the holder's +use is polled directly.
// E fires the selected ability, Shift+E switches to the next one.
//
// Abilities:
//   Charge        — needs a target in the crosshair: stuns it for 2s, locks
//                   the caster's view on it and runs at it at high speed for
//                   up to 3s, striking on arrival; control returns after 3s
//                   even if the target wasn't reached. Anims: "leap", then "attack2".
//   Mortal Strike — heavy melee hit on the closest enemy in front.
//                   Anims: "attack1" / "attack2".
//   Rend          — melee hit that bleeds the target and slows it by 30%
//                   for 8s. Anims: "attack3" / "attack4".
// -----------------------------------------------------------------------

local CHARGE_RANGE        = 1200.0;
// Source caps ground speed at the player's max speed, so instead of a huge
// velocity the charge runs at normal speed with movement time sped up.
local CHARGE_RUN_SPEED    = 350.0;  // steering speed, the knife's normal run speed
local CHARGE_SPEED_MULT   = 4.0;    // m_flLaggedMovementValue during the charge (~1000 u/s)
local CHARGE_MAX_TIME     = 3.0;    // control returns after this even if the target wasn't reached
local CHARGE_ARRIVE_DIST  = 72.0;   // horizontal distance that counts as arrived
local CHARGE_DAMAGE       = 500;
local CHARGE_STUN_TIME    = 2.0;
local CHARGE_COOLDOWN     = 15.0;

local MORTAL_DAMAGE       = 700;
local MORTAL_COOLDOWN     = 4.0;

local REND_DAMAGE         = 400;
local REND_BLEED_DAMAGE   = 75;
local REND_DURATION       = 8.0;    // bleed and slow duration
local REND_BLEED_INTERVAL = 1.0;
local REND_SLOW_MULT      = 0.7;    // 30% slower
local REND_COOLDOWN       = 10.0;

local CHARGE_VOICE_CHANCE = 50;     // % of Charges followed by a grey_knight_charge line
local MORTAL_VOICE_CHANCE = 20;    // % of Mortal Strikes followed by a battlecry
local VOICE_DELAY         = 1.0;    // seconds after the ability

local MELEE_RANGE         = 200.0;
local MELEE_DOT_MIN       = 0.3;    // ~72.5 deg half-angle in front of the caster
local MELEE_ANIM_TIME     = 0.8;
local AIM_TOL             = 90.0;

local ANIM_LEAP           = "leap";
local ANIM_CHARGE_HIT     = "attack2";
local ANIM_MORTAL         = ["attack1", "attack2"];
local ANIM_REND           = ["attack3", "attack4"];

local THINK_INTERVAL      = 0.03; // fast enough to catch quick E taps
local HUD_INTERVAL        = 0.1;  // how often the HUD text is rebuilt and compared
// Every resend makes the client redraw (a visible brightness pulse), so
// unchanged text is only resent shortly before it would expire.
local HUD_HOLD_TIME       = 10.0; // message lifetime on the client
local HUD_KEEPALIVE       = 9.0;  // resend unchanged text before it expires
local HUD_CHANNEL         = 3;    // quest_display uses channel 2
local HUD_X               = 0.01; // left edge, aligned with the radar
local HUD_Y               = 0.25; // just below the radar, clear of the chat

local ABILITY_CHARGE = 0;
local ABILITY_MORTAL = 1;
local ABILITY_REND   = 2;
local ABILITY_NAMES = ["Charge", "Mortal Strike", "Rend"];
local ABILITY_DESCRIPTIONS = [
    "Charge at the enemy in your crosshair for up to " + CHARGE_MAX_TIME.tointeger() + "s, stunning it for "
        + CHARGE_STUN_TIME.tointeger() + "s and striking for " + CHARGE_DAMAGE + " damage on arrival. Cooldown "
        + CHARGE_COOLDOWN.tointeger() + "s.",
    "Heavy strike on the closest enemy in front of you for " + MORTAL_DAMAGE + " damage. Cooldown "
        + MORTAL_COOLDOWN.tointeger() + "s.",
    "Strike for " + REND_DAMAGE + " damage, then the target bleeds for " + REND_BLEED_DAMAGE
        + " per second and is slowed by " + ((1.0 - REND_SLOW_MULT) * 100.0 + 0.5).tointeger()
        + "% for " + REND_DURATION.tointeger() + "s. Cooldown " + REND_COOLDOWN.tointeger() + "s."
];

local player = null;            // Owner of the item.
local model = null;             // This prop_dynamic.
local anim = null;              // Current animation name playing on the model.
local attackAnim = false;       // True while an attack/charge locks movement animation updates.
local attackUnlockAt = 0.0;     // Time the current attack animation releases the lock.
local updatePlayerInterval = WARCRAFT_CONST.TIME_5S;

local selected = ABILITY_CHARGE;
local readyAt = [0.0, 0.0, 0.0];
local charge = null;            // Active charge: { target, endsAt }
local bleeds = {};              // target entity index -> { ent, ticksLeft }
local bleedThinkRunning = false;
local hud = null;
local thinkToken = 0;
local nextHudTime = 0.0;
local lastHudText = null;       // Last text sent; resending identical text causes flicker.
local lastHudSendTime = 0.0;
local nextHideTime = 0.0;
local lastButtons = 0;          // Holder's buttons on the previous think, for press detection.

local soundLevel = WARCRAFT_CONST.SOUND_LEVEL_ITEM; // ability sounds

function Precache() {
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_CHARGE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_CHARGE_VOICE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_CHARGE_HIT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_MORTAL_STRIKE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_BATTLECRY);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_REND);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_HIT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_SWITCH);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_PICKUP);
}

// -----------------------------------------------------------------------
// Setup / think loop
// -----------------------------------------------------------------------

// Binds the item to the activator and starts the think loop.
function Update() {
    player = activator;
    model = self;
    anim = "init";
    attackAnim = false;
    selected = ABILITY_CHARGE;
    if (charge != null && WARCRAFTIsValidEntity(player))
        ::WARCRAFTRefreshPlayerSpeed(player);
    charge = null;

    if (WARCRAFTIsAlivePlayer(player) && player.GetTeam() == WARCRAFT_TEAM.CT) {
        player.SetModel(WARCRAFT_CONST.MODEL_ITEM);
        ::WARCRAFTSetArmorClass(player, "plate", self); // item armor (WARCRAFT_ARMOR_TABLE)
        CreateHud();
        PrintAbilityOverview();
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_PICKUP, player, WARCRAFTGetSoundLevel());
    }

    // A new token stops any loop left over from a previous Update().
    thinkToken++;
    nextHudTime = 0.0;
    lastHudText = null;
    nextHideTime = 0.0;
    // Treat a held E (e.g. from picking up the knife) as already down so it doesn't fire.
    lastButtons = WARCRAFTIsValidEntity(player) ? NetProps.GetPropInt(player, "m_nButtons") : 0;
    Think(thinkToken);
}

function Think(token) {
    if (token != thinkToken || !WARCRAFTIsValidEntity(model))
        return;
    if (!WARCRAFTIsAlivePlayer(player)) {
        Shutdown();
        return;
    }

    local now = Time();
    local isCt = player.GetTeam() == WARCRAFT_TEAM.CT;

    local buttons = NetProps.GetPropInt(player, "m_nButtons");
    local usePressed = (buttons & WARCRAFT_CONST.BTN_USE) && !(lastButtons & WARCRAFT_CONST.BTN_USE);
    lastButtons = buttons;
    if (isCt && usePressed)
        HandleUsePress(buttons, now);

    if (charge != null) {
        if (isCt) { TickCharge(now); } else { EndCharge(false); }
    }

    if (attackAnim && charge == null && now >= attackUnlockAt) {
        attackAnim = false;
        anim = null;
    }
    if (!attackAnim)
        UpdateMovementAnimation();

    if (isCt && now >= nextHudTime) {
        nextHudTime = now + HUD_INTERVAL;
        DrawHud(now);
    } else if (!isCt && lastHudText != null) {
        ClearHud();
    }

    if (now >= nextHideTime) {
        nextHideTime = now + updatePlayerInterval;
        player.KeyValueFromInt("rendermode", 10);
        player.KeyValueFromInt("renderfx", 6);
    }

    EntFireByHandle(self, "RunScriptCode", "Think(" + token + ")", THINK_INTERVAL, null, null);
}

// Stops the charge and removes the HUD once the owner is gone.
function Shutdown() {
    if (charge != null && WARCRAFTIsValidEntity(player))
        ::WARCRAFTRefreshPlayerSpeed(player);
    charge = null;
    ClearHud();
    if (WARCRAFTIsValidEntity(hud))
        EntFireByHandle(hud, "Kill", "", 0.0, null, null);
    hud = null;
}

// Overwrites the long-lived HUD message with a blank one that expires immediately.
function ClearHud() {
    if (WARCRAFTIsValidEntity(hud) && WARCRAFTIsValidEntity(player)) {
        hud.KeyValueFromString("message", " ");
        hud.KeyValueFromFloat("holdtime", 0.1);
        hud.AcceptInput("Display", "", player, player);
    }
    lastHudText = null;
}

// -----------------------------------------------------------------------
// Animation
// -----------------------------------------------------------------------

function SetModelAnimation(nextAnim, defaultAnim) {
    WARCRAFTSetAnimation(model, nextAnim, defaultAnim);
    anim = nextAnim;
}

// Picks the movement animation that matches the owner's current state.
function UpdateMovementAnimation() {
    local onDuck = player.GetFlags() & WARCRAFT_CONST.FL_DUCKING;
    local velLenSqr = player.GetAbsVelocity().LengthSqr();
    local next = WARCRAFT_CONST.ANIM_STAND;
    if (velLenSqr > WARCRAFT_CONST.RUN_VEL_SQR)
        next = WARCRAFT_CONST.ANIM_RUN;
    else if (velLenSqr > WARCRAFT_CONST.WALK_VEL_SQR)
        next = WARCRAFT_CONST.ANIM_WALK;
    else if (onDuck)
        next = WARCRAFT_CONST.ANIM_CROUCH;

    if (anim != next)
        SetModelAnimation(next, next);
}

// Plays a melee animation and locks movement animation updates for MELEE_ANIM_TIME.
function PlayAttackAnimation(attackAnimName) {
    attackAnim = true;
    attackUnlockAt = Time() + MELEE_ANIM_TIME;
    SetModelAnimation(attackAnimName, WARCRAFT_CONST.ANIM_STAND);
}

function RandomAnim(names) {
    return names[RandomInt(0, names.len() - 1)];
}

// -----------------------------------------------------------------------
// Input
// -----------------------------------------------------------------------

// Called from Think when the holder presses E. Shift+E cycles abilities, E casts the selected one.
function HandleUsePress(buttons, now) {
    if (buttons & WARCRAFT_CONST.BTN_SPEED) {
        selected = (selected + 1) % ABILITY_NAMES.len();
        WARCRAFTPlayClientSound(WARCRAFT_CONST.SOUND_GREYKNIGHT_SWITCH, player); // only the holder hears it
        PrintAbility(selected, "\x07FFFFFFSelected: \x07CCCCCC" + ABILITY_DESCRIPTIONS[selected]);
        nextHudTime = 0.0;
        return;
    }

    if (charge != null) {
        PrintAbility(ABILITY_CHARGE, "\x07FF6666Already charging.");
        return;
    }

    if (readyAt[selected] > now) {
        local secs = (readyAt[selected] - now + 0.99).tointeger();
        PrintAbility(selected, "\x07FF6666On cooldown — " + secs + "s remaining.");
        return;
    }

    if (selected == ABILITY_CHARGE)
        StartCharge(now);
    else if (selected == ABILITY_MORTAL)
        CastMortalStrike(now);
    else
        CastRend(now);

    nextHudTime = 0.0;
}

function PrintAbility(ability, text) {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK, "\x0799BBFF[" + ABILITY_NAMES[ability] + "] " + text);
}

// Lists every ability and the controls; shown when the item is picked up.
function PrintAbilityOverview() {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x0799BBFF[Grey Knight] \x07FFFFFFYou are a Grey Knight. \x07CCCCCC[E] use ability, [Shift+E] switch ability.");
    for (local i = 0; i < ABILITY_NAMES.len(); i++)
        PrintAbility(i, "\x07CCCCCC" + ABILITY_DESCRIPTIONS[i]);
}

// -----------------------------------------------------------------------
// HUD
// -----------------------------------------------------------------------

function CreateHud() {
    if (WARCRAFTIsValidEntity(hud))
        return;
    hud = Entities.CreateByClassname("game_text");
    if (!WARCRAFTIsValidEntity(hud))
        return;
    hud.KeyValueFromString("targetname", "greyknight_hud_" + self.GetEntityIndex());
    hud.KeyValueFromFloat("x", HUD_X);
    hud.KeyValueFromFloat("y", HUD_Y);
    hud.KeyValueFromInt("channel", HUD_CHANNEL);
    hud.KeyValueFromInt("effect", 0);
    hud.KeyValueFromString("color", "255 255 255");
    hud.KeyValueFromString("color2", "255 255 255");
    hud.KeyValueFromFloat("fadein", 0.0);
    hud.KeyValueFromFloat("fadeout", 0.0);
    hud.KeyValueFromFloat("holdtime", HUD_HOLD_TIME);
    hud.KeyValueFromInt("spawnflags", 0); // activator only
    hud.DispatchSpawn();
}

function DrawHud(now) {
    if (!WARCRAFTIsValidEntity(hud))
        CreateHud();
    if (!WARCRAFTIsValidEntity(hud))
        return;

    // The HUD font is proportional, so the status column goes first: every
    // line starts at the same x, which keeps the cooldowns aligned.
    local text = "-= GREY KNIGHT =-\n";
    for (local i = 0; i < ABILITY_NAMES.len(); i++) {
        local status = "[R]";
        if (i == ABILITY_CHARGE && charge != null)
            status = "[GO]";
        else if (readyAt[i] > now)
            status = "[" + (readyAt[i] - now + 0.99).tointeger() + "s]";
        text += status + "  " + (i == selected ? ">> " : "") + ABILITY_NAMES[i] + "\n";
    }
    text += "[E] Use   [Shift+E] Switch";

    if (text == lastHudText && now - lastHudSendTime < HUD_KEEPALIVE)
        return;
    lastHudText = text;
    lastHudSendTime = now;
    hud.KeyValueFromFloat("holdtime", HUD_HOLD_TIME); // ClearHud shortens it
    hud.KeyValueFromString("message", text);
    hud.AcceptInput("Display", "", player, player);
}

// -----------------------------------------------------------------------
// Targeting helpers
// -----------------------------------------------------------------------

// Returns the target closest along the eye ray within AIM_TOL.
// Considers T players and registered warcraft NPCs.
function FindTarget(eyePos, aimEnd, caster) {
    local seg       = aimEnd - eyePos;
    local segLenSqr = seg.LengthSqr();
    if (segLenSqr < 0.01) { return null; }

    // Offset trace start past near-ledge geometry so downward traces don't
    // clip the platform lip the player is standing on.
    local segLen  = seg.Length();
    local losStart = eyePos + seg * (40.0 / segLen);

    local bestT      = 99999.0;
    local bestTarget = null;

    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST || p == caster) { continue; }
        local pc  = p.GetCenter();
        local toP = pc - eyePos;
        local t   = (toP.x*seg.x + toP.y*seg.y + toP.z*seg.z) / segLenSqr;
        if (t < 0.0) { t = 0.0; } else if (t > 1.0) { t = 1.0; }
        if ((pc - (eyePos + seg * t)).Length() > AIM_TOL) { continue; }
        if (t >= bestT) { continue; }
        local los = { start = eyePos, end = pc, mask = 16513, ignore = caster };
        TraceLineEx(los);
        if (los.hit && (los.endpos - pc).LengthSqr() > 2500.0) { continue; }
        bestT = t; bestTarget = p;
    }

    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        // Size-aware: the whole body counts, so big NPCs are as easy to hit.
        local t = ::WARCRAFTAimAtNpc(eyePos, seg, losStart, e, AIM_TOL, caster);
        if (t == null || t >= bestT) { continue; }
        bestT = t; bestTarget = e;
    }

    return bestTarget;
}

// Traces the owner's crosshair and returns the targeted enemy, or null.
function FindAimTarget(range) {
    local eyePos = player.EyePosition();
    local forward = player.EyeAngles().Forward();
    if (forward.LengthSqr() > 0.01) { forward.Norm(); } else { forward = Vector(1,0,0); }
    local aimEnd = eyePos + forward * range;
    local aimTrace = { start = eyePos, end = aimEnd, mask = 16513, ignore = player };
    TraceLineEx(aimTrace);
    if (aimTrace.hit) { aimEnd = aimTrace.endpos; }
    return FindTarget(eyePos, aimEnd, player);
}

// Returns the closest enemy within MELEE_RANGE in a frontal arc.
function FindMeleeTarget() {
    local origin = player.GetCenter();
    local fwd    = player.EyeAngles().Forward();
    fwd.z = 0;
    if (fwd.LengthSqr() > 0.01) { fwd.Norm(); } else { fwd = Vector(1, 0, 0); }

    local bestDist   = MELEE_RANGE + 1.0;
    local bestTarget = null;

    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", origin, MELEE_RANGE); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST) { continue; }
        local toP = p.GetCenter() - origin; toP.z = 0;
        if (toP.LengthSqr() >= 0.01) {
            toP.Norm();
            if (fwd.Dot(toP) < MELEE_DOT_MIN) { continue; }
        }
        local dist = (p.GetCenter() - origin).Length();
        if (dist < bestDist) { bestDist = dist; bestTarget = p; }
    }

    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsLiveEnemy(e)) { continue; }
        // Range to the edge of its body, so big NPCs can be hit from their side.
        local dist = ::WARCRAFTDistanceToBody(origin, e);
        if (dist > MELEE_RANGE || dist >= bestDist) { continue; }
        local toE = e.GetCenter() - origin; toE.z = 0;
        // Standing inside a big NPC's radius counts as in front of it.
        if (toE.Length() > ::WARCRAFTGetTargetRadius(e) && toE.LengthSqr() >= 0.01) {
            toE.Norm();
            if (fwd.Dot(toE) < MELEE_DOT_MIN) { continue; }
        }
        bestDist = dist; bestTarget = e;
    }

    return bestTarget;
}

// Turns the caster's view toward a world position.
function FaceTarget(pos) {
    local d = pos - player.EyePosition();
    local yaw = atan2(d.y, d.x) * 180.0 / PI;
    local pitch = -atan2(d.z, sqrt(d.x*d.x + d.y*d.y)) * 180.0 / PI;
    player.SnapEyeAngles(QAngle(pitch, yaw, 0));
}

// Level scaling; player-safe path for T players, TakeDamage for NPCs.
// Melee damage does not benefit from the Terminator's ranged mark.
function DealMeleeDamage(target, baseDamage) {
    if (target.IsPlayer()) {
        WARCRAFTDealTeamSafeDamage(player, target, baseDamage, WARCRAFT_CONST.DMG_SLASH);
    } else {
        local mult = ("WARCRAFTGetDamageMultiplier" in getroottable()) ? ::WARCRAFTGetDamageMultiplier(player) : 1.0;
        target.TakeDamage((baseDamage.tofloat() * mult).tointeger(), WARCRAFT_CONST.DMG_SLASH, player);
    }
}

function SpawnBloodEffect(origin) {
    local blood = Entities.CreateByClassname("env_blood");
    if (!WARCRAFTIsValidEntity(blood)) { return; }
    blood.KeyValueFromInt("color",  0);
    blood.KeyValueFromInt("amount", 350);
    blood.DispatchSpawn();
    blood.SetAbsOrigin(origin);
    blood.AcceptInput("EmitBlood", "", null, null);
    EntFireByHandle(blood, "Kill", "", 0.5, null, null);
}

// Damage, impact sound and blood shared by every hit.
function HitTarget(target, baseDamage) {
    DealMeleeDamage(target, baseDamage);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_HIT, target, soundLevel);
    SpawnBloodEffect(target.GetCenter());
}

// -----------------------------------------------------------------------
// Ability 1 — Charge
// -----------------------------------------------------------------------

function StartCharge(now) {
    local target = FindAimTarget(CHARGE_RANGE);
    if (target == null) {
        PrintAbility(ABILITY_CHARGE, "\x07FF6666No target in range.");
        return;
    }

    readyAt[ABILITY_CHARGE] = now + CHARGE_COOLDOWN;
    charge = { target = target, endsAt = now + CHARGE_MAX_TIME };

    WARCRAFTApplyStun(target, CHARGE_STUN_TIME);
    if (target.IsPlayer()) {
        ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x0799BBFF[Grey Knight] \x07FF9999You have been stunned by a Charge!");
    }

    attackAnim = true;
    SetModelAnimation(ANIM_LEAP, WARCRAFT_CONST.ANIM_RUN);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_CHARGE, model, soundLevel);
    MaybeQueueVoiceLine("SOUND_GREYKNIGHT_CHARGE_VOICE", CHARGE_VOICE_CHANCE);

    // Speed up the caster's movement for the charge. The delayed reset is a safety
    // net in case this script stops thinking mid-charge (model killed, round end).
    NetProps.SetPropFloat(player, "m_flLaggedMovementValue", CHARGE_SPEED_MULT);
    EntFireByHandle(player, "RunScriptCode",
        "::WARCRAFTRefreshPlayerSpeed(self)", CHARGE_MAX_TIME + 0.5, null, null);
    TickCharge(now);
}

// Keeps the caster's view locked on the target and drives them toward it.
function TickCharge(now) {
    local target = charge.target;
    if (!WARCRAFTIsLiveEnemy(target)) {
        EndCharge(false);
        return;
    }

    local to = target.GetOrigin() - player.GetOrigin();
    local distSqr = to.x*to.x + to.y*to.y;
    if (distSqr <= CHARGE_ARRIVE_DIST * CHARGE_ARRIVE_DIST) {
        EndCharge(true);
        return;
    }
    if (now >= charge.endsAt) {
        // Out of time (blocked by geometry): still strike if within melee range.
        EndCharge(distSqr <= MELEE_RANGE * MELEE_RANGE);
        return;
    }

    // Steer straight at the target every tick; gravity keeps the caster on the ground.
    FaceTarget(target.GetCenter());
    local dist = sqrt(distSqr);
    player.SetAbsVelocity(Vector(to.x / dist * CHARGE_RUN_SPEED, to.y / dist * CHARGE_RUN_SPEED, player.GetAbsVelocity().z));
}

function EndCharge(hit) {
    local target = charge.target;
    charge = null;

    ::WARCRAFTRefreshPlayerSpeed(player);
    local vel = player.GetAbsVelocity();
    player.SetAbsVelocity(Vector(0, 0, vel.z));

    if (hit && WARCRAFTIsLiveEnemy(target)) {
        PlayAttackAnimation(ANIM_CHARGE_HIT);
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_CHARGE_HIT, model, soundLevel);
        HitTarget(target, CHARGE_DAMAGE);
    } else {
        attackAnim = false;
        anim = null;
    }
}

// -----------------------------------------------------------------------
// Ability 2 — Mortal Strike
// -----------------------------------------------------------------------

function CastMortalStrike(now) {
    local target = FindMeleeTarget();
    if (target == null) {
        PrintAbility(ABILITY_MORTAL, "\x07FF6666No target in range.");
        return;
    }

    readyAt[ABILITY_MORTAL] = now + MORTAL_COOLDOWN;
    PlayAttackAnimation(RandomAnim(ANIM_MORTAL));
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_MORTAL_STRIKE, model, soundLevel);
    MaybeQueueVoiceLine("SOUND_GREYKNIGHT_BATTLECRY", MORTAL_VOICE_CHANCE);
    HitTarget(target, MORTAL_DAMAGE);
}

// With chancePct % probability, plays a random line from WARCRAFT_CONST[soundKey]
// VOICE_DELAY seconds from now.
function MaybeQueueVoiceLine(soundKey, chancePct) {
    if (RandomInt(1, 100) <= chancePct)
        EntFireByHandle(self, "RunScriptCode", "PlayVoiceLine(\"" + soundKey + "\")", VOICE_DELAY, null, null);
}

function PlayVoiceLine(soundKey) {
    if (WARCRAFTIsAlivePlayer(player))
        WARCRAFTPlayEntitySound(WARCRAFT_CONST[soundKey], model, soundLevel);
}

// -----------------------------------------------------------------------
// Ability 3 — Rend
// -----------------------------------------------------------------------

function CastRend(now) {
    local target = FindMeleeTarget();
    if (target == null) {
        PrintAbility(ABILITY_REND, "\x07FF6666No target in range.");
        return;
    }

    readyAt[ABILITY_REND] = now + REND_COOLDOWN;
    PlayAttackAnimation(RandomAnim(ANIM_REND));
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_GREYKNIGHT_REND, model, soundLevel);
    HitTarget(target, REND_DAMAGE);

    ApplyBleed(target);
    WARCRAFTApplySlow(target, REND_SLOW_MULT, REND_DURATION);

    if (target.IsPlayer()) {
        ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x0799BBFF[Grey Knight] \x07FF9999You are bleeding and slowed by Rend!");
    }
}

// Starts or refreshes a bleed. Ticks run on their own loop so they keep going
// even if the holder dies.
function ApplyBleed(target) {
    bleeds[target.GetEntityIndex()] <- {
        ent       = target,
        ticksLeft = (REND_DURATION / REND_BLEED_INTERVAL).tointeger()
    };
    if (!bleedThinkRunning) {
        bleedThinkRunning = true;
        EntFireByHandle(self, "CallScriptFunction", "TickBleeds", REND_BLEED_INTERVAL, null, null);
    }
}

function TickBleeds() {
    local alive = {};
    foreach (idx, b in bleeds) {
        if (!WARCRAFTIsLiveEnemy(b.ent))
            continue;
        if (WARCRAFTIsValidEntity(player))
            DealMeleeDamage(b.ent, REND_BLEED_DAMAGE);
        SpawnBloodEffect(b.ent.GetCenter());
        b.ticksLeft--;
        if (b.ticksLeft > 0)
            alive[idx] <- b;
    }
    bleeds = alive;

    if (bleeds.len() > 0)
        EntFireByHandle(self, "CallScriptFunction", "TickBleeds", REND_BLEED_INTERVAL, null, null);
    else
        bleedThinkRunning = false;
}

