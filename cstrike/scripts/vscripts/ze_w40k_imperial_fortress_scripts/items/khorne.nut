IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Khorne — zombie (T) item: combined model animation + ability script.
// Goes on the prop_dynamic that is parented to the owner's knife.
//   Knife pickup        -> this model: RunScriptCode "Update()"
// No button needed: the holder's +use is polled directly.
// E fires the selected ability, Shift+E switches to the next one.
// All abilities only target CT players, and are blocked while boss fights
// disable zombie items.
//
// Abilities:
//   Slash  — hits the closest CT in front and makes them bleed for 5s.
//            Anim: "attack".
//   Throw  — throws a spinning axe ("models/dow/korn_axe.mdl") on an arc;
//            the first CT it touches is hit.
//            Anim: "throw".
//   Enrage — 1s channel, then +damage and +movement speed for 10s with a
//            red tint on the model. Anim: "enrage".
// -----------------------------------------------------------------------

local SLASH_DAMAGE         = 50;
local SLASH_RANGE          = 150.0;
local SLASH_DOT_MIN        = 0.4;    // ~66 deg half-angle in front of the caster
local SLASH_BLEED_DAMAGE   = 5;
local SLASH_BLEED_TIME     = 5.0;
local SLASH_BLEED_INTERVAL = 1.0;
local SLASH_COOLDOWN       = 3.0;

local AXE_DAMAGE           = 50;
local AXE_SPEED            = 1100.0; // forward speed (units/s)
local AXE_GRAVITY          = 550.0;  // downward acceleration (units/s²)
local AXE_RANGE            = 4500.0; // max travel distance
local AXE_HIT_RADIUS       = 48.0;   // CT detection sphere, checked against GetCenter
local AXE_KNOCKBACK_XY     = 400.0;
local AXE_KNOCKBACK_Z      = 200.0;
local AXE_SPIN_SPEED       = 1080.0; // degrees per second, end over end
local AXE_STICK_DURATION   = 10.0;   // seconds a landed axe stays
local AXE_THINK_INTERVAL   = 0.03;
local AXE_FLIGHT_SOUND_EVERY = 0.25; // the spin loop's length: replayed this often while the axe flies
local AXE_RELEASE_DELAY    = 0.3;    // time into "throw" when the axe leaves the hand
local THROW_COOLDOWN       = 10.0;

local ENRAGE_CHANNEL_TIME  = 1.0;
local ENRAGE_DURATION      = 10.0;
local ENRAGE_DAMAGE_MULT   = 1.3;
local ENRAGE_SPEED_MULT    = 1.20;
local ENRAGE_TINT          = "255 60 60";
local ENRAGE_COOLDOWN      = 30.0;

local ATTACK_ANIM_TIME     = 0.8;
local ANIM_SLASH           = "attack";
local ANIM_THROW           = "throw";
local ANIM_ENRAGE          = "enrage";

local THINK_INTERVAL       = 0.03; // fast enough to catch quick E taps
local HUD_INTERVAL         = 0.1;  // how often the HUD text is rebuilt and compared
// Every resend makes the client redraw (a visible brightness pulse), so
// unchanged text is only resent shortly before it would expire.
local HUD_HOLD_TIME        = 10.0; // message lifetime on the client
local HUD_KEEPALIVE        = 9.0;  // resend unchanged text before it expires
local HUD_CHANNEL          = 3;    // quest_display uses channel 2
local HUD_X                = 0.01; // left edge, aligned with the radar
local HUD_Y                = 0.25; // just below the radar, clear of the chat

