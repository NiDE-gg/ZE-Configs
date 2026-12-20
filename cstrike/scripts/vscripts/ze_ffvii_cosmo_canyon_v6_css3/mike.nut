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
Back    <- false;
Right   <- false;
Left    <- false;
Attack1 <- false;
Attack2 <- false;

//TICKRATE    <- 0.05
Owner <- null;

Effect <- null;
Rock <- null;
Rock_CD <- 30.0;
Rock_CAN <- true;
au <- true;

PickupPending <- null;    // CS:S: the player the item knife was just moved to (pickup not confirmed yet)
PickupTrigger <- null;    // CS:S: the touched pickup trigger, destroyed once the pickup is confirmed
KnifeHome <- null;        // CS:S: where the item knife was, to put it back if the pickup is blocked
PickupRefused <- [];      // CS:S: players whose pickup was blocked this round
PickupTries <- 0;

// CS:S port: how to use it, shown to the new holder for a few seconds after the pickup
function ShowItemHint(text, time = 7.0)
{
    ShowTextTo(Owner, text, time);
}
function ShowTextTo(ply, text, time = 7.0)
{
    if (ply == null || !ply.IsValid())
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
    EntFireByHandle(t, "Display", "", 1.5, ply, ply);
    EntFireByHandle(t, "Kill", "", time + 3.0, null, null);
}

// CS:S: the pickup trigger's output fires only once (OnStartTouch ...,0,1) - a touch that doesn't give the item
// (zombie, already has an item, item ban) used it up and nobody could take Red XIII any more. Put it back.
function RearmTrigger(trig)
{
    if (trig != null && trig.IsValid() && trig != self)
        EntFireByHandle(trig, "AddOutput", "OnStartTouch " + self.GetName() + ":CallScriptFunction:PickUp:0:1", 0.00, null, null);
}

function PickUp()
{
    if(activator.GetTeam() == 2 ||
    MainScript.GetScriptScope().GetItemByOwner(activator) != null)
    {
        RearmTrigger(caller);
        printl("[" + self.GetName() + "] pickup refused: team " + activator.GetTeam() + ", already has an item: " +
            (MainScript.GetScriptScope().GetItemByOwner(activator) != null));   // CS:S port: so it shows why
        return;
    }
    // CS:S: the item knife is handed over first, and the player only gets the item once he really holds it.
    // An EntWatch item ban (eban) blocks that knife pickup - before, the banned player still got the model,
    // stayed frozen and the item script errored (Destroy ...). Now he gets his knife back and nothing else.
    if (Owner != null || PickupPending != null || PickupRefused.find(activator) != null)
    {
        if (Owner == null)
            RearmTrigger(caller);
        return;
    }
    PortFindHandles();     // CS:S port
    printl("[" + self.GetName() + "] Red XIII pickup: knife " + (Knife != null && Knife.IsValid()) + ", hitbox " + (Hbox != null && Hbox.IsValid()) + ", models " + Model.len());
    if (Knife == null || !Knife.IsValid())
    {
        printl("[" + self.GetName() + "] pickup refused: the item knife is missing");
        RearmTrigger(caller);
        return;
    }
    PickupPending = activator;
    PickupTrigger = caller;
    KnifeHome = Knife.GetOrigin();
    ReplaceKnife(activator);
    PickupTries = 0;
    EntFireByHandle(self, "CallScriptFunction", "PickUpCheck", 0.10, null, null);
}

