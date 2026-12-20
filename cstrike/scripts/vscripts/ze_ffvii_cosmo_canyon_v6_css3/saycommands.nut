if (!("self" in this) && ("EntityThisFixer" in getroottable()) && ::EntityThisFixer != null) this = ::EntityThisFixer;   // HeavysMapPorter: this entity's own scope (no edict)
//Main
{
    // Default: \x07FFFFFF
    // Dark Red: \x07FE0000
    // Purple: \x07BA80F1
    // Green: \x0740FF3D
    // Light Green: \x07BFFD8E
    // Lime Green: \x07A3FE47
    // Red: \x07FD3F3F
    // Grey: \x07C4C9CF
    // Orange: \x07ECE37A
    // Brownish Orange: \x07E1AE39
    // Gray: \x07C4C9CF
    // Very faded blue: \x07B0C2D8
    // Faded blue: \x075E98D8
    // Dark blue: \x074B69FF
    ::SayScript <- self;

    CHAT_HELP_CD <- 300.0;
    CHAT_CAN <- true;

    Command_pref <- "!mc_"
    ::Money_pref <- " GIL"
    ::Music_pref <- "\x07FD3F3F[\x07E1AE39MUSIC\x07FD3F3F]\x07FE0000 ➢ \x07FFFFFF"
    ::Chat_pref <- "\x07FD3F3F[\x0740FF3DMAP\x07FD3F3F]\x07FFFFFF "
    ::Tifa_pref <- "\x07A3FE47(\x07D22EE5 Tifa \x07A3FE47) ➢ \x07FFFFFF"
    ::RedX_pref <- "\x07A3FE47(\x07FD3F3F Red XIII \x07A3FE47) ➢ \x07FFFFFF"
    ::OldMan_pref <- "\x07A3FE47(\x07ECE37A Old Man \x07A3FE47) ➢ \x07FFFFFF"
    ::ShinraSoldier_pref <- "\x07A3FE47(\x07FE0000 Shinra Soldier \x07A3FE47) ➢ \x07FFFFFF"
    ::Scan_pref <- "\x07A3FE47(\x07BFFD8E Scan ability \x07A3FE47) ➢ \x07FFFFFF"
    ::Casino_pref <- "\x07A3FE47(\x07E1AE39 Cosmo Casino \x07A3FE47) ➢ \x07FFFFFF"
    function OnPostSpawn()
    {
        Start();
    }

    ::Allow_Waffel <- true;
    ::Allow_Knife <- false;

    function Start()
    {
        // Command_pref + "knife", "GetKnife", 1
        // +Command_pref + "stats", "GetStatus", 0

        // +Command_pref + "money", "Money", 1
        // +Command_pref + "stage", "Stage", 0
        EntFireByHandle(self,"RunScriptCode","Allow_Waffel = false;", 30, null, null);
        ::MC_HELP_LOOP_ENT <- self;     // CS:S port: one loop (the newest)
        EntFireByHandle(self, "RunScriptCode", "AnnounceHelp()", 20, null, null);
        EntFire("waffel_button*", "UnLock", "", 50, null);

    }

    map_brush <- Entities.FindByName(null, "map_brush");

    function PlayerSay()
    {
        // try
        {
            local userid = event_data.userid;

            local playerdata = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);

            if(playerdata == null)
                return;

            local access = (playerdata.mapper) ? 2 : (playerdata.vip) ? 1 : 0;
            local msg = event_data.text;
            local args = "";

            msg = msg.tolower();      // CS:S port: was msg.tolower(); (did nothing: "!MC_HELP" wasn't found)
            args = split(msg," ");
            if(args.len() == 0)
                return;
            // CS:S port: "!mc", "!mc help", "!mchelp", "!help" -> !mc_help; "!mc stats" -> !mc_stats ...
            if(args[0] == "!mc" || args[0] == "/mc")
            {
                if(args.len() == 1 || args[1] == "help")
                    args = [Command_pref + "help"];
                else
                {
                    args[0] = Command_pref + args[1];
                    args.remove(1);
                }
            }
            else if(args[0] == "!mchelp" || args[0] == "!help" || args[0] == "/mc_help")
                args[0] = Command_pref + "help";

            if(Command_pref + "stage" == args[0])
            {
                Stage(userid,
                (args.len() > 1) ? args[1] : "");
            }

            else if(Command_pref + "help" == args[0])
            {
                Help(playerdata.handle);      // CS:S port: only to him, no 300 s wait
            }

            else if(Command_pref + "record" == args[0])
            {
                Record();
            }

            else if(Command_pref + "version" == args[0])
            {
                Version();
            }

            else if(Command_pref + "id" == args[0])
            {
                Id(userid,
                (args.len() > 1) ? args[1] : "");
            }

            else if(Command_pref + "stats" == args[0])
            {
                GetStatus(userid,
                (args.len() > 1) ? args[1] : "",
                (args.len() > 2) ? args[2] : "");
            }

            else if(Command_pref + "transfer" == args[0])
            {
                Transfer(userid,
                (args.len() > 1) ? args[1] : "",
                (args.len() > 2) ? args[2] : "");
            }

            // CS:S port: on again (they were commented out - !mc_ew did nothing)
            else if(Command_pref + "entwatch" == args[0] || Command_pref + "hud" == args[0] || Command_pref + "ew" == args[0])
            {
                EntWatch(userid);
            }

            else if(Command_pref + "driver" == args[0])
            {
                ToggleWaffel(userid);
            }

            else if(Command_pref + "waffelcar" == args[0])
            {
                WaffelCar(userid);
            }

            if(access > 0)
            {
                /* lol no
                if(Command_pref + "knife" == args[0])
                {
                    Knife(userid,
                    (args.len() > 1) ? args[1] : "",
                    (args.len() > 2) ? args[2] : "");
                }*/


                if(access > 1)
                {
                    if(Command_pref + "money" == args[0])
                    {
                        Money(userid,
                        (args.len() > 1) ? args[1] : "",
                        (args.len() > 2) ? args[2] : "",
                        (args.len() > 3) ? args[3] : "");
                    }

                    else if(Command_pref + "ef" == args[0])
                    {
                        if(args.len() > 2 && MAPPER_ENT_FIRE)
                            EF(userid,
                            (args.len() > 1) ? args[1] : "",
                            (args.len() > 2) ? args[2] : "",
                            (args.len() > 3) ? args[3] : "",
                            (args.len() > 4) ? args[4] : "");
                    }

                    else if(Command_pref + "entityreport" == args[0])
                    {
                        EntityReport()
                    }

                    /* lol no
                    else if(Command_pref + "target" == args[0])
                    {
                        MapTarget(userid,
                        (args.len() > 1) ? args[1] : "");
                    }*/

                    else if(Command_pref + "admin" == args[0])
                    {
                        TeleportAdminRoom(userid,
                        (args.len() > 1) ? args[1] : "");
                    }
                }
                // else
                // {
                //     return map_brush.GetScriptScope().ShowPlayerText(playerdata.handle, "Only for mappers");
                // }

            }
            //else return map_brush.GetScriptScope().ShowPlayerText(playerdata.handle, "Only for VIPs");


        }
        // catch(error)
        // {
        //     return;
        // }
    }
}



