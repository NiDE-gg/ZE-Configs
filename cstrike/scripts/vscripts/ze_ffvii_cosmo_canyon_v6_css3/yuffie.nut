if (!("self" in this) && ("EntityThisFixer" in getroottable()) && ::EntityThisFixer != null) this = ::EntityThisFixer;   // HeavysMapPorter: this entity's own scope (no edict) - CS:S port: game_ui has none, Yuffie and Red XIII shared one script (Red XIII ran Yuffie's)
// Added by HeavysMapPorter: CS:S doesn't have this CS:GO input - these CS:S inputs are fired instead
// (the same as the VMF fixes). target = name or entity, inputs = [[input, parameter, extra delay], ...]
// CS:S: global (::), so class methods (kojima's loader.Destroy ...) find them too
::PortFire <- function(target, inputs, delay = 0.0, activator = null, caller = null)
{
	if ("self" in this && self != null)
	{
		if (activator == null) activator = self;
		if (caller == null) caller = self;
	}
	foreach (i in inputs)
	{
		local d = delay + (i.len() > 2 ? i[2] : 0.0);
		local p = (i.len() > 1 && i[1] != null) ? i[1].tostring() : "";
		if (typeof target == "instance")
			EntFireByHandle(target, i[0], p, d, activator, caller);
		else
			DoEntFire(target.tostring(), i[0], p, d, activator, caller);
	}
}

// Added by HeavysMapPorter: CS:S game_text has no SetText -> the script sets the message and shows it
// (a delayed one: Display 0.03 s after it is set). A point_worldtext keeps SetText (CS:S has it there).
// Not AddOutput "message <text>": CS:S AddOutput turns every ':' into ',' and cuts texts after ~250 characters.
::PortSetText <- function(target, text, delay = 0.0, activator = null, caller = null)
{
	text = text.tostring();
	local e = typeof target == "instance" ? target : Entities.FindByName(null, target.tostring());
	if (e != null && e.GetClassname() == "point_worldtext")
		PortFire(target, [["SetText", text]], delay, activator, caller);
	else if (delay <= 0.0 && e != null)
	{
		// now: straight into the game_text(s) and shown at once (no time for another text to come in between)
		if ("self" in this && self != null)
		{
			if (activator == null) activator = self;
			if (caller == null) caller = self;
		}
		local list = [e];
		if (typeof target != "instance")
			for (local t = e; (t = Entities.FindByName(t, target.tostring())) != null;)
				list.append(t);
		foreach (t in list)
		{
			t.__KeyValueFromString("message", text);
			t.AcceptInput("Display", "", activator, caller);
		}
	}
	else
	{
		// later: a script input at that time (the texts wait in 1024 reused slots)
		if (!("PortTextNext" in getroottable()))
		{
			::PortTextQueue <- array(1024, "");
			::PortTextNext <- 0;
		}
		local i = ::PortTextNext;
		::PortTextNext = (i + 1) % ::PortTextQueue.len();
		::PortTextQueue[i] = text;
		PortFire(target, [["RunScriptCode", "self.__KeyValueFromString(\"message\", ::PortTextQueue[" + i + "])"],
			["Display", "", 0.03]], delay, activator, caller);
	}
}

Forward <- false;
Back <- false;
Right <- false;
Left <- false;
Attack1 <- false;
Attack2 <- false;
bAttack2 <- false;
//TICKRATE    <- 0.05
Owner <- null;

Effect <- null;
Rock <- null;
// Rock_CD <- 0.1;
Rock_CD <- 12.0;
Rock_CAN <- true;
au <- true;
g_bBlockRope <- false;

g_bTicking <- false;
g_bFlyTime <- 0.0;
g_vecHookOrigin_Start <- Vector();
g_vecHookOrigin_End <- Vector();
g_hArray <- null;

g_fDistance_Grab <- 550.0;
// g_fDistance_Grab <- 2550.0;

g_fSpeed <- 1000.0;
g_fDistance <- 56.0;
g_fTimeMax <- g_fDistance_Grab / g_fSpeed;
g_fDistance_UpBoost <- 300;
g_fUnGrab_Velocity <- 0.75;

