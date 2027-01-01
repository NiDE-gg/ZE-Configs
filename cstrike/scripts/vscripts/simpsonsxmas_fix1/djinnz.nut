// Djinnz breakable: a player who hits it 5 times gets the snowy grass overlay with the Djinnz face cam until the round ends.
// Runs on the func_breakable "djinnz" (Entity Scripts), so the hit counts start over every round.

DJINNZ_HITS <- 5;
DJINNZ_OVERLAY <- "simpsonsxmas/djinnz_overlay2";   // snowy grass border + talking Serbian cam top right
djinnz_hits <- {};

function DjinnzCmd()
{
	return Entities.FindByName(null, "djinnz_clientcmd");
}

// djinnz OnHealthChanged -> !self RunScriptCode DjinnzHit()   (activator = who hit it)
function DjinnzHit()
{
	if (activator == null || !activator.IsValid() || activator.GetClassname() != "player")
		return;
	local id = activator.entindex();
	if (!(id in djinnz_hits))
		djinnz_hits[id] <- 0;
	djinnz_hits[id]++;
	if (djinnz_hits[id] == DJINNZ_HITS)
	{
		if ("SIMP_OVERLAY_ON" in getroottable())
			::SIMP_OVERLAY_ON[id] <- true;             // events.nut keeps it on until the round ends
		EntFireByHandle(DjinnzCmd(), "Command", "r_screenoverlay " + DJINNZ_OVERLAY, 0.0, activator, activator);
	}
}

// logic_auto OnMapSpawn -> djinnz RunScriptCode DjinnzClearAll()   (overlay off for everyone at round start)
function DjinnzClearAll()
{
	local cmd = DjinnzCmd();
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		EntFireByHandle(cmd, "Command", "r_screenoverlay \"\"", 0.0, p, p);
}