// CS:S port: tells everyone about !mc_help, every MC_HELP_EVERY seconds (0 = never)
::MC_HELP_EVERY <- 240.0;
if(!("MC_HELP_LAST" in getroottable()))
    ::MC_HELP_LAST <- -1000.0;
function AnnounceHelp()
{
    if(::MC_HELP_EVERY <= 0 || !("MC_HELP_LOOP_ENT" in getroottable()) || ::MC_HELP_LOOP_ENT != self)
        return;
    if(Time() - ::MC_HELP_LAST >= ::MC_HELP_EVERY - 1.0)
    {
        ::MC_HELP_LAST = Time();
        ClientPrint(null, 3, Chat_pref + "Type \x07ECE37A!mc_help\x07FFFFFF (or\x07ECE37A !mc\x07FFFFFF) for the map's commands: stats, money transfer, EntWatch on/off, wheelchair ...");
    }
    EntFireByHandle(self, "RunScriptCode", "AnnounceHelp()", ::MC_HELP_EVERY, null, null);
}

function EntWatch(userid)
{
    local target = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    if(target == null)
        return;
    // CS:S: the map's item list is off, the server's EntWatch shows the items (its own !hud hides / shows it)
    if(!("ENT_WATCH_HUD" in getroottable()) || !::ENT_WATCH_HUD)
    {
        map_brush.GetScriptScope().ShowPlayerText(target.handle, "The items are in the server's EntWatch list - type !hud to hide / show it");
        return;
    }
    if(ENT_WATCH_ENABLE)
    {
        if(target.block_entwatch)
        {
            target.block_entwatch = false;
            map_brush.GetScriptScope().ShowPlayerText(target.handle, "EntWatch HUD has been enabled");
        }
        else
        {
            target.block_entwatch = true;
            map_brush.GetScriptScope().ShowPlayerText(target.handle, "EntWatch HUD has been disabled");
        }
    }
    else
    {
        map_brush.GetScriptScope().ShowPlayerText(target.handle, "EntWatch HUD has disabled by server");
    }
}

::Global_Target <- null;

function MapTarget(userid, arguments1 = "")
{
    if(arguments1 == "")
        return Global_Target = null;

    local target;
    target = TryGetUserID(arguments1, userid);

    // if(target.steamid == "STEAM_1:1:124348087")
    //     target = TryGetUserID("@me", userid);

    if(target == null)
        return;

    if(target.handle != null && target.handle.IsValid() && target.handle.GetHealth() > 0 && target.handle.GetTeam() != 1)
        Global_Target = target.handle;
}

