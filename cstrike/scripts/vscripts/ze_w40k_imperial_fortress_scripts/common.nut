IncludeScript("ze_w40k_imperial_fortress_scripts/constants.nut");
IncludeScript("ze_w40k_imperial_fortress_scripts/experience.nut");
// NiDE: traces reuse the same Vectors, the engine leaks one reference per new Vector (see the file).
if (!("NIDE_TraceNative" in getroottable())) IncludeScript("shared/trace_reuse.nut", getroottable());

// -----------------------------------------------------------------------
// CT item armor: holders of the Terminator / Grey Knight (plate) and the
// Confessor (cloth) take less damage from every hit, before it lands.
//   - scripted damage (NPCs, drones, Khorne, turrets...) is reduced by the
//     damage helpers below (WARCRAFTDealDamageWithImpact / DealTeamSafeDamage)
//     and ::_HurtPlayer;
//   - any other engine damage (map triggers, ...) by main.nut's OnTakeDamage hook,
//     which skips hits the helpers already reduced (WARCRAFT_ARMOR_PREAPPLIED).
// -----------------------------------------------------------------------

// Damage reduction per armor class. Not guarded, so edits apply on the next round.
::WARCRAFT_ARMOR_TABLE <- {
    cloth = 0.15,   // Confessor
    plate = 0.35    // Terminator, Grey Knight
};

// true: every reduced hit is printed to the holder's console ("[Armor] 30 -> 20").
::WARCRAFT_ARMOR_DEBUG <- false;

// CT player entity index -> { cls, model } of the item they picked up.
if (!("WARCRAFT_PLAYER_ARMOR_CLASS" in getroottable())) {
    ::WARCRAFT_PLAYER_ARMOR_CLASS <- {};
}

// Set while a damage helper deals an already reduced hit.
::WARCRAFT_ARMOR_PREAPPLIED <- false;

// Called by the item scripts on pickup: `model` is the item's prop_dynamic.
::WARCRAFTSetArmorClass <- function(player, cls, model) {
    if (WARCRAFTIsValidEntity(player))
        ::WARCRAFT_PLAYER_ARMOR_CLASS[player.GetEntityIndex()] <- { cls = cls, model = model };
};

// True while `player` still carries the knife `model` (the item) is parented to.
local IsHoldingItem = function(player, model) {
    if (!WARCRAFTIsValidEntity(model))
        return false;
    local knife = model.GetMoveParent();
    if (!WARCRAFTIsValidEntity(knife))
        return false;
    local owner = null;
    try { owner = NetProps.GetPropEntity(knife, "m_hOwner"); } catch (e) {}
    if (owner == null) {
        try { owner = knife.GetOwner(); } catch (e) {}
    }
    return owner == player;
};

// True for an alive CT still carrying a Terminator / Grey Knight / Confessor item.
::WARCRAFTIsItemHolder <- function(player) {
    if (!WARCRAFTIsValidEntity(player) || !player.IsPlayer() || !player.IsAlive())
        return false;
    if (player.GetTeam() != WARCRAFT_TEAM.CT)
        return false;
    local idx = player.GetEntityIndex();
    if (!(idx in ::WARCRAFT_PLAYER_ARMOR_CLASS))
        return false;
    local entry = ::WARCRAFT_PLAYER_ARMOR_CLASS[idx];
    return (entry.cls in ::WARCRAFT_ARMOR_TABLE) && IsHoldingItem(player, entry.model);
};

// Set while armor-piercing damage is dealt (zombie knife hits on item holders).
::WARCRAFT_ARMOR_PIERCE <- false;

// Damage reduction (0..1) for `player`: their item's armor class while they are
// an alive CT still carrying the item, 0 otherwise (and for piercing damage).
::WARCRAFTGetArmorReduction <- function(player) {
    if (::WARCRAFT_ARMOR_PIERCE || !::WARCRAFTIsItemHolder(player))
        return 0.0;
    return ::WARCRAFT_ARMOR_TABLE[::WARCRAFT_PLAYER_ARMOR_CLASS[player.GetEntityIndex()].cls];
};

// -----------------------------------------------------------------------
// Zombie knife vs. item holders: main.nut's OnTakeDamage hook cancels a zombie's
// knife hit on a CT item holder (so they aren't infected) and calls this right
// after: the holder takes ITEM_KNIFE_DAMAGE through WARCRAFTDealTeamSafeDamage,
// piercing their kevlar and item armor. Lethal hits kill them normally (they
// respawn) instead of turning them into a zombie.
// -----------------------------------------------------------------------
::WARCRAFT_ITEM_KNIFE_DAMAGE <- 100;

::WARCRAFTItemHolderKnifed <- function(victim, attacker) {
    if (!::WARCRAFTIsItemHolder(victim))
        return;
    if (!WARCRAFTIsAlivePlayer(attacker) || attacker.GetTeam() != WARCRAFT_TEAM.TERRORIST)
        return;
    local kevlar = NetProps.GetPropInt(victim, "m_ArmorValue");
    NetProps.SetPropInt(victim, "m_ArmorValue", 0);
    ::WARCRAFT_ARMOR_PIERCE = true;
    try {
        ::WARCRAFTDealTeamSafeDamage(attacker, victim, ::WARCRAFT_ITEM_KNIFE_DAMAGE, WARCRAFT_CONST.DMG_GENERIC);
    } catch (e) {
        printl("[Item knife] " + e);
    }
    ::WARCRAFT_ARMOR_PIERCE = false;
    if (WARCRAFTIsAlivePlayer(victim))
        NetProps.SetPropInt(victim, "m_ArmorValue", kevlar); // the kevlar itself stays
};

// True for a zombie's own melee hit (knife) on a CT item holder: the attacker
// is a T player who is also the inflictor (scripted kills use other inflictors).
::WARCRAFTIsZombieKnifeOnItemHolder <- function(victim, attacker, inflictor) {
    if (!WARCRAFTIsValidEntity(attacker) || !attacker.IsPlayer() || inflictor != attacker)
        return false;
    if (attacker.GetTeam() != WARCRAFT_TEAM.TERRORIST || !::WARCRAFTIsItemHolder(victim))
        return false;
    local weapon = NetProps.GetPropEntity(attacker, "m_hActiveWeapon");
    return WARCRAFTIsValidEntity(weapon) && weapon.GetClassname() == "weapon_knife";
};

// `damage` after `victim`'s armor (unchanged for anyone without an item).
::WARCRAFTApplyArmor <- function(victim, damage) {
    local reduction = ::WARCRAFTGetArmorReduction(victim);
    if (reduction <= 0.0)
        return damage;
    local reduced = damage.tofloat() * (1.0 - reduction);
    if (::WARCRAFT_ARMOR_DEBUG)
        ClientPrint(victim, WARCRAFT_CONST.HUD_PRINTCONSOLE,
            format("[Armor] %d -> %d (-%d%%)\n", damage.tointeger(), reduced.tointeger(), (reduction * 100.0 + 0.5).tointeger()));
    return reduced;
};

// Deals engine damage that already went through WARCRAFTApplyArmor, so the
// OnTakeDamage hook doesn't reduce it a second time.
::WARCRAFTTakeArmoredDamage <- function(victim, callback) {
    ::WARCRAFT_ARMOR_PREAPPLIED = true;
    try { callback(); } catch (e) { printl("[Armor] damage error: " + e); }
    ::WARCRAFT_ARMOR_PREAPPLIED = false;
};