local ABILITY_SLASH  = 0;
local ABILITY_THROW  = 1;
local ABILITY_ENRAGE = 2;
local ABILITY_NAMES = ["Slash", "Throw", "Enrage"];
local ABILITY_DESCRIPTIONS = [
    "Slash the closest human in front of you for " + SLASH_DAMAGE + " damage; they bleed for "
        + SLASH_BLEED_DAMAGE + " per second for " + SLASH_BLEED_TIME.tointeger() + "s. Cooldown "
        + SLASH_COOLDOWN.tointeger() + "s.",
    "Throw a spinning axe that hits the first human in its path for " + AXE_DAMAGE
        + " damage and knocks them back. Cooldown " + THROW_COOLDOWN.tointeger() + "s.",
    "Channel for " + ENRAGE_CHANNEL_TIME.tointeger() + "s, then deal +"
        + ((ENRAGE_DAMAGE_MULT - 1.0) * 100.0 + 0.5).tointeger() + "% damage and move +"
        + ((ENRAGE_SPEED_MULT - 1.0) * 100.0 + 0.5).tointeger() + "% faster for "
        + ENRAGE_DURATION.tointeger() + "s. Cooldown " + ENRAGE_COOLDOWN.tointeger() + "s."
];

local player = null;            // Owner of the item.
local model = null;             // This prop_dynamic.
local anim = null;              // Current animation name playing on the model.
local attackAnim = false;       // True while an attack/channel locks movement animation updates.
local attackUnlockAt = 0.0;     // Time the current attack animation releases the lock.
local updatePlayerInterval = WARCRAFT_CONST.TIME_5S;

local selected = ABILITY_SLASH;
local readyAt = [0.0, 0.0, 0.0];
local throwAt = 0.0;            // > 0 while an axe is waiting for AXE_RELEASE_DELAY
local enrageChannelEndsAt = 0.0;// > 0 while channeling Enrage
local enragedUntil = 0.0;
local bleeds = {};              // CT entity index -> { ent, ticksLeft, dmg, caster }
local bleedThinkRunning = false;
local axes = [];                // axes in flight
local axeThinkRunning = false;
local hud = null;
local thinkToken = 0;
local nextHudTime = 0.0;
local lastHudText = null;       // Last text sent; resending identical text causes flicker.
local lastHudSendTime = 0.0;
local nextHideTime = 0.0;
local lastButtons = 0;          // Holder's buttons on the previous think, for press detection.

local soundLevel = WARCRAFT_CONST.SOUND_LEVEL_ITEM; // ability sounds

function Precache() {
    PrecacheModel(WARCRAFT_CONST.MODEL_KHORNE_AXE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_SLASH);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_HIT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_BLEED);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_AXE_FLIGHT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_AXE_HIT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_ENRAGE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_SWITCH);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KHORNE_PICKUP);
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
    selected = ABILITY_SLASH;
    throwAt = 0.0;
    if (WARCRAFTIsValidEntity(player))
        CancelEnrageChannel();
    enrageChannelEndsAt = 0.0;

    if (WARCRAFTIsAlivePlayer(player) && player.GetTeam() == WARCRAFT_TEAM.TERRORIST) {
        // The template's enemy logo now belongs to this holder, so the Terminator can mark them.
        local logo = FindTemplateLogo();
        if (logo != null)
            ::WARCRAFTRegisterEnemyLogo(player, logo);
        CreateHud();
        PrintAbilityOverview();
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_PICKUP, player, WARCRAFTGetSoundLevel());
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
    local isT = player.GetTeam() == WARCRAFT_TEAM.TERRORIST;

    local buttons = NetProps.GetPropInt(player, "m_nButtons");
    local usePressed = (buttons & WARCRAFT_CONST.BTN_USE) && !(lastButtons & WARCRAFT_CONST.BTN_USE);
    lastButtons = buttons;
    if (isT && usePressed)
        HandleUsePress(buttons, now);

    if (throwAt > 0.0 && now >= throwAt) {
        throwAt = 0.0;
        if (isT) ReleaseAxe();
    }
    if (enrageChannelEndsAt > 0.0) {
        if (!isT) {
            CancelEnrageChannel();
        } else if (now >= enrageChannelEndsAt) {
            enrageChannelEndsAt = 0.0;
            ApplyEnrage(now);
        }
    }

    if (attackAnim && enrageChannelEndsAt == 0.0 && now >= attackUnlockAt) {
        attackAnim = false;
        anim = null;
    }
    if (!attackAnim)
        UpdateMovementAnimation();

    if (isT && now >= nextHudTime) {
        nextHudTime = now + HUD_INTERVAL;
        DrawHud(now);
    } else if (!isT && lastHudText != null) {
        ClearHud();
    }

    if (now >= nextHideTime) {
        nextHideTime = now + updatePlayerInterval;
        player.KeyValueFromInt("rendermode", 10);
        player.KeyValueFromInt("renderfx", 6);
    }

    EntFireByHandle(self, "RunScriptCode", "Think(" + token + ")", THINK_INTERVAL, null, null);
}