// CS:S port: how to use it, shown to the new holder for a few seconds after the pickup
function ShowItemHint(text, time = 7.0)
{
    if (Owner == null || !Owner.IsValid())
        return;
    local t = Entities.CreateByClassname("game_text");
    t.__KeyValueFromFloat("x", -1.0);
    t.__KeyValueFromFloat("y", 0.32);
    t.__KeyValueFromVector("color", Vector(255, 255, 255));
    t.__KeyValueFromInt("channel", 3);
    t.__KeyValueFromInt("effect", 0);
    t.__KeyValueFromFloat("fadein", 0.1);
    t.__KeyValueFromFloat("fadeout", 0.5);
    t.__KeyValueFromFloat("holdtime", time);
    t.__KeyValueFromInt("spawnflags", 0);
    t.__KeyValueFromString("message", text);
    EntFireByHandle(t, "Display", "", 1.5, Owner, Owner);
    EntFireByHandle(t, "Kill", "", time + 3.0, null, null);
}

function PickUp()
{
    if(activator.GetTeam() == 2 ||
    MainScript.GetScriptScope().GetItemByOwner(activator) != null)
    {
        printl("[" + self.GetName() + "] pickup refused: team " + activator.GetTeam() + ", already has an item: " +
            (MainScript.GetScriptScope().GetItemByOwner(activator) != null));   // CS:S port: so it shows why
        return;
    }
    PortFindHandles();     // CS:S port
    Owner = activator;
    Owner.SetHealth(225);
    Owner.SetMaxHealth(225);
    EntFireByHandle(MainScript, "RunScriptCode", "GetOrAddItemByButton(caller).NewOwner(GetPlayerClassByHandle(activator));", 0.00, Owner, self);   // CS:S port: was GetItemByButton
    caller.Destroy();

    ReplaceKnife();
    SetSkinParametr();

    Freeze();
    SetAnimation(anim_Ultimate);
    Spawning = true;

    ShowItemHint("YUFFIE\nRIGHT CLICK: grappling hook (where you aim, 550 units)\nS + RIGHT CLICK: 4 homing shurikens");
    Tick();
}

function Tick()
{
    try
    {
        if(Owner == null || !Owner.IsValid() || Owner.GetHealth() <= 0 || Owner.GetTeam() != 3)
            return SetDeath();

        if(!Spawning && !Casting)
        {
            if(!Jumping)
            {
                // if(TraceLine(Owner.GetOrigin(),GVO(Owner.GetOrigin(),0,0,-48),Hbox)!=1.00)
                //     SetJumpEnd()
                // else
                //     SetFalling()

                if(!g_bTicking)
                {
                    if(Forward || Back || Right || Left)
                    {
                        SetRun();
                    }
                    else
                    {
                        SetIdel();
                    }
                }
            }
        }

        if (g_bTicking)
        {
            if (GetDistance3D(g_vecHookOrigin_Start, Owner.GetOrigin()) < g_fDistance)
            {
                Owner.SetVelocity(Vector(0, 0, g_fDistance_UpBoost));
                UnHook();
            }
            else if (g_bFlyTime > g_fTimeMax)
            {
                UnHook();
            }
            else
            {
                local dir = (g_vecHookOrigin_Start - Owner.GetOrigin());
                dir.Norm();
                local vel = (dir * g_fSpeed);
                Owner.SetVelocity(vel);

                g_bFlyTime += 0.05;
            }
        }
        PortSetText(g_hText, "HP: " + Hbox.GetHealth(), 0, Owner, Owner);
        EntFireByHandle(g_hText, "Display", "", 0, Owner, Owner);
        //printDebug();
        EntFireByHandle(self, "CallScriptFunction", "Tick", 0.05, null, null);
    }
    catch(error)
    {
        printl("[" + self.GetName() + "] Tick error, the item dies: " + error);   // CS:S port: so it shows why
        return SetDeath();
    }
}

function SetDeath()
{
    if(Owner != null && Owner.IsValid() && Owner.GetHealth() > 0)
    {
        UnFreeze();
        EntFireByHandle(self,"Deactivate","",0,null,null);
        EntFire("speedMod", "ModifySpeed", "1", 0, Owner);   // CS:S port: was EntFireByHandle(Freeze ...) - Freeze is a function, not the speedmod
        EntFireByHandle(Owner, "SetDamageFilter", "", 0.00, null, null);
        EntFireByHandle(Owner, "AddOutput", "rendermode 0", 0.00, null, null);
        EntFireByHandle(Owner, "SetHealth", "-1", 0.02, null, null);
    }
    RemoveHook();
    // for (local i = 0; i < Model.len(); i++)
    // {
    //     if(Model[i].IsValid())
    //         Model[i].Destroy();
    // }
    if(Hbox != null && Hbox.IsValid())       // CS:S: may be gone already when the holder dies ("Accessed null instance")
        Hbox.Destroy();
}

ShurikenData <- [];