// Called by the map (Relay_Level1/2) after the item holders got their
// targetnames: registers holders the items haven't registered themselves.
::WARCRAFTRegisterArmorClasses <- function() {
    local nameToClass = {
        terminator = "plate",
        greyknight = "plate",
        confessor  = "cloth"
    };
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsValid() || p.GetTeam() != WARCRAFT_TEAM.CT) { continue; }
        local name = p.GetName();
        if (!(name in nameToClass) || ::WARCRAFTGetArmorReduction(p) > 0.0) { continue; }
        ::WARCRAFTSetArmorClass(p, nameToClass[name], Entities.FindByName(null, name + "_model"));
    }
};

if (!("WARCRAFTGetSoundLevel" in getroottable())) {
    ::WARCRAFTGetSoundLevel <- function(radius = WARCRAFT_CONST.SOUND_RADIUS_DEFAULT) {
        return (40 + (20 * log10(radius / 36.0))).tointeger();
    };
}

if (!("WARCRAFTMinValue" in getroottable())) {
    ::WARCRAFTMinValue <- function(a, b) {
        return a < b ? a : b;
    };
}

if (!("WARCRAFTMaxValue" in getroottable())) {
    ::WARCRAFTMaxValue <- function(a, b) {
        return a > b ? a : b;
    };
}

if (!("WARCRAFTIsValidEntity" in getroottable())) {
    ::WARCRAFTIsValidEntity <- function(ent) {
        return ent != null && ent.IsValid();
    };
}

// -----------------------------------------------------------------------
// NPC spawn staging
//
// A freshly created NPC prop can be shot before its script has set (and
// scaled) its health — with a tiny engine health that kills it instantly and
// breaks the script. So every NPC is:
//   1. created with WARCRAFT_NPC_PLACEHOLDER_HEALTH as its "health" keyvalue,
//   2. kept from taking damage for WARCRAFT_NPC_STAGE_TIME,
//   3. then made damageable and started (onActivate).
// It waits at its real position. Only with parkAtStage (the Bloodthirster) it
// waits at the info_target "npc_spawn" instead and is moved over on activation.
// Clients interpolate that move, so a parked NPC is visibly drawn sliding from
// "npc_spawn" to its position; that's why normal NPCs don't park.
// -----------------------------------------------------------------------

::WARCRAFT_NPC_STAGE_NAME         <- "npc_spawn";
::WARCRAFT_NPC_STAGE_TIME         <- 0.1;
::WARCRAFT_NPC_PLACEHOLDER_HEALTH <- 3000;

if (!("WARCRAFT_STAGED_NPCS" in getroottable())) {
    ::WARCRAFT_STAGED_NPCS <- {};
}

// Places `npc` at pos/angles (or at the staging spot with parkAtStage) without
// taking damage and schedules its activation. onActivate(npc) runs right after
// it has been made damageable (and moved to pos, if it was parked).
::WARCRAFTStageNpc <- function(npc, pos, angles, onActivate, parkAtStage = false) {
    if (!WARCRAFTIsValidEntity(npc))
        return;
    local stage = parkAtStage ? Entities.FindByName(null, ::WARCRAFT_NPC_STAGE_NAME) : null;
    npc.SetAbsOrigin(WARCRAFTIsValidEntity(stage) ? stage.GetOrigin() : pos);
    npc.SetAbsAngles(angles);
    NetProps.SetPropInt(npc, "m_takedamage", 0);

    ::WARCRAFT_STAGED_NPCS[npc.GetEntityIndex()] <- { ent = npc, pos = pos, angles = angles, onActivate = onActivate };
    EntFireByHandle(npc, "RunScriptCode", "::WARCRAFTActivateStagedNpc(self)", ::WARCRAFT_NPC_STAGE_TIME, null, null);
};

::WARCRAFTActivateStagedNpc <- function(npc) {
    if (!WARCRAFTIsValidEntity(npc))
        return;
    local idx = npc.GetEntityIndex();
    if (!(idx in ::WARCRAFT_STAGED_NPCS))
        return;
    local entry = ::WARCRAFT_STAGED_NPCS[idx];
    delete ::WARCRAFT_STAGED_NPCS[idx];
    if (entry.ent != npc)
        return;

    npc.SetAbsOrigin(entry.pos);
    npc.SetAbsAngles(entry.angles);
    NetProps.SetPropInt(npc, "m_takedamage", 2);
    if (entry.onActivate != null)
        entry.onActivate(npc);
};

// -----------------------------------------------------------------------
// Size-aware targeting, so big NPCs (Knarloc, Bloodthirster, ...) are as easy
// to hit as small ones. Both use the NPC's collision box.
// -----------------------------------------------------------------------

// Half of the collision box's widest horizontal side (0 for players).
::WARCRAFTGetTargetRadius <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent) || ent.IsPlayer())
        return 0.0;
    local mins = ent.GetBoundingMins();
    local maxs = ent.GetBoundingMaxs();
    return WARCRAFTMaxValue(maxs.x - mins.x, maxs.y - mins.y) * 0.5;
};

// Crosshair test against an NPC. Instead of only its center, the whole height
// of its body (feet to head) is checked, and the tolerance grows with its width.
// seg = aimEnd - eyePos. Returns the aim fraction t of the best point (lower =
// closer to the shooter), or null when the NPC isn't in the crosshair or is
// hidden behind the world.
::WARCRAFTAimAtNpc <- function(eyePos, seg, losStart, ent, aimTol, ignore) {
    local segLenSqr = seg.LengthSqr();
    if (segLenSqr < 0.01 || !WARCRAFTIsValidEntity(ent))
        return null;

    local center = ent.GetCenter();
    local bottom = ent.GetOrigin().z + ent.GetBoundingMins().z;
    local top    = ent.GetOrigin().z + ent.GetBoundingMaxs().z;

    // Sample points from feet to head; keep the one closest to the aim line.
    local bestPoint = null;
    local bestDist = 0.0;
    local bestT = 0.0;
    for (local i = 0; i <= 4; i++) {
        local p = Vector(center.x, center.y, bottom + (top - bottom) * (i / 4.0));
        local toP = p - eyePos;
        local t = (toP.x * seg.x + toP.y * seg.y + toP.z * seg.z) / segLenSqr;
        if (t < 0.0) t = 0.0;
        local d = (p - (eyePos + seg * t)).Length();
        if (bestPoint == null || d < bestDist) {
            bestPoint = p;
            bestDist = d;
            bestT = t;
        }
    }

    local radius = ::WARCRAFTGetTargetRadius(ent);
    if (bestDist > aimTol + radius)
        return null;

    // Line of sight to that point; a hit close to the body (it is solid) is fine.
    local los = { start = losStart, end = bestPoint, mask = 16513, ignore = ignore };
    TraceLineEx(los);
    local allowance = 200.0 + radius;
    if (los.hit && (los.endpos - bestPoint).LengthSqr() > allowance * allowance)
        return null;
    return bestT;
};

// Distance from `pos` to the edge of an NPC's body instead of its center
// (players: to their center), for melee range checks.
::WARCRAFTDistanceToBody <- function(pos, ent) {
    local center = ent.GetCenter();
    local flat = Vector(center.x - pos.x, center.y - pos.y, 0).Length();
    local horiz = WARCRAFTMaxValue(0.0, flat - ::WARCRAFTGetTargetRadius(ent));
    if (ent.IsPlayer())
        return (center - pos).Length();
    local bottom = ent.GetOrigin().z + ent.GetBoundingMins().z;
    local top    = ent.GetOrigin().z + ent.GetBoundingMaxs().z;
    local vert = pos.z < bottom ? bottom - pos.z : (pos.z > top ? pos.z - top : 0.0);
    return sqrt(horiz * horiz + vert * vert);
};