// The khorne_template's "khorne_targetframe" enemy logo: the env_sprite parented
// to the same knife as this model (template names get a "&0001"-style suffix).
function FindTemplateLogo() {
    local knife = self.GetMoveParent();
    if (!WARCRAFTIsValidEntity(knife))
        return null;
    for (local s = null; s = Entities.FindByClassname(s, "env_sprite"); ) {
        if (s.GetMoveParent() == knife && s.GetName().find("khorne_targetframe") == 0)
            return s;
    }
    return null;
}

// Removes the HUD once the owner is gone.
function Shutdown() {
    if (WARCRAFTIsValidEntity(player))
        ::WARCRAFTUnregisterEnemyLogo(player);
    throwAt = 0.0;
    CancelEnrageChannel();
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

// Plays an attack animation and locks movement animation updates for `duration`.
function PlayAttackAnimation(attackAnimName, duration) {
    attackAnim = true;
    attackUnlockAt = Time() + duration;
    SetModelAnimation(attackAnimName, WARCRAFT_CONST.ANIM_STAND);
}

// -----------------------------------------------------------------------
// Input
// -----------------------------------------------------------------------

// Called from Think when the holder presses E. Shift+E cycles abilities, E casts the selected one.
function HandleUsePress(buttons, now) {
    if (buttons & WARCRAFT_CONST.BTN_SPEED) {
        selected = (selected + 1) % ABILITY_NAMES.len();
        WARCRAFTPlayClientSound(WARCRAFT_CONST.SOUND_KHORNE_SWITCH, player); // only the holder hears it
        PrintAbility(selected, "\x07FFFFFFSelected: \x07CCCCCC" + ABILITY_DESCRIPTIONS[selected]);
        nextHudTime = 0.0;
        return;
    }

    if (("WARCRAFTIsBossFightZombieItemDisabled" in getroottable()) && ::WARCRAFTIsBossFightZombieItemDisabled()) {
        PrintAbility(selected, "\x07FF6666Zombie items are disabled during boss fights!");
        return;
    }

    if (enrageChannelEndsAt > 0.0) {
        PrintAbility(ABILITY_ENRAGE, "\x07FF6666Still channeling.");
        return;
    }

    if (readyAt[selected] > now) {
        local secs = (readyAt[selected] - now + 0.99).tointeger();
        PrintAbility(selected, "\x07FF6666On cooldown — " + secs + "s remaining.");
        return;
    }

    if (selected == ABILITY_SLASH)
        CastSlash(now);
    else if (selected == ABILITY_THROW)
        CastThrow(now);
    else
        StartEnrage(now);

    nextHudTime = 0.0;
}

function PrintAbility(ability, text) {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK, "\x07CC2222[" + ABILITY_NAMES[ability] + "] " + text);
}