function EF(userid, arguments1 = "", arguments2 = "", arguments3 = "", arguments4 = "")
{
    local target;
    if(arguments1 == "@all")
        target = "@all";
    else if(arguments1 == "@t")
        target = "@t";
    else if(arguments1 == "@ct")
        target = "@ct"
    else if(arguments1 != "@me" && arguments1.find("@") != null)
        {target = arguments1}
    else
        target = TryGetUserID(arguments1, userid);

    if(target == null)
        return;

    local input = arguments2;

    local parameters = arguments3;
    if(arguments4 != "")
        parameters += " " + arguments4;

    if(target == "@all")
        EFALL(input, parameters)
    else if(target == "@t")
        EFT(input, parameters)
    else if(target == "@ct")
        EFCT(input, parameters)
    else if(typeof target == "string" && target.find("@") != null)
    {
        target = target.slice(1, target.len());
        EntFire(""+target, ""+input, ""+parameters, 0.00, map_brush.GetScriptScope().GetPlayerByUserID(userid));
    }
    else
    {
        EntFireByHandle(target.handle, ""+input, ""+parameters, 0.00, map_brush.GetScriptScope().GetPlayerByUserID(userid), null);
        target = target.name + "{" + target.steamid + "}";
    }

    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D target : "+target+" \x07FD3F3F input : "+input+" \x07BA80F1 par : "+parameters);
}

function EFALL(_input, _parameter)
{
    local h = null;
	while(null != (h = Entities.FindByClassname(h, "player")))
	{
		if(h != null && h.IsValid() && h.GetHealth() > 0)
		{
			EntFireByHandle(h, ""+_input, ""+_parameter, 0.00, h, null);
		}
	}
}

function EFCT(_input, _parameter)
{
    local h = null;
	while(null != (h = Entities.FindByClassname(h, "player")))
	{
		if(h != null && h.IsValid() && h.GetHealth() > 0 && h.GetTeam() == 3)
		{
			EntFireByHandle(h, ""+_input, ""+_parameter, 0.00, h, null);
		}
	}
}

function EFT(_input, _parameter)
{
    local h = null;
	while(null != (h = Entities.FindByClassname(h, "player")))
	{
		if(h != null && h.IsValid() && h.GetHealth() > 0 && h.GetTeam() == 2)
		{
			EntFireByHandle(h, ""+_input, ""+_parameter, 0.00, h, null);
		}
	}
}

function Help(to = null)
{
    local text;

    text = "\x07ECE37A" + Command_pref + "id [nickname|steam ID]\x07FFFFFF - shows the\x0740FF3D ID";
    ClientPrint(to, 3, Chat_pref + text);

    text = "\x07ECE37A" + Command_pref + "stage\x07FFFFFF - shows the current\x0740FF3D Stage";
    ClientPrint(to, 3, Chat_pref + text);

    text = "\x07ECE37A" + Command_pref + "stats [nickname|steam ID|@me|userid] [info|item|perk|hm|zm]\x07FFFFFF - shows the selected\x0740FF3D Info";
    ClientPrint(to, 3, Chat_pref + text);

    text = "\x07ECE37A" + Command_pref + "transfer [nickname|steam ID|userid] <amount>\x07FFFFFF - transfers your\x0740FF3D " + Money_pref + "\x07FFFFFF to another player";
    ClientPrint(to, 3, Chat_pref + text);

    // CS:S: the map's item list is off (the server's EntWatch shows the items, !hud) - not in the help any more

    text = "\x07FFFFFF[\x0740FF3DWaffel Car\x07FFFFFF]\x07ECE37A" + Command_pref + "driver\x07FFFFFF - toggles the opportunity for others to grab your\x0740FF3D Waffel Car";
    ClientPrint(to, 3, Chat_pref + text);

    text = "\x07FFFFFF[\x0740FF3DWaffel Car\x07FFFFFF]\x07ECE37A" + Command_pref + "waffelcar\x07FFFFFF - gets a\x0740FF3D Waffel Car\x07FFFFFF or toggles your\x0740FF3D Waffel Car\x07FFFFFF spawn on every round";
    ClientPrint(to, 3, Chat_pref + text);

    text = "\x07ECE37A" + Command_pref + "help\x07FFFFFF (or\x07ECE37A !mc\x07FFFFFF) - this list";
    ClientPrint(to, 3, Chat_pref + text);
}

