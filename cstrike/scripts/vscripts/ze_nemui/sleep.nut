const TEAM_TERRORIST = 2
const TEAM_COUNTER_TERRORIST = 3

const FFADE_IN = 0x0001
const FFADE_OUT = 0x0002

::SleepConfig <- {
    TickRate = 0.5,

    TirednessRate = 1.0,
    RecoveryRate = 6.0,

    MaxTiredness = 110.0,
    MinTiredness = 0.0,

    FadeExponent = 1.2,
    MaxFadeAlpha  = 252.0,
    FadeDuration  = 0.4,

    SlowdownStartTiredness = 60.0,
    MinSpeedMultiplier = 0.50,

    FadeMinTiredness = 20.0,
    FadeMaxTiredness = 110.0,

    ZoneTargetname = "sleep_zone",

    RequiredTeam = TEAM_COUNTER_TERRORIST
}

::SleepActive <- false

::SleepZones <- []

::Clamp <- function(val, min, max)
{
    return (val < min) ? min : ((val > max) ? max : val)
}

::GetFadeAlpha <- function(tiredness)
{
    if (tiredness <= SleepConfig.FadeMinTiredness)
        return 0

    if (tiredness >= SleepConfig.FadeMaxTiredness)
        return SleepConfig.MaxFadeAlpha.tointeger()

    local t =
        (tiredness - SleepConfig.FadeMinTiredness) /
        (SleepConfig.FadeMaxTiredness - SleepConfig.FadeMinTiredness)

    local curved = pow(t, SleepConfig.FadeExponent)

    return Clamp(
        curved * SleepConfig.MaxFadeAlpha,
        0,
        SleepConfig.MaxFadeAlpha
    ).tointeger()
}

::ResetPlayerSleep <- function(player)
{
    if (!player || !player.IsValid())
        return

    player.ValidateScriptScope()

    local playerScope = player.GetScriptScope()

    RestoreSleepSpeed(player, playerScope)

    playerScope.tiredness <- SleepConfig.MinTiredness
    playerScope.inSafeZone <- false
    playerScope.fadeApplied <- false

    ScreenFade(
        player,
        0, 0, 0,
        0,
        0.1,
        0.0,
        FFADE_IN
    )
}

::ResetAllSleep <- function()
{
    local maxPlayers = MaxClients().tointeger()

    for (local i = 1; i <= maxPlayers; i++)
    {
        local player = PlayerInstanceFromIndex(i)

        if (!player || !player.IsValid())
            continue

        ResetPlayerSleep(player)
    }
}

::BindSleepZoneOutput <- function(zone)
{
    if (!zone || !zone.IsValid())
        return

    zone.ValidateScriptScope()

    local zoneScope = zone.GetScriptScope()

    if ("sleepOutputBound" in zoneScope &&
        zoneScope.sleepOutputBound)
    {
        return
    }

    zoneScope.OnSleepPlayerIn <- function()
    {
        local player = activator

        if (!player || !player.IsValid())
            return

        if (player.GetTeam() != SleepConfig.RequiredTeam)
            return

        if (!player.IsAlive())
            return

        player.ValidateScriptScope()

        local playerScope = player.GetScriptScope()

        playerScope.inSafeZone = true
    }

    zone.ConnectOutput(
        "OnPlayerInZone",
        "OnSleepPlayerIn"
    )

    zoneScope.sleepOutputBound <- true
}

::InitializeSleepZones <- function()
{
    ::SleepZones = []

    local zone = null

    while (zone = Entities.FindByName(
        zone,
        SleepConfig.ZoneTargetname
    ))
    {
        if (!zone || !zone.IsValid())
            continue

        SleepZones.append(zone)

        BindSleepZoneOutput(zone)
    }
    printl("[Sleep] Found zones: " + SleepZones.len())
}

::CheckSleepZones <- function()
{
    foreach (zone in SleepZones)
    {
        if (!zone || !zone.IsValid())
            continue

        EntFireByHandle(
            zone,
            "CountPlayersInZone",
            "",
            0.0,
            self,
            self
        )
    }
}

::ClearSleepZoneState <- function()
{
    local maxPlayers = MaxClients().tointeger()

    for (local i = 1; i <= maxPlayers; i++)
    {
        local player = PlayerInstanceFromIndex(i)

        if (!player || !player.IsValid())
            continue

        if (player.GetTeam() != SleepConfig.RequiredTeam)
            continue

        player.ValidateScriptScope()

        local playerScope = player.GetScriptScope()

        playerScope.inSafeZone = false
    }
}

::CollectEventsInScope <- function(events)
{
    local eventTableId = UniqueString()

    getroottable()[eventTableId] <- events

    local eventTable = getroottable()[eventTableId]
    local instance = self

    foreach (name, callback in events)
    {
        local boundCallback = callback.bindenv(this)

        eventTable[name] =
            @(params)
                instance.IsValid()
                ? boundCallback(params)
                : delete getroottable()[eventTableId]
    }

    __CollectGameEventCallbacks(eventTable)
}

CollectEventsInScope({

    OnGameEvent_player_spawn = function(params)
    {
        local player = GetPlayerFromUserID(params.userid)

        if (!player || !player.IsValid())
            return

        player.ValidateScriptScope()

        local playerScope = player.GetScriptScope()

        playerScope.tiredness <- SleepConfig.MinTiredness
        playerScope.inSafeZone <- false
        playerScope.fadeApplied <- false
    },

    OnGameEvent_player_death = function(params)
    {
        local player = GetPlayerFromUserID(params.userid)

        if (player && player.IsValid())
            ResetPlayerSleep(player)
    }
})