function ShurikenDataInit()
{
    CreateShuriken(ShurikenData[0][0], ShurikenData[0][1], ShurikenData[0][2], ShurikenData[0][3]);
    ShurikenData.remove(0);
    MainScript.GetScriptScope().Boss_Damage_Item("shuriken");
}

function TryToHook()
{
    if(!Rock_CAN ||
    Spawning ||
    Casting ||
    g_bTicking)
    {
        return;
    }

    if (Back)
    {
        Rock_CAN = false
        local item = GetItemNameIndexByOwner(Owner);
        local delay = 1.4;
        local dir = g_hEye.GetForwardVector();
        for (local i = 0; i < 4; i++)
        {
            ShurikenData.push([Owner, Hbox, dir - Vector(RandomFloat(-0.1, 0.1), RandomFloat(-0.1, 0.1), RandomFloat(-0.1, 0.1)), item]);
            EntFireByHandle(self, "CallScriptFunction", "ShurikenDataInit", 0 + delay, null, null);
            delay += RandomFloat(0.05, 0.1);
        }

        Casting = true;
        ::HeavyGlowFire(Model, "SetAnimation", "suricen", 0, null, null);
        ::HeavyGlowFire(Model, "SetAnimation", "suricen2", 0.55, null, null);
        ::HeavyGlowFire(Model, "SetAnimation", "suricen3", 1.0, null, null);
        EntFireByHandle(Owner, "AddOutPut", "movetype 5", 0, null, null);
        EntFireByHandle(Owner, "AddOutPut", "movetype 2", 2.6, null, null);

        EntFireByHandle(self, "RunScriptCode", "Casting = false;", 3.0, null, null);
        if (item == -1)
        {
            EntFireByHandle(self, "RunScriptCode", "Rock_CAN = true;", 25, null, null);
            EntFireByHandle(MainScript, "RunScriptCode", "StartCD(25);", 0.00, Owner, self);
        }
        else
        {
            EntFireByHandle(self, "RunScriptCode", "Rock_CAN = true;", 45, null, null);
            EntFireByHandle(MainScript, "RunScriptCode", "StartCD(45);", 0.00, Owner, self);
        }
        return;
    }

    if (g_bBlockRope)
    {
        return;
    }

    // Freeze();
    // SetAnimation(anim_Ultimate);
    // Spawning = true;

    // EntFireByHandle(Effect,"Start","",0,null,null);
    // EntFireByHandle(Rock,"Forcespawn","",2,null,null);
    // EntFireByHandle(Effect,"Stop","",3,null,null);

    local vecOrigin = Trace(Owner.EyePosition(), g_hEye.GetForwardVector(), 10000, Hbox);
    if (GetDistance3D(vecOrigin, Owner.EyePosition()) > g_fDistance_Grab)
    {
        return;
    }
    Rock_CAN = false

    Idling = false;
    Running = false;


    SetAnimation("jump1");
    SetDefAnimation("jump1");

    g_vecHookOrigin_Start = vecOrigin;
    g_vecHookOrigin_End = Owner.EyePosition();
    CreateRope(self);

    local vel = Owner.GetVelocity();
    local dir = g_hEye.GetForwardVector();
    dir.Norm();
    if (vel.z < 10)
    {
        Owner.SetVelocity(Vector(dir.x, dir.y, 320));
    }

    g_bTicking = true;
    g_bFlyTime = 0.0;
}

function UnHookPre()
{
    if (Spawning)
    {
        return;
    }

	if (g_bTicking)
	{
		local vel = Owner.GetVelocity();
		vel.x = vel.x * g_fUnGrab_Velocity;
		vel.y = vel.y * g_fUnGrab_Velocity;
		vel.z = vel.z * g_fUnGrab_Velocity;
		Owner.SetVelocity(vel);
        UnHook();
	}

}

function RemoveHook()
{
    if (g_hArray == null)       // CS:S port: no rope was thrown yet ("cannot iterate null" when the holder dies)
        return;
    foreach (enitity in g_hArray)
    {
        if (enitity != null &&
        enitity.IsValid())
        {
            EntFireByHandle(enitity, "Kill", "", 0, null, null);
        }
    }
}

function UnHook()
{
    RemoveHook();
    EntFireByHandle(self, "RunScriptCode", "Rock_CAN = true;", Rock_CD, null, null);
    EntFireByHandle(MainScript, "RunScriptCode", "StartCD(" + Rock_CD + ");", 0.00, Owner, self);

    if(!Spawning && !Casting)
    {
        SetIdel();
    }

	g_bTicking = false;
}
//////////////////////
//    Anims Block   //
//////////////////////
Casting <- false;
Running  <- false;
Idling  <- false;
Spawning<- false;
FlyIng  <- false;
Jumping <- false;
FlyEnd <- true;

