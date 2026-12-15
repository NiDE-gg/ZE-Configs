//==================================================================================================
// hichatu/golevator.nut - CS:S version
//
// What's different from the CS:GO one:
//  - CS:S has no logic_eventlistener, so the stripper turns "hich_gol_listener" into a logic_script
//    that runs this file, and the chat is read with the VScript game event player_say instead.
//    Only CTs count (the listener had TeamNum 3), and only after the elevator started
//    (the listener started disabled and got enabled together with checkSpeed()).
//  - hich_golevator is a func_door in CS:S (stripper, so humans don't fall through it). A func_door
//    keeps the speed it started with, SetSpeed only counts for its next move. So when the speed
//    changes, the door is sent Close + Open in the same tick: that restarts it upwards from where it
//    is, at the new speed. It isn't touched any more once it's at the top.
//  - playGOL() doesn't error when there's no human near the elevator.
//==================================================================================================
GOLCOUNTER <- 0;
ELEVATOR_RATE <- 0;
MODIFIER <- 1.00;		//this is a speed modifier that gets set via the trigger_multiple: hich_gol_eletrig		(change via stripper, if needed)
PrecacheSound("hichatu/gol.mp3"); //Precache gol sound without using an ambient_generic

GOL_ACTIVE <- false;		//CS:S: set by checkSpeed(), when the elevator starts (the listener's Enable)
GOL_APPLIED <- -1;			//CS:S: the speed the func_door is moving with right now
GOL_TOP_Z <- null;			//CS:S: z of the elevator when it's fully open
GOL_DISTANCE <- 1696.0;		//hich_golevator movedistance

//CS:S: chat -> checkMessage(), like the logic_eventlistener's OnEventFired did
function OnGameEvent_player_say(params)
{
	if (!GOL_ACTIVE || !self.IsValid()) return;
	if (!("text" in params) || !("userid" in params)) return;
	local ply = GetPlayerFromUserID(params.userid);
	if (ply == null || !ply.IsValid() || ply.GetTeam() != 3) return;
	checkMessage(params);
}
__CollectGameEventCallbacks(this);

//Check chat data from logic_eventlistener
function checkMessage(data)
{
	if(data.text.tolower() == "gol")
	{
		updateCounter(1);
		playGOL();
	}
}

//Update GOLCOUNTER with a number
function updateCounter(num)
{
	GOLCOUNTER += num;
}

//Logic timer fires this function every second, giving gols-per-second
function calculateRate()
{
	ELEVATOR_RATE = GOLCOUNTER * MODIFIER;
	if (("TEXT" in getroottable()) && ::TEXT != null && ::TEXT.IsValid())
	{
		EntFireByHandle(TEXT, "AddOutput", "message GOLs PER SECOND: " + GOLCOUNTER + "\n" + "ELEVATOR SPEED: " + ELEVATOR_RATE, 0.0, null, null);
		EntFireByHandle(TEXT, "Display", "", 0.05, null, null);
	}
	GOLCOUNTER = 0;
}

//Setting the elevator speed to gols-per-second, doesnt allow a value of 0 because then the elevator stops completely and breaks
function checkSpeed()
{
	GOL_ACTIVE = true;
	local rate = (ELEVATOR_RATE != 0) ? ELEVATOR_RATE : 1;
	DoEntFire("hich_golevator", "SetSpeed", rate.tostring(), 0.0, null, null);
	if (rate != GOL_APPLIED)
	{
		local ele = Entities.FindByName(null, "hich_golevator");
		if (ele != null && ele.GetClassname() == "func_door")
		{
			if (GOL_TOP_Z == null) GOL_TOP_Z = ele.GetOrigin().z + GOL_DISTANCE;
			if (ele.GetOrigin().z < GOL_TOP_Z - 1.0)
			{
				DoEntFire("hich_golevator", "Close", "", 0.0, null, null);
				DoEntFire("hich_golevator", "Open", "", 0.0, null, null);
			}
		}
		GOL_APPLIED = rate;
	}
	EntFireByHandle(self, "RunScriptCode", "checkSpeed()", 0.1, null, null);
}

//Plays the gol sound on a random human within the radius of the 2048^3 cube, too lazy to do per-player sounds
function playGOL()
{
	local ele = null;
	if (("GOLEVATOR" in getroottable()) && ::GOLEVATOR != null && ::GOLEVATOR.IsValid()) ele = ::GOLEVATOR;
	else ele = Entities.FindByName(null, "hich_golevator");
	if (ele == null) return;

	local ph = null;
	local targets = [];

	while((ph = Entities.FindByClassnameWithin(ph, "player", ele.GetOrigin(), 1024)) != null)
	{
		if(ph.GetTeam()==3 && ph.GetHealth()>0)
		{
			targets.push(ph);
		}
	}
	if (targets.len() == 0) return;

	local target = targets[RandomInt(0,targets.len()-1)];
	target.EmitSound("hichatu/gol.mp3");
}