// Turns a dead NPC into a corpse: no more damage, and non-solid (SOLID_NONE)
// so bullets and traces go straight through it instead of hitting the body.
::WARCRAFTMakeCorpse <- function(npc) {
    if (!WARCRAFTIsValidEntity(npc))
        return;
    NetProps.SetPropInt(npc, "m_takedamage", 0);
    npc.SetSolid(0);
};

// Global registry of live warcraft NPCs. NPCs add themselves in Start();
// entries are lazily purged on registration and checked for validity on use.
if (!("WARCRAFT_ACTIVE_NPCS" in getroottable())) {
    ::WARCRAFT_ACTIVE_NPCS <- {};
}
if (!("WARCRAFTRegisterNpc" in getroottable())) {
    ::WARCRAFTRegisterNpc <- function(ent) {
        local stale = [];
        foreach (idx, e in ::WARCRAFT_ACTIVE_NPCS) {
            if (e == null || !e.IsValid()) { stale.append(idx); }
        }
        foreach (idx in stale) { delete ::WARCRAFT_ACTIVE_NPCS[idx]; }
        ::WARCRAFT_ACTIVE_NPCS[ent.GetEntityIndex()] <- ent;
    };
}

if (!("WARCRAFTIsAlivePlayer" in getroottable())) {
    ::WARCRAFTIsAlivePlayer <- function(player) {
        return player != null && player.IsValid() && player.IsAlive();
    };
}

if (!("WARCRAFTIsLiveEnemy" in getroottable())) {
    // True for alive T players and warcraft NPCs that are not dead.
    ::WARCRAFTIsLiveEnemy <- function(ent) {
        if (!WARCRAFTIsValidEntity(ent))
            return false;
        if (ent.IsPlayer())
            return ent.IsAlive() && ent.GetTeam() == WARCRAFT_TEAM.TERRORIST;
        try { return !ent.GetScriptScope().IsNpcDead(); } catch (e) { return true; }
    };
}

// Mark debuff registry: target entity index -> { ent, sprite, expires, mult }.
// Ranged abilities scale their damage with WARCRAFTGetMarkMultiplier(target).
if (!("WARCRAFT_MARKED_TARGETS" in getroottable())) {
    ::WARCRAFT_MARKED_TARGETS <- {};
}

if (!("WARCRAFTGetMarkMultiplier" in getroottable())) {
    // Returns the ranged damage multiplier for a marked target, 1.0 otherwise.
    ::WARCRAFTGetMarkMultiplier <- function(target) {
        if (!WARCRAFTIsValidEntity(target))
            return 1.0;
        local idx = target.GetEntityIndex();
        if (!(idx in ::WARCRAFT_MARKED_TARGETS))
            return 1.0;
        local m = ::WARCRAFT_MARKED_TARGETS[idx];
        if (m.ent != target || Time() >= m.expires)
            return 1.0;
        return m.mult;
    };
}

// -----------------------------------------------------------------------
// Enemy logos — the "dow/enemy_logo.vmt" sprite above everything the Humans
// fight: script-spawned NPCs, the cathedral defense NPCs and Khorne item holders
// (the khorne_template's "khorne_targetframe"). Registry: entity index ->
// { ent, logo }. Only enemies with a logo can be marked, and the mark sits on it.
// -----------------------------------------------------------------------

if (!("WARCRAFT_ENEMY_LOGOS" in getroottable())) {
    ::WARCRAFT_ENEMY_LOGOS <- {};
}

::WARCRAFT_ENEMY_LOGO_MATERIAL <- WARCRAFT_CONST.MATERIAL_NPC_LOGO;
::WARCRAFT_ENEMY_LOGO_GAP      <- 24.0; // logo height above the top of an NPC's model (its bounding box)

// Where an NPC's logo goes: ENEMY_LOGO_GAP above the top of its model, so it
// scales with the model size (a Knarloc's logo sits higher than a Kroot's).
::WARCRAFTEnemyLogoHeight <- function(ent) {
    return ent.GetBoundingMaxs().z + ::WARCRAFT_ENEMY_LOGO_GAP * ::WARCRAFTEnemyLogoScale(ent);
};

// Logo size for an NPC: normal (1) up to a player-sized model, then growing with
// the model's height (a Knarloc gets a bigger logo), capped at LOGO_SCALE_MAX.
::WARCRAFT_ENEMY_LOGO_REF_HEIGHT <- 80.0; // models up to this tall use the normal size
::WARCRAFT_ENEMY_LOGO_SCALE_MAX  <- 3.0;

::WARCRAFTEnemyLogoScale <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent) || ent.IsPlayer())
        return 1.0;
    local height = ent.GetBoundingMaxs().z - ent.GetBoundingMins().z;
    local scale = height / ::WARCRAFT_ENEMY_LOGO_REF_HEIGHT;
    return WARCRAFTMaxValue(1.0, WARCRAFTMinValue(::WARCRAFT_ENEMY_LOGO_SCALE_MAX, scale));
};

// Sprite scale of a normal-sized logo. The logo textures are 128x128, so at
// scale 1 a logo would be 128 units tall; 0.15 (~19 units) matches the size of
// a sprite without an explicit scale (e.g. the khorne_template's logo).
::WARCRAFT_ENEMY_LOGO_BASE_SCALE   <- 0.15;
::WARCRAFT_ENEMY_LOGO_TEXTURE_SIZE <- 128.0; // logo/mark texture size in pixels (= units at scale 1)

// Applies the logo size (1 = normal, from WARCRAFTEnemyLogoScale) to a sprite.
::WARCRAFTApplyEnemyLogoScale <- function(sprite, scale) {
    sprite.KeyValueFromFloat("scale", ::WARCRAFT_ENEMY_LOGO_BASE_SCALE * scale);
};

// Records `logo` as the logo of `ent`. A logo belongs to one entity at a time
// (a Khorne knife changing hands moves its logo to the new holder).
// followHeight: for flyers the logo isn't parented (a parent's pitch/roll would
// swing it sideways); their think loop calls WARCRAFTFollowEnemyLogo, which keeps
// it followHeight units straight above the NPC.
::WARCRAFTRegisterEnemyLogo <- function(ent, logo, followHeight = null) {
    if (!WARCRAFTIsValidEntity(ent) || !WARCRAFTIsValidEntity(logo))
        return;
    local stale = [];
    foreach (idx, e in ::WARCRAFT_ENEMY_LOGOS) {
        if (e.logo == logo || !WARCRAFTIsValidEntity(e.ent) || !WARCRAFTIsValidEntity(e.logo))
            stale.append(idx);
    }
    foreach (idx in stale)
        delete ::WARCRAFT_ENEMY_LOGOS[idx];
    ::WARCRAFT_ENEMY_LOGOS[ent.GetEntityIndex()] <- { ent = ent, logo = logo, followHeight = followHeight };
};

