// NiDE entWatch support for ze_nomitrone_temple_010
// The Gestalt is a script item (verd/common/items.nut): no button, the script polls the holder's +use.
// The stripper places the weapon (s1-item-gestalt, hammerid 990001), which the map script uses instead of
// spawning its own. This file wraps the item's use so every real use also triggers the stripper relay
// nide_ew_gestalt (hammerid 990002) with the holder as activator, which entWatch tracks for the cooldown.
// Loaded by the stripper's logic_auto 3s into each round, after the map has created the item (0.5s).

::NideEwGestalt <- function()
{
    if (!("g_t_items" in getroottable()) || !("gestalt" in ::g_t_items))
    {
        if (!("nide_ew_tries" in getroottable())) ::nide_ew_tries <- 0;
        if (++::nide_ew_tries <= 20)
            EntFireByHandle(::g_ent_vscriptCore, "RunScriptCode", "::NideEwGestalt()", 0.5, null, null);
        return;
    }
    ::nide_ew_tries <- 0;
    local t = ::g_t_items["gestalt"];
    if (("nide_wrap" in t) && t.func_use == t.nide_wrap) return;
    local orig = t.func_use;
    t.nide_wrap <- function(ent_player, t_item)
    {
        EntFire("nide_ew_gestalt", "Trigger", "", 0.0, ent_player);
        orig.call(this, ent_player, t_item);
    };
    t.func_use = t.nide_wrap;
}

::NideEwGestalt();
