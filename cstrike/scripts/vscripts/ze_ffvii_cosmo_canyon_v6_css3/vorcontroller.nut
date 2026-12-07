mainscript <- Entities.FindByName(null, "map_brush");

difficult_temp <-[
    Entities.FindByName(null, "lock_three_temp"),
    Entities.FindByName(null, "lock_four_temp"),];
FirstPos <- Vector(3358,1904,-2236) + Vector(-8,-16,16)
//FirstPos <- Vector(1999.5,1999.5,1776.5) + Vector(-8,-16,16)
PT_Body <- Vector(0,-54,16);
//0 46 32
owner <- null;
button <- null;
//CheckPos <- Vector()
//0 120|68
// CS:S port: a short center text for one player (game_text channel 4, like the lockpick help)
::VorText <- function(player, text)
{
    if (player == null || !player.IsValid())
        return;
    local t = Entities.CreateByClassname("game_text");
    t.__KeyValueFromString("message", text);
    t.__KeyValueFromInt("channel", 4);
    t.__KeyValueFromFloat("x", -1.0);
    t.__KeyValueFromFloat("y", 0.6);
    t.__KeyValueFromFloat("holdtime", 4.0);
    t.__KeyValueFromFloat("fadein", 0.1);
    t.__KeyValueFromFloat("fadeout", 0.5);
    t.__KeyValueFromString("color", "255 60 60");
    t.__KeyValueFromInt("spawnflags", 0);
    t.AcceptInput("Display", "", player, player);
    EntFireByHandle(t, "Kill", "", 0.1, null, null);
}

function Create(first = true)
{
    local pl = mainscript.GetScriptScope().GetPlayerClassByHandle(activator)
    // CS:S port: say why the chest doesn't open (before: only a red flash)
    local need = first ? 2 : 1;                     // red chest (4 pins): Thief 2, green chest (3 pins): Thief 1
    local chest = first ? "\x07FE0000Red" : "\x0740FF3DGreen";
    if(pl == null || pl.perksteal_lvl < need)
    {
        local have = (pl == null) ? 0 : pl.perksteal_lvl;
        EntFire("fade_red", "Fade", "", 0, activator);
        ClientPrint(activator, 3, "\x07FFFFFFYour \x07FFD700Thief\x07FFFFFF level is too low for the " + chest + "\x07FFFFFF chest: required \x0740FF3D" + need + "\x07FFFFFF, yours \x07FE0000" + have + "\x07FFFFFF. Upgrade \x07FFD700Thief\x07FFFFFF in the perk shop.");
        ::VorText(activator, "Thief level too low\nRequired: " + need + "   Yours: " + have);
        return;
    }
    if(pl.otm <= 0)
    {
        EntFire("fade_red", "Fade", "", 0, activator);
        ClientPrint(activator, 3, "\x07FFFFFFYou have no \x07FFD700lockpicks\x07FFFFFF left this round (you get one per \x07FFD700Thief\x07FFFFFF level every round).");
        ::VorText(activator, "No lockpicks left this round");
        return;
    }
        
    local temp = difficult_temp[0];
    if(first)
        temp = difficult_temp[1];
    temp.SetOrigin(CheckOrigin());
    owner = activator;
    button = caller;
    EntFireByHandle(button,"Lock","",0,null,null);
    EntFireByHandle(temp,"ForceSpawn","",0,null,null);
}

function Connect()
{
    EntFireByHandle(activator,"CallScriptFunction","Start",0.1,owner,button);
    owner = null;
    button = null;
}

function CheckOrigin()
{
    local origin = FirstPos;

    for (local i = 0; i < 10; i++)
    {
        local body_origin = origin + PT_Body;
        if(InSight(body_origin,body_origin + Vector(-16,0,0)))
            break;
        origin += Vector(0,-120,0);
    }

    return origin;
}

function CheckRecord(handle, chest_type, time)
{
    time = floor(time * 100.0) / 100.0;   // 2 decimals (14.7451 -> 14.74)
    if(chest_type == 3)
    {
        if(GREEN_CHEST_RECORD > time)
        {
            local pl = MainScript.GetScriptScope().GetPlayerClassByHandle(handle);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "" + pl.name + " has set a new Record hacking the \x0740FF3DGreen\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(time) + "\x07FFFFFF sec. Previous Record was \x07FE0000" + ::FormatRecord(GREEN_CHEST_RECORD) + "\x07FFFFFF sec (\x07FE0000-" + ::FormatRecord(GREEN_CHEST_RECORD - time) + "\x07FFFFFF sec)")
            GREEN_CHEST_RECORD = time;
            GREEN_CHEST_RECORD_CLASS = pl;
        }
        if(GREEN_CHEST_RECORD == 0.00)
        {
            local pl = MainScript.GetScriptScope().GetPlayerClassByHandle(handle);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "" + pl.name + " has set the First Record hacking the \x0740FF3DGreen\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(time) + "\x07FFFFFF sec");
            GREEN_CHEST_RECORD = time;
            GREEN_CHEST_RECORD_CLASS = pl;
        }
    }
    else if(chest_type == 4)
    {
        if(RED_CHEST_RECORD > time)
        {
            local pl = MainScript.GetScriptScope().GetPlayerClassByHandle(handle);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "" + pl.name + " has set a new Record hacking the \x07FE0000Red\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(time) + "\x07FFFFFF sec. Previous Record was \x07FE0000" + ::FormatRecord(RED_CHEST_RECORD) + "\x07FFFFFF sec (\x07FE0000-" + ::FormatRecord(RED_CHEST_RECORD - time) + "\x07FFFFFF sec)")
            RED_CHEST_RECORD = time;
            RED_CHEST_RECORD_CLASS = pl;
        }
        if(RED_CHEST_RECORD == 0.00)
        {
            local pl = MainScript.GetScriptScope().GetPlayerClassByHandle(handle);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "" + pl.name + " has set the First Record hacking the \x07FE0000Red\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(time) + "\x07FFFFFF sec");
            RED_CHEST_RECORD = time;
            RED_CHEST_RECORD_CLASS = pl;
        }
    }
}
IsStop <- false;

function Stop()
{
    if(IsStop)
        return;
    IsStop = true;
    EntFire("lock_four_body*", "CallScriptFunction", "Stop", 0);
    EntFire("lock_three_body*", "CallScriptFunction", "Stop", 0);

    EntFire("chest_0_button*", "Kill", "", 0);
    EntFire("chest_3_button*", "Kill", "", 0);
    EntFire("chest_4_button*", "Kill", "", 0); 
}

function InSight(start,target)
{
    if(TraceLine(start,target,null)<1.00)
    {
        //DebugDrawLine(start, target, 255,0,0, true, 5)
        return false;
    }
    //DebugDrawLine(start, target, 0,0,255, true, 5)
    return true;
}

// function DrawBox(origin,size,color,time)
// {
//     DebugDrawBox(origin, Vector(size,size,size), Vector(size,size,size)*-1, color.x, color.y, color.z, 50, time)
// }