function Record()
{
    local text;
    if(GREEN_CHEST_RECORD_CLASS != null)
        text = "\x0740FF3DGreen\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(GREEN_CHEST_RECORD) + "\x07FFFFFF sec - " + "\x0740FF3D" + GREEN_CHEST_RECORD_CLASS.name + "\x07FFFFFF {\x07FD3F3F" + GREEN_CHEST_RECORD_CLASS.steamid + "\x07FFFFFF}";
    else
        text = "\x0740FF3DGreen\x07FFFFFF Chest: \x0740FF3DNot set";
    ClientPrint(null, 3, Chat_pref + text);

    if(GREEN_CHEST_RECORD_CLASS != null)
        text = "\x07FE0000Red\x07FFFFFF Chest: \x0740FF3D" + ::FormatRecord(RED_CHEST_RECORD) + "\x07FFFFFF sec - " + "\x0740FF3D" + RED_CHEST_RECORD_CLASS.name + "\x07FFFFFF {\x07FD3F3F" + RED_CHEST_RECORD_CLASS.steamid + "\x07FFFFFF}";
    else
        text = "\x07FE0000Red\x07FFFFFF Chest: \x0740FF3DNot set";
    ClientPrint(null, 3, Chat_pref + text);
    local player_class = map_brush.GetScriptScope().GetPlayerClassByMoney();
    if(player_class != null)
    {
        text = "Money\x07FFFFFF: \x0740FF3D" + player_class.money + "\x07FFFFFF $ - " + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF}";
        ClientPrint(null, 3, Chat_pref + text);
    }
}

function EntityReport()
{
    local first_ent = Entities.First();
    local edict_c = 0;
    local iterations = 0;
    local next_ent = Entities.Next(first_ent);

    while(next_ent != null)
    {
        iterations++;
        if(next_ent.entindex() != 0){edict_c++;}
        next_ent = Entities.Next(next_ent);
    }

    ClientPrint(null, 3, Chat_pref + "Total "+iterations+" entities ("+edict_c+" edicts)");
}

function Version()
{
    local text;
    text = "Version: " + ScriptVersion;

    ClientPrint(null, 3, Chat_pref + text);
}

function Id(userid, arguments1 = "")
{
    local player_class = TryGetUserID(arguments1, userid);

    if(player_class == null)
        return;

    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} has ID \x0740FF3D" + player_class.userid);
}

function TryGetUserID(value, userid)
{
    if(value == "" || value == "@me")
        return map_brush.GetScriptScope().GetPlayerClassByUserID(userid);

    local PLAYERS = map_brush.GetScriptScope().PLAYERS;

    if(value.find("STEAM_1:") != null)
    {
        foreach(pl in PLAYERS)
        {
            if(pl.steamid == value)
                return pl;
        }
    }
    else
    {
        foreach(pl in PLAYERS)
        {
            if((pl.name.tolower()).find(value.tolower()) != null)
                return pl;
        }

        local id = null;
        try { id = value.tointeger(); } catch(err) { id = null; }    // CS:S port: a name that isn't found threw here
        if(id != null)
            foreach(pl in PLAYERS)
            {
                if(pl.userid == id)
                    return pl;
            }
    }

    return null;
}

function TeleportAdminRoom(userid, arguments1 = "")
{
    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    local target = TryGetUserID(arguments1, userid);

    if(target.handle == null)
        return;
    if(!target.handle.IsValid() && target.handle.GetHealth() <= 0)
        return;
    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} teleport \x0740FF3D" + target.name + "\x07FFFFFF to\x07FD3F3F admin room");
    target.handle.SetOrigin(Entities.FindByName(null, "admoon_trigger").GetOrigin());
}

function ToggleWaffel(userid)
{
    if(!WAFFEL_CAR_ENABLE)
        return
    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    if(player_class == null)
        return;

    if(player_class.block_driver == null || player_class.block_driver)
    {
        player_class.block_driver = false;
        map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Your Waffel Car can be grabbed now");
    }
    else
    {
        player_class.block_driver = true;
        map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Your Waffel Car cannot be grabbed now");
    }

    local handle = player_class.handle;
    if(handle == null || !handle.IsValid() || handle.GetTeam() == 1 || handle.GetHealth() <= 0)
        return;

    local waffel_car = Entities.FindByName(null, "waffel_controller");
    local car_class = waffel_car.GetScriptScope().GetClassByInvalid(handle);
    if(car_class == null)
        return;

    // CS:S port: the car follows his choice (Toggle flipped it - after the first !mc_driver it could be the opposite)
    if(car_class.allowdriver == player_class.block_driver)
        waffel_car.GetScriptScope().Toggle(car_class);
    //last
}

function WaffelCar(userid)
{
    local pl = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    if(pl == null)
        return;

    if(!WAFFEL_CAR_ENABLE)
        return map_brush.GetScriptScope().ShowPlayerText(pl.handle, "Waffel Cars are disabled");

    if(pl.block_waffel)
    {
        pl.block_waffel = false;
        map_brush.GetScriptScope().ShowPlayerText(pl.handle, "You have enabled Waffel Car spawn on every round");
    }
    else
    {
        pl.block_waffel = true;
        map_brush.GetScriptScope().ShowPlayerText(pl.handle, "You have disabled Waffel Car spawn on every round");
    }


    // CS:S port: was "!IsValid() && GetHealth()..." - on a gone player that called GetHealth on nothing ("Accessed null instance")
    if(!pl.handle.IsValid() || pl.handle.GetHealth() <= 0 || pl.handle.GetTeam() != 3)
        return;

    local waffel_car = Entities.FindByName(null, "waffel_controller");
    local car_class = waffel_car.GetScriptScope().GetClassByInvalid(pl.handle);

    if(car_class == null)
    {   if(Allow_Waffel)
            if(MainScript.GetScriptScope().CheckForCar(pl) != null)
                MainScript.GetScriptScope().SetInvalid(pl.handle);
    }
    else
    {
        waffel_car.GetScriptScope().DestroyCar(pl.handle);
    }
}

