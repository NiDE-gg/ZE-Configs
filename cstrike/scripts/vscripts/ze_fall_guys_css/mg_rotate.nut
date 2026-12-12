origin_mg2 <- Vector(-4752, 1864, 187);
rotate_ticking <- false;
mg2_finished <- false;

function startgame()
{
    if (rotate_ticking || mg2_finished)
        return;

    rotate_ticking = true;

    EntFire("rodacorrida6", "RunScriptCode", "StartRotation()", 5.0);
    EntFire("rodacorrida7", "RunScriptCode", "StartRotation()", 5.0);

    Tick_mg2();
}

function Tick_mg2()
{
    if (!rotate_ticking || mg2_finished)
        return;

    EntFireByHandle(self, "RunScriptCode", "Tick_mg2()", 1.0, null, null);
}

function StopMinigame()
{
    if (mg2_finished)
        return;

    rotate_ticking = false;
    mg2_finished = true;

    local ent = Entities.FindByName(null, "rodacorrida6");
    if (ent != null && ent.IsValid())
        EntFireByHandle(ent, "RunScriptCode", "StopRotation()", 0.0, null, null);

    ent = Entities.FindByName(null, "rodacorrida7");
    if (ent != null && ent.IsValid())
        EntFireByHandle(ent, "RunScriptCode", "StopRotation()", 0.0, null, null);
}

function CleanupMG2()
{
    EntFire("push_rot*", "Kill", "", 0);
    EntFire("rotate_prop_bottom*", "Kill", "", 0);
    EntFire("rotate_prop_top*", "Kill", "", 0);
    EntFire("rodacorrida6", "Kill", "", 0);
    EntFire("rodacorrida7", "Kill", "", 0);
    EntFire("rotate_protect_push*", "Kill", "", 0);
}

function OnRoundEnded()
{
    if (mg2_finished)
        return;

    StopMinigame();
    CleanupMG2();
}

function PrintMG2Message(message)
{
    local p = null;

    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.IsValid())
            ClientPrint(p, 3, message);
    }
}

function StopRopeMG2()
{
    if (mg2_finished)
        return;

    StopMinigame();
    CleanupMG2();
}

function ResetMG2()
{
    rotate_ticking = false;
    mg2_finished = false;
}

getroottable()["StopRopeMG2"] <- StopRopeMG2;
getroottable()["ResetMG2"] <- ResetMG2;