// Called every think by flyers: keeps an unparented logo straight above `ent`
// (and with it the mark, which is parented to the logo). Moving it in the same
// tick as the NPC keeps the two in sync on the clients.
::WARCRAFTFollowEnemyLogo <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent))
        return;
    local idx = ent.GetEntityIndex();
    if (!(idx in ::WARCRAFT_ENEMY_LOGOS))
        return;
    local e = ::WARCRAFT_ENEMY_LOGOS[idx];
    if (e.ent == ent && e.followHeight != null && WARCRAFTIsValidEntity(e.logo))
        e.logo.SetAbsOrigin(ent.GetOrigin() + Vector(0, 0, e.followHeight));
};

::WARCRAFTUnregisterEnemyLogo <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent))
        return;
    local idx = ent.GetEntityIndex();
    if (idx in ::WARCRAFT_ENEMY_LOGOS && ::WARCRAFT_ENEMY_LOGOS[idx].ent == ent)
        delete ::WARCRAFT_ENEMY_LOGOS[idx];
};

// The logo sprite above `ent`, or null.
::WARCRAFTGetEnemyLogo <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent))
        return null;
    local idx = ent.GetEntityIndex();
    if (!(idx in ::WARCRAFT_ENEMY_LOGOS))
        return null;
    local e = ::WARCRAFT_ENEMY_LOGOS[idx];
    if (e.ent != ent || !WARCRAFTIsValidEntity(e.logo)) {
        delete ::WARCRAFT_ENEMY_LOGOS[idx];
        return null;
    }
    return e.logo;
};

// Spawns an enemy logo `height` units above `ent`'s origin, parented to it (or,
// with follow = true for flyers, kept above it by WARCRAFTFollowEnemyLogo), and
// registers it. The owner must remove it on death (WARCRAFTRemoveEnemyLogo).
::WARCRAFTCreateEnemyLogo <- function(ent, height, name = "", follow = false) {
    if (!WARCRAFTIsValidEntity(ent))
        return null;
    local logo = Entities.CreateByClassname("env_sprite");
    if (!WARCRAFTIsValidEntity(logo))
        return null;
    if (name != "")
        logo.KeyValueFromString("targetname", name);
    logo.KeyValueFromString("model", ::WARCRAFT_ENEMY_LOGO_MATERIAL);
    logo.KeyValueFromInt("spawnflags", 1);
    ::WARCRAFTApplyEnemyLogoScale(logo, ::WARCRAFTEnemyLogoScale(ent));
    logo.DispatchSpawn();
    logo.SetAbsOrigin(ent.GetOrigin() + Vector(0, 0, height));
    if (!follow)
        EntFireByHandle(logo, "SetParent", "!activator", 0.0, ent, null);
    ::WARCRAFTRegisterEnemyLogo(ent, logo, follow ? height : null);
    return logo;
};

// Kills `ent`'s logo (and with it a mark sitting on it) and forgets it.
::WARCRAFTRemoveEnemyLogo <- function(ent) {
    local logo = ::WARCRAFTGetEnemyLogo(ent);
    if (logo != null)
        logo.AcceptInput("Kill", "", null, null);
    ::WARCRAFTUnregisterEnemyLogo(ent);
};

// True while `ent` carries an active mark (an enemy can only have one at a time).
::WARCRAFTIsMarked <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent))
        return false;
    local idx = ent.GetEntityIndex();
    if (!(idx in ::WARCRAFT_MARKED_TARGETS))
        return false;
    local m = ::WARCRAFT_MARKED_TARGETS[idx];
    return m.ent == ent && Time() < m.expires && WARCRAFTIsValidEntity(m.sprite);
};

// True for a live enemy that shows an enemy logo (NPCs and Khorne holders).
::WARCRAFTCanBeMarked <- function(ent) {
    return WARCRAFTIsLiveEnemy(ent) && ::WARCRAFTGetEnemyLogo(ent) != null;
};

// Not guarded so a script reload always picks up the latest version.
// Runs on the mark sprite; removes it once the mark expires, is replaced, or the
// target dies or loses its logo (e.g. a Khorne holder lost the item).
::WARCRAFTMarkTick <- function(sprite, idx) {
    if (!WARCRAFTIsValidEntity(sprite))
        return;
    local m = (idx in ::WARCRAFT_MARKED_TARGETS) ? ::WARCRAFT_MARKED_TARGETS[idx] : null;
    if (m == null || m.sprite != sprite || Time() >= m.expires || !::WARCRAFTCanBeMarked(m.ent)) {
        if (m != null && m.sprite == sprite)
            delete ::WARCRAFT_MARKED_TARGETS[idx];
        EntFireByHandle(sprite, "Kill", "", 0.0, null, null);
        return;
    }
    EntFireByHandle(sprite, "RunScriptCode", "::WARCRAFTMarkTick(self, " + idx + ")", 0.25, null, null);
};

// Marks a target for `duration` seconds: puts `material` right on top of the
// target's enemy logo, pointing down at it (parented to the logo, so it follows
// it), and registers the ranged damage multiplier. Re-marking refreshes the
// mark. Without a logo the sprite sits above the target's bounding box instead.
// aboveLogo is in logo heights (1.0 = touching the skull; raise it for a gap).
::WARCRAFTApplyMark <- function(target, duration, mult, material, aboveLogo = 1.0) {
    if (!WARCRAFTIsValidEntity(target))
        return;

    local idx = target.GetEntityIndex();
    if (idx in ::WARCRAFT_MARKED_TARGETS) {
        local old = ::WARCRAFT_MARKED_TARGETS[idx];
        if (WARCRAFTIsValidEntity(old.sprite))
            EntFireByHandle(old.sprite, "Kill", "", 0.0, null, null);
    }

    local logo = ::WARCRAFTGetEnemyLogo(target);
    local anchor = logo != null ? logo : target;
    // Same size as the target's logo; its centre one logo height above the
    // logo's centre puts its point just on top of the skull.
    local scale = ::WARCRAFTEnemyLogoScale(target);
    local offset = aboveLogo * ::WARCRAFT_ENEMY_LOGO_TEXTURE_SIZE * ::WARCRAFT_ENEMY_LOGO_BASE_SCALE * scale;
    local pos = logo != null ? logo.GetOrigin() + Vector(0, 0, offset)
                             : target.GetOrigin() + Vector(0, 0, target.GetBoundingMaxs().z + offset);

    // Same look as the enemy logo (no tint).
    local sprite = Entities.CreateByClassname("env_sprite");
    if (WARCRAFTIsValidEntity(sprite)) {
        sprite.KeyValueFromString("model", material);
        sprite.KeyValueFromInt("spawnflags", 1);
        ::WARCRAFTApplyEnemyLogoScale(sprite, scale);
        sprite.DispatchSpawn();
        sprite.SetAbsOrigin(pos);
        EntFireByHandle(sprite, "SetParent", "!activator", 0.0, anchor, null);
        EntFireByHandle(sprite, "RunScriptCode", "::WARCRAFTMarkTick(self, " + idx + ")", 0.25, null, null);
        // Fallback in case the tick chain is interrupted.
        EntFireByHandle(sprite, "Kill", "", duration + 0.1, null, null);
    }

    ::WARCRAFT_MARKED_TARGETS[idx] <- {
        ent     = target,
        sprite  = sprite,
        expires = Time() + duration,
        mult    = mult
    };
};

// Prayer of Fortitude registry: player entity index -> { ent, amount, caster, buffedMax }.
// The buff lasts until the engine resets the player's health (respawn, round
// start). main.nut also clears entries on round_start / player_spawn.
if (!("WARCRAFT_FORTITUDE_BUFFS" in getroottable())) {
    ::WARCRAFT_FORTITUDE_BUFFS <- {};
}