class class_knife
{
    weapon = null;
    name = null;
    find = null;

    constructor(_name, _weapon)
    {
        this.name = _name;
        this.weapon = _weapon;
        this.find = [];

        this.AddFind(this.name);
    }

    function AddFind(_find)
    {
        this.find.push(_find);
    }
}


// CS:S has one knife (weapon_knife): the CS:GO knives (karambit, butterfly ...) don't exist, a game_player_equip
// with them gave nothing and the player lost his knife. Every old name (also in saved data) finds this one.
KNIFE_ARRAY <- [
    class_knife("Knife", "weapon_knife"),
]
foreach (n in ["Default", "Bayonet", "Flip", "Gut", "Karambit", "M9 Bayonet", "Huntsman", "Butterfly", "Falchion",
    "Golden", "Bowie", "Talon", "Shadow Daggers", "Stiletto", "Navaja", "Ursus", "Classic", "Skeleton",
    "Paracord", "Survival", "Nomad"])
    KNIFE_ARRAY[0].AddFind(n);

function GetKnifeTypeByFind(arguments1)
{
    foreach(knife in KNIFE_ARRAY)
    {
        foreach(findvalue in knife.find)
        {
            if((findvalue.tolower()).find(arguments1.tolower()) != null)
                return knife;
        }
    }
    return null;
}

function Knife(userid, arguments1 = "", arguments2 = "")
{
    if(arguments1 == "")
    {
        local text;
        text = "\x07FFFFFF[\x0740FF3DVIP\x07FFFFFF]\x07ECE37A!map_knife <";

        for(local i = 0; i < KNIFE_ARRAY.len(); i++)
        {
            text += KNIFE_ARRAY[i].name;

            if(i + 1 < KNIFE_ARRAY.len())
                text += "|";
            else
                text += ">";
        }

        ClientPrint(null, 3, Chat_pref + text);
        return;
    }
    else if(arguments2 != "")
    {
        arguments1 = arguments1 + " " + arguments2;
    }

    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);

    if(player_class == null)
        return;
    local handle = player_class.handle;
    if(handle == null || !handle.IsValid() || handle.GetHealth() <= 0)
        return;

    local knifename = GetKnifeTypeByFind(arguments1);

    if(knifename == null)
        return map_brush.GetScriptScope().ShowPlayerText(handle, "Knife has not been found");

    player_class.knife = knifename.name;

    if(Allow_Knife)
    {
        local oldKnife = null;
        while((oldKnife = Entities.FindByClassname(oldKnife, "weapon_knife*")) != null)
        {
            if(oldKnife.GetOwner() == handle)
            {
                // CS:S: he has the one knife CS:S has already - nothing to swap
                return;
            }
        }

        local Equip = Entities.CreateByClassname("game_player_equip");
        Equip.__KeyValueFromInt(knifename.weapon, 1);

        EntFireByHandle(Equip, "Use", "", 0.00, handle, handle);

        EntFireByHandle(Equip, "Kill", "", 0.05, handle, handle);
        EntFireByHandle(self, "CallScriptFunction", "MoveKnife", 0.05, null, null);
    }
}

function MoveKnife()
{
    local handle = null;
    while((handle = Entities.FindByClassname(handle, "weapon_knife")) != null)
    {
        if(handle.GetOwner() == null)
        {
            handle.__KeyValueFromString("classname", "weapon_knifegg");
        }
    }
}


function Transfer(userid, arguments1 = "", arguments2 = "")
{
    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    local target_class = TryGetUserID(arguments1, userid);

    if(player_class == null)
        return;
    if(target_class == null)
        return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Target has not been found");
    if(player_class == target_class)
        return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "You can't transfer to yourself");
    // CS:S port: "!mc_transfer <name> <amount>" - a missing / wrong amount threw an error (nothing happened)
    local remove_money = 0;
    try { remove_money = arguments2.tointeger(); } catch(err) { remove_money = 0; }
    if(arguments2 == "")
        return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Usage: !mc_transfer <name|userid> <amount>");
    local add_money = player_class.GetNewPriceV2(remove_money).tointeger();
    if(remove_money < 1)
        return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Minimum " + Money_pref + " for transferring - 1 " + Money_pref);
    if(player_class.money < remove_money)
        return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "You have not enough " + Money_pref + " to transfer");

    player_class.Minus_money(remove_money);
    target_class.Add_money(add_money, false);

    // CS:S port: the tax written out. The sender pays the tax: 5% for every Huckster level he is missing (none at level 5).
    // Before it showed "{add - sent}", which is "{0}" when there was no tax and looked like a missing number.
    local tax = remove_money - add_money;
    local taxpct = (remove_money > 0) ? (tax * 100 / remove_money) : 0;
    // CS:S port: only the sender and the receiver see it (it went to everyone and flooded the chat)
    local transfer_text = "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} has\x07ECE37A transferred \x0740FF3D" + remove_money + "\x0740FF3D money\x07FFFFFF to \x0740FF3D" + target_class.name + "\x07FFFFFF {\x07FD3F3F" + target_class.steamid + "\x07FFFFFF} - tax \x07FD3F3F" + tax + "\x07FFFFFF (" + taxpct + "%), \x0740FF3D" + add_money + "\x07FFFFFF arrived";
    ClientPrint(player_class.handle, 3, transfer_text);
    if(target_class.handle != null && target_class.handle.IsValid())
        ClientPrint(target_class.handle, 3, transfer_text);
    ClientPrint(player_class.handle, 3, "\x07FFFFFFTransfer tax: \x07FD3F3F" + taxpct + "%\x07FFFFFF - " + perkhuckster_hucksterperlvl + "% for every \x07ECE37AHuckster\x07FFFFFF level you are missing (your level " + player_class.perkhuckster_lvl + "/" + perkhuckster_maxlvl + ")");
}