// Lists every ability and the controls; shown when the item is picked up.
function PrintAbilityOverview() {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x07CC2222[Khorne] \x07FFFFFFBlood for the Blood God! \x07CCCCCC[E] use ability, [Shift+E] switch ability.");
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
    hud.KeyValueFromString("targetname", "khorne_hud_" + self.GetEntityIndex());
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
    local text = "-= KHORNE =-\n";
    for (local i = 0; i < ABILITY_NAMES.len(); i++) {
        local status = "[R]";
        if (i == ABILITY_ENRAGE && enrageChannelEndsAt > 0.0)
            status = "[...]";
        else if (i == ABILITY_ENRAGE && now < enragedUntil)
            status = "[ON]";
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
// Damage helpers
// -----------------------------------------------------------------------

function IsAliveCt(p) {
    return WARCRAFTIsAlivePlayer(p) && p.GetTeam() == WARCRAFT_TEAM.CT;
}

// Damage scaled by Enrage at the moment the attack starts.
function ScaledDamage(baseDamage) {
    local mult = Time() < enragedUntil ? ENRAGE_DAMAGE_MULT : 1.0;
    return (baseDamage.tofloat() * mult).tointeger();
}

// T -> CT damage through the team-safe path (credits the kill only on lethal hits).
function HurtCt(caster, victim, damage) {
    WARCRAFTDealTeamSafeDamage(WARCRAFTIsValidEntity(caster) ? caster : null, victim, damage, WARCRAFT_CONST.DMG_SLASH);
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

// -----------------------------------------------------------------------
// Ability 1 — Slash
// -----------------------------------------------------------------------

// Returns the closest alive CT within SLASH_RANGE in a frontal arc.
function FindSlashTarget() {
    local origin = player.GetCenter();
    local fwd    = player.EyeAngles().Forward();
    fwd.z = 0;
    if (fwd.LengthSqr() > 0.01) { fwd.Norm(); } else { fwd = Vector(1, 0, 0); }

    local bestDist   = SLASH_RANGE + 1.0;
    local bestTarget = null;
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", origin, SLASH_RANGE); ) {
        if (!IsAliveCt(p)) { continue; }
        local toP = p.GetCenter() - origin; toP.z = 0;
        if (toP.LengthSqr() >= 0.01) {
            toP.Norm();
            if (fwd.Dot(toP) < SLASH_DOT_MIN) { continue; }
        }
        local dist = (p.GetCenter() - origin).Length();
        if (dist < bestDist) { bestDist = dist; bestTarget = p; }
    }
    return bestTarget;
}

function CastSlash(now) {
    local target = FindSlashTarget();
    if (target == null) {
        PrintAbility(ABILITY_SLASH, "\x07FF6666No human in range.");
        return;
    }

    readyAt[ABILITY_SLASH] = now + SLASH_COOLDOWN;
    PlayAttackAnimation(ANIM_SLASH, ATTACK_ANIM_TIME);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_SLASH, model, soundLevel);

    HurtCt(player, target, ScaledDamage(SLASH_DAMAGE));
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_HIT, target, soundLevel);
    SpawnBloodEffect(target.GetCenter());
    ApplyBleed(target);

    ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x07CC2222[Khorne] \x07FF9999You are bleeding!");
}

// Starts or refreshes a bleed. Ticks run on their own loop so they keep going
// even if the holder dies.
function ApplyBleed(target) {
    bleeds[target.GetEntityIndex()] <- {
        ent       = target,
        ticksLeft = (SLASH_BLEED_TIME / SLASH_BLEED_INTERVAL).tointeger(),
        dmg       = ScaledDamage(SLASH_BLEED_DAMAGE),
        caster    = player
    };
    if (!bleedThinkRunning) {
        bleedThinkRunning = true;
        EntFireByHandle(self, "CallScriptFunction", "TickBleeds", SLASH_BLEED_INTERVAL, null, null);
    }
}

function TickBleeds() {
    local alive = {};
    foreach (idx, b in bleeds) {
        if (!IsAliveCt(b.ent))
            continue;
        HurtCt(b.caster, b.ent, b.dmg);
        SpawnBloodEffect(b.ent.GetCenter());
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_BLEED, b.ent, soundLevel);
        b.ticksLeft--;
        if (b.ticksLeft > 0)
            alive[idx] <- b;
    }
    bleeds = alive;

    if (bleeds.len() > 0)
        EntFireByHandle(self, "CallScriptFunction", "TickBleeds", SLASH_BLEED_INTERVAL, null, null);
    else
        bleedThinkRunning = false;
}

// -----------------------------------------------------------------------
// Ability 2 — Throw
// -----------------------------------------------------------------------

