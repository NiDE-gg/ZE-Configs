// cstrike/scripts/vscripts/ze_fall_guys_css/math.nut

::MG_EnsureRoot <- function()
{
    if (!("MG_Bridge" in getroottable()))
    {
        getroottable()["MG_Bridge"] <- {};
    }
};

::MG_EnsureRoot();

::MG_PlayerKey <- function(ent)
{
    if (ent == null || !ent.IsValid())
        return "";
    return "p_" + ent.entindex();
};

::MG_Get <- function(id, ratio = 0.65, counterName = "")
{
    ::MG_EnsureRoot();

    if (!(id in ::MG_Bridge))
    {
        ::MG_Bridge[id] <- {
            id = id,
            ratio = ratio,
            counterName = counterName,
            enteredCount = 0,
            finishedCount = 0,
            triggered = false,
            hudActive = false,
            entered = {},
            finished = {}
        };
    }
    else
    {
        if (ratio != null)
            ::MG_Bridge[id].ratio = ratio;
        if (counterName != null && counterName != "")
            ::MG_Bridge[id].counterName = counterName;
    }

    return ::MG_Bridge[id];
};

::MG_CalcNeeded <- function(mg)
{
    if (mg.enteredCount <= 0)
        return 1;

    local needed = (mg.enteredCount * mg.ratio + 0.9999).tointeger();
    return (needed < 1) ? 1 : needed;
};

::MG_HudText <- function(mg)
{
    local needed = ::MG_CalcNeeded(mg);
    return "[" + mg.finishedCount + "/" + needed + "]";
};

::MG_ShowHud <- function(mg)
{
    // 4 = center HUD (HUD_PRINTCENTER)
    ClientPrint(null, 4, ::MG_HudText(mg));
};

::MG_EnsureHudLoop <- function(host, id, mg)
{
    if (host == null || !host.IsValid() || mg.triggered)
        return;

    mg.hudActive = true;

    local scope = host.GetScriptScope();
    local fnName = "MG_Think_" + id;
    local boundId = id;

    scope[fnName] <- function()
    {
        ::MG_EnsureRoot();
        if (!(boundId in ::MG_Bridge))
            return 99999.0;

        local curMg = ::MG_Bridge[boundId];
        if (curMg.triggered || !curMg.hudActive || curMg.enteredCount <= 0)
        {
            curMg.hudActive = false;
            return 99999.0;
        }

        ::MG_ShowHud(curMg);
        return 0.25;
    };

    AddThinkToEnt(host, fnName);
};

::MG_Enter <- function(host, player, id, ratio, counterName)
{
    if (player == null || !player.IsValid() || !player.IsPlayer())
        return;

    local key = ::MG_PlayerKey(player);
    if (key == "")
        return;

    ::MG_EnsureRoot();
    foreach (otherId, otherMg in ::MG_Bridge)
    {
        if (otherId != id)
            otherMg.hudActive = false;
    }

    local mg = ::MG_Get(id, ratio, counterName);
    if (mg.triggered || (key in mg.entered))
        return;

    mg.entered[key] <- true;
    mg.enteredCount++;

    ::MG_ShowHud(mg);
    ::MG_EnsureHudLoop(host, id, mg);
};

::MG_Finish <- function(player, id, ratio, counterName)
{
    if (player == null || !player.IsValid() || !player.IsPlayer())
        return;

    local key = ::MG_PlayerKey(player);
    if (key == "")
        return;

    local mg = ::MG_Get(id, ratio, counterName);
    if (mg.triggered || !(key in mg.entered) || (key in mg.finished))
        return;

    mg.finished[key] <- true;
    mg.finishedCount++;

    local needed = ::MG_CalcNeeded(mg);
    ::MG_ShowHud(mg);

    if (mg.finishedCount >= needed)
    {
        mg.triggered = true;
        mg.hudActive = false;

        local counter = Entities.FindByName(null, mg.counterName);
        if (counter != null && counter.IsValid())
        {
            EntFireByHandle(counter, "Subtract", "1", 0.0, player, player);
        }
    }
};

::MG_ResetOne <- function(id)
{
    ::MG_EnsureRoot();
    if (!(id in ::MG_Bridge))
        return;

    local mg = ::MG_Bridge[id];
    mg.enteredCount = 0;
    mg.finishedCount = 0;
    mg.triggered = false;
    mg.hudActive = false;
    mg.entered.clear();
    mg.finished.clear();
};

::MG_ResetAll <- function()
{
    ::MG_EnsureRoot();
    foreach (id, mg in ::MG_Bridge)
    {
        mg.enteredCount = 0;
        mg.finishedCount = 0;
        mg.triggered = false;
        mg.hudActive = false;
        mg.entered.clear();
        mg.finished.clear();
    }
};

local root = getroottable();

root["MG_EnsureRoot"] <- ::MG_EnsureRoot;
root["MG_PlayerKey"] <- ::MG_PlayerKey;
root["MG_Get"] <- ::MG_Get;
root["MG_CalcNeeded"] <- ::MG_CalcNeeded;
root["MG_HudText"] <- ::MG_HudText;
root["MG_ShowHud"] <- ::MG_ShowHud;
root["MG_EnsureHudLoop"] <- ::MG_EnsureHudLoop;
root["MG_Enter"] <- ::MG_Enter;
root["MG_Finish"] <- ::MG_Finish;
root["MG_ResetOne"] <- ::MG_ResetOne;
root["MG_ResetAll"] <- ::MG_ResetAll;

root["Enter_MG1"]  <- function() { ::MG_Enter(self, activator, "mg1", 0.65, "math_1"); };
root["Finish_MG1"] <- function() { ::MG_Finish(activator, "mg1", 0.65, "math_1"); };

root["Enter_MG2"]  <- function() { ::MG_Enter(self, activator, "mg2", 0.65, "math_2"); };
root["Finish_MG2"] <- function() { ::MG_Finish(activator, "mg2", 0.65, "math_2"); };

root["Enter_MG3"]  <- function() { ::MG_Enter(self, activator, "mg3", 0.65, "math_3"); };
root["Finish_MG3"] <- function() { ::MG_Finish(activator, "mg3", 0.65, "math_3"); };

root["Enter_MG4"]  <- function() { ::MG_Enter(self, activator, "mg4", 0.65, "math_4"); };
root["Finish_MG4"] <- function() { ::MG_Finish(activator, "mg4", 0.65, "math_4"); };

root["Enter_MG5"]  <- function() { ::MG_Enter(self, activator, "mg5", 0.50, "math_5"); };
root["Finish_MG5"] <- function() { ::MG_Finish(activator, "mg5", 0.50, "math_5"); };

root["Enter_MG6"]  <- function() { ::MG_Enter(self, activator, "mg6", 0.50, "math_6"); };
root["Finish_MG6"] <- function() { ::MG_Finish(activator, "mg6", 0.50, "math_6"); };

root["Enter_MG7"]  <- function() { ::MG_Enter(self, activator, "mg7", 0.65, "math_7"); };
root["Finish_MG7"] <- function() { ::MG_Finish(activator, "mg7", 0.65, "math_7"); };