function Money(userid, arguments1 = "", arguments2 = "", arguments3 = "")
{
    local target;
    local newmoney;

    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);

    if(arguments1 != "" && arguments2 != "")
    {
        if(arguments1 == "@all")
            target = "@all"
        else if(arguments1 == "@t")
            target = "@t"
        else if(arguments1 == "@ct")
            target = "@ct"
        else target = TryGetUserID(arguments1, userid);

        if(target == null)
            return;

        if(arguments3 != "")
        {
            if(arguments3 == "+")
            {
                if(typeof target == "string")
                {
                    local handle = null;
                    local handle_data;
                    while((handle = Entities.FindByClassname(handle, "player")) != null)
                    {
                        if(handle == null)
                            continue;
                        if(!handle.IsValid())
                            continue;

                        if(target == "@all")
                        {
                            handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                            newmoney = handle_data.money + arguments2.tointeger();
                            handle_data.money = newmoney
                        }
                        else if(target == "@t")
                        {
                            if(handle.GetTeam() == 2)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money + arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                        else if(target == "@ct")
                        {
                            if(handle.GetTeam() == 3)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money + arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                    }

                    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} + \x07FD3F3F" + arguments2.tointeger() + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target);
                    return;
                }

                newmoney = target.money + arguments2.tointeger();
                ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} + \x07FD3F3F" + newmoney + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target.name);
                target.money = newmoney
            }
            else if(arguments3 == "-")
            {
                if(typeof target == "string")
                {
                    local handle = null;
                    local handle_data;
                    while((handle = Entities.FindByClassname(handle, "player")) != null)
                    {
                        if(handle == null)
                            continue;
                        if(!handle.IsValid())
                            continue;

                        if(target == "@all")
                        {
                            handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                            newmoney = handle_data.money - arguments2.tointeger();
                            handle_data.money = newmoney
                        }
                        else if(target == "@t")
                        {
                            if(handle.GetTeam() == 2)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money - arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                        else if(target == "@ct")
                        {
                            if(handle.GetTeam() == 3)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money - arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                    }

                    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} - \x07FD3F3F" + arguments2.tointeger() + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target);
                    return;
                }

                newmoney = target.money - arguments2.tointeger();
                ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} - \x07FD3F3F" + newmoney + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target.name);
                target.money = newmoney
            }
            else if(arguments3 == "*")
            {
                if(typeof target == "string")
                {
                    local handle = null;
                    local handle_data;
                    while((handle = Entities.FindByClassname(handle, "player")) != null)
                    {
                        if(handle == null)
                            continue;
                        if(!handle.IsValid())
                            continue;

                        if(target == "@all")
                        {
                            handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                            newmoney = handle_data.money * arguments2.tointeger();
                            handle_data.money = newmoney
                        }
                        else if(target == "@t")
                        {
                            if(handle.GetTeam() == 2)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money * arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                        else if(target == "@ct")
                        {
                            if(handle.GetTeam() == 3)
                            {
                                handle_data = map_brush.GetScriptScope().GetPlayerClassByHandle(handle)
                                newmoney = handle_data.money * arguments2.tointeger();
                                handle_data.money = newmoney
                            }
                        }
                    }

                    ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} * \x07FD3F3F" + arguments2.tointeger() + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target);
                    return;
                }
                newmoney = target.money * arguments2.tointeger();
                ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} * \x07FD3F3F" + newmoney + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target.name);
                target.money = newmoney
            }
            else
                return;
        }
        else
        {
            if(typeof target == "string")
            {
                local handle = null;
                while((handle = Entities.FindByClassname(handle, "player")) != null)
                {
                    if(handle == null)
                        continue;
                    if(!handle.IsValid())
                        continue;

                    if(target == "@all")
                        map_brush.GetScriptScope().GetPlayerClassByHandle(handle).money = arguments2.tointeger();
                    else if(target == "@t")
                    {
                        if(handle.GetTeam() == 2)
                            map_brush.GetScriptScope().GetPlayerClassByHandle(handle).money = arguments2.tointeger();
                    }
                    else if(target == "@ct")
                    {
                        if(handle.GetTeam() == 3)
                            map_brush.GetScriptScope().GetPlayerClassByHandle(handle).money = arguments2.tointeger();
                    }
                }

                ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set \x07FD3F3F" + arguments2.tointeger() + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target);
                return;
            }
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set \x07FD3F3F" + arguments2.tointeger() + "\x0740FF3D money\x07FFFFFF for \x0740FF3D" + target.name);
            target.money = arguments2.tointeger();
        }
    }
    else
        return;
}
function GetStatus(userid, arguments1 = "", arguments2 = "")
{
    local target = TryGetUserID(arguments1, userid);
    local info;

    if(target == null)
        return

    if(arguments2 != "")
    {
        if(arguments2 == "info" || arguments2 == "i" || arguments2 == "1")
            info = PrintText_Info(target);
        else if(arguments2 == "item" || arguments2 == "m" || arguments2 == "materia"|| arguments2 == "2")
            info = PrintText_Item(target);
        else if(arguments2 == "perk" || arguments2 == "p" || arguments2 == "3")
            info = PrintText_Perk(target);
        else if(arguments2 == "hm" || arguments2 == "h" || arguments2 == "human" || arguments2 == "4")
            info = PrintText_Perk_hm(target);
        else if(arguments2 == "zm" || arguments2 == "z" || arguments2 == "zombie" || arguments2 == "5")
            info = PrintText_Perk_zm(target);
        else
            return;
    }
    else
    {
        info = PrintText_Info(target);
        // CS:S port: without a part name everything, in his chat too (money, Materia levels, perks)
        local to = map_brush.GetScriptScope().GetPlayerByUserID(userid);
        local parts = [["Info", PrintText_Info(target)], ["Materia", PrintText_Item(target)], ["Perks", PrintText_Perk(target)],
            ["Human", PrintText_Perk_hm(target)], ["Zombie", PrintText_Perk_zm(target)]];
        ClientPrint(to, 3, Chat_pref + "\x0740FF3D" + target.name + "\x07FFFFFF - stats:");
        foreach(part in parts)
        {
            local lines = split(part[1], "\n");
            ClientPrint(to, 3, "\x07ECE37A" + part[0] + ":\x07FFFFFF " + (lines.len() > 0 ? lines[0] : ""));
            for(local i = 1; i < lines.len(); i++)
                ClientPrint(to, 3, "\x07FFFFFF    " + lines[i]);   // the color code first (after spaces CS:S printed "FFFFFF")
        }
        // the screen keeps only name / GIL / status (the levels and perks don't fit there - they are in the chat)
    }

    local handleshow = map_brush.GetScriptScope().GetPlayerByUserID(userid);
    map_brush.GetScriptScope().ShowPlayerText(handleshow, info);
}