anim_Attack         <- "attack";

anim_Idle           <- "idle";
anim_Run_Start      <- "run1";
anim_Run_Idle       <- "run2";

anim_Jump_Start     <- "jump2";
anim_Jump_Idle      <- "falling";
anim_Jump_End       <- "jump3";

anim_Ultimate       <- "item";
/*
attack - атака

jump
fall_up - призимление
falling - падение зацикленное

idle

run - старт анимки
run01 - бег зацикленное
takedamage
voi - ульта
*/
function AnimComplete()
{
    if(Owner == null)return;
    if(Spawning)
    {
        Spawning = false;
        UnFreeze();
        return;
    }
    if(Jumping)
    {
        Jumping = false;
        return;
    }
    if(FlyEnd && FlyIng)
    {
        Running = false;
        Idling = false;
        FlyIng = false;
        return;
    }
}

function SetRun()
{
    Idling = false;
    if(!Running)
    {
        SetDefAnimation(anim_Run_Idle);
        SetAnimation(anim_Run_Start);
    }
    Running = true;
}

function SetJumpStart()
{
    //FlyIng = true;
    //FlyEnd = false;

    if(!Jumping)
    {
        SetDefAnimation(anim_Jump_Idle);
        SetAnimation(anim_Jump_Start);
    }
    Jumping = true;
}

function SetFalling()
{
    FlyEnd = false;
    if(!FlyIng)
    {
        SetDefAnimation(anim_Jump_Idle);
        SetAnimation(anim_Jump_Idle);
    }
    FlyIng = true;
}

function SetJumpEnd()
{
    if(!FlyEnd && FlyIng)
    {
        SetDefAnimation(anim_Idle);
        SetAnimation(anim_Jump_End);
    }
    FlyEnd = true;
}

function SetIdel()
{
    Running = false;
    if(!Idling)
    {
        SetDefAnimation(anim_Idle);
        SetAnimation(anim_Idle);
    }
    Idling = true;
}

function Freeze()
{
   Owner.__KeyValueFromInt("movetype" 5);
}

function UnFreeze()
{
   Owner.__KeyValueFromInt("movetype" 2);    // CS:S port: 2 = walk (1 = isometric skips the stuck check)
}

function ReplaceKnife()
{
    local knife = null;
    while((knife = Entities.FindByClassname(knife,"weapon_knife")) != null)
    {
        if(knife.GetOwner() == Owner)
        {
            knife.Destroy();
            break;
        }
    }
    Knife.SetOrigin(Owner.GetOrigin() + Vector(0, 0, 32));    // CS:S: weapons 32 units higher
}

function GetStatus()
{
    if(!au)
    {
        return false;
    }
    else
    {
        return true;
    }
}

function CreateRopeCallBack(entities)
{
    g_hArray = entities;
    EntFireByHandle(g_hArray[0], "Toggle", "", 0, null, null);
    g_hArray[1].SetOrigin(g_vecHookOrigin_Start);
    ::HeavyParentFire(g_hArray[2], "SetParent", "!activator", 0.05, Model, Model);
    g_hArray[2].SetOrigin(g_vecHookOrigin_End);
}

function SetSkinParametr()
{
    Owner.__KeyValueFromInt("rendermode" 10);

    // for (local i = 0; i < Model.len(); i++)
    // {
        EntFireByHandle(Model, "RunScriptCode", "HeavyGlowSet(0)", 0, null, null);
    // }
    Hbox.SetOwner(Owner);
    // CS:S port: the hitbox was debris - zombie knives (and grenades) went through it and hit the holder.
    // Interactive debris: knives and bullets hit it, players still walk through it.
    try { Hbox.SetCollisionGroup(3); } catch (e) { NetProps.SetPropInt(Hbox, "m_CollisionGroup", 3); }
    EntFireByHandle(Hbox, "SetDamageFilter", "filter_zombies", 0, null, null);
    EntFireByHandle(Owner, "SetDamageFilter", "filter_no_zombie", 0, null, null);
    EntFireByHandle(self, "Activate", "", 0, Owner, Owner);

    g_hText = Entities.CreateByClassname("game_text");
    g_hText.__KeyValueFromFloat("x", -1.0);    // CS:S port: centered, halfway between the top and the middle
    g_hText.__KeyValueFromFloat("y", 0.25);
    g_hText.__KeyValueFromVector("color", Vector(255, 128, 0));
    g_hText.__KeyValueFromFloat("holdtime", 0.2);
    g_hText.__KeyValueFromInt("channel", 1);
}