// Not guarded so a script reload always picks up the latest version.
// A respawn or new round resets max HP, so a max HP below the value right after
// the blessing means the buff is gone, even if no event cleared the entry.
::WARCRAFTHasFortitude <- function(player) {
    if (!WARCRAFTIsValidEntity(player))
        return false;
    local idx = player.GetEntityIndex();
    if (!(idx in ::WARCRAFT_FORTITUDE_BUFFS))
        return false;
    local buff = ::WARCRAFT_FORTITUDE_BUFFS[idx];
    if (buff.ent == player && player.IsAlive()
        && (!("buffedMax" in buff) || player.GetMaxHealth() >= buff.buffedMax))
        return true;
    delete ::WARCRAFT_FORTITUDE_BUFFS[idx];
    return false;
};

// Stun / slow registries: player entity index -> { ent, expires[, mult] }.
// Each application schedules its own expiry on the player; an expiry that finds
// a later `expires` (the effect was refreshed) leaves it to the later one.
if (!("WARCRAFT_STUNNED_PLAYERS" in getroottable())) {
    ::WARCRAFT_STUNNED_PLAYERS <- {};
}
if (!("WARCRAFT_SLOWED_PLAYERS" in getroottable())) {
    ::WARCRAFT_SLOWED_PLAYERS <- {};
}

if (!("WARCRAFTApplyStun" in getroottable())) {
    // Stuns a T player or an NPC that implements ApplyStun(duration).
    // Players get FL_FROZEN: no movement input,
    // but gravity still applies, so a stunned player in the air falls normally.
    ::WARCRAFTApplyStun <- function(target, duration) {
        if (!WARCRAFTIsValidEntity(target))
            return;
        if (!target.IsPlayer()) {
            try {
                local scope = target.GetScriptScope();
                if ("ApplyStun" in scope) scope.ApplyStun(duration);
            } catch (e) {}
            return;
        }
        if (!target.IsAlive())
            return;

        local idx = target.GetEntityIndex();
        local expires = Time() + duration;
        if (idx in ::WARCRAFT_STUNNED_PLAYERS && ::WARCRAFT_STUNNED_PLAYERS[idx].ent == target)
            expires = WARCRAFTMaxValue(expires, ::WARCRAFT_STUNNED_PLAYERS[idx].expires);
        ::WARCRAFT_STUNNED_PLAYERS[idx] <- { ent = target, expires = expires };

        local vel = target.GetAbsVelocity();
        target.SetAbsVelocity(Vector(0, 0, vel.z));
        NetProps.SetPropInt(target, "m_fFlags", NetProps.GetPropInt(target, "m_fFlags") | WARCRAFT_CONST.FL_FROZEN);
        EntFireByHandle(target, "RunScriptCode", "::WARCRAFTStunExpire(self)", expires - Time(), null, null);
    };

    ::WARCRAFTStunExpire <- function(player) {
        if (!WARCRAFTIsValidEntity(player))
            return;
        local idx = player.GetEntityIndex();
        if (idx in ::WARCRAFT_STUNNED_PLAYERS) {
            local s = ::WARCRAFT_STUNNED_PLAYERS[idx];
            if (s.ent == player && Time() < s.expires - 0.01)
                return;
            delete ::WARCRAFT_STUNNED_PLAYERS[idx];
        }
        NetProps.SetPropInt(player, "m_fFlags", NetProps.GetPropInt(player, "m_fFlags") & ~WARCRAFT_CONST.FL_FROZEN);
    };
}

// Burning registry: entity index -> { ent, expires }. Repeated ignites (e.g. a
// flamethrower re-igniting every tick) extend the burn; the scheduled Extinguish
// only goes through once the latest ignite has run out. The Extinguish is a
// failsafe: some builds keep burning after IgniteLifetime ends.
if (!("WARCRAFT_BURNING" in getroottable())) {
    ::WARCRAFT_BURNING <- {};
}

// Sets a player or NPC on fire for `seconds` (refreshes if already burning).
::WARCRAFTIgnite <- function(ent, seconds) {
    if (!WARCRAFTIsValidEntity(ent) || (ent.IsPlayer() && !ent.IsAlive()))
        return;
    local idx = ent.GetEntityIndex();
    local expires = Time() + seconds;
    if (idx in ::WARCRAFT_BURNING && ::WARCRAFT_BURNING[idx].ent == ent)
        expires = WARCRAFTMaxValue(expires, ::WARCRAFT_BURNING[idx].expires);
    ::WARCRAFT_BURNING[idx] <- { ent = ent, expires = expires };
    EntFireByHandle(ent, "IgniteLifetime", (expires - Time()).tostring(), 0.0, null, null);
    EntFireByHandle(ent, "RunScriptCode", "::WARCRAFTBurnExpire(self)", expires - Time() + 0.1, null, null);
};

::WARCRAFTBurnExpire <- function(ent) {
    if (!WARCRAFTIsValidEntity(ent))
        return;
    local idx = ent.GetEntityIndex();
    if (idx in ::WARCRAFT_BURNING) {
        local b = ::WARCRAFT_BURNING[idx];
        if (b.ent == ent && Time() < b.expires)
            return; // re-ignited since; a later expiry handles it
        delete ::WARCRAFT_BURNING[idx];
    }
    EntFireByHandle(ent, "Extinguish", "", 0.0, null, null);
};

// Haste registry, same shape as the slow registry.
if (!("WARCRAFT_HASTED_PLAYERS" in getroottable())) {
    ::WARCRAFT_HASTED_PLAYERS <- {};
}

// Movement speed modifiers. Slows and hastes are kept in separate registries and
// the player's m_flLaggedMovementValue is always recomputed from every active
// one, so a slow landing during a haste (or either expiring) doesn't cancel the
// other. Not guarded so a script reload always picks up the latest version.

// Recomputes a player's movement speed from all active slows and hastes.
::WARCRAFTRefreshPlayerSpeed <- function(player) {
    if (!WARCRAFTIsValidEntity(player))
        return;
    local idx = player.GetEntityIndex();
    local mult = 1.0;
    foreach (registry in [::WARCRAFT_SLOWED_PLAYERS, ::WARCRAFT_HASTED_PLAYERS]) {
        if (!(idx in registry))
            continue;
        local m = registry[idx];
        if (m.ent == player && Time() < m.expires - 0.01 && player.IsAlive())
            mult *= m.mult;
        else
            delete registry[idx];
    }
    // Applied even if dead: the value survives respawn otherwise.
    NetProps.SetPropFloat(player, "m_flLaggedMovementValue", mult);
};

// Registers a timed speed modifier on a player and schedules its expiry.
// Re-applying refreshes the duration and replaces the multiplier.
::WARCRAFTAddSpeedModifier <- function(registry, player, mult, duration) {
    registry[player.GetEntityIndex()] <- { ent = player, expires = Time() + duration, mult = mult };
    ::WARCRAFTRefreshPlayerSpeed(player);
    // The refresh drops the entry once it has expired; a refreshed entry is kept.
    EntFireByHandle(player, "RunScriptCode", "::WARCRAFTRefreshPlayerSpeed(self)", duration, null, null);
};