::SleepThink <- function()
{
    if (!SleepActive)
        return -1

    local maxPlayers = MaxClients().tointeger()

    for (local i = 1; i <= maxPlayers; i++)
    {
        local player = PlayerInstanceFromIndex(i)

        if (!player || !player.IsValid())
            continue

        player.ValidateScriptScope()

        local playerScope = player.GetScriptScope()

        if (!("tiredness" in playerScope))
            playerScope.tiredness <- SleepConfig.MinTiredness

        if (!("inSafeZone" in playerScope))
            playerScope.inSafeZone <- false

        if (!("fadeApplied" in playerScope))
            playerScope.fadeApplied <- false

        if (player.GetTeam() != SleepConfig.RequiredTeam)
        {
            if (playerScope.tiredness != SleepConfig.MinTiredness ||
                playerScope.fadeApplied ||
                ("baseMaxSpeed" in playerScope) ||
                ("lastAppliedMaxSpeed" in playerScope))
            {
                ResetPlayerSleep(player)
            }
            else
            {
                playerScope.tiredness = SleepConfig.MinTiredness
                playerScope.inSafeZone = false
            }

            continue
        }

        if (!player.IsAlive())
        {
            if (playerScope.tiredness != SleepConfig.MinTiredness ||
                playerScope.fadeApplied)
            {
                ResetPlayerSleep(player)
            }

            continue
        }

        if (playerScope.inSafeZone)
        {
            playerScope.tiredness = Clamp(
                playerScope.tiredness - SleepConfig.RecoveryRate,
                SleepConfig.MinTiredness,
                SleepConfig.MaxTiredness
            )
        }
        else
        {
            playerScope.tiredness = Clamp(
                playerScope.tiredness + SleepConfig.TirednessRate,
                SleepConfig.MinTiredness,
                SleepConfig.MaxTiredness
            )
        }

        local speedMultiplier = GetSleepSpeedMultiplier(playerScope.tiredness)

        if (speedMultiplier < 0.999)
        {
            UpdateSleepSpeed(player, playerScope, speedMultiplier)
        }
        else
        {
            RestoreSleepSpeed(player, playerScope)
        }

        local alpha = GetFadeAlpha(playerScope.tiredness)

        ScreenFade(
            player,
            0, 0, 0,
            alpha,
            SleepConfig.FadeDuration,
            SleepConfig.TickRate + 0.1,
            FFADE_OUT
        )

        playerScope.fadeApplied = (alpha > 0)
    }

    ClearSleepZoneState()
    CheckSleepZones()

    return SleepConfig.TickRate
}

::GetSleepSpeedMultiplier <- function(tiredness)
{
    if (tiredness <= SleepConfig.SlowdownStartTiredness)
        return 1.0

    local range = SleepConfig.MaxTiredness - SleepConfig.SlowdownStartTiredness

    if (range <= 0.0)
        return SleepConfig.MinSpeedMultiplier

    local t = Clamp(
        (tiredness - SleepConfig.SlowdownStartTiredness) / range,
        0.0,
        1.0
    )

    return 1.0 - t * (1.0 - SleepConfig.MinSpeedMultiplier)
}

::RestoreSleepSpeed <- function(player, playerScope)
{
    local hasBase = ("baseMaxSpeed" in playerScope)
    local hasLast = ("lastAppliedMaxSpeed" in playerScope)

    if (hasBase && hasLast && player && player.IsValid())
    {
        local currentSpeed = NetProps.GetPropFloat(player, "m_flMaxspeed")

        if (fabs(currentSpeed - playerScope.lastAppliedMaxSpeed) <= 1.0)
        {
            NetProps.SetPropFloat(
                player,
                "m_flMaxspeed",
                playerScope.baseMaxSpeed
            )
        }
    }

    if (hasBase)
        delete playerScope.baseMaxSpeed

    if (hasLast)
        delete playerScope.lastAppliedMaxSpeed
}

::UpdateSleepSpeed <- function(player, playerScope, multiplier)
{
    local currentSpeed =
        NetProps.GetPropFloat(player, "m_flMaxspeed")

    if (currentSpeed <= 0.0)
        return

    local hasBase = ("baseMaxSpeed" in playerScope)
    local hasLast = ("lastAppliedMaxSpeed" in playerScope)

    if (!hasBase || !hasLast)
    {
        if (hasBase)
            playerScope.baseMaxSpeed = currentSpeed
        else
            playerScope.baseMaxSpeed <- currentSpeed
    }
    else if (fabs(currentSpeed - playerScope.lastAppliedMaxSpeed) > 1.0)
    {
        playerScope.baseMaxSpeed = currentSpeed
    }

    local targetSpeed = playerScope.baseMaxSpeed * multiplier

    if (fabs(currentSpeed - targetSpeed) > 0.1)
    {
        NetProps.SetPropFloat(
            player,
            "m_flMaxspeed",
            targetSpeed
        )
    }

    if (hasLast)
        playerScope.lastAppliedMaxSpeed = targetSpeed
    else
        playerScope.lastAppliedMaxSpeed <- targetSpeed
}

::StartSleep <- function()
{
    if (SleepActive)
        return

    InitializeSleepZones()

    ClearSleepZoneState()
    CheckSleepZones()

    SleepActive = true

    self.ValidateScriptScope()

    local playerScope = self.GetScriptScope()

    playerScope.SleepThink <- ::SleepThink

    AddThinkToEnt(self, "SleepThink")
}

::StopSleep <- function()
{
    if (!SleepActive)
        return

    SleepActive = false

    AddThinkToEnt(self, null)

    ResetAllSleep()
}

::ToggleSleep <- function()
{
    if (SleepActive)
        StopSleep()
    else
        StartSleep()
}

StartSleep()