function printDebug()
{
    local message = "Forward ";
    message += (Forward) ? "+" : "-";
    message += "\nBack "
    message += (Back) ? "+" : "-";
    message += "\nRight "
    message += (Right) ? "+" : "-";
    message += "\nLeft "
    message += (Left) ? "+" : "-";
    message += "\nIdling "
    message += (Idling) ? "+" : "-";
    message += "\nRunning "
    message += (Running) ? "+" : "-";
    message += "\nFlyIng "
    message += (FlyIng) ? "+" : "-";
    message += "\nJumping "
    message += (Jumping) ? "+" : "-";
    message += "\nFlyEnd "
    message += (FlyEnd) ? "+" : "-";
    ClientPrint(null, 4, message);
}

//////////////////////
//   Handle block   //
//////////////////////
Model <- null;
Hbox <- null;
Knife <- null;
g_hText <- null;
g_hEye <- null;

// CS:S (HeavysMapPorter): prop_dynamic_glow doesn't exist - it became a prop_dynamic + a glow outline copy
// (same name, *_glowshell model). True for the prop that was a prop_dynamic_glow, not for its outline copy.
function IsGlowProp(e)
{
	if (e == null || !e.IsValid())
		return false;
	local c = e.GetClassname();
	if (c == "prop_dynamic_glow")
		return true;
	if (c != "prop_dynamic" || !("HeavyGlowClassOk" in getroottable()))
		return false;
	return ::HeavyGlowClassOk(e, "prop_dynamic_glow");
}

// CS:S port: the item's parts by name if their FireUser1 -> SetHandle didn't come (Knife / Hbox / Model were null:
// "Accessed null instance", and Red XIII killed his holder - every error in Tick kills him)
function PortFindHandles()
{
    local pre = self.GetPreTemplateName();
    local item = pre.slice("item_button_".len());
    local suf = self.GetName().slice(pre.len());
    local find = ("HeavyGlowFindByName" in getroottable()) ? ::HeavyGlowFindByName : function(s, n) { return Entities.FindByName(s, n); };
    if (Knife == null || !Knife.IsValid())
        Knife = find(null, "item_gun_" + item + suf);
    if (Hbox == null || !Hbox.IsValid())
        Hbox = find(null, "item_hbox_" + item + suf);
    if (Effect == null || !Effect.IsValid())
        Effect = find(null, "item_effect_trigger_" + item + suf);
    if (Model == null || !Model.IsValid())
        for (local e = null; (e = Entities.FindByName(e, "item_model_" + item + suf)) != null;)
            if (IsGlowProp(e))
            {
                Model = e;
                break;
            }
    if (g_hEye == null || !g_hEye.IsValid())
        g_hEye = Entities.FindByName(null, "item_center_" + item + suf);
}

function SetHandle()
{
    local name = caller.GetName();
    local clas = caller.GetClassname();
    if(IsGlowProp(caller))   // CS:S: was clas == "prop_dynamic_glow"
    {
        Model = caller;
    }
    else if(clas == "func_physbox_multiplayer")
    {
        Hbox = caller;
    }
    else if(clas == "weapon_knife")
    {
        Knife = caller;
    }
    else if(clas == "func_door")
    {
        g_hEye = caller;
    }
}
function SetDefAnimation(animationName)
{
    // for (local i = 0; i < Model.len(); i++)
    // {
        ::HeavyGlowFire(Model, "SetDefaultAnimation", animationName.tostring(), 0.01, null, null);
    // }
}

function SetAnimation(animationName)
{
    // for (local i = 0; i < Model.len(); i++)
    // {
        ::HeavyGlowFire(Model, "SetAnimation", animationName.tostring(), 0.00, null, null);
    // }
}


function InSight(start,target){if(TraceLine(start,target,self)<1.00)return false;return true;}
function GVO(vec,_x,_y,_z){return Vector(vec.x+_x,vec.y+_y,vec.z+_z);}
::Trace <- function(origin, dir, distance = 4096, filter = null)
{
	return  origin + (dir * (distance * TraceLine(origin, origin + dir * distance, filter)));
}

::GetDistance3D <- function(v1, v2){return sqrt((v1.x-v2.x)*(v1.x-v2.x)+(v1.y-v2.y)*(v1.y-v2.y)+(v1.z-v2.z)*(v1.z-v2.z));}

function OnPostSpawn()
{
    EntFireByHandle(MainScript, "RunScriptCode", "ITEM_OWNER.push(ItemOwner(caller))", 0.05, self, self);
}