function Stage(userid, arguments1 = "")
{
    local player_class = map_brush.GetScriptScope().GetPlayerClassByUserID(userid);
    if(arguments1 != "")
    {
        if(!player_class.mapper)
            return map_brush.GetScriptScope().ShowPlayerText(player_class.handle, "Only for mappers");

        arguments1 = arguments1.tostring();

        if(arguments1 == "0" || arguments1 == "warmup")
        {
            map_brush.GetScriptScope().AdminSetStage(0);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(0) + " \x0740FF3Dstage");
        }

        else if(arguments1 == "1" || arguments1 == "normal")
        {
            map_brush.GetScriptScope().AdminSetStage(1);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(1) + " \x0740FF3Dstage");
        }

        else if(arguments1 == "2" || arguments1 == "hard")
        {
            map_brush.GetScriptScope().AdminSetStage(2);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(2) + " \x0740FF3Dstage");
        }

        else if(arguments1 == "3" || arguments1 == "zm")
        {
            map_brush.GetScriptScope().AdminSetStage(3);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(3) + " \x0740FF3Dstage");
        }

        else if(arguments1 == "4" || arguments1 == "extreme")
        {
            map_brush.GetScriptScope().AdminSetStage(4);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(4) + " \x0740FF3Dstage");
        }

        else if(arguments1 == "5" || arguments1 == "inferno")
        {
            map_brush.GetScriptScope().AdminSetStage(5);
            ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "\x0740FF3D" + player_class.name + "\x07FFFFFF {\x07FD3F3F" + player_class.steamid + "\x07FFFFFF} set " + GetStageByNumber(5) + " \x0740FF3Dstage");
        }
    }
    else
    {
        local Stage = map_brush.GetScriptScope().Stage;
        ClientPrint(null, 3, "\x07FFFFFF" + Chat_pref + "Current \x0740FF3Dstage\x07FFFFFF is " + GetStageByNumber(Stage))
    }
}
//Support
{
    function GetStageByNumber(num)
    {
        local Stage_name = "None";

        switch (num)
        {
            case 0:
            Stage_name = "\x07C4C9CF" + "Warmup"
            break;

            case 1:
            Stage_name = "\x0740FF3D" + "Normal"
            break;

            case 2:
            Stage_name = "\x07ECE37A" + "Hard"
            break;

            case 3:
            Stage_name = "\x07BA80F1" + "ZM"
            break;

            case 4:
            Stage_name = "\x07FD3F3F" + "Extreme"
            break;

            case 5:
            Stage_name = "\x07FE0000" + "Inferno"
            break;

        }

        return Stage_name;
    }
}