// CS:S: every 0.1 s for up to 0.8 s: does the player hold the item knife yet?
function PickUpCheck()
{
    local ply = PickupPending;
    if (ply == null)
        return;
    local alive = ply.IsValid() && ply.GetHealth() > 0 && ply.GetTeam() == 3;
    local held = alive && Knife != null && Knife.IsValid() && (Knife.GetOwner() == ply || Knife.GetMoveParent() == ply);
    if (!held && alive && PickupTries < 7)
    {
        PickupTries++;
        EntFireByHandle(self, "CallScriptFunction", "PickUpCheck", 0.10, null, null);
        return;
    }
    PickupPending = null;
    if (!held)
        return PickUpRefused(ply, alive);

    Owner = ply;
    Owner.SetHealth(300);
    Owner.SetMaxHealth(300);
    EntFireByHandle(MainScript, "RunScriptCode", "GetOrAddItemByButton(caller).NewOwner(GetPlayerClassByHandle(activator));", 0.00, Owner, self);   // CS:S port: was GetItemByButton
    if (PickupTrigger != null && PickupTrigger.IsValid())
        PickupTrigger.Destroy();

    SetSkinParametr();

    Freeze();
    SetAnimation(anim_Ultimate);
    Spawning = true;

    ShowItemHint("RED XIII\nRIGHT CLICK: stone attack - burns and slows zombies (30 s cooldown)\nZombies have to break your hitbox to kill you");
    Tick();
}

// CS:S: the knife wasn't picked up (item ban): knife back on its spot, the player gets his own knife back,
// and he's ignored by this item for the rest of the round (no knife destroying every time he touches it)
function PickUpRefused(ply, alive)
{
    printl("[" + self.GetName() + "] pickup refused: the item knife wasn't picked up (EntWatch item ban?)");
    if (Knife != null && Knife.IsValid() && Knife.GetMoveParent() == null && KnifeHome != null)
        Knife.SetOrigin(KnifeHome);
    RearmTrigger(PickupTrigger);
    if (!alive)
        return;
    PickupRefused.append(ply);
    local eq = Entities.CreateByClassname("game_player_equip");
    eq.__KeyValueFromInt("spawnflags", 1);
    eq.__KeyValueFromString("weapon_knife", "1");
    EntFireByHandle(eq, "Use", "", 0.00, ply, ply);
    EntFireByHandle(eq, "Kill", "", 0.20, null, null);
    ShowTextTo(ply, "YOU CAN'T PICK UP RED XIII\n(item ban)", 4.0);
}