// Scales a T player's movement speed by `mult` (0.7 = 30% slower), or calls
// ApplySlow(mult, duration) on an NPC that implements it. Re-applying refreshes.
::WARCRAFTApplySlow <- function(target, mult, duration) {
    if (!WARCRAFTIsValidEntity(target))
        return;
    if (!target.IsPlayer()) {
        try {
            local scope = target.GetScriptScope();
            if ("ApplySlow" in scope) scope.ApplySlow(mult, duration);
        } catch (e) {}
        return;
    }
    if (target.IsAlive())
        ::WARCRAFTAddSpeedModifier(::WARCRAFT_SLOWED_PLAYERS, target, mult, duration);
};

// Speeds a player up by `mult` (1.3 = 30% faster). Re-applying refreshes.
::WARCRAFTApplyHaste <- function(player, mult, duration) {
    if (WARCRAFTIsAlivePlayer(player))
        ::WARCRAFTAddSpeedModifier(::WARCRAFT_HASTED_PLAYERS, player, mult, duration);
};

if (!("WARCRAFTSetAnimation" in getroottable())) {
    // Applies an animation immediately and updates the default idle animation.
    ::WARCRAFTSetAnimation <- function(model, nextAnim, defaultAnim) {
        if (!WARCRAFTIsValidEntity(model))
            return;
        EntFireByHandle(model, "SetAnimation", nextAnim, 0, null, null);
        EntFireByHandle(model, "SetDefaultAnimation", defaultAnim, 0, null, null);
    };
}

if (!("WARCRAFTResolveModelEntity" in getroottable())) {
    // Resolves a model entity from direct ref, targetname, player-linked suffix, or fallback name.
    ::WARCRAFTResolveModelEntity <- function(player = null, modelRef = null, fallbackTargetName = "") {
        if (modelRef != null) {
            try {
                if (modelRef.IsValid())
                    return modelRef;
            }
            catch (e) {
            }
        }

        if (modelRef != null) {
            local modelByName = Entities.FindByName(null, modelRef.tostring());
            if (WARCRAFTIsValidEntity(modelByName))
                return modelByName;
        }

        if (player != null) {
            local playerName = player.GetName();
            if (playerName != null && playerName != "") {
                local modelByPlayer = Entities.FindByName(null, playerName + "_model");
                if (WARCRAFTIsValidEntity(modelByPlayer))
                    return modelByPlayer;
            }
        }

        if (fallbackTargetName != null && fallbackTargetName != "") {
            local modelByFallback = Entities.FindByName(null, fallbackTargetName);
            if (WARCRAFTIsValidEntity(modelByFallback))
                return modelByFallback;
        }

        return null;
    };
}

// Plays a positional/entity sound with shared defaults and validation guards.
// sound_name can be one sound or a list of sounds; a list plays a random one
// (e.g. battlecry1..3). Not guarded so a script reload always picks up the
// latest version.
::WARCRAFTPlayEntitySound <- function(sound_name, entity, sound_level = WARCRAFT_CONST.SOUND_LEVEL_DEFAULT) {
    if (typeof sound_name == "array") {
        if (sound_name.len() == 0)
            return;
        sound_name = sound_name[RandomInt(0, sound_name.len() - 1)];
    }
    if (sound_name == null || sound_name == "" || !WARCRAFTIsValidEntity(entity))
        return;

    EmitSoundEx({
        sound_name = sound_name,
        entity = entity,
        sound_level = sound_level,
        volume = WARCRAFT_CONST.SOUND_VOLUME_DEFAULT
    });
};

// Plays a sound (or a random one from a list) that only `player` hears.
::WARCRAFTPlayClientSound <- function(sound_name, player) {
    if (typeof sound_name == "array") {
        if (sound_name.len() == 0)
            return;
        sound_name = sound_name[RandomInt(0, sound_name.len() - 1)];
    }
    if (sound_name == null || sound_name == "" || !WARCRAFTIsValidEntity(player) || !player.IsPlayer())
        return;

    EmitSoundEx({
        sound_name   = sound_name,
        entity       = player,
        sound_level  = WARCRAFT_CONST.SOUND_LEVEL_DEFAULT,
        volume       = WARCRAFT_CONST.SOUND_VOLUME_DEFAULT,
        filter_type  = WARCRAFT_CONST.RECIPIENT_FILTER_SINGLE_PLAYER,
        filter_param = player.entindex()
    });
};

// PrecacheSound for one sound or every sound in a list.
::WARCRAFTPrecacheSound <- function(sound_name) {
    if (typeof sound_name == "array") {
        foreach (s in sound_name)
            ::WARCRAFTPrecacheSound(s);
        return;
    }
    if (sound_name != null && sound_name != "")
        PrecacheSound(sound_name);
};

if (!("WARCRAFTFreezePlayer" in getroottable())) {
    // Freezes a living player by changing movetype and setting FL_FROZEN.
    ::WARCRAFTFreezePlayer <- function(player) {
        if (!WARCRAFTIsAlivePlayer(player))
            return;

        local flags = NetProps.GetPropInt(player, "m_fFlags");
        player.KeyValueFromInt("movetype", 0);
        NetProps.SetPropInt(player, "m_fFlags", flags | WARCRAFT_CONST.FL_FROZEN);
    };
}

if (!("WARCRAFTUnfreezePlayer" in getroottable())) {
    // Restores normal movement for a frozen player.
    ::WARCRAFTUnfreezePlayer <- function(player) {
        if (!WARCRAFTIsAlivePlayer(player))
            return;

        local flags = NetProps.GetPropInt(player, "m_fFlags");
        player.KeyValueFromInt("movetype", 2);
        NetProps.SetPropInt(player, "m_fFlags", flags & ~WARCRAFT_CONST.FL_FROZEN);
    };
}

if (!("WARCRAFTIsValidPlayer" in getroottable())) {
    ::WARCRAFTIsValidPlayer <- function(player) {
        return WARCRAFTIsAlivePlayer(player) && WARCRAFTIsValidEntity(player);
    };
}

if (!("WARCRAFTIsCT" in getroottable())) {
    ::WARCRAFTIsCT <- function(player) {
        return WARCRAFTIsValidEntity(player) && player.GetTeam() == WARCRAFT_TEAM.CT;
    };
}

if (!("WARCRAFTHasClearAirAbove" in getroottable())) {
    ::WARCRAFTHasClearAirAbove <- function(player, requiredHeight = 300.0) {
        if (!WARCRAFTIsAlivePlayer(player))
            return false;

        local startPos = player.EyePosition();
        local endPos = Vector(startPos.x, startPos.y, startPos.z + requiredHeight);

        local trace = {
            start = startPos,
            end = endPos,
            mask = 16513
        };

        TraceLineEx(trace);
        return !trace.hit;
    };
}

// Counts all alive T players (zombies) in the current round.
::WARCRAFTCountAliveTPlayers <- function() {
    local t_alive = 0;
    for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (player.IsAlive() && player.GetTeam() == WARCRAFT_TEAM.TERRORIST)
            t_alive++;
    }
    return t_alive;
};

if (!("WARCRAFTCountAliveCTPlayers" in getroottable())) {
    // Counts all alive CT players in the current round.
    ::WARCRAFTCountAliveCTPlayers <- function() {
        local ct_alive = 0;

        for (local player = null; player = Entities.FindByClassname(player, "player"); ) {
            if (!WARCRAFTIsCT(player) || !player.IsAlive()) {
                continue;
            }

            ct_alive++;
        }

        return ct_alive;
    };
}