function CastThrow(now) {
    readyAt[ABILITY_THROW] = now + THROW_COOLDOWN;
    PlayAttackAnimation(ANIM_THROW, ATTACK_ANIM_TIME);
    // The axe leaves the hand partway through the animation, aimed where the
    // holder is looking at that moment.
    throwAt = now + AXE_RELEASE_DELAY;
}

// Faces the axe along its flight direction and spins it end over end. The yaw
// is remembered so it survives a hit, which zeroes the horizontal velocity.
function OrientAxe(a) {
    if (a.vx * a.vx + a.vy * a.vy > 0.01)
        a.yaw = atan2(a.vy, a.vx) * 180.0 / PI;
    a.ent.SetAbsAngles(QAngle(a.spin, a.yaw, 0));
}

function ReleaseAxe() {
    local eyePos  = player.EyePosition();
    local forward = player.EyeAngles().Forward();
    if (forward.LengthSqr() > 0.0001) { forward.Norm(); } else { forward = Vector(1, 0, 0); }

    // Start 50 units forward so the axe clears the caster's body.
    local startPos = eyePos + forward * 50.0;

    local axe = Entities.CreateByClassname("prop_dynamic_override");
    if (!WARCRAFTIsValidEntity(axe)) { return; }
    axe.KeyValueFromString("model",              WARCRAFT_CONST.MODEL_KHORNE_AXE);
    axe.KeyValueFromInt("solid",                 0);
    axe.KeyValueFromInt("DisableBoneFollowers",  1);
    axe.KeyValueFromInt("disablereceiveshadows", 1);
    axe.KeyValueFromInt("disableshadows",        1);
    axe.DispatchSpawn();
    axe.SetAbsOrigin(startPos);

    local a = {
        ent    = axe,
        px     = startPos.x, py = startPos.y, pz = startPos.z,
        vx     = forward.x * AXE_SPEED, vy = forward.y * AXE_SPEED, vz = forward.z * AXE_SPEED,
        spin   = 0.0,
        yaw    = 0.0,
        dist   = 0.0,
        dmg    = ScaledDamage(AXE_DAMAGE),
        caster = player,
        hit    = false,
        soundLeft = 0.0   // time until the spin loop is played again
    };
    OrientAxe(a);
    axes.append(a);

    if (!axeThinkRunning) {
        axeThinkRunning = true;
        EntFireByHandle(self, "CallScriptFunction", "AxeThink", AXE_THINK_INTERVAL, null, null);
    }
}

function HitWithAxe(a, victim) {
    HurtCt(a.caster, victim, a.dmg);

    local dir = Vector(a.vx, a.vy, 0.0);
    if (dir.LengthSqr() > 0.0001) { dir.Norm(); } else { dir = Vector(1, 0, 0); }
    victim.SetAbsVelocity(Vector(dir.x * AXE_KNOCKBACK_XY, dir.y * AXE_KNOCKBACK_XY, AXE_KNOCKBACK_Z));

    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_AXE_HIT, victim, soundLevel);
    SpawnBloodEffect(victim.GetCenter());
    ClientPrint(victim, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x07CC2222[Khorne] \x07FFCCAAYou were hit by a thrown axe!");
}

// Returns the alive CT whose center is within AXE_HIT_RADIUS of pos, or null.
function FindAxeVictim(pos) {
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pos, AXE_HIT_RADIUS + 64.0); ) {
        if (IsAliveCt(p) && (p.GetCenter() - pos).Length() <= AXE_HIT_RADIUS)
            return p;
    }
    return null;
}

// Leaves the axe where it landed and removes it later. It lands in its default
// pose (no pitch/roll from the spin) but keeps the direction it was thrown in.
function StickAxe(a, pos) {
    if (!WARCRAFTIsValidEntity(a.ent)) { return; }
    a.ent.SetAbsOrigin(pos);
    a.ent.SetAbsAngles(QAngle(0, a.yaw, 0));
    EntFireByHandle(a.ent, "Kill", "", AXE_STICK_DURATION, null, null);
}