function Tick()
{
    try
    {
        if(Owner == null || !Owner.IsValid() || Owner.GetHealth() <= 0 || Owner.GetTeam() != 3)
            return SetDeath();

        if(!Spawning)
        {
            if(!Jumping)
            {
                // if(TraceLine(Owner.GetOrigin(),GVO(Owner.GetOrigin(),0,0,-48),Hbox)!=1.00)
                //     SetJumpEnd()
                // else
                //     SetFalling()

                //if(!FlyIng && FlyEnd)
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
                if(Attack1 || Attack2)EntFireByHandle(self, "CallScriptFunction", "Attack", 0.05, null, null);
            }
        }
        // CS:S port: keep the holder hidden - something else (round / perk / color code) can switch him back to normal
        if(NetProps.GetPropInt(Owner, "m_nRenderMode") != 10)
            Owner.__KeyValueFromInt("rendermode", 10);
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
    UnFreeze();
    if(Owner != null && Owner.IsValid() && Owner.GetHealth() > 0)
    {
        EntFireByHandle(self,"Deactivate","",0,null,null);
        EntFire("speedMod", "ModifySpeed", "1", 0, Owner);   // CS:S port: was EntFireByHandle(Freeze ...) - Freeze is a function, not the speedmod
        EntFireByHandle(Owner, "SetDamageFilter", "", 0.00, null, null);
        EntFireByHandle(Owner, "AddOutput", "rendermode 0", 0.00, null, null);
        EntFireByHandle(Owner, "SetHealth", "-1", 0.02, null, null);
    }
    for (local i = 0; i < Model.len(); i++)
    {
        if(Model[i].IsValid())
            Model[i].Destroy();
    }
    if(Hbox != null && Hbox.IsValid())       // CS:S: may be gone already when the holder dies ("Accessed null instance")
        Hbox.Destroy();
}

function Attack()
{
    if(!au)return;
    if(Casting)return;
    if(Attack2 && Rock_CAN)
    {
        Idling = false;
        Running = false;
        Rock_CAN = false

        Freeze();

        SetPlayBack(1.5);
        SetAnimation(anim_Ultimate);
        Spawning = true;


        EntFireByHandle(Effect,"Start","",0,null,null);
        EntFireByHandle(Rock,"Forcespawn","",2,null,null);
        EntFireByHandle(Effect,"Stop","",3,null,null);
        EntFireByHandle(self, "RunScriptCode", "Rock_CAN = true;", Rock_CD, null, null);

        EntFireByHandle(MainScript, "RunScriptCode", "StartCD(" + Rock_CD + ");", 0.00, Owner, self);
        if (Owner != null && Owner.IsValid())
            EntFireByHandle(self, "FireUser3", "", 0.00, Owner, Owner);   // CS:S: the server's EntWatch shows the 30 s
        return;
    }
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
anim_Run_Start      <- "run";
anim_Run_Idle       <- "run01";

anim_Jump_Start     <- "jump";
anim_Jump_Idle      <- "falling";
anim_Jump_End       <- "fall_up";

anim_Ultimate       <- "voi";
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
    if(Casting)
    {
        Casting = false;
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
        //SetDefAnimation(anim_Jump_Idle);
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

function ReplaceKnife(ply = null)
{
    if (ply == null)
        ply = Owner;
    local knife = null;
    while((knife = Entities.FindByClassname(knife,"weapon_knife")) != null)
    {
        if(knife.GetOwner() == ply && knife != Knife)
        {
            knife.Destroy();
            break;
        }
    }
    Knife.SetOrigin(ply.GetOrigin() + Vector(0, 0, 32));    // CS:S: weapons 32 units higher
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

function SetSkinParametr()
{
    Owner.__KeyValueFromInt("rendermode" 10);

    for (local i = 0; i < Model.len(); i++)
    {
        EntFireByHandle(Model[i], "RunScriptCode", "HeavyGlowSet(0)", 0, null, null);
    }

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
Model <- [];
Hbox <- null;
g_hText <- null;
Knife <- null;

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
    local ok = 0;
    foreach (m in Model)
        if (m != null && m.IsValid())
            ok++;
    if (ok == 0)
    {
        Model.clear();
        for (local e = null; (e = Entities.FindByName(e, "item_model_" + item + suf)) != null;)
            if (IsGlowProp(e))
                Model.push(e);
    }
}

function SetHandle()
{
    local name = caller.GetName();
    local clas = caller.GetClassname();
    if(IsGlowProp(caller))   // CS:S: was clas == "prop_dynamic_glow"
    {
        Model.push(caller);
    }
    else if(clas == "func_physbox_multiplayer")
    {
        Hbox = caller;
    }
    else if(clas == "weapon_knife")
    {
        Knife = caller;
    }
}
function SetDefAnimation(animationName)
{
    for (local i = 0; i < Model.len(); i++)
    {
        ::HeavyGlowFire(Model[i], "SetDefaultAnimation", animationName.tostring(), 0.01, null, null);
    }
}
function SetPlayBack(rate)
{
    for (local i = 0; i < Model.len(); i++)
    {
        ::HeavyGlowFire(Model[i], "setplaybackrate", rate.tostring(), 0.00, null, null);
    }
}

function SetAnimation(animationName)
{
    for (local i = 0; i < Model.len(); i++)
    {
        ::HeavyGlowFire(Model[i], "SetAnimation", animationName.tostring(), 0.00, null, null);
    }
}


function InSight(start,target){if(TraceLine(start,target,self)<1.00)return false;return true;}
function GVO(vec,_x,_y,_z){return Vector(vec.x+_x,vec.y+_y,vec.z+_z);}

function OnPostSpawn()
{
    EntFireByHandle(MainScript, "RunScriptCode", "ITEM_OWNER.push(ItemOwner(caller))", 0.05, self, self);
}