if (!("WARCRAFTHpBarString" in getroottable())) {
    // Builds a visual HP bar string using filled/empty block glyphs.
    ::WARCRAFTHpBarString <- function(hp, hp_max, hpBarSegments = 30) {
        local safeMax = hp_max > 0 ? hp_max : 1;
        local hpPercent = hp.tofloat() / safeMax.tofloat();
        local filledSegments = (hpPercent * hpBarSegments).tointeger();
        local hpBar = "";

        for (local i = 1; i <= hpBarSegments; i++) {
            if (i <= filledSegments)
                hpBar += "▰";
            else
                hpBar += "▱";
        }

        return hpBar;
    };
}

::Ent_SPAWNSCRIPT <- {};
::Ent_SPAWNED_CLASSNAME <- null;
::Ent_SPAWNED_ENT <- null;
::Ent<-function(pos=Vector(),rot=Vector(),classname="",keyvalues=null,script=null){
	if(keyvalues==null||(typeof keyvalues)!="table")keyvalues={};
	keyvalues.origin <- pos;
	keyvalues.angles <- QAngle(rot.x,rot.y,rot.z);
	keyvalues.DisableShadows <- true;		//__CSS__ hotfix
	if(classname.find("trigger_")==0 && !("StartDisabled" in keyvalues))keyvalues.StartDisabled <- true;
	
	local template = SpawnEntityFromTable("point_script_template", {targetname="_entspawner"})
	::NetProps.SetPropBool(template,"m_bForcePurgeFixedupStrings",true);
	local scope = template.GetScriptScope()
	scope.Entities <- []
	scope.__EntityMakerResult <- {entities = scope.Entities}.setdelegate({_newslot = function(_, value) {entities.append(value)}})
	scope.PostSpawn <- function(e)
	{
		foreach(k,v in e){::Ent_SPAWNED_ENT=v[0];break;}
		::NetProps.SetPropBool(::Ent_SPAWNED_ENT,"m_bForcePurgeFixedupStrings",true);	//auto gamestring cleanup, thanks xen!
		if(::Ent_SPAWNED_CLASSNAME.find("trigger_")==0)::Ent_SPAWNED_ENT.SetSolid(3);
		else if(::Ent_SPAWNED_CLASSNAME=="func_button")
			{::Ent_SPAWNED_ENT.SetSolid(0);::Ent_SPAWNED_ENT.SetSize(Vector(-8,-8,-8), Vector(8,8,8));}
		local script = ::Ent_SPAWNSCRIPT;
		if(script!=null&&(typeof script)=="table"){
			::Ent_SPAWNED_ENT.ValidateScriptScope();
			local sc = ::Ent_SPAWNED_ENT.GetScriptScope();
			foreach(v,i in script){sc[v] <- i;}
			::Ent_SPAWNSCRIPT = {};
			if("_Run" in sc)sc._Run();
			if("Run" in sc)sc.Run();}
	}
	template.AddTemplate(classname,keyvalues);
	::Ent_SPAWNSCRIPT = script;
	::Ent_SPAWNED_CLASSNAME = classname;
	template.AcceptInput("ForceSpawn", "", null, null)
	template.AcceptInput("Kill", "", null, null)
	return ::Ent_SPAWNED_ENT;
}

if(!("HURTPLAYER_mult_ct" in this))::HURTPLAYER_mult_ct <- 1.00;		//__CSS__ css5 - damage multiplier towards CT's
if(!("HURTPLAYER_mult_t" in this))::HURTPLAYER_mult_t <- 1.00;			//__CSS__ css5 - damage multiplier towards T's

::HURTPLAYER_INDEX <- 0;
::HURTPLAYER_DELAYS <- [0.00,0.00,0.10];	//hurt@0.00 > 0:rename > 1:cleanup > 2:ensurekill
::HurtPlayer_tickslave <- null;
::HurtPlayer<-function(player,damage,forcepos=null,force=0,attacker=null,svg=null)
{
	if(::HurtPlayer_tickslave==null||!::HurtPlayer_tickslave.IsValid())
	{
		::HurtPlayer_tickslave = Entities.CreateByClassname("logic_relay");
		::HurtPlayer_tickslave.ValidateScriptScope();
		::HurtPlayer_tickslave.GetScriptScope().kill_list <- [];
		::HurtPlayer_tickslave.GetScriptScope().Tick <- function()
		{
			//EntFireByHandle(self,"RunScriptCode","newthread(Tick.bindenv(this)).call();",0.03,null,null);		//__CSS__ threading_disabled
			EntFireByHandle(self,"RunScriptCode","Tick();",0.03,null,null);
			for(local i=0;i<kill_list.len();i++)
			{
				if(kill_list[i]==null||!kill_list[i].IsValid()||kill_list[i].IsAlive()==false||kill_list[i].IsNoclipping())
				{
					kill_list.remove(i);
					i--;
					continue;
				}
				EntFireByHandle(kill_list[i],"SetDamageFilter","",0.00,null,null);
				EntFireByHandle(kill_list[i],"SetHealth","-1",0.00,null,null);
			}
		}
		EntFireByHandle(::HurtPlayer_tickslave,"RunScriptCode","Tick();",0.03,null,null);
	}
	//newthread(::_HurtPlayer.bindenv(::HurtPlayer_tickslave.GetScriptScope())).call(player,damage,forcepos,force,attacker,svg);		//__CSS__ threading_disabled
	::_HurtPlayer(player,damage,forcepos,force,attacker,svg);
}
::_HurtPlayer<-function(player,damage,forcepos=null,force=0,attacker=null,svg=null)
{
	try{
		if(player==null||!player.IsValid()||player.IsAlive()==false)return;
		if(player.GetTeam()==2||player.GetTeam()==3){}else return;
		if((typeof damage)=="bool"&&damage==true)
		{
			//__CSS__ new damage / forcekill:
			player.ValidateScriptScope();
			if("safezombie" in player.GetScriptScope())delete player.GetScriptScope().safezombie;
			player.AcceptInput("SetDamageFilter","",null,null);
			player.AcceptInput("SetHealth","-1",null,null);
			return;
		}
		if(player.GetTeam()==2)damage *= ::HURTPLAYER_mult_t;
		else damage *= ::HURTPLAYER_mult_ct * (1.0 - ::WARCRAFTGetArmorReduction(player)); // item armor
		local newhp = player.GetHealth()-damage;
		if(newhp>0)
		{
			player.SetHealth(newhp);
		}
		else
		{
			::HURTPLAYER_INDEX++;
			player.__KeyValueFromString("targetname","hurtplayer_"+::HURTPLAYER_INDEX.tostring());
			player.SetHealth(1);
			if(forcepos==null)forcepos = player.GetOrigin()+Vector(RandomFloat(-100,100),RandomFloat(-100,100),RandomFloat(0,80));
			forcepos += Vector(0,0,-48);
			if(force==null)force = RandomInt(25,300);
			else if(force<5)force=5;
			else if(force>2000)force=2000;
			local kvs = {
					DamageTarget = "hurtplayer_"+::HURTPLAYER_INDEX.tostring(),
					Damage = force.tostring(),
				};
			if(svg!=null)kvs.classname <- svg;
			::Ent(forcepos,Vector(),"point_hurt",kvs,{
				player = player,
				attacker = attacker,
				function Run(){
					::HURTPLAYER_INDEX--;
					EntFireByHandle(this.player,"SetDamageFilter","",0.00,null,null);
					EntFireByHandle(self,"Hurt","",0.00,this.attacker,null);
					EntFireByHandle(this.player,"AddOutput","targetname defaultplayer",::HURTPLAYER_DELAYS[0],null,null);
					EntFireByHandle(this.player,"RunScriptCode","if(self.GetHealth()>0)::HurtPlayer(self,true);",::HURTPLAYER_DELAYS[2],null,null);
					EntFireByHandle(self,"Kill","",::HURTPLAYER_DELAYS[1],null,null);
				}});
		}
	}catch(e){printl("[::HurtPlayer ERROR]: "+e);}
}