// Flight loop for every axe of this item, independent of the holder.
function AxeThink() {
    local dt = AXE_THINK_INTERVAL;
    local alive = [];

    foreach (a in axes) {
        if (!WARCRAFTIsValidEntity(a.ent)) { continue; }

        a.vz -= AXE_GRAVITY * dt;
        local prevPos = Vector(a.px, a.py, a.pz);
        local newPos  = Vector(a.px + a.vx * dt, a.py + a.vy * dt, a.pz + a.vz * dt);

        a.dist += (newPos - prevPos).Length();
        if (a.dist >= AXE_RANGE) {
            StickAxe(a, newPos);
            continue;
        }

        // One hit per throw; afterwards the axe loses its momentum and drops.
        if (!a.hit) {
            local victim = FindAxeVictim(newPos);
            if (victim != null) {
                HitWithAxe(a, victim);
                a.hit = true;
                a.vx = 0.0;
                a.vy = 0.0;
                if (a.vz > -200.0) { a.vz = -200.0; }
            }
        }

        // World geometry: sweep for a CT flush against the wall, then stick.
        local tr = { start = prevPos, end = newPos, mask = 16513, ignore = a.caster };
        TraceLineEx(tr);
        if (tr.hit && !(WARCRAFTIsValidEntity(tr.enthit) && tr.enthit.GetClassname() == "func_button")) {
            if (!a.hit) {
                local victim = FindAxeVictim(tr.endpos);
                if (victim != null) { HitWithAxe(a, victim); }
            }
            StickAxe(a, tr.endpos);
            continue;
        }

        a.px = newPos.x; a.py = newPos.y; a.pz = newPos.z;
        a.spin = (a.spin + AXE_SPIN_SPEED * dt) % 360.0;

        // Spinning whoosh while it flies (stops once it sticks or is removed).
        a.soundLeft -= dt;
        if (a.soundLeft <= 0.0) {
            a.soundLeft = AXE_FLIGHT_SOUND_EVERY;
            WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_AXE_FLIGHT, a.ent, soundLevel);
        }
        a.ent.SetAbsOrigin(newPos);
        OrientAxe(a);
        alive.append(a);
    }

    axes = alive;
    if (axes.len() > 0)
        EntFireByHandle(self, "CallScriptFunction", "AxeThink", AXE_THINK_INTERVAL, null, null);
    else
        axeThinkRunning = false;
}

// -----------------------------------------------------------------------
// Ability 3 — Enrage
// -----------------------------------------------------------------------

function StartEnrage(now) {
    readyAt[ABILITY_ENRAGE] = now + ENRAGE_COOLDOWN;
    enrageChannelEndsAt = now + ENRAGE_CHANNEL_TIME;
    PlayAttackAnimation(ANIM_ENRAGE, ENRAGE_CHANNEL_TIME);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_KHORNE_ENRAGE, model, soundLevel);

    // Rooted for the channel, like the Terminator's Aimed Shot. The delayed
    // unfreeze is a safety net in case this script stops thinking mid-channel.
    player.SetAbsVelocity(Vector(0, 0, 0));
    WARCRAFTFreezePlayer(player);
    EntFireByHandle(player, "RunScriptCode", "::WARCRAFTUnfreezePlayer(self)", ENRAGE_CHANNEL_TIME + 0.5, null, null);
}

// Ends the channel early (holder died or left the T team) and releases the freeze.
function CancelEnrageChannel() {
    if (enrageChannelEndsAt == 0.0)
        return;
    enrageChannelEndsAt = 0.0;
    WARCRAFTUnfreezePlayer(player);
}

function ApplyEnrage(now) {
    WARCRAFTUnfreezePlayer(player);
    enragedUntil = now + ENRAGE_DURATION;
    WARCRAFTApplyHaste(player, ENRAGE_SPEED_MULT, ENRAGE_DURATION);

    model.AcceptInput("Color", ENRAGE_TINT, null, null);
    EntFireByHandle(model, "Color", "255 255 255", ENRAGE_DURATION, null, null);

    PrintAbility(ABILITY_ENRAGE, "\x07FF4444You are enraged for " + ENRAGE_DURATION.tointeger() + "s!");
}

