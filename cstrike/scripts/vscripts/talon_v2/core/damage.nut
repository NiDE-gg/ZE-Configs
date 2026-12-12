// ============================================================
// talon/core/damage.nut - who is shooting which wyvern
//
// Damage AMOUNTS still come from the hitbox health poll (brain.nut PollDamage). This hook only
// ATTRIBUTES the hits: which human shot which wyvern, for grudges and overwatch (pack.nut).
// The same listener table carries round_end (director.nut OnRoundEnd: stop all looping sounds).
// If the hook never fires, both quietly do nothing - nothing else depends on it.
//
// Pattern copied from ze_tob core/damage_hook.nut (confirmed live there): CS:S needs
// __CollectGameEventCallbacks(table) called explicitly, and the hook MUST return true or the
// engine discards the damage table. One handler for the whole VM, dispatched by hitbox entindex.
// The logic_script is respawned every round: the old round's wrapper sees its entity is gone,
// unregisters itself, and still returns true.
// ============================================================

::Talon.Damage <- {
    byHitbox = {}       // hitbox entindex -> wyvern
}

::Talon.Damage.Install <- function(scriptEnt, wyverns)
{
    byHitbox = {}
    foreach (w in wyverns) byHitbox[w.hitbox.entindex()] <- w
    if (!("__CollectGameEventCallbacks" in getroottable()) || !("RegisterScriptHookListener" in getroottable()))
    {
        Talon.Util.Log("damage hook unavailable - grudges and overwatch off")
        return
    }
    RegisterScriptHookListener("OnTakeDamage")
    if ("RegisterScriptGameEventListener" in getroottable()) { RegisterScriptGameEventListener("round_end"); RegisterScriptGameEventListener("player_spawn"); RegisterScriptGameEventListener("player_say") }
    local events = {
        function OnScriptHook_OnTakeDamage(params) { Talon.Damage.OnHit(params); return true }
        function OnGameEvent_round_end(params) { Talon.Director.OnRoundEnd(params) }      // stop every loop before the restart
        function OnGameEvent_player_spawn(params) { Talon.Cine.OnSpawn(params) }     // the film pass on a spawning player
        function OnGameEvent_player_say(params) { if ("Chat" in Talon) Talon.Chat.OnSay(params) }   // !talon (core/chat.nut)
    }
    local events_id = UniqueString()
    getroottable()[events_id] <- events
    local events_table = getroottable()[events_id]
    local Instance = scriptEnt
    foreach (name, callback in events)
    {
        local cb = callback
        events_table[name] = function(params)
        {
            if (Instance.IsValid()) return cb(params)
            if (events_id in getroottable()) delete getroottable()[events_id]
            return true
        }
    }
    __CollectGameEventCallbacks(events_table)
}

::Talon.Damage.OnHit <- function(params)
{
    local ent = params.const_entity
    if (ent == null) return
    // a human hurt by a creature (its model / hitbox: wyvN_, dragonN_, drake_): the pacing's pressure (pacing.nut)
    local ha = ("attacker" in params) ? params.attacker : null
    if (ent.IsPlayer() && ent.GetTeam() == 3 && ha != null && ha.IsValid() && !ha.IsPlayer())
    {
        local an = ha.GetName()
        if ((an.find("wyv") == 0 || an.find("dragon") == 0 || an.find("drake_") == 0) && (an.find("_model") != null || an.find("_hitbox") != null))
            Talon.Pacing.MarkCreatureHit(ent.entindex())
    }
    // a Fire Ward (core/items.nut): no fire damage (8 = DMG_BURN: breath, patches, fireballs, burning)
    if (ent.IsPlayer() && ("damage_type" in params) && (params.damage_type & 8) && Talon.Items.Warded(ent)) { params.damage = 0; return }
    // a seal carrier takes no fall damage (core/seals.nut, mapper 2026-10-08); 32 = DMG_FALL
    if (ent.IsPlayer() && ("damage_type" in params) && (params.damage_type & 32) && Talon.Seals.IsHolder(ent))
    {
        params.damage = 0
        return
    }
    // zombies never hurt Talon's creatures (Drake, his adds, wyverns, guardians): their knife hits do no
    // damage, so they never count toward health, phases, crashes or drive-offs (mapper 2026-10-07, critic r3 M3)
    local za = params.attacker
    local zn = ent.GetName()
    if (za != null && za.IsValid() && za.IsPlayer() && za.GetTeam() == 2 && zn.find("_hitbox") != null
        && (zn.find("wyv") == 0 || zn.find("dragon") == 0 || zn.find("drake_") == 0))
    {
        params.damage = 0
        return
    }
    // Drake's hitbox: who hurts him (drake2.nut focus / reactions)
    if (("Drake" in Talon) && Talon.Drake.hitbox != null && (ent == Talon.Drake.hitbox || ent == Talon.Drake.hitboxAir) && ("NoteShooter" in Talon.Drake))
    {
        local da = params.attacker
        if (da != null && da.IsValid() && da.IsPlayer() && da.GetTeam() == 3) Talon.Drake.NoteShooter(da.entindex(), params.damage)
        return
    }
    local idx = ent.entindex()
    if (!(idx in byHitbox)) return
    local a = params.attacker
    if (a == null || !a.IsValid() || !a.IsPlayer() || a.GetTeam() != 3) return
    byHitbox[idx].NoteShooter(a.entindex(), params.damage)
}