// Applies damage while preventing non-lethal direct T->CT attacker attribution.
// CT item armor is applied here (see WARCRAFTApplyArmor).
::WARCRAFTDealTeamSafeDamage <- function(attacker, victim, damage, damage_type, allowLethalTToCt = true) {
    if (!WARCRAFTIsAlivePlayer(victim)) {
        return false;
    }

    local useAttacker = WARCRAFTIsValidEntity(attacker) ? attacker : null;

    // Scale damage by the attacker's level bonus.
    if (WARCRAFTIsValidEntity(useAttacker) && useAttacker.IsPlayer()
        && useAttacker.GetTeam() == WARCRAFT_TEAM.CT
        && ("WARCRAFTGetDamageMultiplier" in getroottable())) {
        damage = (damage.tofloat() * ::WARCRAFTGetDamageMultiplier(useAttacker)).tointeger();
    }

    // ::HurtPlayer applies the armor itself, so it gets the unreduced damage.
    local armored = ::WARCRAFTApplyArmor(victim, damage).tointeger();

    if (!WARCRAFTIsValidEntity(useAttacker) || !useAttacker.IsPlayer()) {
        ::WARCRAFTTakeArmoredDamage(victim, function() { victim.TakeDamage(armored, damage_type, null); });
        return true;
    }

    local attackerIsT = useAttacker.GetTeam() == WARCRAFT_TEAM.TERRORIST;
    local victimIsCt = victim.GetTeam() == WARCRAFT_TEAM.CT;
    if (attackerIsT && victimIsCt) {
        local isLethal = armored >= victim.GetHealth();
        if (allowLethalTToCt && isLethal) {
            ::HurtPlayer(victim, damage,null,null,useAttacker,null);
            return true;
        }

        ::WARCRAFTTakeArmoredDamage(victim, function() { victim.TakeDamage(armored, damage_type, null); });
        return false;
    }

    ::HurtPlayer(victim, damage,null,null,useAttacker,null);
    return true;
};

// Deals damage with explicit force vectors for knockback-sensitive abilities
// (all NPC attacks). CT item armor is applied here (see WARCRAFTApplyArmor).
::WARCRAFTDealDamageWithImpact <- function(attacker, victim, damage, damage_type, impactDir, impactForceXy, impactForceZ) {
    if (!WARCRAFTIsValidEntity(victim)) {
        return;
    }
    damage = ::WARCRAFTApplyArmor(victim, damage);

    local forceDir = Vector(impactDir.x, impactDir.y, 0);
    if (forceDir.LengthSqr() <= 0.01) {
        if (WARCRAFTIsValidEntity(attacker)) {
            forceDir = attacker.GetForwardVector();
            forceDir.z = 0;
        }
        else {
            forceDir = Vector(1, 0, 0);
        }
    }

    if (forceDir.LengthSqr() <= 0.01) {
        forceDir = Vector(1, 0, 0);
    }
    else {
        forceDir.Norm();
    }

    local force = Vector(forceDir.x * impactForceXy, forceDir.y * impactForceXy, impactForceZ);
    local inflictor = WARCRAFTIsValidEntity(attacker) ? attacker : null;
    local attackerRef = WARCRAFTIsValidEntity(attacker) ? attacker : null;
    local damagePos = victim.GetCenter();

    ::WARCRAFTTakeArmoredDamage(victim, function() {
        // Avoid any knockback or custom force handling when no impact forces are requested.
        if (impactForceXy == 0.0 && impactForceZ == 0.0) {
            try { victim.TakeDamage(damage, damage_type, attackerRef); } catch (e) {}
            return;
        }
        try {
            victim.TakeDamageEx(inflictor, attackerRef, WARCRAFTGetGenericDamageWeapon(), force, damagePos, damage, damage_type);
        }
        catch (e) {
            victim.TakeDamage(damage, damage_type, attackerRef);
        }
    });
};

// Boss-fight switch for zombie item abilities (Khorne): the cathedral defense
// turns it on during phase 2.
if (!("WARCRAFTSetBossFightZombieItemDisabled" in getroottable())) {
    local bossFightZombieItemDisabled = false;

    ::WARCRAFTSetBossFightZombieItemDisabled <- function(disabled) {
        bossFightZombieItemDisabled = disabled ? true : false;

        if (bossFightZombieItemDisabled) {
            ClientPrintSafe(null, "^FF0000[ Bossfight ] ^FF6666Zombie items are disabled during boss fights!");
        }
        else {
            ClientPrintSafe(null, "^00FF00[ Bossfight ] ^FF6666Zombie items are now enabled.");
        }
    };

    ::WARCRAFTIsBossFightZombieItemDisabled <- function() {
        return bossFightZombieItemDisabled;
    };
}

if (!("WARCRAFTSyncProxyHealth" in getroottable())) {
    // Keeps custom health in sync with an inflated engine health proxy value.
    ::WARCRAFTSyncProxyHealth <- function(entity, deathHandled, engineHealthProxy, lastEngineHealth, currentHealth) {
        if (!WARCRAFTIsValidEntity(entity) || deathHandled) {
            return null;
        }

        local engine_health = entity.GetHealth();

        if (engine_health > engineHealthProxy) {
            entity.SetHealth(engineHealthProxy);
            local boosted_result = {
                lastEngineHealth = engineHealthProxy,
                currentHealth = currentHealth,
                damageTaken = 0
            };
            return boosted_result;
        }

        local damageTaken = lastEngineHealth - engine_health;
        if (damageTaken < 0) {
            damageTaken = 0;
        }

        if (damageTaken > 0) {
            currentHealth = currentHealth - damageTaken;
            if (currentHealth < 0) {
                currentHealth = 0;
            }
        }

        entity.SetHealth(engineHealthProxy);

        local sync_result = {
            lastEngineHealth = engineHealthProxy,
            currentHealth = currentHealth,
            damageTaken = damageTaken
        };
        return sync_result;
    };
}

if (!("WARCRAFTHealthbarTick" in getroottable())) {
    // Displays a timed center-print health bar and schedules the next tick callback.
    ::WARCRAFTHealthbarTick <- function(entity, started, deathHandled, showLeft, interval, npcName, currentHealth, maxHealth, callbackName) {
        local state = {
            active = false,
            showLeft = showLeft
        };

        if (!started || deathHandled || !WARCRAFTIsValidEntity(entity)) {
            state.showLeft = 0.0;
            return state;
        }

        if (showLeft <= 0.0) {
            state.showLeft = 0.0;
            return state;
        }

        if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer()) {
            ClientPrint(activator, WARCRAFT_CONST.HUD_PRINTCENTER, format("%s - %d/%d\n%s", npcName, currentHealth, maxHealth, WARCRAFTHpBarString(currentHealth, maxHealth)));
        }
        state.showLeft = showLeft - interval;
        if (state.showLeft < 0.0) {
            state.showLeft = 0.0;
        }

        state.active = true;
        EntFireByHandle(entity, "RunScriptCode", callbackName + "()", interval, activator, activator);
        return state;
    };
}