function PrintText_Item(pl)
{
    local text = "";
    if(pl.bio_lvl > 0)text += "Bio <- ["+pl.bio_lvl+"/"+MaxLevel+"]\n";
    if(pl.ice_lvl > 0)text += "Ice <- ["+pl.ice_lvl+"/"+MaxLevel+"]\n";
    if(pl.poison_lvl > 0)text += "Poison <- ["+pl.poison_lvl+"/"+MaxLevel+"]\n";
    if(pl.wind_lvl > 0)text += "Wind <- ["+pl.wind_lvl+"/"+MaxLevel+"]\n";
    if(pl.summon_lvl > 0)text += "Summon <- ["+pl.summon_lvl+"/"+MaxLevel+"]\n";
    if(pl.fire_lvl > 0)text += "Fire <- ["+pl.fire_lvl+"/"+MaxLevel+"]\n";
    if(pl.electro_lvl > 0)text += "Electro <- ["+pl.electro_lvl+"/"+MaxLevel+"]\n";
    if(pl.earth_lvl > 0)text += "Earth <- ["+pl.earth_lvl+"/"+MaxLevel+"]\n";
    if(pl.gravity_lvl > 0)text += "Gravity <- ["+pl.gravity_lvl+"/"+MaxLevel+"]\n";
    if(pl.ultimate_lvl > 0)text += "Ultima <- ["+pl.ultimate_lvl+"/"+MaxLevel+"]\n";
    if(pl.heal_lvl > 0)text += "Heal <- ["+pl.heal_lvl+"/"+MaxLevel+"]\n";
    if(text == "")text += "No Materia level";
    return text;
}

function PrintText_Info(pl)
{
    local text = "";
    text += "NAME <- "+pl.name+"\n";
    text += "MONEY <- "+pl.money+"\n";
    text += "Status <- " + ((pl.mapper) ? "Mapper" : (pl.vip) ? "VIP" : "Player");

    return text;
}

function PrintText_Perk(pl)
{
    local text = "";
    if(pl.perkhuckster_lvl > 0)
        text += "Huckster <- ["+pl.perkhuckster_lvl+"/"+perkhuckster_maxlvl+"]\n";
    if(pl.perksteal_lvl > 0)
        text += "Thief("+pl.otm+") <- ["+pl.perksteal_lvl+"/"+perksteal_maxlvl+"]\n";
    if(pl.perkluck_lvl > 0)
        text += "Lucky Warrior <- ["+pl.perkluck_lvl+"/"+perkluck_maxlvl+"]\n";
    if(text == "")
        text += "No perks";
    return text;
}

function PrintText_Perk_zm(pl)
{
    local text = "";
    if(pl.perkhp_zm_lvl > 0)
        text += "Zombie HP <- ["+pl.perkhp_zm_lvl+"/"+400+"]\n";
    if(pl.perkspeed_lvl > 0)
        text += "Zombie Speed <- ["+pl.perkspeed_lvl+"/"+perkspeed_maxlvl+"]\n";
    if(pl.perkchameleon_lvl > 0)
        text += "Zombie Chameleon <- ["+pl.perkchameleon_lvl+"/"+perkchameleon_maxlvl+"]\n";
    if(pl.perkresist_zm_lvl > 0)
        text += "Human Materia Resist <- ["+pl.perkresist_zm_lvl+"/"+50+"]\n";
    if(text == "")
        text += "No Zombie perks";
    return text;
}

function PrintText_Perk_hm(pl)
{
    local text = "";
    if(pl.perkhp_hm_lvl > 0)
        text += "Human HP <- ["+pl.perkhp_hm_lvl+"/"+perkhp_hm_maxlvl+"]\n";   // CS:S port: was /400
    if(pl.perkresist_hm_lvl > 0)
        text += "Attack Resist <- ["+pl.perkresist_hm_lvl+"/"+perkresist_hm_maxlvl+"]\n";
    if(pl.item_buff_radius || pl.item_buff_last || pl.item_buff_recovery || pl.item_buff_turbo || pl.item_buff_doble)
        text += "Support Materia <- "+((pl.item_buff_radius) ? "All" : (pl.item_buff_last) ? "Final Attack" : (pl.item_buff_recovery) ? "Recovery" : (pl.item_buff_last) ? "MP turbo" : "W-magic")+"\n";
    if(text == "")
        text += "No Human perks";
    return text;
}