IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Last zombie guard — there is always at least one T alive.
// Included by main.nut; runs on main_script.
//
// Killing every zombie would end the round as a CT win, which high-level item
// spam can do by accident. So while exactly one T is alive, that player can't
// take any damage (m_takedamage 0). As soon as a second T is alive again
// (respawn, infection, join) the protection is lifted.
//
// For the legit ending (the nuke after the humans won) the map calls, before
// killing the zombies:
//   RunScriptCode on main_script -> WARCRAFTAllowZombieWipe()
// That switches the guard off for the rest of the round. Every new round
// starts with the guard on again.
// -----------------------------------------------------------------------

local GUARD_INTERVAL = 0.1;

::LAST_ZOMBIE_GUARD_HOST <- self;
// main.nut runs again every round: guard on, nobody protected.
::LAST_ZOMBIE_GUARD <- { enabled = true, protected = null, token = 0 };

local SetProtected = function(p) {
    local g = ::LAST_ZOMBIE_GUARD;
    if (g.protected == p)
        return;

    // Hand the protection over: the previous player takes damage again.
    if (WARCRAFTIsValidEntity(g.protected) && g.protected.IsAlive())
        NetProps.SetPropInt(g.protected, "m_takedamage", 2);
    g.protected = p;

    if (p != null) {
        NetProps.SetPropInt(p, "m_takedamage", 0);
        local name = "The last zombie";
        try { name = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
        ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07FFD700[Server] \x07FFFFFFOnly one zombie is left: \x07FF4444" + name
            + " \x07FFFFFFcan't die until more zombies are back. The humans win by holding out, not by killing every zombie!");
    }
};

::LastZombieGuardTick <- function(token) {
    local g = ::LAST_ZOMBIE_GUARD;
    if (token != g.token || !g.enabled)
        return;

    local aliveTs = [];
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (p.IsAlive() && p.GetTeam() == WARCRAFT_TEAM.TERRORIST)
            aliveTs.append(p);
    }

    // Exactly one alive T: keep them alive. None (round start, before the
    // first infection) or several: nobody needs protecting.
    SetProtected(aliveTs.len() == 1 ? aliveTs[0] : null);
    // Something else (e.g. the end of a staging freeze) may have reset it.
    if (g.protected != null)
        NetProps.SetPropInt(g.protected, "m_takedamage", 0);

    EntFireByHandle(::LAST_ZOMBIE_GUARD_HOST, "RunScriptCode", "::LastZombieGuardTick(" + token + ")", GUARD_INTERVAL, null, null);
};

// Map call before the ending nuke (RunScriptCode on main_script, no parameters).
::WARCRAFTAllowZombieWipe <- function() {
    local g = ::LAST_ZOMBIE_GUARD;
    if (!g.enabled)
        return;
    SetProtected(null);
    g.enabled = false;
    g.token++;
};

::LAST_ZOMBIE_GUARD.token++;
EntFireByHandle(self, "RunScriptCode", "::LastZombieGuardTick(" + ::LAST_ZOMBIE_GUARD.token + ")", GUARD_INTERVAL, null, null);
