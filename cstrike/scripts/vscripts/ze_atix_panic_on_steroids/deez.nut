
//::DevMode <- true;
::DevMode <- false;
if(!("DevPlayer" in this))
{
    ::DevPlayer <- null;
}

//::DevMode <- false;
//function DevPrintL(msg){if(::DevMode)printl(msg +  "!!!!!!!!!!!!!!!");}
//function DevPrintL(msg) {if(::DevMode && ::DevPlayer)ClientPrint(::DevPlayer,4,"\x04"+msg +  "!!!!!!!!!!!!!!!");}
function DevPrintL(msg) {if(::DevMode && ::DevPlayer)ClientPrint(::DevPlayer,2, msg +  "!!!!!!!!!!!!!!!");}

IncludeScript("trace_filter");

/*
todo


change zm regen rate
nuke trigger is leaking into playable area
make player score more accurate
make imposter switch to knife on activation
ammo weapon is bugged
player lighting is reset upon mz infection
propper only goes to 11 instead of 12
vomit is instakilling people
some zmskins show holstered weapons
brighten player tint in extinction and night
hunter mechanics needs improvement
edit ct skins textures
modify extinction hue

item modes are broken
vomit is hurting the user instead
fix ztele limits

powerup props also get bugged out lighting
boomette powerup prop is minimized
*/


::serverEnt <- Entities.CreateByClassname("point_servercommand");

::ServerSay <- function(msg,delay)
{
	if(msg.find("say ")!=0)msg = "say " + msg;
	local newmsg = "";
	local ii = 0;
	foreach(i,c in msg)
	{
		ii++;
		if(ii<5)continue;
		newmsg += c.tochar();
	}
	EntFire("manager","RunScriptCode","ClientPrint(null,3,\"\x04"+newmsg+"\");",delay,null);
	//ClientPrint(null,3,"\x04"+newmsg);
}

::HumanWinScore <- 100;
::ZombieWinScore <- 0;

::ZombieItemTPOrigin <- Vector(-356 144 52);
::ZombieItemTPAngles <- Vector(0 270 0);

::HumanItemTPOrigin <- Vector(874 1661 53);
::HumanItemTPAngles <- Vector(0 90 0);

::LeetModel <- [
    //"models/steroids!!!!/player/leet/t_leet.mdl",
    "models/steroids!!!!/player/elite_hunterz/rewards/t_leet_bronze/t_leet_bronze.mdl",
    "models/steroids!!!!/player/pro-strel.ru/insurgency/insurgent/insurgent_leet.mdl",
    "models/steroids!!!!/player/ics/t_leet_kking/t_leet.mdl",
]

for(local x = 0; x < ::LeetModel.len(); x++)
{
    PrecacheModel(::LeetModel[x]);
}

function GetRandomCtModel()
{
    return ::LeetModel[RandomInt(0, ::LeetModel.len() - 1)];
}


::SkyboxesTime <- [
    "day",
   //"militia_hdr",           //sunny
   "evening",      //evening
   "night",
   //"sky_day01_01_hdr"       //overcast

   "extinction",
   //"space",
]

::Skyboxes <- [
    "office",
   //"militia_hdr",           //sunny
   "sky_day03_06_hdr",      //evening
   "sky_day01_09_hdr",      //night
   //"sky_day01_01_hdr"       //overcast
   "mpa120",      //extinction
   //"sky_night010",      //space
]

::matLogicNames <- [
    "matlogic_day",
   //"militia_hdr",           //sunny
   "matlogic_evening",      //evening
   "matlogic_night",      //night
   //"sky_day01_01_hdr"       //overcast

   "matlogic_extinction",      //extinction
   //"matlogic_space",      //space
]

::sunNames <- [
    "overcast_sun",
    "evening_sun",
    "night_sun",
    "extinction_sun",
]

/*
*/

::entityTintVec <- [
    Vector(255, 255, 255),
   //"militia_hdr",           //sunny
   Vector(155, 135, 135),      //evening
   Vector(98, 98, 115),      //night
   //"sky_day01_01_hdr"       //overcast

    Vector(104, 115, 98),      //extinction
    //Vector(40, 40, 40),      //space

]
::playerTintVec <- [
    Vector(255, 255, 255),
   //"militia_hdr",           //sunny
   Vector(165, 140, 140),      //evening
   Vector(98, 98, 115),      //night
   //"sky_day01_01_hdr"       //overcast

   Vector(104, 115, 98),      //extinction
   //Vector(47, 47, 47),      //space
]


function ColorToString(color)
{
    return color.x.tostring() + " " + color.y.tostring() + " " + color.z.tostring() + " " + "255";
}
function ColorToInt(color)
{
    return (color.x.tointeger() & 255) | ((color.y.tointeger() & 255) << 8) | ((color.z.tointeger() & 255) << 16) | (255 << 24);
}

entityTints <- [
    ColorToString(entityTintVec[0]), //"255 255 255",
   //"militia_hdr",           //sunny
   ColorToString(entityTintVec[1]),//"155 135 135",      //evening
   ColorToString(entityTintVec[2]),//"80 80 95"//,      //night
   //"sky_day01_01_hdr"       //overcast

   ColorToString(entityTintVec[3]),
   //ColorToString(entityTintVec[4]),
]
playerTints <- [
    ColorToString(playerTintVec[0]), //"255 255 255",
   //"militia_hdr",           //sunny
   ColorToString(playerTintVec[1]),//"155 135 135",      //evening
   ColorToString(playerTintVec[2]),//"80 80 95"//,      //night
   //"sky_day01_01_hdr"       //overcast

   ColorToString(playerTintVec[3]),
   //ColorToString(playerTintVec[4]),
]

lightNames <- [
    "light7",
    "light10",
    "light9",
    "light90",
    "light4",
    "light6",
    "light100",
    //"light200",
    "light13"
]

weaponNames <- [
    "weapon_c4",
    "weapon_flashbang",
    "weapon_hegrenade",
    "weapon_smokegrenade",
    "weapon_knife",
    "weapon_m249",
    "weapon_deagle",
    "weapon_elite",
    "weapon_fiveseven",
    "weapon_glock",
    "weapon_p228",
    "weapon_usp",
    "weapon_ak47",
    "weapon_aug",
    "weapon_famas",
    "weapon_galil",
    "weapon_m4a1",
    "weapon_sg552",
    "weapon_m3",
    "weapon_xm1014",
    "weapon_mac10",
    "weapon_mp5navy",
    "weapon_p90",
    "weapon_tmp"//,
    "weapon_ump45",
    "weapon_awp",
    "weapon_g3sg1",
    "weapon_scout",
    "weapon_sg550"
    //""
]

/*
defViewmodelNames <- [
    //"models/weapons/v_c4.mdl",
    "models/weapons/v_eq_flashbang.mdl",
    "models/weapons/v_eq_fraggrenade.mdl",
    "models/weapons/v_eq_smokegrenade.mdl",
    "models/weapons/v_knife_t.mdl",
    //"models/weapons/v_mach_m249para.mdl",
    //"models/weapons/v_pist_deagle.mdl",
    //"models/weapons/v_pist_elite.mdl",
    //"models/weapons/v_pist_fiveseven.mdl",
    //"models/weapons/v_pist_glock18.mdl",
    //"models/weapons/v_pist_p228.mdl",
    "models/weapons/v_pist_usp.mdl",
    //"models/weapons/v_rif_ak47.mdl",
    //"models/weapons/v_rif_aug.mdl",
    //"models/weapons/v_rif_famas.mdl",
    //"models/weapons/v_rif_galil.mdl",
    //"models/weapons/v_rif_m4a1.mdl",
    //"models/weapons/v_rif_sg552.mdl",
    //"models/weapons/v_shot_m3super90.mdl",
    //"models/weapons/v_shot_xm1014.mdl",
    //"models/weapons/v_smg_mac10.mdl",
    //"models/weapons/v_smg_mp5.mdl",
    //"models/weapons/v_smg_p90.mdl",
    "models/weapons/v_smg_tmp.mdl",
    //"models/weapons/v_smg_ump45.mdl",
    //"models/weapons/v_snip_awp.mdl",
    //"models/weapons/v_snip_g3sg1.mdl",
    //"models/weapons/v_snip_scout.mdl",
    //"models/weapons/v_snip_sg550.mdl"
    ""
]
*/

::defViewmodelTable <- {
    weapon_c4 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_c4.mdl"),
    weapon_flashbang = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_eq_flashbang.mdl"),
    weapon_hegrenade = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_eq_fraggrenade.mdl"),
    weapon_smokegrenade = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_eq_smokegrenade.mdl"),
    weapon_knife = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_knife_t.mdl"),
    weapon_m249 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_mach_m249para.mdl"),
    weapon_deagle = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_deagle.mdl"),
    weapon_elite = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_elite.mdl"),
    weapon_fiveseven = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_fiveseven.mdl"),
    weapon_glock = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_glock18.mdl"),
    weapon_p228 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_p228.mdl"),
    weapon_usp = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_pist_usp.mdl"),
    weapon_ak47 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_ak47.mdl"),
    weapon_aug = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_aug.mdl"),
    weapon_famas = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_famas.mdl"),
    weapon_galil = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_galil.mdl"),
    weapon_m4a1 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_m4a1.mdl"),
    weapon_sg552 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_rif_sg552.mdl"),
    weapon_m3 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_shot_m3super90.mdl"),
    weapon_xm1014 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_shot_xm1014.mdl"),
    weapon_mac10 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_smg_mac10.mdl"),
    weapon_mp5navy = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_smg_mp5.mdl"),
    weapon_p90 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_smg_p90.mdl"),
    weapon_tmp = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_smg_tmp.mdl"),
    weapon_ump45 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_smg_ump45.mdl"),
    weapon_awp = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_snip_awp.mdl"),
    weapon_g3sg1 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_snip_g3sg1.mdl"),
    weapon_scout = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_snip_scout.mdl"),
    weapon_sg550 = PrecacheModel("models/steroids!!!!/viewmodelsdef/v_snip_sg550.mdl"),
}
::custViewmodelTable <- {
    weapon_c4 = PrecacheModel("models/steroids!!!!/viewmodels/v_c4.mdl"),
    weapon_flashbang = PrecacheModel("models/steroids!!!!/viewmodels/v_eq_flashbang.mdl"),
    weapon_hegrenade = PrecacheModel("models/steroids!!!!/viewmodels/v_eq_fraggrenade.mdl"),
    weapon_smokegrenade = PrecacheModel("models/steroids!!!!/viewmodels/v_eq_smokegrenade.mdl"),
    weapon_knife = PrecacheModel("models/steroids!!!!/viewmodels/v_knife_t.mdl"),
    weapon_m249 = PrecacheModel("models/steroids!!!!/viewmodels/v_mach_m249para.mdl"),
    weapon_deagle = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_deagle.mdl"),
    weapon_elite = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_elite.mdl"),
    weapon_fiveseven = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_fiveseven.mdl"),
    weapon_glock = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_glock18.mdl"),
    weapon_p228 = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_p228.mdl"),
    weapon_usp = PrecacheModel("models/steroids!!!!/viewmodels/v_pist_usp.mdl"),
    weapon_ak47 = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_ak47.mdl"),
    weapon_aug = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_aug.mdl"),
    weapon_famas = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_famas.mdl"),
    weapon_galil = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_galil.mdl"),
    weapon_m4a1 = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_m4a1.mdl"),
    weapon_sg552 = PrecacheModel("models/steroids!!!!/viewmodels/v_rif_sg552.mdl"),
    weapon_m3 = PrecacheModel("models/steroids!!!!/viewmodels/v_shot_m3super90.mdl"),
    weapon_xm1014 = PrecacheModel("models/steroids!!!!/viewmodels/v_shot_xm1014.mdl"),
    weapon_mac10 = PrecacheModel("models/steroids!!!!/viewmodels/v_smg_mac10.mdl"),
    weapon_mp5navy = PrecacheModel("models/steroids!!!!/viewmodels/v_smg_mp5.mdl"),
    weapon_p90 = PrecacheModel("models/steroids!!!!/viewmodels/v_smg_p90.mdl"),
    weapon_tmp = PrecacheModel("models/steroids!!!!/viewmodels/v_smg_tmp.mdl"),
    weapon_ump45 = PrecacheModel("models/steroids!!!!/viewmodels/v_smg_ump45.mdl"),
    weapon_awp = PrecacheModel("models/steroids!!!!/viewmodels/v_snip_awp.mdl"),
    weapon_g3sg1 = PrecacheModel("models/steroids!!!!/viewmodels/v_snip_g3sg1.mdl"),
    weapon_scout = PrecacheModel("models/steroids!!!!/viewmodels/v_snip_scout.mdl"),
    weapon_sg550 = PrecacheModel("models/steroids!!!!/viewmodels/v_snip_sg550.mdl"),
}

::defViewmodelNames <- {
    weapon_c4 = "models/steroids!!!!/viewmodelsdef/v_c4.mdl",
    weapon_flashbang = "models/steroids!!!!/viewmodelsdef/v_eq_flashbang.mdl",
    weapon_hegrenade = "models/steroids!!!!/viewmodelsdef/v_eq_fraggrenade.mdl",
    weapon_smokegrenade = "models/steroids!!!!/viewmodelsdef/v_eq_smokegrenade.mdl",
    weapon_knife = "models/steroids!!!!/viewmodelsdef/v_knife_t.mdl",
    weapon_m249 = "models/steroids!!!!/viewmodelsdef/v_mach_m249para.mdl",
    weapon_deagle = "models/steroids!!!!/viewmodelsdef/v_pist_deagle.mdl",
    weapon_elite = "models/steroids!!!!/viewmodelsdef/v_pist_elite.mdl",
    weapon_fiveseven = "models/steroids!!!!/viewmodelsdef/v_pist_fiveseven.mdl",
    weapon_glock = "models/steroids!!!!/viewmodelsdef/v_pist_glock18.mdl",
    weapon_p228 = "models/steroids!!!!/viewmodelsdef/v_pist_p228.mdl",
    weapon_usp = "models/steroids!!!!/viewmodelsdef/v_pist_usp.mdl",
    weapon_ak47 = "models/steroids!!!!/viewmodelsdef/v_rif_ak47.mdl",
    weapon_aug = "models/steroids!!!!/viewmodelsdef/v_rif_aug.mdl",
    weapon_famas = "models/steroids!!!!/viewmodelsdef/v_rif_famas.mdl",
    weapon_galil = "models/steroids!!!!/viewmodelsdef/v_rif_galil.mdl",
    weapon_m4a1 = "models/steroids!!!!/viewmodelsdef/v_rif_m4a1.mdl",
    weapon_sg552 = "models/steroids!!!!/viewmodelsdef/v_rif_sg552.mdl",
    weapon_m3 = "models/steroids!!!!/viewmodelsdef/v_shot_m3super90.mdl",
    weapon_xm1014 = "models/steroids!!!!/viewmodelsdef/v_shot_xm1014.mdl",
    weapon_mac10 = "models/steroids!!!!/viewmodelsdef/v_smg_mac10.mdl",
    weapon_mp5navy = "models/steroids!!!!/viewmodelsdef/v_smg_mp5.mdl",
    weapon_p90 = "models/steroids!!!!/viewmodelsdef/v_smg_p90.mdl",
    weapon_tmp = "models/steroids!!!!/viewmodelsdef/v_smg_tmp.mdl",
    weapon_ump45 = "models/steroids!!!!/viewmodelsdef/v_smg_ump45.mdl",
    weapon_awp = "models/steroids!!!!/viewmodelsdef/v_snip_awp.mdl",
    weapon_g3sg1 = "models/steroids!!!!/viewmodelsdef/v_snip_g3sg1.mdl",
    weapon_scout = "models/steroids!!!!/viewmodelsdef/v_snip_scout.mdl",
    weapon_sg550 = "models/steroids!!!!/viewmodelsdef/v_snip_sg550.mdl",
}
::custViewmodelNames <- {
    weapon_c4 = "models/steroids!!!!/viewmodels/v_c4.mdl",
    weapon_flashbang = "models/steroids!!!!/viewmodels/v_eq_flashbang.mdl",
    weapon_hegrenade = "models/steroids!!!!/viewmodels/v_eq_fraggrenade.mdl",
    weapon_smokegrenade = "models/steroids!!!!/viewmodels/v_eq_smokegrenade.mdl",
    weapon_knife = "models/steroids!!!!/viewmodels/v_knife_t.mdl",
    weapon_m249 = "models/steroids!!!!/viewmodels/v_mach_m249para.mdl",
    weapon_deagle = "models/steroids!!!!/viewmodels/v_pist_deagle.mdl",
    weapon_elite = "models/steroids!!!!/viewmodels/v_pist_elite.mdl",
    weapon_fiveseven = "models/steroids!!!!/viewmodels/v_pist_fiveseven.mdl",
    weapon_glock = "models/steroids!!!!/viewmodels/v_pist_glock18.mdl",
    weapon_p228 = "models/steroids!!!!/viewmodels/v_pist_p228.mdl",
    weapon_usp = "models/steroids!!!!/viewmodels/v_pist_usp.mdl",
    weapon_ak47 = "models/steroids!!!!/viewmodels/v_rif_ak47.mdl",
    weapon_aug = "models/steroids!!!!/viewmodels/v_rif_aug.mdl",
    weapon_famas = "models/steroids!!!!/viewmodels/v_rif_famas.mdl",
    weapon_galil = "models/steroids!!!!/viewmodels/v_rif_galil.mdl",
    weapon_m4a1 = "models/steroids!!!!/viewmodels/v_rif_m4a1.mdl",
    weapon_sg552 = "models/steroids!!!!/viewmodels/v_rif_sg552.mdl",
    weapon_m3 = "models/steroids!!!!/viewmodels/v_shot_m3super90.mdl",
    weapon_xm1014 = "models/steroids!!!!/viewmodels/v_shot_xm1014.mdl",
    weapon_mac10 = "models/steroids!!!!/viewmodels/v_smg_mac10.mdl",
    weapon_mp5navy = "models/steroids!!!!/viewmodels/v_smg_mp5.mdl",
    weapon_p90 = "models/steroids!!!!/viewmodels/v_smg_p90.mdl",
    weapon_tmp = "models/steroids!!!!/viewmodels/v_smg_tmp.mdl",
    weapon_ump45 = "models/steroids!!!!/viewmodels/v_smg_ump45.mdl",
    weapon_awp = "models/steroids!!!!/viewmodels/v_snip_awp.mdl",
    weapon_g3sg1 = "models/steroids!!!!/viewmodels/v_snip_g3sg1.mdl",
    weapon_scout = "models/steroids!!!!/viewmodels/v_snip_scout.mdl",
    weapon_sg550 = "models/steroids!!!!/viewmodels/v_snip_sg550.mdl",
}


worldspawn <- Entities.FindByClassname (null, "worldspawn");

::_ButtonMap<-{
    IN_ATTACK = 1,
    IN_JUMP = 2,
    IN_DUCK = 4,
    IN_FORWARD = 8,
    IN_BACK = 16,
    IN_USE = 32,
    IN_CANCEL = 64,
    IN_LEFT = 128,
    IN_RIGHT = 256,
    IN_MOVELEFT = 512,
    IN_MOVERIGHT = 1024,
    IN_ATTACK2 = 2048,
    IN_RUN = 4096,
    IN_RELOAD = 8192,
    IN_ALT1 = 16384,
    IN_ALT2 = 32768,
    IN_SCORE = 65536,
    IN_SPEED = 131072,
    IN_WALK = 262144,
    IN_ZOOM = 524288,
    IN_WEAPON1 = 1048576,
    IN_WEAPON2 = 2097152,
    IN_BULLRUSH = 4194304,
    IN_GRENADE1 = 8388608,
    IN_GRENADE2 = 16777216,
    IN_ATTACK3 = 33554432,
}
::_KeyMap<-{
    LMB = 1,
    RMB = 2048,
    SPACE = 2,
    W = 8,
    A = 512,
    S = 16,
    D = 1024,
    CTRL = 4,
    SHIFT = 131072,
    TAB = 65536,
    R = 8192,
    E = 32,
};
::GetKeysPressed<-function(handle)
{
	if(handle==null||!handle.IsValid())return {};
	local keyspressed = {};
    foreach (key,value in ::_KeyMap){
		keyspressed[key]<-(::NetProps.GetPropInt(handle,"m_nButtons") & value)!=0;}
    return keyspressed;
}
::IsUseKeyPressed<-function(handle)
{
    if(handle==null||!handle.IsValid())return {};
    return (::NetProps.GetPropInt(handle,"m_nButtons") & ::_KeyMap.E)!=0;
}
::IsRMBPressed<-function(handle)
{
    if(handle==null||!handle.IsValid())return {};
    return (::NetProps.GetPropInt(handle,"m_nButtons") & ::_KeyMap.RMB)!=0;
}
::IsWPressed<-function(handle)
{
    if(handle==null||!handle.IsValid())return {};
    return (::NetProps.GetPropInt(handle,"m_nButtons") & ::_KeyMap.W)!=0;
}
::IsSpacePressed<-function(handle)
{
    if(handle==null||!handle.IsValid())return {};
    return (::NetProps.GetPropInt(handle,"m_nButtons") & ::_KeyMap.SPACE)!=0;
}

function max(a, b) {
    return (a > b) ? a : b;
}
function min(a, b) {
    return (a < b) ? a : b;
}

::manager <- Entities.FindByName(null,"manager"); //::manager <- self;
::score2 <- Entities.FindByName(null,"score2");//

::GetPlayerName<-function(p){return NetProps.GetPropString(p,"m_szNetname");}
::GetPlayerSteamID<-function(p){return NetProps.GetPropString(p,"m_szNetworkIDString");}
::PlayerManager<-Entities.FindByClassname(null,"cs_player_manager")
::GetPlayerUserID<-function(p){return NetProps.GetPropIntArray(PlayerManager,"m_iUserID",p.entindex());}
::NormalizedSteamID<-function(id){      //steam_to_uid:((22521282*2)+1)  /  uid_to_steam:(45042565/2)
	local uid_id="";local uid_stage=0;  //     STEAM_0:1:22521282                    [U:1:45042565]
	if(id.find("[U")!=0&&id.find("STEAM_")!=0)return id;                       //returns '45042565'
	foreach(i,c in id){if(uid_stage>=2){if(c.tochar()=="]")break;
		uid_id += c.tochar();}if(c.tochar()==":")uid_stage++;}
	if(id.find("STEAM_")==0) return ((uid_id.tointeger()*2)+1).tostring();
	return uid_id;}
::MatchingSteamID<-function(id1,id2){
	try{
		//return ::NormalizedSteamID(id1)==::NormalizedSteamID(id2);		//OLD LOGIC, borked since some ID's are offset (???)
		
			//NEW LOGIC - i don't know what's what anymore
		local norm1 = ::NormalizedSteamID(id1);
		local norm2 = ::NormalizedSteamID(id2);
		local ofs1 = (norm1.tointeger() + 1).tostring()
		local ofs2 = (norm1.tointeger() - 1).tostring()
		local ofs3 = (norm1.tointeger() - 2).tostring()
		if(norm2 == norm1 || norm2 == ofs1 || norm2 == ofs2 || norm2 == ofs3)
			return true;
		return false;
	}catch(e){return false;}
}

::GetMagnitude<-function(v1){return sqrt((v1.x)*(v1.x)+(v1.y)*(v1.y)+(v1.z)*(v1.z));}
::GetDistance<-function(v1,v2){return sqrt((v1.x-v2.x)*(v1.x-v2.x)+(v1.y-v2.y)*(v1.y-v2.y)+(v1.z-v2.z)*(v1.z-v2.z));}
::DirToAngles<-function(dir){::manager.SetForwardVector(dir);return ::manager.GetAngles();}
::AnglesToDir<-function(angles){::manager.SetAngles(angles.x,angles.y,angles.z);return ::manager.GetForwardVector();}
::ScrambleArray <- function(arr)
{
	if(arr==null||arr.len()<=0)return [];
	local scrambled = false;
	local arr_scrambled = [];
	while(!scrambled)
	{
		local arrindex = RandomInt(0,arr.len()-1);
		arr_scrambled.push(arr[arrindex]);
		arr.remove(arrindex);
		if(arr.len()<=0)scrambled = true;
	}
	return arr_scrambled;
}

function ApplyFixedKnockback(push_scale = 50)
{
	// Check if item holder or person shooting the item is valid
	if (activator == null || caller == null)
		return;

    local knockback_target = caller;

	// Compute the direction vector from player to knockback_target
	local a = knockback_target.GetCenter();
	local b = activator.GetCenter();
	local dir = Vector(a.x - b.x, a.y - b.y, a.z - b.z);

	// Normalize the direction
	dir.Norm();

	// Scale appropiately to get the velocity
	local vel = Vector(push_scale * dir.x, push_scale * dir.y, push_scale * dir.z);

	// Apply onto the knockback_target
	knockback_target.__KeyValueFromVector("basevelocity", vel);
}

if (!("SoundManager" in getroottable()))
    ::SoundManager <- {}

::SoundManager.PlaySoundGlobal <- function(sound, volume = 1.0) {
    // Reason why it is being played twice is because custom sounds are quiet as fuck
    EmitSoundEx({ sound_name = sound, channel = 0, sound_level = 0, volume = volume })
    //EmitSoundEx({ sound_name = sound, channel = 0, sound_level = 0, volume = volume })
}

// These will play only on one client.
::SoundManager.PlaySoundClient <- function(sound, player, volume = 1.0) {
    // FIXED: Added commas to the table properties (best practice in Squirrel to prevent parser issues)
    EmitSoundEx({
        sound_name = sound,
        volume = volume,
        channel = 0,
        origin = player.GetOrigin(),
        filter_type = 4,
        entity = player
    })
    EmitSoundEx({
        sound_name = sound,
        volume = volume,
        channel = 0,
        origin = player.GetOrigin(),
        filter_type = 4,
        entity = player
    })
}

// Plays a sound on an origin point specified.
::SoundManager.PlaySoundOrigin <- function(sound, origin, sound_level = 85, volume = 1.0) {
    // FIXED: Changed 'vec' to 'origin' so it uses the correct parameter
    EmitSoundEx({ sound_name = sound, channel = 0, sound_level = sound_level, origin = origin, volume = volume })
    //EmitSoundEx({ sound_name = sound, channel = 0, sound_level = sound_level, origin = origin, volume = volume })
}

// Plays a sound on an entity.
::SoundManager.PlaySoundEntity <- function(sound, ent, sound_level = 85, volume = 1.0) {
    EmitSoundEx({ sound_name = sound, channel = 0, sound_level = sound_level, entity = ent, volume = volume })
    //EmitSoundEx({ sound_name = sound, channel = 0, sound_level = sound_level, entity = ent, volume = volume })
}

//this.ValidateScriptScope();
//local i = 0;
if(!("skyIdx" in this))// || ::i==null)
//if(!"roundnum" in this)
{
   ::roundnum <- 1;
   ::roundcount <- 0;
   //::skyIdx <- -1;
   //::skyIdx <- 1;
   ::skyIdx <- (::roundnum) % Skyboxes.len();
   ::music_factor <- [];//array(music_names.len(), music_names.len() / 2);
   ::music_pos <- 0;
   ::isScrambled <- false;
   //ScrambleMusic();
   /*
   music_names <- [
    "#steroids!!!!/music/Dog Days Are Over.mp3",
    "#steroids!!!!/music/Extreme Ways.mp3",
    "#steroids!!!!/music/Butterflies and Hurricanes.mp3",
    "#steroids!!!!/music/Lowly.mp3",
    "#steroids!!!!/music/I Am Electric.mp3",
    "#steroids!!!!/music/Back To Black.mp3",
    "#steroids!!!!/music/Gallow Dance.mp3",
    "#steroids!!!!/music/Dirty Diana.mp3",
    "#steroids!!!!/music/Free Bird.mp3",
    "#steroids!!!!/music/What is Love.mp3",
    "#steroids!!!!/music/Sinnerman.mp3",
    "#steroids!!!!/music/I Feel Good.mp3",
    "#steroids!!!!/music/White Wedding Pt1.mp3",
    "#steroids!!!!/music/Bad To The Bone.mp3",
    "#steroids!!!!/music/Cult of Personality.mp3",
    "#steroids!!!!/music/Welcome To The Jungle.mp3",
    "#steroids!!!!/music/Like A Prayer.mp3",


    ]
    */


    /*
    */
    music_entries <- [
        {
            NAME = "#steroids!!!!/music/Beauty Of Annihilation.mp3"
            DUR = 240
        },
        {
            NAME = "#steroids!!!!/music/Dog Days Are Over.mp3"
            DUR = 250
        },
        {
            NAME = "#steroids!!!!/music/Extreme Ways.mp3"
            DUR = 240
        },
        {
            NAME = "#steroids!!!!/music/Butterflies and Hurricanes.mp3"
            DUR = 240
        },
        {
            NAME = "#steroids!!!!/music/Lowly.mp3"
            DUR = 216
        },
        {
            NAME = "#steroids!!!!/music/I Am Electric.mp3"
            DUR = 182
        },
        {
            NAME = "#steroids!!!!/music/Back To Black.mp3"
            DUR = 241
        },
        {
            NAME = "#steroids!!!!/music/Gallow Dance.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Dirty Diana.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Free Bird.mp3"
            DUR = 156
        },
        {
            NAME = "#steroids!!!!/music/What is Love.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Sinnerman.mp3"
            DUR = 184
        },
        {
            NAME = "#steroids!!!!/music/I Feel Good.mp3"
            DUR = 166
        },
        {
            NAME = "#steroids!!!!/music/White Wedding Pt1.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Bad To The Bone.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Cult of Personality.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Welcome To The Jungle.mp3"
            DUR = 180
        },
        {
            NAME = "#steroids!!!!/music/Like A Prayer.mp3"
            DUR = 155
        },
        /*
        */


    ]

    ::zombie_skin_samples <- []

    //PrecacheSoundScript("Music.Precache");
    //PrecacheSoundScript("Music.Track");
    

    for(local sndIdx = 0; sndIdx < music_entries.len(); sndIdx++)
    {
        PrecacheSound(music_entries[sndIdx].NAME);
    }

    ::itemModeSample <- ::ScrambleArray([ 0,0,0,0,0,1,1,1,1,1,3,3 ]);
    ::itemModeIndex <- 0;
}
//else
{
    DevPrintL(entityTintVec[skyIdx]);
    

    /*
    for(local sk = 0; sk < Skyboxes.len(); sk++)
    {
        if(skyIdx != sk)
            EntFire(::sunNames[sk], "TurnOn");
        else
            EntFire(::sunNames[sk], "TurnOff");
    }
    */

    worldspawn.__KeyValueFromString("skyname",Skyboxes[skyIdx])
    EntFire(matLogicNames[skyIdx], "Enable");

    local lightState4 = true;
    local lightState6 = true;
    local lightState7 = true;
    local lightState9 = true;
    local lightState90 = true;
    local lightState10 = true;

    local randEnd = 2;


    local trg = RandomInt(0, randEnd);
    for(local pj = 0; pj < lightNames.len(); pj++)
    {
        local rnd = RandomInt(0, randEnd);

        //rnd = trg;

        if(SkyboxesTime[skyIdx] == "space" || SkyboxesTime[skyIdx] == "extinction")
            rnd = trg;

        if(rnd == trg)
        {
            EntFire(lightNames[pj], "TurnOff");
            
            if(lightNames[pj] == "light4")
            {
                lightState4 = false;
            }
            if(lightNames[pj] == "light6")
            {
                lightState6 = false;
            }
            if(lightNames[pj] == "light7")
            {
                lightState7 = false;
            }
            if(lightNames[pj] == "light9")
            {
                lightState9 = false;
            }
            if(lightNames[pj] == "light10")
            {
                lightState10 = false;
            }
            if(lightNames[pj] == "light90")
            {
                lightState90 = false;
            }
        }
    }

    


    if(lightState4 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room4", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room4", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room4", "Enable");
        }

        EntFire("light4", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room4", "Enable");
    }

    if(lightState6 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room6", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room6", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room6", "Enable");
        }

        EntFire("light6", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room6", "Enable");
    }

    if(lightState7 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room7", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room7", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room7", "Enable");
        }

        EntFire("light7", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room7", "Enable");
    }

    if(lightState9 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room9", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room9", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room9", "Enable");
        }

        EntFire("light9", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room9", "Enable");
    }

    if(lightState90 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room90", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room90", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room90", "Enable");
        }

        EntFire("light90", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room90", "Enable");
    }

    if(lightState10 == false)
    {
        if(SkyboxesTime[skyIdx] == "day")
        {
            EntFire("matlogic_day_room10", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "evening")
        {
            EntFire("matlogic_evening_room10", "Enable");
        }
        else if(SkyboxesTime[skyIdx] == "night" || SkyboxesTime[skyIdx] == "extinction" || SkyboxesTime[skyIdx] == "space")
        {
            EntFire("matlogic_night_room10", "Enable");
        }

        EntFire("light10", "TurnOff");
    }
    else
    {
        EntFire("matlogic_day_room10", "Enable");
    }

    {
        local item_shed = null;
        while (item_shed = Entities.FindByName(item_shed, "item_shed"))
        {
            item_shed.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local item_teleplatform = null;
        while (item_teleplatform = Entities.FindByName(item_teleplatform, "item_teleplatform"))
        {
            item_teleplatform.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local bird = null;
        while (bird = Entities.FindByName(bird, "bird"))
        {
            bird.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local rope = null;
        while (rope = Entities.FindByName(rope, "rope"))
        {
            rope.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local bunker_cage1 = null;
        while (bunker_cage1 = Entities.FindByName(bunker_cage1, "bunker_cage1"))
        {
            bunker_cage1.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local bunker_cage3 = null;
        while (bunker_cage3 = Entities.FindByName(bunker_cage3, "bunker_cage3"))
        {
            bunker_cage3.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }

        local health_powerup_prop = null;
        while (health_powerup_prop = Entities.FindByName(health_powerup_prop, "health_powerup_prop"))
        {
            health_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(health_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local ammo_powerup_prop = null;
        while (ammo_powerup_prop = Entities.FindByName(ammo_powerup_prop, "ammo_powerup_prop"))
        {
            ammo_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(ammo_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local shield_powerup_prop = null;
        while (shield_powerup_prop = Entities.FindByName(shield_powerup_prop, "shield_powerup_prop"))
        {
            shield_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(shield_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local chicken_powerup_prop = null;
        while (chicken_powerup_prop = Entities.FindByName(chicken_powerup_prop, "chicken_powerup_prop"))
        {
            chicken_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(chicken_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local human_unkown_powerup_prop = null;
        while (human_unkown_powerup_prop = Entities.FindByName(human_unkown_powerup_prop, "human_unkown_powerup_prop"))
        {
            human_unkown_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(human_unkown_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }

        local jumper_powerup_prop = null;
        while (jumper_powerup_prop = Entities.FindByName(jumper_powerup_prop, "jumper_powerup_prop"))
        {
            jumper_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(jumper_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local vomit_powerup_prop = null;
        while (vomit_powerup_prop = Entities.FindByName(vomit_powerup_prop, "vomit_powerup_prop"))
        {
            vomit_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(vomit_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local farter_powerup_prop = null;
        while (farter_powerup_prop = Entities.FindByName(farter_powerup_prop, "farter_powerup_prop"))
        {
            farter_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(farter_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local charger_powerup_prop = null;
        while (charger_powerup_prop = Entities.FindByName(charger_powerup_prop, "charger_powerup_prop"))
        {
            charger_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(charger_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }
        local zombie_unkown_powerup_prop = null;
        while (zombie_unkown_powerup_prop = Entities.FindByName(zombie_unkown_powerup_prop, "zombie_unkown_powerup_prop"))
        {
            zombie_unkown_powerup_prop.__KeyValueFromString("rendercolor", entityTints[skyIdx]);

            ::NetProps.SetPropBool(zombie_unkown_powerup_prop,"m_bForcePurgeFixedupStrings",true);
        }

        local glass_window = null;
        while (glass_window = Entities.FindByName(glass_window, "glass_window"))
        {
            glass_window.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
        }
    }

    EntFire("entity_lighting_trigger", "Enable");

    
}



if(!("_joined_buffer" in this))::_joined_buffer <- {};
function CollectEventsInScope(events)
{
	local events_id = UniqueString()
	getroottable()[events_id] <- events
	local events_table = getroottable()[events_id]
	local Instance = ::manager
	foreach (name, callback in events) 
	{
		if(name.find("_")==0)continue;
		//local callback_binded = callback.bindenv(this) 
		local callback_binded = callback.bindenv(events) 
		events_table[name] = @(params) Instance.IsValid() ? callback_binded(params) : delete getroottable()[events_id]
	}
	__CollectGameEventCallbacks(events_table)	
}

if(!("player_data_bank" in this))::player_data_bank <- [];

if(!("player_scores" in this))::player_scores <- {};



/*
function GetPlayerScore(player)
{
    if(!player)return null;
    local steamID = ::GetPlayerSteamID(player);

    DevPrintL("steamID : " + steamID);

    local score = 0;

    if(steamID in ::player_scores)
    {
        score = ::player_scores[steamID];
    }
    else
    {
        ::player_scores[steamID] <- score;
    }

    return score;
}
function SetPlayerScore(player, score)
{
    if(!player)return null;
    local steamID = ::GetPlayerSteamID(player);

    DevPrintL("steamID : " + steamID);

    if(steamID in ::player_scores)
    {
        ::player_scores[steamID] = score;
    }
    else
    {
        ::player_scores[steamID] <- score;
    }
}

function AddPlayerScore(player, score)
{
    local score_tot = GetPlayerScore(player);
    score_tot += score;
    SetPlayerScore(player, score_tot);
}

function GetPlayerDataTable(player)
{
    if(!player)return null;
    local steamID = ::GetPlayerSteamID(player);

    for(local x = 0; x < ::player_data_bank.len(); x++)
    {
        if(::player_data_bank[x].steamid == steamID)
        {
            return ::player_data_bank[x];
        }
    }

    local data = {
        steamid = steamID,
        score = 0
    };

    ::player_data_bank.append(data)

    return data;
}
function SetPlayerDataTable(data)
{
    if(!data) return;
    local steamID = data.steamid;

    for(local x = 0; x < ::player_data_bank.len(); x++)
    {
        if(::player_data_bank[x].steamid == steamID)
        {
            ::player_data_bank[x] = data;
            return;
        }
    }

    ::player_data_bank.append(data)
    return;
}

function ReapplyScore2(player)
{
    if(!player)return 0;
    if(!player.IsValid())return 0;

    local data = GetPlayerDataTable(player);
    local net_score = NetProps.GetPropInt(player, "m_iFrags");

    if(net_score < data.score)
    {
        local gsc = Entities.CreateByClassname("game_score");
        gsc.__KeyValueFromInt("points",player.GetScriptScope().score);
        EntFireByHandle(gsc,"ApplyScore","",0.00,player,null);

        local gsc2 = Entities.CreateByClassname("game_score");
        gsc2.__KeyValueFromInt("points",-net_score);
        EntFireByHandle(gsc2,"ApplyScore","",0.00,player,null);

        EntFireByHandle(gsc,"Kill","",10.00,null,null);
        EntFireByHandle(gsc2,"Kill","",10.00,null,null);
    }
    else
    {
        data.score = net_score;
        
        SetPlayerDataTable(data);
    }

    return data.score;
}
function ReapplyScore(player)
{
    if(!player)return 0;
    if(!player.IsValid())return 0;

    //local data = GetPlayerDataTable(player);
    local score = GetPlayerScore(player);
    local net_score = NetProps.GetPropInt(player, "m_iFrags");

    if(net_score < score)
    {
        local gsc = Entities.CreateByClassname("game_score");
        gsc.__KeyValueFromInt("points",player.GetScriptScope().score);
        EntFireByHandle(gsc,"ApplyScore","",0.00,player,null);

        local gsc2 = Entities.CreateByClassname("game_score");
        gsc2.__KeyValueFromInt("points",-net_score);
        EntFireByHandle(gsc2,"ApplyScore","",0.00,player,null);

        EntFireByHandle(gsc,"Kill","",10.00,null,null);
        EntFireByHandle(gsc2,"Kill","",10.00,null,null);
    }
    else
    {
        score = net_score;
        
        //SetPlayerDataTable(data);
        SetPlayerScore(player, score);
    }

    return score;
}
function ReapplyPlayerScores()
{
    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        ReapplyScore(player);
    }
}
*/

function SpawnAndAttachProp()
{
    local player = activator;
    player.ValidateScriptScope();

    if(!("propcap" in player.GetScriptScope()))
    {
        local orgn = player.GetOrigin();
        local ang = player.GetAbsAngles();
        
        player.GetScriptScope().propcap <- SpawnEntityFromTable("prop_dynamic_override", 
        {
            model = "models/props/cs_office/cardboard_box02.mdl",
            origin = Vector(orgn.x, orgn.y, orgn.z + 130),
            angles = QAngle(0, 0, 0),
            solid = 0
            //targetname = "scripted_prop"
        })

        NetProps.SetPropBool(player.GetScriptScope().propcap, "m_bForcePurgeFixedupStrings", true);

        player.GetScriptScope().propcap.AcceptInput("SetParent", "!activator", player, null);
        //player.GetScriptScope().propcap.AcceptInput("SetParentAttachment", "forward", null, null);

        //EntFireByHandle(player.GetScriptScope().propcap,"SetParent","!activator",0.00,player,null);
    }
}

::item_holsters <- [
    "holster1",
    "holster2",
    "holster3",
    "holster4",
    "holster5",
    "holster6",
    "holster7",
    "holster8",
    "holster9",
]



function RecordZombieSkin()
{
    local player = activator;

    player.ValidateScriptScope();

    if(!player) return;
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;
    //if(!player.GetScriptScope().first_infector) return;

    //DevPrintL(player.GetScriptScope().first_infector);
    if(!IsMotherZM(player)) return;

    DevPrintL("ZM skin recorded")

    if(::zombie_skin_samples.len() < 16)
    {
        ::zombie_skin_samples.push(player.GetModelName());
    }
    else
    {
        local idx = RandomInt(0, ::zombie_skin_samples.len() - 1);

        ::zombie_skin_samples[idx] = player.GetModelName();
    }

    DevPrintL("skin count : " + ::zombie_skin_samples.len().tostring());
}
function RecordZombieSkinLoop()
{

    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        if(player.GetTeam() == 2)
        {
            EntFire("manager","RunScriptCode","RecordZombieSkin();", 1.0, player);
        }
    }

    DevPrintL("ZM skin recorder Loooooop")

    EntFire("manager","RunScriptCode","RecordZombieSkinLoop();", 30.0, null);
}
RecordZombieSkinLoop();

/*
*/
function HideHUDs()
{
    DevPrintL("HideHUD Loooooop")

    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        //::NetProps.SetPropFloat(player,"m_flFlashDuration",1000);
        //::NetProps.SetPropFloat(player,"m_flFlashMaxAlpha",0.5);
        
        NetProps.SetPropInt(player, "m_Local.m_iHideHUD", NetProps.GetPropInt(player, "m_Local.m_iHideHUD") | 1 | 1 << 4);
    }

    EntFire("manager","RunScriptCode","HideHUDs();", 1.0, null);
}
//HideHUDs();

if(!("RadarQueue" in this)) 
{
    DevPrintL("New Radar Queue");
    ::RadarQueue <- []
}
function HidePlayerRadars()
{
    //DevPrintL("HideHUD Loooooop");
    //DevPrintL(RadarQueue.len().tostring());

    for(local x = 0; x < ::RadarQueue.len(); x++)
    {
        DevPrintL("Radar hidden");
        //NetProps.SetPropInt(::RadarQueue[x], "m_Local.m_iHideHUD", NetProps.GetPropInt(::RadarQueue[x], "m_Local.m_iHideHUD") | 1 | 1 << 4);

        ::NetProps.SetPropFloat(::RadarQueue[x],"m_flFlashDuration",1000);
        ::NetProps.SetPropFloat(::RadarQueue[x],"m_flFlashMaxAlpha",0.5);
    }

    
    if(::RadarQueue.len())::RadarQueue.clear();

    EntFire("manager","RunScriptCode","HidePlayerRadars();", 1.0, null);
}
//HidePlayerRadars();


function HidePlayerRadar(count = 10)
{
    DevPrintL("HideHUD Loooooop");

    local player = activator;
    if(!player) return;
    if(!player.IsValid() || !player.IsPlayer()) return;

    ::NetProps.SetPropFloat(player,"m_flFlashDuration",1000);
    ::NetProps.SetPropFloat(player,"m_flFlashMaxAlpha",0.5);

    count += -1;

    if(count > 0) EntFire("manager","RunScriptCode","HidePlayerRadar(" + count.tostring() + ");", 0.5, player);
}

function FixBlackProps2()
{
    local prop = null;
    // Loop through all dynamic props (change to "prop_physics" if needed)
    while (prop = Entities.FindByClassname(prop, "prop_physics"))
    {
        if (prop.IsValid())
        {
            // Read current network render color
            local clr = NetProps.GetPropInt(prop, "m_clrRender");
            
            // Slightly nudge the color bitmask to force a rendering state refresh
            NetProps.SetPropInt(prop, "m_clrRender", clr + 1);
            NetProps.SetPropInt(prop, "m_clrRender", clr);
        }
    }
}
function FixBlackProps()
{
    local prop = null;
    // Loop through all dynamic props (change to "prop_physics" if needed)
    while (prop = Entities.FindByClassname(prop, "prop_physics"))
    {
        if (prop.IsValid())
        {
            EntFireByHandle(prop, "Wake", "", 0.0, null, null);

            /*
            */
            local orig = prop.GetOrigin();
            orig.z += 4;
            prop.SetAbsOrigin(orig);
        }
    }
}

function DoBirdTrigger()
{
    if(!activator) return;
    if(!activator.IsValid()) return;
    if(!activator.IsPlayer()) return;

    local player = activator;

    if(player.GetScriptScope().level >= 200)
    {
        EntFire("bird_train", "SetSpeed", "300");
    }
}

//need motherzm logic!!!!!!!!!!!!!!
//is_mother_zm
::mother_zm_spawned <- false;

function Add100Points()
{
    if(!activator) return;
    if(!::DevMode) return;

    local player = activator;

    //if(!("level" in player.GetScriptScope())) player.GetScriptScope().level <- 0;

    player.GetScriptScope().level += 100;

    SaveLevel(player);

    //::player_frags[steamID] = player.GetScriptScope().level;
    //NetProps.SetPropInt(player, "m_iFrags", player.GetScriptScope().level);

    //local scorer = Entities.CreateByClassname("game_score");

    //scorer.__KeyValueFromInt("points",100);

    //EntFireByHandle(scorer,"ApplyScore","",0.00,player,null);
}


function StopMusic(count = -1000)
{
    DevPrintL("music stopped")

    //local amb_mus = Entities.FindByName(null, "ambient_music");
    //DevPrintL("Sound Level : " + NetProps.GetPropInt(amb_mus, "m_iSoundLevel"));

    if(!::is_music_playing && count == -1000) 
        return;
    else 
        ::is_music_playing = false;

    if(count == -1000) count = 10;

    EntFire("ambient_music", "Volume", count.tostring());

    count += -1;

    if(count >= 1)
    {
        EntFire("manager", "RunScriptCode", "StopMusic(" + count.tostring() + ");", 0.5);
    }
    /*
    else
    {
        ::is_music_playing = false;
    }
    */
}
//
function AdvanceRound()
{
    DevPrintL("Round won");

    //EntFireByHandle(::serverEnt,"Command", "zr_respawn 0", 0.00, null, null);

    local ct_scorer = Entities.CreateByClassname("game_score");

    //if(!("level" in player.GetScriptScope())) player.GetScriptScope().level <- 0;

    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        if(player.IsAlive() && player.GetTeam() == 3)
        {        
            if(::SkyboxesTime[::skyIdx] == "extinction")
            {
                player.GetScriptScope().level += 200;
            }
            else
            {
                player.GetScriptScope().level += 100;
            }

            //NetProps.SetPropInt(player, "m_iFrags", player.GetScriptScope().level);

            SaveLevel(player)
        }
    }

    

    /*

    

    if(ct_scorer)
    {
        if(::SkyboxesTime[::skyIdx] == "extinction")
        {
            ct_scorer.__KeyValueFromInt("points", 200);
            player.GetScriptScope().level += 200;
        }
        else
        {
            ct_scorer.__KeyValueFromInt("points",100);
            player.GetScriptScope().level += 100;
        }

        EntFire("score_trigger", "Enable");  
    }



    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        if(NetProps.GetPropInt(player, "m_lifeState") == 0)
        {
            //DevPrintL("health : " + player.GetHealth());
            player.ValidateScriptScope();

            if(player.GetTeam() == 3)
            {
                EntFireByHandle(ct_scorer,"ApplyScore","",0.00,player,null);
            }
        }
    }

    EntFireByHandle(ct_scorer,"Kill","",10.00,null,null);
    */

    ::roundnum++;
    ::skyIdx = (::roundnum) % Skyboxes.len();

    DevPrintL("Round num : " + ::roundnum.tostring());
    //::skyIdx = (::roundnum) % Skyboxes.len();

    EntFire("manager", "RunScriptCode", "StopMusic()", 0, null);
    //EntFireByHandle(::serverEnt,"Command", "endround", 5.00, null, null);
}

function KillThink(ent)
{
    NetProps.SetPropString(ent, "m_iszScriptThinkFunction", "");
}

/*
*/
function DectectDoorUse()
{
    DevPrintL("Door Used");

    local player = activator;
    if(!player) return;
    //if(!caller) return;
    if(!player.IsValid() || !player.IsPlayer()) return;

    player.ValidateScriptScope();

    if(!("use_freeze" in player.GetScriptScope())) player.GetScriptScope().use_freeze <- 0;

    player.GetScriptScope().use_freeze += 1;

    EntFire("manager", "RunScriptCode", "activator.GetScriptScope().use_freeze += -1;", 0.5, player);

    local door = Entities.FindByClassnameNearest("prop_door_rotating", player.GetOrigin(), 300);

    DevPrintL("dorrs unlocked : " + ::doors_unlocked.tostring());
    if(::doors_unlocked && door)
    {
        EntFireByHandle(door, "Unlock", "", 0.00, null, null);
        EntFireByHandle(door, "Open", "", 0.10, null, null);

        DevPrintL(door.tostring());
    }
}
function UnlockDoors()
{
    DevPrintL("Doors Unlocked")
    ::doors_unlocked = true;
}
function DectectPlayerUse()
{
    DevPrintL(activator.tostring() + " used entity");
    //DevPrintL(activator.tostring() + " used " + caller.tostring());

    local player = activator;
    if(!player) return;
    //if(!caller) return;
    if(!player.IsValid() || !player.IsPlayer()) return;

    player.ValidateScriptScope();

    if(!("use_freeze" in player.GetScriptScope())) player.GetScriptScope().use_freeze <- 0;

    player.GetScriptScope().use_freeze += 1;

    EntFire("manager", "RunScriptCode", "activator.GetScriptScope().use_freeze += -1;", 0.5, player);
}
function ResetPlayer(player)
{
    player.ValidateScriptScope();

    if(player.GetTeam() == 3 && "lastctskin" in player.GetScriptScope())
    {
        player.SetModel(player.GetScriptScope().lastctskin);
    }

    ::NetProps.SetPropFloat(player,"m_flFlashDuration",1000);
    ::NetProps.SetPropFloat(player,"m_flFlashMaxAlpha",0.5);
}
function ResetPlayerLoop()
{
    DevPrintL("Reset Loooooop")

    for(local player;player=Entities.FindByClassname(player,"player");)
    {
        ResetPlayer(player);
    }

    EntFire("manager","RunScriptCode","ResetPlayerLoop();", 15.0, null);
}
//ResetPlayerLoop();

function PlayerThink()
{
    self.ValidateScriptScope();

    if(self.GetTeam() == 3 && "lastctskin" in self.GetScriptScope())
    {
        self.SetModel(self.GetScriptScope().lastctskin);
    }

    ::NetProps.SetPropFloat(self,"m_flFlashDuration",1000);
    ::NetProps.SetPropFloat(self,"m_flFlashMaxAlpha",0.5);

    return 5;
}

function LoadLevel(player)
{
    if(!player) return;
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    local steamID = ::GetPlayerSteamID(player);

    DevPrintL("Player Steam : " + steamID);
    DevPrintL("FragList : " + ::player_frags.tostring());

    player.GetScriptScope().level <- 0;

    if(!(steamID in ::player_frags))
    {
        ::player_frags[steamID] <- player.GetScriptScope().level;
    }
    else
    {
        player.GetScriptScope().level <- ::player_frags[steamID];
    }

    NetProps.SetPropInt(player, "m_iFrags", player.GetScriptScope().level);
}
function SaveLevel(player)
{
    if(!player) return;
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    local steamID = ::GetPlayerSteamID(player);

    ::player_frags[steamID] <- player.GetScriptScope().level;

    NetProps.SetPropInt(player, "m_iFrags", player.GetScriptScope().level);
}

::doors_unlocked <- false;
::is_round_active <- false;
//::credits <- false;

if(!("player_frags" in this)) ::player_frags <- {};

::infectTreshold <- 85;
//::infectTreshold <- 5;

if(!("last_item_mode" in this)) ::last_item_mode <- "";

function SpawnItems()
{
    local scrambledHolsters = ::ScrambleArray(::item_holsters);
        
    /*
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[0]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[1]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[2]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[3]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[4]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[5]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[6]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[7]), ::item_list[4]);
    CreateCtItem(Entities.FindByName(null,scrambledHolsters[8]), ::item_list[4]);
    */


    
    ::itemModeIndex = (::itemModeIndex + 1) % ::itemModeSample.len();
    DevPrintL("item mode - " + itemModeIndex.tostring());

    local itemModeType = ::itemModeSample[::itemModeIndex];

    if(itemModeType == 3)
    {
        itemModeType = RandomInt(0, 2);
    }

    //no sparce items allowed in extinction stage
    while(::SkyboxesTime[::skyIdx] == "extinction" && itemModeType == 2)
    {
        itemModeType = RandomInt(0, 1);
    }


    if(itemModeType == 0)
    {
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[0]), ::item_list[0]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[1]), ::item_list[1]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[2]), ::item_list[2]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[3]), ::item_list[3]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[4]), ::item_list[4]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[5]), ::item_list[5]);
        //CreateCtItem(Entities.FindByName(null,scrambledHolsters[6]), ::item_list[6]);
        ::ServerSay("item mode - regular", 2.00);
    }
    else if(itemModeType == 1)
    {
        local itemIdx = RandomInt(0, ::item_list.len() - 1);


        //no lamp mode unless in extinction stage 
        while(
            (::item_list[itemIdx].NAME == "Lantern" && ::SkyboxesTime[::skyIdx] != "extinction")
        || (::last_item_mode == ::item_list[itemIdx].NAME))
        {
            itemIdx = RandomInt(0, ::item_list.len() - 1);
        }

        ::last_item_mode = ::item_list[itemIdx].NAME;


        //local itemIdx = RandomInt(0, ::item_list.len() - 2);//!!!!!!!!!!!!!!!!!!!!

        CreateCtItem(Entities.FindByName(null,scrambledHolsters[0]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[1]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[2]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[3]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[4]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[5]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[6]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[7]), ::item_list[itemIdx]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[8]), ::item_list[itemIdx]);

        //if(itemIdx == )
        //::ServerSay("item mode - " + ::item_list[itemIdx].MODE_NAME, 2.00);
        ::ServerSay("item mode - " + ::item_list[itemIdx].MODE_NAME, 2.00);
    }
    else
    {
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[0]), ::item_list[RandomInt(0, ::item_list.len() - 1)]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[1]), ::item_list[RandomInt(0, ::item_list.len() - 1)]);
        CreateCtItem(Entities.FindByName(null,scrambledHolsters[3]), ::item_list[RandomInt(0, ::item_list.len() - 1)]);

        ::ServerSay("item mode - lite", 2.00);
    }
}

CollectEventsInScope
({
	OnGameEvent_round_start = function(data) 
	{
        ::is_round_active = true;
        ::roundcount += 1;
        
        

        //if(!::credits)
        {
            ::ServerSay("Remixed by Worororororororo", 10.00);
            //::ServerWhisper("Remixed by Worororororororo", 10.00);
            //::credits = true;
        }

        EntFire("manager", "RunScriptCode", "::doors_unlocked = true;", 110.0, null);

        //prop_door_rotating

        /*
        for(local door; door = Entities.FindByClassname(door, "prop_door_rotating");)
        {
            door.ValidateScriptScope();

            door.ConnectOutput("OnPlayerUse", "DectectPlayerUse");
        }
        for(local butt; butt = Entities.FindByClassname(butt, "func_button");)
        {
            butt.ValidateScriptScope();

            butt.ConnectOutput("OnPressed", "DectectPlayerUse");
            butt.ConnectOutput("OnUseLocked", "DectectPlayerUse");
        }
        */

        {
            EntFireByHandle(::serverEnt,"Command", "mp_roundtime 5", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "mp_freezetime 0", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "sv_airaccelerate 150", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "sv_enablebunnyhopping 1", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "mp_flashlight 0", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_infect_mzombie_ratio 15", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_infect_spawntime_max 10", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_infect_spawntime_min 9.5", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_zspawn_timelimit_time 10", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_infect_mzombie_respawn 0", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_roundend_zombies_win 0", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_class_modify humans immunity_mode infect", 0.00, null, null);
            //EntFireByHandle(::serverEnt,"Command", "zr_class_modify humans immunity_amount 1", 0.00, null, null);
            //EntFireByHandle(::serverEnt,"Command", "zr_class_modify humans immunity_amount 99", 0.00, null, null);
            //EntFireByHandle(::serverEnt,"Command", "zr_class_modify humans immunity_amount 200", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_class_modify humans immunity_amount " + ::infectTreshold.tostring(), 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_weapons_infect_removeknife 0", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_infect_weapons_drop 1", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_respawn 1", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_respawn_delay 3", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_respawn_team_zombie 1", 0.00, null, null);
            EntFireByHandle(::serverEnt,"Command", "zr_respawn_team_zombie_world 1", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_roundend_balance_teams 0", 0.00, null, null);

            EntFireByHandle(::serverEnt,"Command", "zr_respawn 0", 217.00, null, null);
        }   

		DevPrintL("ROUND START : " + ::roundnum);   

        local ambient_music = Entities.FindByName(null, "ambient_music");
        NetProps.SetPropInt(ambient_music, "m_iSoundLevel", 10);

        //DevPrintL(ambient_music);
        //DevPrintL(NetProps.GetPropInt(ambient_music, "m_iSoundLevel"));

        //EntFire("ambient_music", "Volume", " 10");

        //SetupMusic();   

        if(SkyboxesTime[::skyIdx] == "extinction")
            EntFire("bird_trigger", "Disable");
        else
            EntFire("bird_trigger", "Enable");  

        //printl("bank size : " + ::player_data_bank.len());

        //ReapplyPlayerScores();
        

        ::mother_zm_spawned = false;

        EntFire("manager", "RunScriptCode", "SpawnItems();", 0.3, null);
        //SpawnItems()

        

        //EntFire("manager", "RunScriptCode", "FixBlackProps()", 2.0, null);
        //EntFire("manager", "RunScriptCode", "ResetPropLighting()", 1.0, null);
        //ResetPropLighting
	}

    OnGameEvent_round_end = function(data) 
	{
        EntFire("manager", "RunScriptCode", "StopMusic()", 0, null);
        
        

        DevPrintL("Round Num : " + ::roundnum.tostring());
        
        ::is_round_active = false;
        local winnerTeamID = data.winner;

		DevPrintL("ROUND END ");

        for(local pj = 0; pj < lightNames.len(); pj++)
        {
            EntFire(lightNames[pj], "TurnOn");
        }

        //StopMusic();
        

        /*
        for(local itemIdx; itemIdx < ::item_entities.len(); itemIdx++)
        {
            if(!item) continue;
            if(!item.IsValid()) continue;

            local item = ::item_entities[itemIdx];
            DevPrintL(item.tostring() + " killed");

            item.ValidateScriptScope();
            item.GetScriptScope().shouldkill = true;
        }

        for(local weapon;weapon=Entities.FindByClassname(weapon,::ct_item_class);)
        {
            DevPrintL("Think Killed");
            KillThink(weapon);
        }
        for(local knife;knife=Entities.FindByClassname(knife,"weapon_knife");)
        {
            KillThink(knife);
        }
        */

        /*
        local ambient_music = null;
        while (ambient_music = Entities.FindByName(ambient_music, "ambient_music"))
        {
            ambient_music.__KeyValueFromString("message", music_names[::music_pos]);

            EntFireByHandle(ambient_music, "Stopsound", "", 0, null, null );
        }
        */

        /*
        if(winnerTeamID == 3)
        {
            ::roundnum++;
            ::skyIdx = (::roundnum) % Skyboxes.len();
        }

        local extBonus = 1.0;
        if(::SkyboxesTime[::skyIdx] == "extinction") extBonus = 2.0;


        local ct_scorer = Entities.CreateByClassname("game_score");
        ct_scorer.__KeyValueFromInt("points",::HumanWinScore * extBonus);
        local zm_scorer = Entities.CreateByClassname("game_score");
        zm_scorer.__KeyValueFromInt("points",::ZombieWinScore);

        for(local player;player=Entities.FindByClassname(player,"player");)
        {
            if(NetProps.GetPropInt(player, "m_lifeState") == 0)
            {
                DevPrintL("health : " + player.GetHealth());
                player.ValidateScriptScope();

                if(player.GetTeam() == winnerTeamID)
                {
                    if(winnerTeamID == 2)
                    {
                        EntFireByHandle(zm_scorer,"ApplyScore","",0.00,player,null);
                    }
                    else if(winnerTeamID == 3)
                    {
                        EntFireByHandle(ct_scorer,"ApplyScore","",0.00,player,null);
                    }
                }
            }
        }

        EntFireByHandle(zm_scorer,"Kill","",10.00,null,null);
        EntFireByHandle(ct_scorer,"Kill","",10.00,null,null);

        */

        //ReapplyPlayerScores();
	}

    OnGameEvent_player_connect = function(data) 
	{
        // 'networkid' contains the SteamID in STEAM_X:Y:Z format
        local steamID = data.networkid;
        local playerName = data.name;
        local userID = data.userid;

        DevPrintL("Player " + playerName + " connected with SteamID: " + steamID);

        //local player = GetPlayerFromUserID(data.userid);

        
        //LoadLevel(player);
    }


	OnGameEvent_player_spawn = function(data) 
	{

        if(!(data.userid in ::_joined_buffer))
        {
            ::_joined_buffer[data.userid] <- true;
        }

        local player = GetPlayerFromUserID(data.userid);

        local playerName = ::GetPlayerName(player);

        if(playerName == "Wororororororo")
        {
            ::DevPlayer = player;
            DevPrintL("Dev Player Found");
        }

        //NetProps.SetPropInt(player, "m_ArmorValue", 1900);
        //NetProps.SetPropInt(player, "m_ArmorValue", 127);



        player.ValidateScriptScope();
        player.GetScriptScope().speed_mult <- 1.0;
        player.GetScriptScope().grav_mult <- 1.0;
        player.GetScriptScope().color_tint <- Vector(255, 255, 255);
        player.GetScriptScope().knife_damage <- 55;
        player.GetScriptScope().powerup <- "";
        player.GetScriptScope().isimposter <- false;
        player.__KeyValueFromFloat("modelscale", 1.0);
        player.SetHealth(100);
        player.GetScriptScope().killer <- null;

        player.GetScriptScope().use_freeze <- 0;

        player.GetScriptScope()["Thinker"] <- function ()
        {
            //if(self.IsValid() && self.IsAlive())
            {
                self.ValidateScriptScope();

                if(self.GetTeam() == 3 && "lastctskin" in self.GetScriptScope())
                {
                    self.SetModel(self.GetScriptScope().lastctskin);
                }

                ::NetProps.SetPropFloat(self,"m_flFlashDuration",1000);
                ::NetProps.SetPropFloat(self,"m_flFlashMaxAlpha",0.5);

                if(player.GetScriptScope().tintcol)
                {
                    EntFireByHandle(player, "Color", player.GetScriptScope().tintcol, 0, null, null);
                }
                else if(!player.GetScriptScope().isIndoors)
                {
                    EntFireByHandle(player, "Color", playerTints[::skyIdx], 0, null, null);
                }
                else
                {
                    EntFireByHandle(player, "Color", "255 255 255 255", 0, null, null);
                }
            }

            DevPrintL("Player Think : " + ::GetPlayerName(self));
            
            return 5;
        }
        //player.GetScriptScope().Thinker();
        AddThinkToEnt(player, "Thinker");

        LoadLevel(player);
        {
            //if(!("level" in player.GetScriptScope())) player.GetScriptScope().level <- 0;

            //DevPrintL("Player : " + player.tostring() + " at level " + player.GetScriptScope().level.tostring());

            //NetProps.SetPropInt(player, "m_iFrags", player.GetScriptScope().level);
        }


        ::RadarQueue.append(player);
        DevPrintL("player added to radar queue : " + ::RadarQueue.len().tostring());


        /*
        if("not_first_round" in player.GetScriptScope())
        {
            DevPrintL("not first round");
            ::NetProps.SetPropFloat(player,"m_flFlashDuration",1000);
            ::NetProps.SetPropFloat(player,"m_flFlashMaxAlpha",0.5);    
        }
        else
        {
            EntFire("manager", "RunScriptCode", "::NetProps.SetPropFloat(activator,\"m_flFlashDuration\",1000);", 2.00, player);
            EntFire("manager", "RunScriptCode", "::NetProps.SetPropFloat(activator,\"m_flFlashMaxAlpha\",0.5);", 2.00, player);
        }
        */


        //EntFire("manager", "RunScriptCode", "NetProps.SetPropInt(activator, \"m_Local.m_iHideHUD\", NetProps.GetPropInt(activator, \"m_Local.m_iHideHUD\") | 1 | 1 << 4);", 2.00, player);

        //::NetProps.SetPropFloat(player,"m_flFlashDuration",1000);
        //::NetProps.SetPropFloat(player,"m_flFlashMaxAlpha",0.5);

        //EntFire("manager", "RunScriptCode", "HidePlayerRadar();", 0.00, player);
        //HidePlayerRadar

        //DevPrintL("Flash Dur : " + ::NetProps.GetPropFloat(player,"m_flFlashDuration").tostring());

        player.GetScriptScope().InputPlayerUse <- function()
        {
            DevPrintL("Player Use")
        }

        //player.SetScriptOverlayMaterial("");
        
        player.SetScriptOverlayMaterial("effects/combine_binocoverlay");
        player.SetScriptOverlayMaterial("");
        //EntFire("client","Command","r_screenoverlay XXX_NULL_XXX", 0.0, player);

        player.SetGravity(1.0);


		DevPrintL("Player Spawned, teeam : " + player.GetTeam().tostring());




        ///////////////////////////////////////////////////////////////////
        //tiny player mode!!!!!!!!!!!!!!!!!
        ///////////////////////////////////////////////////////////////////
        if(false)
        {
            EntFireByHandle(player, "SetModelScale", "0.5", 0.00, null, null);
            NetProps.SetPropVector(player, "m_vecViewOffset", Vector(0, 0, 500));

            //disable duck
            local current_disabled = NetProps.GetPropInt(player, "m_afButtonDisabled");
            NetProps.SetPropInt(player, "m_afButtonDisabled", current_disabled | IN_DUCK);

            //enable duck
            //local current_disabled = NetProps.GetPropInt(player, "m_afButtonDisabled");
            //NetProps.SetPropInt(player, "m_afButtonDisabled", current_disabled & (~IN_DUCK));
        }


        


        //player.__KeyValueFromFloat("modelscale", 2.5);
        //player.SetViewOffset(Vector(50,0,0));
        //
        //EntFire("client","Command","r_nearz 1", 0.00, player);

        //player.GetScriptScope().score <- ReapplyScore(player);

        player.GetScriptScope().first_infector <- null;
        player.GetScriptScope().death_count <- 0;
        player.GetScriptScope().is_mother_zm <- false;

        if(player.GetTeam() == 2 && player.GetHealth() >= 1000)// || ::mother_zm_spawned)
        {
            player.GetScriptScope().first_infector = player;
        }

        local leetskin = GetRandomCtModel();
        player.GetScriptScope().lastctskin <- leetskin;
        player.GetScriptScope().basectskin <- leetskin;

        if(player.GetTeam() == 3)
        {
            player.SetModel(leetskin);
        }

        player.GetScriptScope().isIndoors <- false;
        player.GetScriptScope().tintcol <- null;
        activate_custom_lighting(player, ::skyIdx)
        DevPrintL("sky index : " + ::skyIdx);
        DevPrintL("round num : " + ::roundnum);

        EntFire("speedmod","ModifySpeed",player.GetScriptScope().speed_mult.tostring(),0,player);

        local knife = GetPlayerKnife(player);
        if(knife)
        {
            if(knife.IsValid())
            {
                knife.ValidateScriptScope();

                if("item" in knife.GetScriptScope())delete knife.GetScriptScope().item;
                if("ItemUpdate" in knife.GetScriptScope())delete knife.GetScriptScope()["ItemUpdate"];
            }
        }

        
        

	}

	OnGameEvent_player_falldamage = function(data) 
	{
		DevPrintL("Player Fell");
	}
    
	OnGameEvent_player_death = function(data)
	{
		DevPrintL("Player Death");

		//if(data.attacker == 0) return;

		local victim = GetPlayerFromUserID(data.userid);

        if(!victim) return;
        if(!victim.IsValid()) return;
        

        victim.ValidateScriptScope()

        victim.GetScriptScope().death_count += 1;

        DevPrintL("Death count : " + victim.GetScriptScope().death_count.tostring());

        local attacker = GetPlayerFromUserID(data.attacker);

        

        if("shield_prop" in victim.GetScriptScope())
        {
            if(victim.GetScriptScope().shield_prop)
            {
                if(victim.GetScriptScope().shield_prop.IsValid()) victim.GetScriptScope().shield_prop.Destroy();
                delete victim.GetScriptScope().shield_prop;
            }
        }
        victim.GetScriptScope().first_infector = victim;

        if(victim.GetTeam() == 3 && !victim.GetScriptScope().first_infector && attacker)
        {
            if(attacker.GetTeam() == 2)
            {
                victim.GetScriptScope().first_infector = attacker;
            }
        }
	}

    OnScriptHook_OnTakeDamage = function(data)
    {
        DevPrintL("Damage Taken");

        local victim = data.const_entity;
        //local attacker = data.attacker;

        //local inflictor = data.inflictor;
        local wepp = data.weapon

        local isPowerupDamage = ::GetMagnitude(data.damage_force) < 1;

        DevPrintL("weapon : " + wepp);

        if(!victim) return;
        if(!victim.IsValid()) return;
        
        //if (victim.GetHealth() == 0) return false;

        //if(!(NetProps.GetPropInt(victim, "m_lifeState")) && victim.IsPlayer()) return;

        DevPrintL("Player Health : " + victim.GetHealth().tostring());

        victim.ValidateScriptScope()

        DevPrintL("attacker : " + data.attacker);
        DevPrintL("victim : " + victim);

        local damage_force = CloneVec(data.damage_force);

        if(victim.IsPlayer() && victim.IsAlive())
        {
            //if((data.attacker == victim || data.attacker == null) && "attacker" in victim.GetScriptScope())
            if((data.attacker == victim || data.attacker == null) && "attacker" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().attacker && victim.GetScriptScope().attacker.IsValid())
                {
                    data.attacker = victim.GetScriptScope().attacker;
                }
            }
            if(data.attacker == null || !data.attacker.IsValid())
            {
                data.attacker = victim;
            }

            //ResetPlayer(victim);

            local isHunterAttacker = false;
            local isAntmanAttacker = false;
            local isPhantomAttacker = false;
            local isShieldPuAttacker = false;
            local isChickenPuAttacker = false;
            local isImposterAttacker = false;

            local isHealthPuVictim = false;
            local isAmmoPuVictim = false;

            local isPhantomVictim = false;
            local isShieldPuVictim = false;
            local isChickenPuVictim = false;
            local isImposterVictim = false;
            local isBoometteVictim = false;
            local isHunterVictim = false;
            local isChargerVictim = false;

            if("isimposter" in victim.GetScriptScope())
            {
                isImposterVictim = victim.GetScriptScope().isimposter;
            }

            if("is_antman" in data.attacker.GetScriptScope())
            {
                isAntmanAttacker = data.attacker.GetScriptScope().is_antman;
            }

            if("is_phantom" in data.attacker.GetScriptScope())
            {
                //DevPrintL("Phantom Attacker");

                isPhantomAttacker = data.attacker.GetScriptScope().is_phantom;
            }
            if("isimposter" in data.attacker.GetScriptScope())
            {
                //DevPrintL("Phantom Attacker");

                isImposterAttacker = data.attacker.GetScriptScope().isimposter;
            }

            if("is_phantom" in victim.GetScriptScope())
            {
                //DevPrintL("Phantom Attacker");

                isPhantomVictim = victim.GetScriptScope().is_phantom;
            }

            if("powerup" in data.attacker.GetScriptScope())
            {
                if(data.attacker.GetScriptScope().powerup == "Hunter")
                {
                    isHunterAttacker = true;
                }
                if(data.attacker.GetScriptScope().powerup == "Shield")
                {
                    isShieldPuAttacker = true;
                }
                if(data.attacker.GetScriptScope().powerup == "Chicken")
                {
                    isChickenPuAttacker = true;
                }
            }

            if("powerup" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().powerup == "Shield")
                {
                    isShieldPuVictim = true;
                }
                if(victim.GetScriptScope().powerup == "Chicken")
                {
                    isChickenPuVictim = true;
                }
                if(victim.GetScriptScope().powerup == "Ammo")
                {
                    isAmmoPuVictim = true;
                }
                if(victim.GetScriptScope().powerup == "Health")
                {
                    isHealthPuVictim = true;
                }
            }

            //knockback handling
            if("powerup" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().powerup == "Hunter")
                {
                    isHunterVictim = true;

                    damage_force.x = damage_force.x * 2;
                    damage_force.y = damage_force.y * 2;
                    damage_force.z = damage_force.z * 2;
                }
                else if(victim.GetScriptScope().powerup == "Boomette")
                {
                    isBoometteVictim = true;

                    damage_force.x = damage_force.x / 4;
                    damage_force.y = damage_force.y / 4;
                    damage_force.z = damage_force.z / 4;
                }
                else if(victim.GetScriptScope().powerup == "Charger")
                {
                    isChargerVictim = true;
                    
                    damage_force.x = damage_force.x / 2;
                    damage_force.y = damage_force.y / 2;
                    damage_force.z = damage_force.z / 2;
                }
            }

            //sound handling
            if(isChickenPuVictim)
            {
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);

                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
            }
            if(isShieldPuVictim)
            {
                //victim.EmitSound(::ShieldPuSound);
                //victim.EmitSound(::ShieldPuSound);
                //victim.EmitSound(::ShieldPuSound);

                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
            }

            data.damage_force = damage_force;

            local weapon = NetProps.GetPropEntity(data.attacker, "m_hActiveWeapon");

            if(data.attacker.IsPlayer() && data.attacker != victim && weapon)
            {
                if(data.attacker.GetTeam() == 2 && victim.GetTeam() == 3 && !victim.GetScriptScope().first_infector)
                {
                    victim.GetScriptScope().first_infector = data.attacker;
                }

                if(data.attacker.GetTeam() == 2 && !isPowerupDamage)
                {
                    if(isShieldPuVictim || isChickenPuVictim || isImposterVictim || isPhantomVictim)
                    {
                        if(victim.GetHealth() - data.damage <= ::infectTreshold)
                        {
                            victim.GetScriptScope().attacker <- victim;

                            EntFireByHandle(::manager,"RunScriptCode","activator.TakeDamage(100000, 4, null);", 0.1, victim, null);
                        }
                    }
                    //else if((isHealthPuVictim || isAmmoPuVictim))// && !(isImposterVictim || isPhantomVictim))
                    else if(victim.GetHealth() - data.damage > ::infectTreshold)
                    {
                        victim.GetScriptScope().attacker <- data.attacker;

                        //EntFireByHandle(::manager,"RunScriptCode","KillPlayer(activator, caller);", 0.1, victim, data.attacker);
                        EntFireByHandle(::manager,"RunScriptCode","activator.TakeDamage(100000, 4, caller);", 0.1, victim, data.attacker);
                    }
                }
                else if(data.attacker.GetTeam() == 3 && weapon.GetClassname() == "weapon_knife")
                {
                    if(!isAntmanAttacker && !isShieldPuAttacker && !isChickenPuAttacker && !isImposterAttacker && !isPhantomAttacker)
                    {
                        data.damage = 1000;

                        damage_force.x = damage_force.x * 10000;
                        damage_force.y = damage_force.y * 10000;
                        damage_force.z = damage_force.z * 10000;

                        data.damage_force = damage_force;
                    }
                    else if(isAntmanAttacker)
                    {
                        damage_force.x = 0;
                        damage_force.y = 0;
                        damage_force.z = 0;

                        data.damage_force = damage_force;
                    }
                } 

                if(isAntmanAttacker)
                {
                    damage_force.x = damage_force.x / 4;
                    damage_force.y = damage_force.y / 4;
                    damage_force.z = damage_force.z / 4;

                    data.damage_force = damage_force;
                }

                
            }

            DevPrintL("Damage Force : " + data.damage_force.tostring());
            DevPrintL("Damage : " + data.damage.tostring());
        }
        
    }

    /*

	OnScriptHook_OnTakeDamage = function(data)
	{
		DevPrintL("Damage Taken");
        //return false;///////////////////////////!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

        

        local victim = data.const_entity;
        //local attacker = data.attacker;

        victim.ValidateScriptScope()

        DevPrintL("attacker : " + data.attacker);
        DevPrintL("victim : " + victim);

        local damage_force = CloneVec(data.damage_force);
        
        //if(true)
        if(victim.IsPlayer())
        {
            ResetPlayer(victim);

            if((data.attacker == victim || data.attacker == null) && "attacker" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().attacker.IsValid())
                {
                    data.attacker = victim.GetScriptScope().attacker;
                }
            }
            else if(data.attacker == null)
            {
                return;
            }

            //local isPuAttacker = "powerup" in attacker.GetScriptScope();
            local isHunterAttacker = false;
            local isAntmanAttacker = false;
            local isPhantomAttacker = false;
            local isPhantomVictim = false;

            local isShieldPuVictim = false;
            local isChickenPuVictim = false;
            local isImposterVictim = false;

            local isBoometteVictim = false;
            local isHunterVictim = false;
            local isChargerVictim = false;

            if("isimposter" in victim.GetScriptScope())
            {
                isImposterVictim = victim.GetScriptScope().isimposter;
            }

            if("is_antman" in data.attacker.GetScriptScope())
            {
                isAntmanAttacker = data.attacker.GetScriptScope().is_antman;
            }

            //isPhantomAttacker

            if("is_phantom" in data.attacker.GetScriptScope())
            {
                //DevPrintL("Phantom Attacker");

                isPhantomAttacker = data.attacker.GetScriptScope().is_phantom;
            }
            if("is_phantom" in victim.GetScriptScope())
            {
                //DevPrintL("Phantom Attacker");

                isPhantomVictim = victim.GetScriptScope().is_phantom;
            }

            if("powerup" in data.attacker.GetScriptScope())
            {
                if(data.attacker.GetScriptScope().powerup == "Hunter")
                {
                    isHunterAttacker = true;
                }
            }

            

            if("powerup" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().powerup == "Hunter")
                {
                    isHunterVictim = true;

                    damage_force.x = damage_force.x * 2;
                    damage_force.y = damage_force.y * 2;
                    damage_force.z = damage_force.z * 2;
                }
                else if(victim.GetScriptScope().powerup == "Boomette")
                {
                    isBoometteVictim = true;

                    damage_force.x = damage_force.x / 4;
                    damage_force.y = damage_force.y / 4;
                    damage_force.z = damage_force.z / 4;
                }
                else if(victim.GetScriptScope().powerup == "Charger")
                {
                    isChargerVictim = true;
                    
                    damage_force.x = damage_force.x / 2;
                    damage_force.y = damage_force.y / 2;
                    damage_force.z = damage_force.z / 2;
                }
            }

            data.damage_force = damage_force;


            if("powerup" in victim.GetScriptScope())
            {
                if(victim.GetScriptScope().powerup == "Shield")
                {
                    isShieldPuVictim = true;
                }
                if(victim.GetScriptScope().powerup == "Chicken")
                {
                    isChickenPuVictim = true;
                }
            }

            
            if(isChickenPuVictim)
            {
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);
                //victim.EmitSound(::ChickenPuSound[3]);

                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
                ::SoundManager.PlaySoundEntity(::ChickenPuSound[3], victim, 85);
            }

            if(isShieldPuVictim)
            {
                //victim.EmitSound(::ShieldPuSound);
                //victim.EmitSound(::ShieldPuSound);
                //victim.EmitSound(::ShieldPuSound);

                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
                ::SoundManager.PlaySoundEntity(::ShieldPuSound, victim, 85);
            }

            if(data.attacker.IsPlayer() && data.attacker != victim)
            {    
                ResetPlayer(data.attacker);

                if(data.attacker.GetTeam() == 2 && victim.GetTeam() == 3 && !victim.GetScriptScope().first_infector)
                {
                    victim.GetScriptScope().first_infector = data.attacker;
                }
                //printl(data.damage_type);
                local weapon = NetProps.GetPropEntity(data.attacker, "m_hActiveWeapon");

                if(weapon)
                {
                    DevPrintL("Damage Weapon : " + weapon.GetClassname());

                    if(weapon.GetClassname() == "weapon_knife")
                    {
                        if(data.attacker.GetTeam() == 2)
                        {
                            if(isShieldPuVictim || isChickenPuVictim || isImposterVictim)// || isPhantomVictim)
                            {
                                victim.GetScriptScope().attacker <- attacker;
                                victim.GetScriptScope().damage <- data.damage;
                                
                                data.damage = 0;
                                //data.attacker = victim;//incase o dmage still trigers infection
                                data.attacker = Entities.FindByClassname(null, "worldspawn");
                                data.inflictor = null;

                                data.early_out = true
                                data.damage_type = 1;

                                EntFire("manager","RunScriptCode","KnifePlayer();", 0, victim);

                                //printl("item user dmg");
                            }
                        }
                        else if(data.attacker.GetTeam() == 3)
                        {
                            if(isAntmanAttacker)
                            {
                                data.damage = 0;
                                data.attacker = victim;
                            }
                            else
                            {
                                data.damage = 1000;

                                damage_force.x = damage_force.x * 10000;
                                damage_force.y = damage_force.y * 10000;
                                damage_force.z = damage_force.z * 10000;

                                data.damage_force = damage_force;
                            }
                        } 
                    }

                    if(isAntmanAttacker)
                    {
                        damage_force.x = damage_force.x / 4;
                        damage_force.y = damage_force.y / 4;
                        damage_force.z = damage_force.z / 4;

                        data.damage_force = damage_force;
                    }

                    
                    DevPrintL("Damage Force : " + data.damage_force.tostring());
                }
            }

        }

        data.damage = 10000;

        DevPrintL("Damage : " + data.damage.tostring());


        //printl(victim);
        //printl(attacker);

	}

    */


    /*
    OnScriptHook_OnTakeDamage = function(data)
	{
		DevPrintL("Damage Taken");
        //return false;///////////////////////////!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

        

        local victim = data.const_entity;
        local attacker = data.attacker;

        victim.ValidateScriptScope()

        DevPrintL("attacker : " + data.attacker);
        DevPrintL("victim : " + victim);

        //data.damage = 200;
        

        DevPrintL("Damage : " + data.damage.tostring());


        //printl(victim);
        //printl(attacker);

	}

    OnGameEvent_player_hurt = function(data)
    {
        DevPrintL("player_hurt");

        local victim = GetPlayerFromUserID(data.userid);
        local attacker = data.attacker;

        local weapon = data.weapon;

        local health = data.health;
        local dmg_health = data.dmg_health;

        //data.health += -dmg_health * 3;
        //data.dmg_health = dmg_health * 4;

        DevPrintL(attacker);

        //if(attacker.GetTeam() == 2 && dmg_health > 60 && weapon)
        {
            victim.SetHealth(victim.GetHealth() - 60 + dmg_health);
        }
    }
    */


    OnGameEvent_player_team = function(data)
    {
        DevPrintL("Playr team change");
        /*
        // 'params' contains event data
        local playerID = params.userid;
        local teamNum = params.team; // 0=Unassigned, 1=Spectator, 2=T, 3=CT
        local oldTeam = params.oldteam;
        local isBot = params.isbot;

        local player = GetPlayerFromUserID(data.userid);

        if(!player) return;
        if(!player.IsValid()) return;

        //ResetPlayer(player);
        
        player.ValidateScriptScope();
        if("first_infector" in player.GetScriptScope() && data.team == 2 && data.oldteam == 3)
        {
            //printl("mother zm found!!!!!!!!!")
            //printl("first infector : " + player.GetScriptScope().first_infector);
            //printl("has mother spawned : " + ::mother_zm_spawned);
            if(!player.GetScriptScope().first_infector && player.GetScriptScope().death_count == 0)
            {
                player.GetScriptScope().is_mother_zm = true;
                ::mother_zm_spawned = true;
                DevPrintL("mother zm found!!!!!!!!!");
            }
        }
        */


        //printl("player team change!!!!")
    }

    OnGameEvent_item_pickup = function(data)
    {
        //printl("weapon picked up!!!")

        local player = GetPlayerFromUserID(data.userid);

        if(!player) return;
        if(!player.IsValid()) return;

        player.ValidateScriptScope();

        //ResetPlayer(player);

        if("isIndoors" in player.GetScriptScope())
        {
            if(!player.GetScriptScope().isIndoors)
            {
                activate_custom_lighting(player, ::skyIdx);
            }
        }
        
    }

    OnGameEvent_weapon_fire = function(data)
    {
        DevPrintL("shots fired!!!")

        local player = GetPlayerFromUserID(data.userid);

        if(!player) return;
        if(!player.IsValid()) return;

        player.ValidateScriptScope();

        //ResetPlayer(player);
    }

    OnGameEvent_weapon_reload = function(data)
    {
        DevPrintL("reloading!!!")

        local player = GetPlayerFromUserID(data.userid);

        if(!player) return;
        if(!player.IsValid()) return;

        player.ValidateScriptScope();

        //ResetPlayer(player);
    }
})

function IsMotherZM(player)
{
    if(!player) return false;
    if(!player.IsValid() || !player.IsPlayer()) return false;
    if(player.GetTeam() != 2) return false;
    if(player.GetHealth() < 1000) return false;
    
    player.ValidateScriptScope();

    if(!player.GetScriptScope().first_infector)
    {
        return true
    }

    return false;
}

function SetEntityColor(entity, r, g, b, a) 
{
    // Pack 4 bytes into a single integer
    // Format: (A << 24) | (B << 16) | (G << 8) | (R)
    local colorInt = (r & 255) | ((g & 255) << 8) | ((b & 255) << 16) | ((a & 255) << 24);
    
    // Set the network property
    NetProps.SetPropInt(entity, "m_clrRender", colorInt);
}

function is_custom_lighting_activated(ent, skyindex);
function is_custom_lighting_deactivated(ent, skyindex);

function deactivate_custom_lighting(ent, skyindex)
{
    if(!ent) return;
    if(!ent.IsValid()) return;

    EntFireByHandle(ent, "Color", "255 255 255 255", 0, null, null);
    
    if(ent.IsPlayer())
    {
        DevPrintL("iNDOOR LIGHTINNGGG");

        local player = ent;

        player.GetScriptScope().isIndoors = true;

        local activeWep = NetProps.GetPropEntity(player, "m_hActiveWeapon");

        if(activeWep)
        {
            local vm = NetProps.GetPropEntity(player, "m_hViewModel");

            local cycle = vm.GetCycle();
            local seq = vm.GetSequence();

            vm.SetModel(::defViewmodelNames[activeWep.GetClassname()]);

            vm.SetCycle(cycle);
            vm.SetSequence(seq);
        }
        
        for (local i = 0; i < 8; i++)
        {
            local weapon = NetProps.GetPropEntityArray(player, "m_hMyWeapons", i)

            if (weapon == null)
                continue;

            weapon.__KeyValueFromString("rendercolor", "255, 255, 255");

            NetProps.SetPropInt(weapon, "m_nCustomViewmodelModelIndex", ::defViewmodelTable[weapon.GetClassname()]);
        }


    }

    //EntFire("manager","RunScriptCode", "echo_veiwmodel_setup()", 0.1, ent);
}

function activate_custom_lighting(ent, skyindex)
{
    if(!ent) return;
    if(!ent.IsValid()) return;

    DevPrintL("env tint : " + entityTints[skyindex]);
    EntFireByHandle(ent, "Color", playerTints[skyindex], 0, null, null);


    if(ent.IsPlayer())
    {
        DevPrintL("oUTDOOR LIGHTINNGGG");

        local player = ent;

        player.GetScriptScope().isIndoors = false;

        local activeWep = NetProps.GetPropEntity(player, "m_hActiveWeapon");

        if(activeWep)
        {
            local vm = NetProps.GetPropEntity(player, "m_hViewModel");

            local cycle = vm.GetCycle();
            local seq = vm.GetSequence();

            vm.SetModel(::custViewmodelNames[activeWep.GetClassname()]);

            vm.SetCycle(cycle);
            vm.SetSequence(seq);
        }

        for (local i = 0; i < 8; i++)
        {
            local weapon = NetProps.GetPropEntityArray(player, "m_hMyWeapons", i)
            if (weapon == null)
                continue;

            weapon.__KeyValueFromString("rendercolor", entityTints[skyindex]);

            NetProps.SetPropInt(weapon, "m_nCustomViewmodelModelIndex", ::custViewmodelTable[weapon.GetClassname()]);
        }

    }

    //EntFire("manager","RunScriptCode", "echo_veiwmodel_setup()", 0.1, ent);
}

function entity_lighting_start_echo()
{
    deactivate_custom_lighting(activator, ::skyIdx);
}
function entity_lighting_end_echo()
{
    activate_custom_lighting(activator, ::skyIdx);
}
function entity_lighting_start()
{
    deactivate_custom_lighting(activator, ::skyIdx);

    //EntFire("manager","RunScriptCode", "entity_lighting_start_echo()", 0.3, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_start_echo()", 0.6, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_start_echo()", 0.9, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_start_echo()", 1.2, activator);
}
function entity_lighting_end()
{
    activate_custom_lighting(activator, ::skyIdx);
    
    //EntFire("manager","RunScriptCode", "entity_lighting_end_echo()", 0.3, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_end_echo()", 0.6, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_end_echo()", 0.9, activator);
    //EntFire("manager","RunScriptCode", "entity_lighting_end_echo()", 1.2, activator);
}


::anime_glass_sound <- [
    "steroids!!!!/sfx/yamete0.wav",
    "steroids!!!!/sfx/yamete1.wav",
    "steroids!!!!/sfx/yamete2.wav",
    "steroids!!!!/sfx/yamete3.wav",
    //"Sfx.Yamete0",
    //"Sfx.Yamete1",
    //"Sfx.Yamete2",
    //"Sfx.Yamete3",
]
for(local s = 0; s < ::anime_glass_sound.len(); s++)
{
    PrecacheSound(::anime_glass_sound[s]);
    //PrecacheSoundScript(::anime_glass_sound[s]);
}

::anime_glass_sound_toggle <- true;


function anime_glass_damaged()
{
    return;
    //printl("yyeeeeeaaa");
    //printl(caller);

    DevPrintL(caller);
    DevPrintL(caller.GetOrigin());

    if(anime_glass_sound_toggle)
    {
        local yameteidx = RandomInt(0, ::anime_glass_sound.len() - 1);

        /*
        for(local s = 0; s < ::anime_glass_ambient.len(); s++)
        {
            ::anime_glass_ambient[s].SetAbsOrigin(caller.GetOrigin());
            ::anime_glass_ambient[s].__KeyValueFromString("message", ::anime_glass_sound[yameteidx]);

            EntFireByHandle(::anime_glass_ambient[s], "Playsound", "", 0, null, null );
            DevPrintL(::anime_glass_ambient);
        }
        */

        //EntFire("anime_glass_ambient", "Playsound", "", 0, null);
        

        
        //EntFireByHandle(, "Playsound", "", 0, null, null );


        //caller.EmitSound("Sfx.Yamete");

        //caller.EmitSound(::anime_glass_sound[yameteidx]);
        //caller.EmitSound(::anime_glass_sound[yameteidx]);
        //caller.EmitSound(::anime_glass_sound[yameteidx]);

        //caller.EmitSound(::anime_glass_sound[yameteidx]);
        //caller.EmitSound(::anime_glass_sound[yameteidx]);
        //caller.EmitSound(::anime_glass_sound[yameteidx]);
        ::SoundManager.PlaySoundEntity(::anime_glass_sound[yameteidx], caller, 75);
        ::SoundManager.PlaySoundEntity(::anime_glass_sound[yameteidx], caller, 35);
        //::SoundManager.PlaySoundEntity(::anime_glass_sound[yameteidx], caller, 75);

        anime_glass_sound_toggle = false;

        EntFire("manager","RunScriptCode","::anime_glass_sound_toggle = true;", 0.7, activator);
    }
}

//::music_pos = 0;


function ScrambleMusic()
{
    ::music_pos = RandomInt(0,::music_entries.len()-1);

    /*
    */
    for(local i = 0; i < music_entries.len() * 4 + ::music_pos; i++)
    {
        local j = i % (music_entries.len());
        local k = RandomInt(0,::music_entries.len()-1);

        local jName = music_entries[j];
        local kName = music_entries[k];

        music_entries[j] = kName;
        music_entries[k] = jName;
    }

    DevPrintL("start music pos : " + ::music_pos);
    DevPrintL(music_entries);
    for(local i = 0; i < music_entries.len(); i++)
    {
        DevPrintL("music name " + i + " : " + music_entries[i].NAME);
    }

    isScrambled = true;
}

::is_music_playing <- false;
function SetupMusic()
{
    
    if(!::isScrambled)
    {
        ScrambleMusic();
    }
    else
    {
        DevPrintL("start music pos : " + ::music_pos);
    }

    
    local ambient_music = null;
    while (ambient_music = Entities.FindByName(ambient_music, "ambient_music"))
    {
        ambient_music.__KeyValueFromString("message", music_entries[::music_pos].NAME);

        EntFireByHandle(ambient_music, "Playsound", "", 0, null, null );
    }

    EntFire("manager", "RunScriptCode", "StopMusic();", music_entries[::music_pos].DUR - 7);
    /*
    */

    ::music_pos = (::music_pos + 1) % (music_entries.len());
    ::is_music_playing = true;

}




function GetPlayerKnife(player)
{
    if(!player) return null;
    if(player.GetClassname() != "player") return null;

    for (local i = 0; i < 8; i++)
    {
        local weapon = NetProps.GetPropEntityArray(player, "m_hMyWeapons", i);

        if(weapon != null)
        {
            if (weapon.GetClassname() == "weapon_knife")
            {
                //if(weapon.GetHealth() > 0)
                {
                    //printl("knife found");
                    return weapon;
                }
            }
        }
    }

    return null;
}

function GetPlayerTmp(player)
{
    if(!player) return null;
    if(player.GetClassname() != "player") return null;

    for (local i = 0; i < 8; i++)
    {
        local weapon = NetProps.GetPropEntityArray(player, "m_hMyWeapons", i);

        if(weapon != null)
        {
            if (weapon.GetClassname() == "weapon_tmp")
            {
                //if(weapon.GetHealth() > 0)
                {
                    //printl("knife found");
                    return weapon;
                }
            }
        }
    }

    return null;
}

function PrecacheParticle(name)
{
	PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = name })
}




::itemgtext_holdtime <- 7.00;
::itemgtext_channel <- 2;
::itemgtext <- null;
::itemgtext2 <- null;

/*
*/

local item_table_template = 
{
    NAME = ""
    DESC = ""
    CD = 1.0
    TICK = 1.0

    ON_INIT = null
    ON_PICKUP = null
    ON_DROP = null
    ON_USE = null
    ON_TICK = null
}

function PickupAntman()
{
    DevPrintL("Antman picked up");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    ///////////////////

    player.__KeyValueFromFloat("modelscale", 0.2);
    player.SetHealth(player.GetHealth() / 5);

    player.GetScriptScope().is_antman <- true;
}
function DropAntman()
{
    DevPrintL("Antman dropped");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;

    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    ///////////////////

    player.__KeyValueFromFloat("modelscale", 1.0);

    local is_stale = pistol.GetScriptScope().roundcount != ::roundcount;

    if(!is_stale) player.SetHealth(player.GetHealth() * 5);

    player.GetScriptScope().is_antman <- false;
}

::lowgrav_tick <- 0.03;
::lowgrav_time <- 30.0;
::lowgrav_cd <- 1.0;

function InitLowgrav()
{
    DevPrintL("Lowgrav init");

    local pistol = activator;

    if(!pistol) return;

    pistol.ValidateScriptScope();
    pistol.GetScriptScope().lowgrav_time <- ::lowgrav_time;
    pistol.GetScriptScope().lowgrav_on <- false;
}
function UseLowgrav()
{
    DevPrintL("Lowgrav used");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;
    if(!("grav_mult" in player.GetScriptScope())) return;

    pistol.ValidateScriptScope();

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze)
    {
        if(pistol.GetScriptScope().uses >= 0) pistol.GetScriptScope().uses += 1;
        return;
    }

    ///////////////////

    if(pistol.GetScriptScope().lowgrav_time > 0)
    {
        if(!pistol.GetScriptScope().lowgrav_on)
        {
            //player.GetScriptScope().grav_mult = player.GetScriptScope().grav_mult / 5;
            //player.SetGravity(player.GetScriptScope().grav_mult);
            player.SetGravity(0.2);

            pistol.GetScriptScope().lowgrav_on = true;
        }
        else
        {
            //player.GetScriptScope().grav_mult = player.GetScriptScope().grav_mult * 5;
            //player.SetGravity(player.GetScriptScope().grav_mult);
            player.SetGravity(1.0);

            pistol.GetScriptScope().lowgrav_on = false;
        }
    }

}
function TickLowgrav()
{
    //DevPrintL("Lowgrav tick");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;
    if(!("grav_mult" in player.GetScriptScope())) return;

    if(pistol.GetScriptScope().lowgrav_on)
    {
        pistol.GetScriptScope().lowgrav_time += -::lowgrav_tick;
    }

    if(pistol.GetScriptScope().lowgrav_time <= 0)
    {
        //player.GetScriptScope().grav_mult = player.GetScriptScope().grav_mult * 5;
        //player.SetGravity(player.GetScriptScope().grav_mult);
        player.SetGravity(1.0);

        pistol.GetScriptScope().lowgrav_on = false;
    }
}
function DropLowgrav()
{
    DevPrintL("Lowgrav dropped");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    ///////////////////

    if(pistol.GetScriptScope().lowgrav_on)
    {
        //player.GetScriptScope().grav_mult = player.GetScriptScope().grav_mult * 5;
        //player.SetGravity(player.GetScriptScope().grav_mult);
        player.SetGravity(1.0);

        pistol.GetScriptScope().lowgrav_on = false;
    }
}



function PickupStealth()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    /////

    player.GetScriptScope().stealth <- 255;
    DevPrintL("Stealth Picked up");
}
function TickStealth()
{
    //DevPrintL("");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    ///////////////////

    local vel = player.GetVelocity();
    vel.z = 0;

    local speed = vel.Length();
    local stealth = player.GetScriptScope().stealth;

    //NetProps.SetPropBool(player, "m_bDrawViewmodel", false);

    //DevPrintL(viewmodel);
    local viewmodel = NetProps.GetPropEntity(player, "m_hViewModel");

    if(stealth == 0)
        viewmodel.DisableDraw();
    else
        viewmodel.EnableDraw();

    if(speed < 130 && stealth > 0)
    {
        stealth += -15;
        if(stealth < 0) stealth = 0;

        player.__KeyValueFromInt("rendermode", 2);
        player.__KeyValueFromInt("renderamt", stealth);
        
        local child = player.FirstMoveChild();
        while (child != null)
        {
            local classname = child.GetClassname();

            child.__KeyValueFromInt("rendermode", 2);
            child.__KeyValueFromInt("renderamt", stealth);

            child = child.NextMovePeer();
        }

        player.GetScriptScope().stealth = stealth;
    }
    else if(speed >= 130 && stealth < 255)
    {
        stealth += 15;
        if(stealth > 255) stealth = 255;

        player.__KeyValueFromInt("rendermode", 2);
        player.__KeyValueFromInt("renderamt", stealth);
        
        local child = player.FirstMoveChild();
        while (child != null)
        {
            local classname = child.GetClassname();
            
            child.__KeyValueFromInt("rendermode", 2);
            child.__KeyValueFromInt("renderamt", stealth);
            
            child = child.NextMovePeer();
        }

        player.GetScriptScope().stealth = stealth;
    }

    
}
function DropStealth()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    //////
    local viewmodel = NetProps.GetPropEntity(player, "m_hViewModel");
    viewmodel.EnableDraw();

    player.__KeyValueFromInt("rendermode", 2);
    player.__KeyValueFromInt("renderamt", 255);
    
    local child = player.FirstMoveChild();
    while (child != null)
    {
        local classname = child.GetClassname();

        child.__KeyValueFromInt("rendermode", 2);
        child.__KeyValueFromInt("renderamt", 255);

        child = child.NextMovePeer();
    }

    player.GetScriptScope().stealth = 255;

    local viewmodel = NetProps.GetPropEntity(player, "m_hViewModel");

    viewmodel.EnableDraw();
}

::ImposterSound <-"steroids!!!!/sfx/zombie_scream1.mp3";
PrecacheSound(::ImposterSound);

::ImposterHPmult <- 2;

function PickupImposter()
{
    DevPrintL("Imposter picked up");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    player.ValidateScriptScope();

    ///////////////////
    
    player.GetScriptScope().isimposter <- false;
}
function UseImposter()
{
    DevPrintL("Imposter used");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze)
    {
        if(pistol.GetScriptScope().uses >= 0) pistol.GetScriptScope().uses += 1;
        return;
    }


    if(!player.GetScriptScope().isimposter)
    {
        player.GetScriptScope().isimposter = true;

        //player.EmitSound(::ImposterSound);
        //player.EmitSound(::ImposterSound);

        //DevPrintL("Pickup prev stat : " + NetProps.GetPropBool(player, "m_bPreventWeaponPickup").tostring());

        //NetProps.SetPropBool(player, "m_bPreventWeaponPickup", true);

        ::SoundManager.PlaySoundEntity(::ImposterSound, player, 85);
        ::SoundManager.PlaySoundEntity(::ImposterSound, player, 85);

        //player.EmitSound(::ImposterSound);

        player.SetHealth(player.GetHealth() * ::ImposterHPmult);

        if(::zombie_skin_samples.len())
        {
            local idx = RandomInt(0, ::zombie_skin_samples.len() - 1);

            player.GetScriptScope().lastctskin = ::zombie_skin_samples[idx]
        }
        else
        {
            player.GetScriptScope().lastctskin = ::VomiterModel;
        }

        player.SetModel(player.GetScriptScope().lastctskin);

        local knife = GetPlayerKnife(player);
        local vmidx = NetProps.GetPropInt(knife, "m_nCustomViewmodelModelIndex"); 

        if(knife)
        {
            NetProps.SetPropEntity(player, "m_hActiveWeapon", knife);

            local viewmodel = NetProps.GetPropEntity(player, "m_hViewModel");

            NetProps.SetPropInt(viewmodel, "m_nModelIndex", vmidx);
        }
    }
    else
    {
        player.GetScriptScope().isimposter = false;

        //DevPrintL("Pickup prev stat : " + NetProps.GetPropBool(player, "m_bPreventWeaponPickup").tostring());

        //NetProps.SetPropBool(player, "m_bPreventWeaponPickup", false);

        //player.SetModel(GetRandomCtModel());
        player.GetScriptScope().lastctskin = player.GetScriptScope().basectskin;

        player.SetModel(player.GetScriptScope().basectskin);

        player.SetHealth(player.GetHealth() / ::ImposterHPmult);
    }
}
function TickImposter()
{

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    ///////////////////

    if(player.GetScriptScope().isimposter)
    {
        local actWeap = NetProps.GetPropEntity(player, "m_hActiveWeapon");

        if(actWeap.GetClassname() != "weapon_knife" && actWeap.GetClassname() != ::ct_item_class)
        {
            local knife = GetPlayerKnife(player);
            local vmidx = NetProps.GetPropInt(knife, "m_nCustomViewmodelModelIndex"); 

            if(knife)
            {
                DevPrintL("knife set");//NOT WORKING!!!

                NetProps.SetPropEntity(player, "m_hActiveWeapon", knife);

                local viewmodel = NetProps.GetPropEntity(player, "m_hViewModel");

                NetProps.SetPropInt(viewmodel, "m_nModelIndex", vmidx);
            }
        }

        //DevPrintL("Imposter Tick");
        for (local i = 0; i < 8; i++)
        {
            local weapon = NetProps.GetPropEntityArray(player, "m_hMyWeapons", i)

            if (weapon == null)
                continue;
            local wepclass = weapon.GetClassname();
            if(wepclass != "weapon_knife" && wepclass != ::ct_item_class)
            {
                //NetProps.SetPropEntityArray(player, "m_hMyWeapons", i, null);
                //NetProps.SetPropEntityArray(player, "m_hMyWeapons", i, 0);
                //weapon.Destroy();
                EntFireByHandle(weapon, "Kill", "", 0, null, null);
                
                weapon = null;
                
                //NetProps.SetPropEntityArray(player, "m_hMyWeapons", i, weapon);
            }
        }
    }

    
}
function DropImposter()
{
    DevPrintL("Imposter dropped");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    player.ValidateScriptScope();

    ///////////////////

    local is_stale = pistol.GetScriptScope().roundcount != ::roundcount;


    if(player.GetScriptScope().isimposter && !is_stale)
    {
        player.GetScriptScope().lastctskin = player.GetScriptScope().basectskin;

        player.SetModel(player.GetScriptScope().basectskin);

        //player.SetModel(GetRandomCtModel());

        player.SetHealth(player.GetHealth() / ::ImposterHPmult);
    }

    player.GetScriptScope().isimposter = false;
}

::propper_models <- [
    /*
    */
    "models/props/cs_office/Vending_machine.mdl",
    "models/props/cs_office/sofa.mdl",
    "models/props/cs_office/Table_meeting.mdl",
    "models/props/cs_office/Bookshelf1.mdl",
    "models/props/cs_office/sofa_chair.mdl",
    "models/props/cs_havana/bookcase_large.mdl",
    "models/props_wasteland/controlroom_storagecloset001a.mdl",
]
::propper_zRots <- [
    /*
    */
    90,
    0,
    90,
    0,
    0,
    90,
    0,
]
::propper_offsets <- [
    /*
    */
    Vector(20, 24, 42),
    Vector(23, 52, 22),
    Vector(64, 153, 15),
    Vector(7, 27, 42),
    Vector(22, 29, 22),
    Vector(8, 74, 34),
    Vector(20,25,44),
]

::propper_z <- [
    /*
    */
    -16,
    -16,
    -16,
    -16,
    -16,
    -16,
    28,
]

::propper_uses <- 12;

for(local m = 0; m < ::propper_models.len(); m++)
{
    PrecacheModel(::propper_models[m]);
}

function InitPropper()
{
    DevPrintL("Propper initialized");

    local pistol = activator;

    if(!pistol) return;

    pistol.ValidateScriptScope();
    pistol.GetScriptScope().propidx <- RandomInt(0, ::propper_models.len() - 1);

    pistol.ValidateScriptScope();

    local propIdx = pistol.GetScriptScope().propidx;

    local org = pistol.GetOrigin();
    local ang = pistol.GetAbsAngles();

    local offset = ::propper_offsets[propIdx].x + 64;

    local offVec = pistol.GetForwardVector();

    org.x += offVec.x * offset;
    org.y += offVec.y * offset;
    //org.z += offVec.z * offset - 16;
    //org.z += offset - 16;
    org.z += ::propper_z[propIdx]

    ang.y += ::propper_zRots[propIdx]

    ang.y = ang.y % 360;

    DevPrintL("propper model : " + ::propper_models[propIdx].tostring());

    pistol.GetScriptScope().prop <- SpawnEntityFromTable("prop_dynamic_override", 
    {
        model = ::propper_models[propIdx],
        origin = org,
        angles = ang,
        solid = 0
    })

    NetProps.SetPropBool(pistol.GetScriptScope().prop, "m_bForcePurgeFixedupStrings", true);

    DevPrintL("propper prop origin : " + pistol.GetScriptScope().prop.GetOrigin().tostring());

    pistol.GetScriptScope().prop.AcceptInput("SetParent", "!activator", pistol, null);

    pistol.GetScriptScope().prop.__KeyValueFromInt("rendermode", 2);
    pistol.GetScriptScope().prop.__KeyValueFromInt("renderamt", 0);
}
function PickupPropper()
{
    DevPrintL("Propper picked");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();

    if(!("prop" in pistol.GetScriptScope())) return;

    ////////////////
    
    pistol.GetScriptScope().prop.__KeyValueFromInt("rendermode", 2);
    pistol.GetScriptScope().prop.__KeyValueFromInt("renderamt", 127);
}
function UsePropper()
{
    DevPrintL("Propper used");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();

    if(!("prop" in pistol.GetScriptScope())) return;
    if(!pistol.GetScriptScope().prop) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze)
    {
        if(pistol.GetScriptScope().uses >= 0) pistol.GetScriptScope().uses += 1;
        return;
    }

    //DevPrintL("cheskc");
    ////////////////

    local propIdx = pistol.GetScriptScope().propidx;

    //local org = pistol.GetScriptScope().prop.GetAbsOrigin();
    //local ang = pistol.GetScriptScope().prop.GetAbsAngles();

    local org = pistol.GetOrigin();
    local ang = pistol.GetAbsAngles();

    local offset = ::propper_offsets[propIdx].x + 64;

    local offVec = pistol.GetForwardVector();

    org.x += offVec.x * offset;
    org.y += offVec.y * offset;
    //org.z += offVec.z * offset;
    org.z += ::propper_z[propIdx] + 32;

    ang.y += ::propper_zRots[propIdx]

    ang.y = ang.y % 360;

    local prop = SpawnEntityFromTable("prop_physics_override", 
    {
        model = ::propper_models[propIdx],
        origin = org,
        angles = ang,
    })
    NetProps.SetPropBool(prop, "m_bForcePurgeFixedupStrings", true);

    if(!player.GetScriptScope().isIndoors)
    {
        EntFireByHandle(prop, "Color", entityTints[::skyIdx], 0, null, null);
    }

    local vel = player.GetAbsVelocity();

    //vel.x = vel.x * 0.75;
    //vel.y = vel.y * 0.75;
    //vel.z = vel.z * 0.75;

    //prop.SetAbsVelocity(vel);
    prop.ApplyAbsVelocityImpulse(vel);

    DevPrintL("propper vel : " + vel.tostring() + ", prop vel : " + prop.GetAbsVelocity().tostring());


}
function ExhaustPropper()
{
    DevPrintL("Propper exhausted");

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();

    if(!("prop" in pistol.GetScriptScope())) return;
    if(!pistol.GetScriptScope().prop) return;

    //EntFireByHandle(pistol.GetScriptScope().prop, "ClearParent", "", 0.0, null, null);
    //EntFireByHandle(pistol.GetScriptScope().prop, "Kill", "", 0.0, null, null);

    //pistol.GetScriptScope().prop = null;

    pistol.GetScriptScope().prop.__KeyValueFromInt("rendermode", 2);
    pistol.GetScriptScope().prop.__KeyValueFromInt("renderamt", 0);

}

::imposter_cd <- 1.0;
function InitLamp()
{
    local pistol = activator;

    if(!pistol) return;

    pistol.ValidateScriptScope();

    local org = pistol.GetOrigin();
    local ang = pistol.GetAbsAngles();

    local offVec = pistol.GetForwardVector();

    org.x += offVec.x * 8;
    org.y += offVec.y * 8;
    org.z += offVec.z * 8;

    org.z += 24;

    /*
    pistol.GetScriptScope().light <- SpawnEntityFromTable("light_dynamic", {
        origin = org,
        lightcolor = "255 200 100 500",
        distance = 250,
        brightness = 3
    });

    DevPrintL(pistol.GetScriptScope().light);

    pistol.GetScriptScope().light.AcceptInput("TurnOn", "", null, null);
    */

    DevPrintL("Lamp Init");

    pistol.GetScriptScope().light <- SpawnEntityFromTable("light_dynamic", 
    {
        targetname = "light_item"
        origin = org,
        angles = QAngle(0,0,0),
        _light = "240 120 40 200",//"254 216 200 200",
        _inner_cone = 0,
        _cone = 0,
        brightness = 3,
        pitch = -90,
        spotlight_radius = 128,
        distance = 192,
        style = 1,
    })
    NetProps.SetPropBool(pistol.GetScriptScope().light, "m_bForcePurgeFixedupStrings", true);

    //EntFireByHandle(pistol.GetScriptScope().light, "TurnOn", "", 0, null, null);
    EntFireByHandle(pistol.GetScriptScope().light, "TurnOff", "", 0, null, null);

    pistol.GetScriptScope().light.AcceptInput("SetParent", "!activator", pistol, null);
}
function UseLamp()
{

    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();
    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze)
    {
        if(pistol.GetScriptScope().uses >= 0) pistol.GetScriptScope().uses += 1;
        return;
    }

    if(!("light" in pistol.GetScriptScope())) return;
    DevPrintL("Lamp used");
    //EntFireByHandle(pistol.GetScriptScope().light, "TurnOn", "", 0, null, null);
    
    EntFireByHandle(pistol.GetScriptScope().light, "Toggle", "", 0, null, null);
    //EntFireByHandle(pistol.GetScriptScope().light, "TurnOn");
    //EntFireByHandle(pistol.GetScriptScope().light, "Toggle")
    /*
    */
}


function PickupPhantom()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();
    player.ValidateScriptScope();

    player.GetScriptScope().is_phantom <- false;  

    

    pistol.GetScriptScope().phantom_orig <- null;
    pistol.GetScriptScope().is_phasing <- false;
    pistol.GetScriptScope().phase_z <- 0;

    //player.SetHealth(player.GetHealth() / 2);
    
}
::phantom_stride <- 4;
::phantom_stride_max <- 32;
::phantom_jump <- 72;
::phantomHPmult <- 2;

function UsePhantom()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();
    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0)
    {
        if(pistol.GetScriptScope().uses >= 0) pistol.GetScriptScope().uses += 1;
        return;
    }

    player.GetScriptScope().is_phantom = !player.GetScriptScope().is_phantom;

    if(player.GetScriptScope().is_phantom)
    {
        player.SetScriptOverlayMaterial("effects/combine_binocoverlay");

        player.__KeyValueFromInt("rendermode", 2);
        player.__KeyValueFromInt("renderamt", 155);

        player.SetHealth(player.GetHealth() * ::phantomHPmult);
    }
    else
    {
        player.SetScriptOverlayMaterial("");

        player.__KeyValueFromInt("rendermode", 2);
        player.__KeyValueFromInt("renderamt", 255);

        player.SetHealth(player.GetHealth() / ::phantomHPmult);
    }
}

function TickPhantom()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();
    player.ValidateScriptScope();

    if(!player.GetScriptScope().is_phantom) return; 
    
    local wPressed = ::IsWPressed(player);
    local spacePressed = ::IsSpacePressed(player);

    if(!pistol.GetScriptScope().phantom_orig)
    {
        pistol.GetScriptScope().phantom_orig = player.GetOrigin()
    }

    if(!("phantom_streak" in pistol.GetScriptScope()))
    {
        pistol.GetScriptScope().phantom_streak <- false;
    }

    if(!("phantom_orig_last" in pistol.GetScriptScope()))
    {
        pistol.GetScriptScope().phantom_orig_last <- null;
    }

    if(wPressed && pistol.GetScriptScope().phantom_streak)
    {
        //DevPrintL("is_phantom : " + pistol.GetScriptScope().is_phantom.tostring() + " phantom_streak : " + pistol.GetScriptScope().phantom_streak.tostring());

        local vel = player.GetAbsVelocity();

        local orig = player.GetOrigin();

        if(!pistol.GetScriptScope().phantom_orig)
        {
            pistol.GetScriptScope().phantom_orig = orig;
        }
        
        if(!pistol.GetScriptScope().phantom_orig_last)
        {
            pistol.GetScriptScope().phantom_orig_last = Vector(0,0,0);
        }

        local offset = ::GetDistance(orig, pistol.GetScriptScope().phantom_orig);

        local dir = player.GetForwardVector();

        orig.x += dir.x * min(::phantom_stride + offset, ::phantom_stride_max);
        orig.y += dir.y * min(::phantom_stride + offset, ::phantom_stride_max);

        pistol.GetScriptScope().phantom_orig = orig;

        //if((vel.z < 2 && vel.z > -2) || (pistol.GetScriptScope().phantom_orig_last == player.GetOrigin()))
        //if((vel.z < 2 && vel.z > -2) || (::GetDistance(pistol.GetScriptScope().phantom_orig_last, player.GetOrigin()) < 1))
        if(::GetDistance(pistol.GetScriptScope().phantom_orig_last, player.GetOrigin()) < 1)
        {

            player.SetAbsOrigin(orig);

            /*
            */
            if(pistol.GetScriptScope().is_phasing == false && orig.z != pistol.GetScriptScope().phase_z + ::phantom_jump)
            {
                pistol.GetScriptScope().phase_z = orig.z;
                pistol.GetScriptScope().is_phasing = true;
            }

            //DevPrintL("Origin : " + player.GetOrigin().tostring() + " last origin : " + pistol.GetScriptScope().phantom_orig_last.tostring());
        }
        else
        {
            pistol.GetScriptScope().is_phasing = false;
        }


        pistol.GetScriptScope().phantom_orig_last = player.GetOrigin();
    }
    else
    {
        pistol.GetScriptScope().phantom_orig = null;
    }

    if(wPressed == true && pistol.GetScriptScope().phantom_streak == false)
    {
        pistol.GetScriptScope().phantom_streak = true;
        pistol.GetScriptScope().phantom_orig_last = player.GetOrigin();
    }
    else if(wPressed == false && pistol.GetScriptScope().phantom_streak == true)
    {
        pistol.GetScriptScope().phantom_streak <- false;
    }

    if(spacePressed && pistol.GetScriptScope().is_phasing)
    {
        local orig = player.GetOrigin();

        if(orig.z - pistol.GetScriptScope().phase_z < ::phantom_jump)
        {
            orig.z += ::phantom_stride / 2;
            player.SetOrigin(orig);
        }
        /*
        else
        {
            player.SetOrigin(pistol.GetScriptScope().phase_z + ::phantom_jump);
        }
        */
    }
}

function DropPhantom()
{
    local pistol = activator;
    local player = caller;

    if(!pistol) return;
    if(!player) return;
    
    if(!player.IsValid()) return;
    if(!player.IsPlayer()) return;

    pistol.ValidateScriptScope();

    local is_stale = pistol.GetScriptScope().roundcount != ::roundcount;

    if(player.GetScriptScope().is_phantom && !is_stale)
    {
        player.SetHealth(player.GetHealth() / ::phantomHPmult);
    }

    player.GetScriptScope().is_phantom <- false;   

    player.__KeyValueFromInt("rendermode", 2);
    player.__KeyValueFromInt("renderamt", 255);

    player.SetScriptOverlayMaterial("");

    //if(pistol.GetScriptScope().roundcount != ::roundcount)

    //player.SetHealth(player.GetHealth() * 2);
}

::item_list <- [
    /*
    {
        NAME = ""
        DESC = ""
        CD = 1.0
        DUR = null
        TICK = 1.0
        USES = null

        ON_INIT = null
        ON_PICKUP = null
        ON_DROP = null
        ON_USE = null
        ON_TICK = null
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = null

        MODE_NAME = ""
    }
    */
    {
        NAME = "Ant Man"
        DESC = ""
        CD = null
        DUR = null
        TICK = 0.1
        USES = null

        ON_INIT = null
        ON_PICKUP = "PickupAntman"
        ON_DROP = "DropAntman"
        ON_USE = null
        ON_TICK = null
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = "11111008"

        MODE_NAME = "ants"
    }
    /*
    {
        NAME = "Low Gravity"
        DESC = "Press E to toggle low gravity\n Usage limit : " + ::lowgrav_time.tostring() + "s"
        CD = ::lowgrav_cd
        DUR = null
        TICK = ::lowgrav_tick
        USES = null

        ON_INIT = "InitLowgrav"
        ON_PICKUP = null
        ON_DROP = "DropLowgrav"
        ON_USE = "UseLowgrav"
        ON_TICK = "TickLowgrav"
        POST_USE = null
        ON_EXHAUSTED = null
    }
    */
    {
        NAME = "Stealth"
        DESC = "You turn invisible when you move slowly"
        CD = null
        DUR = null
        TICK = 0.03
        USES = null

        ON_INIT = null
        ON_PICKUP = "PickupStealth"
        ON_DROP = "DropStealth"
        ON_USE = null
        ON_TICK = "TickStealth"
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = "11111009"

        MODE_NAME = "stealth"
    }
    {
        NAME = "Imposter"
        DESC = "Press E to switch between Zombie and Human skin"//\nCooldown : " + ::imposter_cd.tostring() + "s"
        CD = ::imposter_cd
        DUR = null
        TICK = 0.03
        USES = null

        ON_INIT = null
        ON_PICKUP = "PickupImposter"
        ON_DROP = "DropImposter"
        ON_USE = "UseImposter"
        ON_TICK = "TickImposter"
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = "11111010"

        MODE_NAME = "imposters"
    }
    {
        NAME = "Propper"
        DESC = "Press E to spawn props\n Usage limit : " + ::propper_uses.tostring() + " props"
        CD = 0.5
        DUR = null
        TICK = 0.03
        USES = ::propper_uses

        ON_INIT = "InitPropper"
        ON_PICKUP = "PickupPropper"
        ON_DROP = null
        ON_USE = "UsePropper"
        ON_TICK = null
        POST_USE = null
        ON_EXHAUSTED = "ExhaustPropper"
        HAMMERID = "11111011"

        MODE_NAME = "props"
    }
    {
        NAME = "Lantern"
        DESC = "Press E to toggle light"
        CD = 0.5
        DUR = null
        TICK = 0.03
        USES = null

        ON_INIT = "InitLamp"
        ON_PICKUP = null
        ON_DROP = null
        ON_USE = "UseLamp"
        ON_TICK = null
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = "11111012"

        MODE_NAME = "lamp"
    }
    {
        NAME = "Phantom"
        DESC = "Press E to toggle phantom mode \n You can phase through walls and objects when activated \nRestricted areas deal damage,"
        CD = 1.5
        DUR = null
        TICK = 0.03
        USES = null

        ON_INIT = null
        ON_PICKUP = "PickupPhantom"
        ON_DROP = "DropPhantom"
        ON_USE = "UsePhantom"
        ON_TICK = "TickPhantom"
        POST_USE = null
        ON_EXHAUSTED = null
        HAMMERID = "11111013"

        MODE_NAME = "ghosts"
    }
    /*
    */
]
::ct_item_class <- "weapon_deagle";

//::item_entities <- []

::item_use_delay <- 0.1;

function CreateCtItem(holster, item_table)
{
    local org = holster.GetOrigin();
    local ang = holster.GetAbsAngles();

    org.z += 30;


    local pistol = SpawnEntityFromTable(::ct_item_class, {
        origin = org
        angles = ang
        spawnflags = 1
    });

    //::item_entities.append(pistol);
    NetProps.SetPropBool(pistol, "m_bForcePurgeFixedupStrings", true);

    pistol.ValidateScriptScope();


    //pistol.GetScriptScope().shouldkill <- false;
    pistol.GetScriptScope().roundcount <- ::roundcount;
    pistol.GetScriptScope().user <- null;
    //pistol.GetScriptScope().incd <- false;
    //pistol.GetScriptScope().inuse <- false;
    pistol.GetScriptScope().usetime <- 0.0;
    pistol.GetScriptScope().cdtime <- 0.0;
    pistol.GetScriptScope()["ItemUpdate"] <- function (){}

    if(item_table.USES)
    {
        pistol.GetScriptScope().uses <- item_table.USES;
    }
    else
    {
        pistol.GetScriptScope().uses <- -1;
    }

    if(::itemgtext==null||!::itemgtext.IsValid())
    {
        ::itemgtext = Entities.CreateByClassname("game_text");
        ::itemgtext.__KeyValueFromInt("channel",::itemgtext_channel);
        ::itemgtext.__KeyValueFromInt("spawnflags",0);
        ::itemgtext.__KeyValueFromInt("effect",0);
        ::itemgtext.__KeyValueFromFloat("x",-1);
        ::itemgtext.__KeyValueFromFloat("y",0.10);
        ::itemgtext.__KeyValueFromVector("color",Vector(255,0,0));
        ::itemgtext.__KeyValueFromFloat("fadein",0.00);
        ::itemgtext.__KeyValueFromFloat("fadeout",1.00);
        ::itemgtext.__KeyValueFromFloat("holdtime",::itemgtext_holdtime);
        ::itemgtext.ValidateScriptScope();
        ::itemgtext.GetScriptScope().printqueue <- [];
        ::itemgtext.GetScriptScope().TickPrint <- function()
        {
            EntFireByHandle(self,"RunScriptCode","TickPrint();",0.01,null,null);
            if(printqueue.len()<=0)return;
            local pq = printqueue[0];
            printqueue.remove(0);
            if(pq.handle==null||!pq.handle.IsValid())return;
            self.__KeyValueFromString("message",pq.message);
            EntFireByHandle(self,"Display","",0.00,pq.handle,null);
        }
        EntFireByHandle(::itemgtext,"RunScriptCode","TickPrint();",0.01,null,null);
    }

    if(::itemgtext2==null||!::itemgtext2.IsValid())
    {
        ::itemgtext2 = Entities.CreateByClassname("game_text");
        ::itemgtext2.__KeyValueFromInt("channel",::itemgtext_channel);
        ::itemgtext2.__KeyValueFromInt("spawnflags",0);
        ::itemgtext2.__KeyValueFromInt("effect",0);
        ::itemgtext2.__KeyValueFromFloat("x",-1);
        ::itemgtext2.__KeyValueFromFloat("y",0.10);
        ::itemgtext2.__KeyValueFromVector("color",Vector(0,140,255));
        ::itemgtext2.__KeyValueFromFloat("fadein",0.00);
        ::itemgtext2.__KeyValueFromFloat("fadeout",1.00);
        ::itemgtext2.__KeyValueFromFloat("holdtime",::itemgtext_holdtime);
        ::itemgtext2.ValidateScriptScope();
        ::itemgtext2.GetScriptScope().printqueue <- [];
        ::itemgtext2.GetScriptScope().TickPrint <- function()
        {
            EntFireByHandle(self,"RunScriptCode","TickPrint();",0.01,null,null);
            if(printqueue.len()<=0)return;
            local pq = printqueue[0];
            printqueue.remove(0);
            if(pq.handle==null||!pq.handle.IsValid())return;
            self.__KeyValueFromString("message",pq.message);
            EntFireByHandle(self,"Display","",0.00,pq.handle,null);
        }
        EntFireByHandle(::itemgtext2,"RunScriptCode","TickPrint();",0.01,null,null);
    }

    if(item_table.ON_INIT)
    {
        DevPrintL("item init");
        EntFireByHandle(::manager,"RunScriptCode",item_table.ON_INIT + "()", 0, pistol, null);
    }
    //return;

    pistol.GetScriptScope()["ItemUpdate"] = function ()
    {
        if(!pistol) {return null}
        if(!pistol.IsValid()) {NetProps.SetPropString(self, "m_iszScriptThinkFunction", ""); return null};
        if(!item_table) {NetProps.SetPropString(self, "m_iszScriptThinkFunction", ""); return null};

        pistol.ValidateScriptScope();

        

        local player = pistol.GetOwner();

        if(player)
        {
            if(!player.IsValid())player = null;
            if(!player.IsPlayer())player = null;
        }

        //if(pistol.GetScriptScope().shouldkill)//::roundcount
        if(pistol.GetScriptScope().roundcount != ::roundcount)
        {
            player = null;   
        }



        if(pistol.GetScriptScope().uses == 0)
        {
            if(item_table.ON_EXHAUSTED)
            {
                EntFireByHandle(::manager,"RunScriptCode",item_table.ON_EXHAUSTED + "()", 0, pistol, pistol.GetScriptScope().user);
            }

                //AddThinkToEnt(pistol, null);
                NetProps.SetPropString(self, "m_iszScriptThinkFunction", "");
                
                return null;
                //return 1000000;

        }

        //if(pistol.GetScriptScope().inuse)
        if(pistol.GetScriptScope().usetime > 0)
        {
            //pistol.GetScriptScope().inuse = false;

            pistol.GetScriptScope().usetime += item_table.TICK;

            //if(item_table.POST_USE)
            if(pistol.GetScriptScope().usetime > item_table.DUR)
            {
                DevPrintL("item Post Use");

                pistol.GetScriptScope().usetime = 0.0;

                EntFireByHandle(::manager,"RunScriptCode",item_table.POST_USE + "()", 0, pistol, pistol.GetScriptScope().user);
            }
        }

        if(pistol.GetScriptScope().cdtime > 0)
        {
            pistol.GetScriptScope().cdtime += item_table.TICK;

            if(pistol.GetScriptScope().cdtime > item_table.CD)
            {
                pistol.GetScriptScope().cdtime = 0.0;
            }
        }


        

        if(pistol.GetScriptScope().user != player && pistol.GetScriptScope().user)
        {
            if(item_table.ON_DROP) 
            {
                DevPrintL("item dropped");

                EntFireByHandle(::manager,"RunScriptCode",item_table.ON_DROP + "()", 0, pistol, pistol.GetScriptScope().user);
            }

            pistol.GetScriptScope().user = null;
        }

        

        if(player)
        {
            if(pistol.GetScriptScope().user == null)
            {
                pistol.GetScriptScope().user = player;

                if(::itemgtext2)
                {
                    ::itemgtext2.GetScriptScope().printqueue.push({message=item_table.NAME+"\n"+item_table.DESC,handle=player});
                }

                if(item_table.ON_PICKUP) 
                {
                    DevPrintL("item picked up");
                    EntFireByHandle(::manager,"RunScriptCode",item_table.ON_PICKUP + "()", 0, pistol, player);
                }

                local ammoTypeIdx = NetProps.GetPropInt(pistol, "m_iPrimaryAmmoType");
                NetProps.SetPropIntArray(player, "m_iAmmo", 69000, ammoTypeIdx);
            }

            if(item_table.ON_TICK)
            {
                //DevPrintL("item tick");

                EntFireByHandle(::manager,"RunScriptCode",item_table.ON_TICK + "()", 0, pistol, player);

                /*
                if(!::is_round_active && player)
                {
                    pistol.GetScriptScope().user = null;

                    if(item_table.ON_DROP) 
                    {
                        DevPrintL("item dropped");

                        EntFireByHandle(::manager,"RunScriptCode",item_table.ON_DROP + "()", 0, pistol, pistol.GetScriptScope().user);
                    }

                    KillThink(pistol);
                }
                */
            }

            if(item_table.ON_USE && ::IsUseKeyPressed(player) 
                && item_table.CD 
                && pistol.GetScriptScope().uses != 0
                && pistol.GetScriptScope().usetime == 0
                && pistol.GetScriptScope().cdtime == 0
                && player.GetScriptScope().use_freeze == 0
                //&& pistol.GetScriptScope().incd == false
                //&& pistol.GetScriptScope().inuse == false
                //&& ::iw_round_active
                )
            {
                DevPrintL("item used");
                DevPrintL("Useage Freeze : " + player.GetScriptScope().use_freeze.tostring());

                if(pistol.GetScriptScope().uses > 0)
                {
                    pistol.GetScriptScope().uses += -1;
                }
                

                EntFireByHandle(::manager,"RunScriptCode",item_table.ON_USE + "()", ::item_use_delay, pistol, player);

                if(item_table.DUR)
                {
                    //pistol.GetScriptScope().inuse = true;
                    //StartCooldown()

                    //EntFireByHandle(::manager,"RunScriptCode","StartDuration();", 0, pistol, player);
                    //EntFireByHandle(::manager,"RunScriptCode","EndDuration();", item_table.DUR, pistol, player);

                    pistol.GetScriptScope().usetime += item_table.TICK;

                    //return item_table.DUR;
                }
                else
                {
                    //pistol.GetScriptScope().incd = true;
                    //EntFireByHandle(::manager,"RunScriptCode","StartCooldown();", 0, pistol, player);
                    //EntFireByHandle(::manager,"RunScriptCode","EndCooldown();", item_table.CD, pistol, player);

                    pistol.GetScriptScope().cdtime += item_table.TICK;

                    //return item_table.CD;
                }
            }

            if(pistol.GetScriptScope().roundcount != ::roundcount)
            {
                KillThink(pistol);
            }

            return item_table.TICK;
        }

        

        return 0.1;
    }

    AddThinkToEnt(pistol, "ItemUpdate");
}
function StartCooldown()
{
    local pistol = activator;

    if(!pistol) return;

    pistol.GetScriptScope().incd <- true;
}
function EndCooldown()
{
    local pistol = activator;

    if(!pistol) return;

    if(("cd" in pistol.GetScriptScope()))
    {
        pistol.GetScriptScope().incd = false;
    }
}
function StartDuration()
{
    local pistol = activator;

    if(!pistol) return;

    pistol.GetScriptScope().inuse <- true;
}
function EndDuration()
{
    local pistol = activator;

    if(!pistol) return;

    if(("inuse" in pistol.GetScriptScope()))
    {
        pistol.GetScriptScope().inuse = false;
    }
}

function KillPlayer(victim, attacker)
{
    if(!victim)
        return false;
    if(!victim.IsValid())
        return false;
    if(!victim.GetClassname() == "player")
        return false;

    if(!("killer" in victim.GetScriptScope())) victim.GetScriptScope().killer <- null;;

    EntFireByHandle(victim,"SetHealth","-1",0, null, null);

    victim.GetScriptScope().killer = attacker;
}
function HurtPlayer(victim, attacker, damage, selfkill = false, teamkill = false)
{
    if(!victim)
        return false;
    if(!victim.IsValid() || damage < 0)
        return false;
    //if(!victim.GetClassname() == "player")
    if(!victim.IsPlayer())
        return false;

    if(!("attacker" in victim.GetScriptScope()))
    {
        victim.GetScriptScope().attacker <- null;
    }
        //victim.GetScriptScope().attacker <- attacker;
    //else
        //victim.GetScriptScope().attacker = attacker;
        /*
        */

    if(attacker) 
    {
        if(attacker.IsValid()) 
        {
            if(attacker.GetTeam() == victim.GetTeam() && !teamkill && !selfkill)
                return false;
        }
    }

    if(!("killer" in victim.GetScriptScope())) victim.GetScriptScope().killer <- null;;

    if(victim.GetHealth() > damage)
    {
        //victim.SetHealth(victim.GetHealth() - damage);
        EntFireByHandle(victim,"SetHealth",(victim.GetHealth() - damage).tostring(),0, null, null);
        victim.GetScriptScope().killer = null;

        //EntFireByHandle(victim,"Hurt","",0.00,attacker,null);
        
        return true;
    }
    else
    {
        victim.GetScriptScope().attacker = attacker;

        EntFireByHandle(victim,"SetHealth","-1",0, null, null);
        victim.GetScriptScope().killer = attacker;
        
        /*
        if(attacker)
        {
            if(attacker.IsValid() && false)
            {
                local gsc = Entities.CreateByClassname("game_score");
                gsc.__KeyValueFromInt("points",1);

                EntFireByHandle(gsc,"ApplyScore","",0.00,attacker,null);
                EntFireByHandle(gsc,"Kill","",1.00,null,null);
            }
        }
        */

        return false;
    }
}
function KnifePlayer()
{
    local attacker = activator.GetScriptScope().attacker;
    //local damage = attacker.GetScriptScope().knife_damage;
    local damage = attacker.GetScriptScope().damage;

    HurtPlayer(activator, attacker, damage);
}


::VomiterHealth <- 7500
::VomiterKnifeDmg <- 75
::VomiterModel <- "models/player/night_fighter/cso2_zombie/normal/zombie_normal.mdl";
::VomiterSound <- "steroids!!!!/sfx/Boomer_Vomit_01.wav";
//::VomiterSound <- "Sfx.Vomit";
::VomitCD <- 15;
::VomitTick <- 0.05;
::VomitDuration <- 3.0;
::VomitBlindDuration <- 7.0;
::VomitHurtDamage <- 4;

PrecacheModel(VomiterModel);
PrecacheSound(VomiterSound);

function VomitAttack3()
{
    if(!activator)return;
    if(!activator.IsValid())return;

    local origin = activator.GetOrigin();

    activator.ValidateScriptScope();

    local player = activator;

    //local poisonTint = entityTintVec[skyIdx];
    local poisonTint = playerTintVec[skyIdx];
    poisonTint.x *= 1;
    poisonTint.z *= 0.1;

    local trace =
	{
		start = player.EyePosition(),
		end = player.EyePosition() + player.EyeAngles().Forward() * 80,
		ignore = player,
		mask = 0x4600400B,//1107296257, // CONTENTS_SOLID|CONTENTS_MONSTER|CONTENTS_HITBOX
		filter = function(entity)
		{
			if (entity.IsPlayer())
			{
				// if player is on red team, accept the hit and continue
				if (entity.GetTeam() == 3 && !("has_vomit" in entity.GetScriptScope())) 
                {
                    DevPrintL("player vomitted on");

                    EntFire("manager","RunScriptCode","BeginVomitAttack();", 0, entity);

                    EntFireByHandle(::manager,"RunScriptCode","VomitHurtTick3(" + ::VomitBlindDuration.tostring() + ");", 0.1, entity, player);

                    EntFire("manager","RunScriptCode","EndVomitAttack();", ::VomitBlindDuration + 0.5, entity);

					return TRACE_OK_CONTINUE;
                }
				// player is not on red team, continue but don't accept hit
				else
					return TRACE_CONTINUE;
			}
            else if(entity.GetClassname() == "prop_physics")
            {
                entity.__KeyValueFromString("rendercolor", ColorToString(poisonTint));

                return TRACE_OK_CONTINUE;
            }
			
			// hit something that isn't a player, stop
			return TRACE_STOP;
		}
	};

    //DebugDrawLine(trace.start, trace.end, 255, 0, 0, false, 15.0);

	TraceLineGather(trace);
}

function VomitAttack2()
{
    //player.GetScriptScope().vomit_particle
    if(!activator)return;
    if(!activator.IsValid())return;

    local origin = activator.GetOrigin();

    activator.ValidateScriptScope();

    activator.GetScriptScope().vomit_origin <- origin;

    
    local rot = activator.EyeAngles()
	local dir = ::AnglesToDir(rot);
    local dirmag = GetMagnitude(dir);

    dir.x = dir.x / dirmag;
    dir.y = dir.y / dirmag;
    dir.z = dir.z / dirmag;
    
    //for(local h;h=Entities.FindByClassnameWithin(h,"player",activator.GetOrigin()+(activator.GetForwardVector()*30),35);)
    for(local h;h=Entities.FindByClassnameWithin(h,"player",activator.GetOrigin()+(dir*30),35);)
    {
        h.ValidateScriptScope();

        if(h.GetTeam() == 3 && !("has_vomit" in h.GetScriptScope()))
        {
            if(!("attacker" in h.GetScriptScope()))
                h.GetScriptScope().attacker <- activator;
            else
                h.GetScriptScope().attacker = activator;

                DevPrintL("vomitt");

            EntFire("manager","RunScriptCode","BeginVomitAttack();", 0, h);

            EntFire("manager","RunScriptCode","VomitHurtTick(" + ::VomitBlindDuration.tostring() + ");", 0.0, h);

            EntFire("manager","RunScriptCode","EndVomitAttack();", ::VomitBlindDuration + 0.2, h);
        }
    }
}

function VomitAttack(attacker, victim)
{
    if(!attacker || !victim)return;
    if(!attacker.IsValid() || !victim.IsValid())return;
    
    victim.ValidateScriptScope();

    if(!("attacker" in victim.GetScriptScope()))
        victim.GetScriptScope().attacker <- attacker;
    else
        victim.GetScriptScope().attacker = attacker;

    EntFire("manager","RunScriptCode","BeginVomitAttack();", 0, victim);

    EntFire("manager","RunScriptCode","VomitHurtTick(" + ::VomitBlindDuration.tostring() + ");", 0.0, victim);

    EntFire("manager","RunScriptCode","EndVomitAttack();", ::VomitBlindDuration + 0.2, victim);
}

function BeginVomitAttack()
{
    if(activator==null||!activator.IsValid())return;

    EntFire("client","Command","r_screenoverlay steroids!!!!/overlays/vomit_overlay", 0.00, activator);

    activator.ValidateScriptScope();
    activator.GetScriptScope().has_vomit <- true;

    local poisonTint = playerTintVec[skyIdx];
    poisonTint.x *= 1;
    poisonTint.z *= 0.1;

    activator.GetScriptScope().tintcol <- ColorToString(poisonTint);
}
function EndVomitAttack()
{
    if(activator==null||!activator.IsValid())return;

    EntFire("client","Command","r_screenoverlay XXX_NULL_XXX", ::VomitBlindDuration, activator);

    //activator.__KeyValueFromString("rendercolor", entityTints[skyIdx]);
    activator.__KeyValueFromString("rendercolor", playerTints[skyIdx]);
    
    delete activator.GetScriptScope().has_vomit;
    activator.GetScriptScope().tintcol <- null;
}
function VomitHurtTick(hurtleft)
{
    if(activator==null||!activator.IsValid())return;
    if(hurtleft == 0)
        return;

    //local poisonTint = entityTintVec[skyIdx];
    local poisonTint = playerTintVec[skyIdx];
    poisonTint.x *= 1;
    poisonTint.z *= 0.1;

    activator.__KeyValueFromString("rendercolor", ColorToString(poisonTint));

    activator.EmitSound("Player.Death");

    if(activator.GetHealth() > ::VomitHurtDamage)
    {
        activator.TakeDamage(::VomitHurtDamage, 1, null);

        local variation = RandomFloat(-0.25, 0.25);

        EntFire("manager","RunScriptCode","VomitHurtTick(" + (hurtleft - 1).tostring() + ");", 1 + variation, activator);
    }
    else
    {
        activator.TakeDamage(1000000, 1, null);
    }
}

function VomitHurtTick3(hurtleft)
{
    //DevPrintL("vomit victim : " + activator);
    //DevPrintL("vomit attacker : " + caller);

    if(activator==null || caller==null)return;
    //if(!activator.IsValid() || !caller.IsValid())return;
    if(hurtleft == 0)
        return;
    if(!activator.IsAlive()) return;

    DevPrintL("vomit tick55");


    //local poisonTint = entityTintVec[skyIdx];
    local poisonTint = playerTintVec[skyIdx];
    poisonTint.x *= 1;
    poisonTint.z *= 0.1;

    activator.__KeyValueFromString("rendercolor", ColorToString(poisonTint));

    activator.EmitSound("Player.Death");

    //if(!("attacker" in activator.GetScriptScope()))
        //activator.GetScriptScope().attacker <- null;//activator;
    //else
        //activator.GetScriptScope().attacker = null;//activator;

    //local health = activator.GetHealth();

    /*
    if(activator.GetHealth() > ::VomitHurtDamage)
    {
        //activator.TakeDamage(::VomitHurtDamage, 8, null);
        //activator.SetHealth(health - ::VomitHurtDamage);
        //activator.SetHealth(activator.GetHealth() - ::VomitHurtDamage);
        EntFireByHandle(activator,"SetHealth",(activator.GetHealth() - ::VomitHurtDamage).tostring(),0, null, null);

        local variation = RandomFloat(-0.25, 0.25);

        //EntFire("manager","RunScriptCode","VomitHurtTick(" + (hurtleft - 1).tostring() + ");", 1 + variation, activator);
        EntFireByHandle(::manager,"RunScriptCode","VomitHurtTick3(" + (hurtleft - 1).tostring() + ");", 1 + variation, activator, caller);
    }
    else
    {
        activator.GetScriptScope().attacker = caller;//activator;

        //activator.TakeDamage(1000000, 8, null);
        //activator.SetHealth(-1);
        EntFireByHandle(activator,"SetHealth", "-1",0, null, null);
    }
    */


    HurtPlayer(activator, caller, ::VomitHurtDamage/2);

    //DevPrintL("check 55hwy7");

    if(activator.IsAlive())
    {
        local variation = RandomFloat(-0.25, 0.25);

        //EntFireByHandle(::manager,"RunScriptCode","VomitHurtTick3(" + (hurtleft - 1).tostring() + ");", 1 + variation, activator, caller);
        EntFireByHandle(::manager,"RunScriptCode","VomitHurtTick3(" + (hurtleft - 0.5).tostring() + ");", 0.5, activator, caller);
    }

    DevPrintL("victim health : " + activator.GetHealth().tostring())
}

::DestroyerHealth <- 15000
::DestroyerKnifeDmg <- 150
::DestroyerModel <- "models/player/night_fighter_kodua/sourcem.ru/infected/charger.mdl";
//::DestroyerSound <- "steroids!!!!/sfx/tp_tpbounce.mp3";
::DestroyerSound <- "steroids!!!!/sfx/fz_alert_close1.wav";
//::DestroyerSound <- "Sfx.ChargerPush";
//::DestroyerParticles <- "paranoid_4.pcf::hunter_projectile_explosion_2i";
::DestroyerCD <- 15;
::DestroyerTick <- 0.05;
::DestroyerDuration <- 0.5;
::DestroyerPushVelocity <- 300;
::DestroyerRadius <- 100;
::DestroyerHurtDamage <- 45;

PrecacheModel(::DestroyerModel);
PrecacheSound(::DestroyerSound);

function DestructionAttack(attacker, victim)
{
    victim.ValidateScriptScope();

    if(!("attacker" in victim.GetScriptScope()))
        victim.GetScriptScope().attacker <- attacker;
    else
        victim.GetScriptScope().attacker = attacker;

    if(victim.GetClassname() == "player")
    {

    }
    else if(victim.GetClassname() == "prop_physics")
    {
        //EntFire("manager","RunScriptCode","BeginPropDestruction();", 0, victim);

        /*
        local explosion = Entities.CreateByClassname("env_physexplosion");
        explosion.SetAbsOrigin(attacker.GetOrigin());//magnitude
        explosion.__KeyValueFromFloat( "magnitude", 1500 );
        explosion.__KeyValueFromFloat( "radius", 300 );

        local explosionWave = Entities.CreateByClassname("env_explosion");
        explosionWave.SetAbsOrigin(attacker.GetOrigin());//magnitude
        explosionWave.__KeyValueFromInt( "magnitude", 1500 );
        explosionWave.__KeyValueFromInt( "radius", 1 );
        explosionWave.__KeyValueFromString( "fireballsprite", "sprites/heatwave.vmt");
        explosionWave.__KeyValueFromString( "ignoredEntity", attacker.GetName());

        EntFireByHandle(explosion, "Explode", "", 0, null, null);
        EntFireByHandle(explosionWave, "Explode", "", 0, null, null);
        */

        

        EntFire("manager","RunScriptCode","EndPropDestruction();", ::DestroyerDuration, victim);
    }
}
function EndPropDestruction()
{
     if(activator==null||!activator.IsValid())return;

    local pushvec = (activator.GetOrigin() - activator.GetScriptScope().attacker.GetOrigin());

    if(pushvec.Length() < ::DestroyerRadius)
    {
        DevPrintL("destroy!!")
        activator.__KeyValueFromFloat( "ExplodeDamage", 10 );
        activator.__KeyValueFromFloat( "ExplodeRadius", 100 );

        //EntFireByHandle(activator,"SetHealth","0",0.00, null,null);

        //activator.Destroy();
    }
}

::FarterHealth <- 5000
::FarterKnifeDmg <- 100
::FarterModel <- "models/player/eminem/l4d2/boomette/boomette_v2.mdl";
::FarterSounds <- [
    "steroids!!!!/sfx/Fart1.mp3",
    "steroids!!!!/sfx/Fart1.mp3",
    "steroids!!!!/sfx/Fart1.mp3",
    "steroids!!!!/sfx/Fart2.mp3",
    "steroids!!!!/sfx/Fart3.mp3",
    "steroids!!!!/sfx/Fart4.mp3",
    "steroids!!!!/sfx/Fart5.mp3",
    "steroids!!!!/sfx/Fart6.mp3",
    /*
    "Sfx.Farting1",
    "Sfx.Farting2",
    "Sfx.Farting3",
    "Sfx.Farting4",
    "Sfx.Farting5",
    "Sfx.Farting6",
    */
];
::FarterDuration <- 10;
//::FarterRadius <- 195;
//::FarterRadius <- 85;
::FarterRadius <- 90;
::FarterHeight <- 140;
::FarterHurtDamage <- 30;
::FarterCD <- 25;
::FarterTick <- 0.05;
::FarterSpeed <- 0.75;
::FarterGrav <- 1;

::sound_clientcmd <- null;



for(local s = 0; s < ::FarterSounds.len(); s++)
{
    PrecacheSound(::FarterSounds[s]);
}
PrecacheModel(::FarterModel);

function FartAttack()
{
    if(!activator)return;
    if(!activator.IsValid())return;

    local origin = activator.GetOrigin();

    activator.ValidateScriptScope();

    //activator.GetScriptScope().fart_origin <- origin;

    //EntFire("manager","RunScriptCode","FartHurtTick(" + ::FarterDuration.tostring() + ");", 0.0, activator);
    EntFire("manager","RunScriptCode","FartHurtTick(Vector(" 
            + origin.x + "," 
            + origin.y + "," 
            + origin.z + ")" 
        + ");", 0.5, activator);
}

function EmitPowerupRefillSound()
{
    if(activator==null||!activator.IsValid())return;

    //activator.EmitSound("Chain.BulletImpact");
    //activator.EmitSound("Chain.BulletImpact");
    //activator.EmitSound("Chain.BulletImpact");

    if(::sound_clientcmd==null)::sound_clientcmd = Entities.CreateByClassname("point_clientcommand");
    {
        EntFireByHandle(::sound_clientcmd,"Command","play Chain.BulletImpact",0.00,activator,null);
    }
}

function CloneVec(v)
{
    return Vector(v.x, v.y, v.z);
}

function FartHurtTick(fartorig, hurtleft = -10000)
{
    if(activator==null||!activator.IsValid())return;
    if(hurtleft == -10000)
    {
        hurtleft = ::FarterDuration;
    }
    else if(hurtleft <= 0)
    {
        return;
    }
    
    DevPrintL("hurt left : " + hurtleft.tostring());
    /*
    if(hurtleft <= 0)
    {
        delete activator.GetScriptScope().fart_origin;
        return;
    }
    */

    activator.ValidateScriptScope();

    //if(!("fart_origin" in activator.GetScriptScope()))return;

    //local fartorig = CloneVec(activator.GetScriptScope().fart_origin);

    local srchorg = CloneVec(fartorig); 
    srchorg.z += ::FarterRadius;

    local srchrad = ::FarterRadius * 1.7320508;

    DevPrintL("Fart Origin : " + fartorig.tostring());
    DevPrintL("Fart Search Origin : " + srchorg.tostring());
    DevPrintL("Fart Search Radius : " + srchrad.tostring());

    for(local h;h=Entities.FindByClassnameWithin(h,"player", srchorg, srchrad);)
    {
        if(!h.IsAlive()) continue;
        //if(HurtPlayer(activator, null, ::FarterHurtDamage/2))
        local orig = h.GetOrigin();
        local rad = ::GetDistance(Vector(orig.x, orig.y, 0), Vector(fartorig.x, fartorig.y, 0));

        DevPrintL("Fart Origin : " + fartorig.tostring());
        DevPrintL("Fart Radius : " + rad.tostring());

        if (orig.z - fartorig.z <= ::FarterHeight && rad <= ::FarterRadius)
        {
            DevPrintL("Fart Hurt");
            //if(HurtPlayer(h, activator, ::FarterHurtDamage/2, true))
            if(HurtPlayer(h, activator, ::FarterHurtDamage/2))
            {
                //activator.EmitSound("Flesh.BulletImpact");
                h.EmitSound("Flesh.BulletImpact");
            }
        }
        
    }

    //EntFire("manager","RunScriptCode","FartHurtTick(" + (hurtleft - 0.5).tostring() + ");", 0.5, activator);
    EntFire("manager","RunScriptCode","FartHurtTick("
            + "Vector(" 
                + fartorig.x + "," 
                + fartorig.y + "," 
                + fartorig.z + ")" 
            + ","
            + (hurtleft - 0.5).tostring()
        + ");", 0.5, activator);
}
function BeginFartAttack()
{
    //
}
function EndFartAttack()
{
    //
}

::JumpFactor <- 1.0;

function JumpLaunch(jumpleft)
{
    if(!activator)return;
    if(!activator.IsValid())return;

    local rot = activator.EyeAngles()
	local dir = ::AnglesToDir(rot);
    local dirmag = GetMagnitude(dir);

    dir.x = dir.x / dirmag;
    dir.y = dir.y / dirmag;
    dir.z = dir.z / dirmag;

    local myVel = activator.GetAbsVelocity();

    //activator.SetAbsVelocity((dir * ::JumperVel) + Vector(0,0,50) + myVel);
    activator.SetAbsVelocity((dir * ::JumperVel) + Vector(0,0,50));

    EntFire("manager","RunScriptCode","JumpAccent(" + (jumpleft).tostring() + ");", 0.1, activator);
}
function JumpAccent(jumpleft)
{
    if(!activator)return;
    if(!activator.IsValid())return;
    if(jumpleft <= 0)
    {
        //delete activator.GetScriptScope().jump_vel;
        return;
    }

    local rot = activator.EyeAngles()
	local dir = ::AnglesToDir(rot);
    local dirmag = GetMagnitude(dir);

    dir.x = dir.x / dirmag;
    dir.y = dir.y / dirmag;
    dir.z = dir.z / dirmag;

    //local vel = activator.GetVelocity();
    //local lift = dir.z * GetMagnitude(vel);

    //vel.z = lift * ::JumpFactor;
    //vel.z = 0.00 + 600;//lift * ::JumpFactor;
    
    //printl(dir);
    //printl(GetMagnitude(vel));

    //local newvel = Vector(vel);

    local myVel = activator.GetAbsVelocity();
    local velMag = GetMagnitude(myVel);

    //myVel.z += dir.z * ::JumperVel;
    myVel.x += dir.x * 5;
    myVel.y += dir.y * 5;
    myVel.z = dir.z * ::JumperVel + 50;

    activator.SetAbsVelocity(myVel);

    //activator.SetVelocity((dir * ::JumperVel) + Vector(0,0,50));

    
    EntFire("manager","RunScriptCode","JumpAccent(" + (jumpleft - 0.1).tostring() + ");", 0.1, activator);
}

//
::JumperModel <- "models/player/night_fighter_kodua/sourcem.ru/infected/hunter_ver1.mdl";
::JumperSound <- "steroids!!!!/sfx/Hunter_Scream.mp3";
//::JumperSound <- "Sfx.HunterScream";
::JumperHealth <- 2500;
::JumperKnifeDmg <- 200
::JumperCD <- 15;
::JumperDuration <- 2.2;
::JumperTick <- 0.05;
//::JumperVel <- 175;//300;
::JumperVel <- 400;
::JumperSpeed <- 1.3;
::JumperGrav <- 0.75;

PrecacheSound(::JumperSound);

function ConvertPowerupUser(level)
{
    if(!activator) return;
    if(!activator.IsValid() || !activator.IsPlayer()) return;


    local player = activator;

    player.ValidateScriptScope();

    //local level = player.GetScriptScope().level;
    local func = null;

    player.GetScriptScope().donttp <- true;

    switch(level)
    {
        case 100 :
        {
            func = "SetupVomiter()";
            break;
        }
        case 200 :
        {
            func = "SetupFarter()";
            break;
        }
        case 300 :
        {
            func = "SetupDestroyer()";
            break;
        }
        case 400 :
        {
            func = "SetupJumper()";
            break;
        }
        default :
        {

        }
    }

    DevPrintL("Item Level : " + level.tostring());
    DevPrintL("Item Func : " + func);


    if(func) EntFire("manager","RunScriptCode",func, 0, player);
}

::PowerUpLimitTab <- {}
::PowerUpIndicatorTab <- {}

::HealthHID <- "11111000";
::AmmoHID <- "11111001";
::ShieldHID <- "11111002";
::ChickenHID <- "11111003";

::SheriffHID <- "11111004";
::BoometteHID <- "11111005";
::ChargerHID <- "11111006";
::HunterHID <- "11111007";



function SetupPowerupUser(
                            player, 
                            name, 
                            hammerid,
                            description,
                            indicatorName, 
                            limit, 
                            score, 
                            hp, 
                            damage, 
                            model, 
                            speed, 
                            grav, 
                            tp_dest, 
                            cd, 
                            tick, 
                            init_call, 
                            use_call, 
                            tick_call = null,
                            isMotherZM = null)
{
    //local description = " "
    if(!player) return false;
    if(!player.IsValid()) return false;
    if(!player.IsPlayer()) return false;

    if(!(name in ::PowerUpLimitTab))
    {
        ::PowerUpLimitTab[name] <- 0;
    }

    if(::SkyboxesTime[::skyIdx] == "extinction" && player.GetTeam() == 3)
    {
        limit *= 2;
    }

    if(!(name in ::PowerUpIndicatorTab))
    {
        ::PowerUpIndicatorTab[name] <- indicatorName;
    }

    //::PowerUpIndicatorTab

    if(player.GetClassname() == "player")
    {
        player.ValidateScriptScope();

        //ReapplyScore(player);

        /*
        if(!("level" in player.GetScriptScope()))
        {
            player.GetScriptScope().level <- 0;//should perform loading operation for players that rejoin!!!!!!!!!!!!!!!!!!!!!
        }
        */

        if(::itemgtext==null||!::itemgtext.IsValid())
        {
            ::itemgtext = Entities.CreateByClassname("game_text");
            ::itemgtext.__KeyValueFromInt("channel",::itemgtext_channel);
            ::itemgtext.__KeyValueFromInt("spawnflags",0);
            ::itemgtext.__KeyValueFromInt("effect",0);
            ::itemgtext.__KeyValueFromFloat("x",-1);
            ::itemgtext.__KeyValueFromFloat("y",0.10);
            ::itemgtext.__KeyValueFromVector("color",Vector(255,200,0));
            ::itemgtext.__KeyValueFromFloat("fadein",0.00);
            ::itemgtext.__KeyValueFromFloat("fadeout",1.00);
            ::itemgtext.__KeyValueFromFloat("holdtime",::itemgtext_holdtime);
            ::itemgtext.ValidateScriptScope();
            ::itemgtext.GetScriptScope().printqueue <- [];
            ::itemgtext.GetScriptScope().TickPrint <- function()
            {
                EntFireByHandle(self,"RunScriptCode","TickPrint();",0.01,null,null);
                if(printqueue.len()<=0)return;
                local pq = printqueue[0];
                printqueue.remove(0);
                if(pq.handle==null||!pq.handle.IsValid())return;
                self.__KeyValueFromString("message",pq.message);
                EntFireByHandle(self,"Display","",0.00,pq.handle,null);
            }
            EntFireByHandle(::itemgtext,"RunScriptCode","TickPrint();",0.01,null,null);
        }

        if(::itemgtext2==null||!::itemgtext2.IsValid())
        {
            ::itemgtext2 = Entities.CreateByClassname("game_text");
            ::itemgtext2.__KeyValueFromInt("channel",::itemgtext_channel);
            ::itemgtext2.__KeyValueFromInt("spawnflags",0);
            ::itemgtext2.__KeyValueFromInt("effect",0);
            ::itemgtext2.__KeyValueFromFloat("x",-1);
            ::itemgtext2.__KeyValueFromFloat("y",0.10);
            ::itemgtext2.__KeyValueFromVector("color",Vector(0,140,255));
            ::itemgtext2.__KeyValueFromFloat("fadein",0.00);
            ::itemgtext2.__KeyValueFromFloat("fadeout",1.00);
            ::itemgtext2.__KeyValueFromFloat("holdtime",::itemgtext_holdtime);
            ::itemgtext2.ValidateScriptScope();
            ::itemgtext2.GetScriptScope().printqueue <- [];
            ::itemgtext2.GetScriptScope().TickPrint <- function()
            {
                EntFireByHandle(self,"RunScriptCode","TickPrint();",0.01,null,null);
                if(printqueue.len()<=0)return;
                local pq = printqueue[0];
                printqueue.remove(0);
                if(pq.handle==null||!pq.handle.IsValid())return;
                self.__KeyValueFromString("message",pq.message);
                EntFireByHandle(self,"Display","",0.00,pq.handle,null);
            }
            EntFireByHandle(::itemgtext2,"RunScriptCode","TickPrint();",0.01,null,null);
        }


        //------------------------------------------------------------

        local shouldtp = true;

        if("donttp" in player.GetScriptScope())
        {
            shouldtp = !player.GetScriptScope().donttp;
            player.GetScriptScope().donttp = false;
        }
        
        if(shouldtp)
        {
            player.SetAbsOrigin(tp_dest);
            player.SetVelocity(Vector(0,0,0));
        }

        if(::PowerUpLimitTab[name] == limit)
        {
            

            ::SoundManager.PlaySoundClient("common/stuck2.wav", player);

            DevPrintL(name + " Usage Limit Reached : " + ::PowerUpLimitTab[name].tostring());

            return false;
        }

        //if(GetPlayerScore(player) < score - 5)
        if(player.GetScriptScope().level < score)
        {
            //DevPrintL(name + " Score faliure : " + GetPlayerScore(player).tostring());

            ::SoundManager.PlaySoundClient("common/stuck2.wav", player);
            return false;
        }

        local knife = GetPlayerKnife(player);

        if(!knife) return false;

        knife.ValidateScriptScope();
        if(!("roundcount" in knife.GetScriptScope())) knife.GetScriptScope().roundcount <- -1;

        if(!("item" in knife.GetScriptScope()))
        {
            knife.GetScriptScope().item <- "";
            knife.GetScriptScope()["ItemUpdate"] <- function (){}
        }
        
        if(!("item_history" in knife.GetScriptScope())
            || knife.GetScriptScope().roundcount != ::roundcount)
        {
            knife.GetScriptScope().item_history <- {}
            knife.GetScriptScope().item_history_count <- 0
        }

        if(!(name in knife.GetScriptScope().item_history))
        {
            knife.GetScriptScope().item_history[name] <- 0;
        }

        if(knife.GetScriptScope().item_history[name] > 0 || knife.GetScriptScope().item == name)
        {
            //player.EmitSound("common/stuck2.wav");
            /*
            if(::sound_clientcmd==null)::sound_clientcmd = Entities.CreateByClassname("point_clientcommand");
            {
                EntFireByHandle(::sound_clientcmd,"Command","play common/stuck2.wav",0.00,player,null);
            }
            */

            DevPrintL("No Repeat Allowed");

            ::SoundManager.PlaySoundClient("common/stuck2.wav", player);

            return false;
        }


        //SUCCESS!!!!!!!!!!!!!!!
        ::SoundManager.PlaySoundClient("common/stuck1.wav", player);

        knife.GetScriptScope().hammerid <- hammerid;

        if(knife.GetScriptScope().item != "")
        {
            if(::PowerUpLimitTab[knife.GetScriptScope().item] > 0)
            {
                ::PowerUpLimitTab[knife.GetScriptScope().item] += -1;
            }

            local indicator = Entities.FindByName(null, ::PowerUpIndicatorTab[knife.GetScriptScope().item]);

            if(indicator)
            {
                indicator.__KeyValueFromInt("rendermode", 2);
                indicator.__KeyValueFromInt("renderamt", 255);
            }
        }

        knife.GetScriptScope().item = name;
        knife.GetScriptScope().team <- player.GetTeam();
        knife.GetScriptScope().roundcount = ::roundcount;
        //knife.GetScriptScope().item_history[name] <- true;
        knife.GetScriptScope().item_history[name] += 1;
        knife.GetScriptScope().item_history_count += 1;



        //AddThinkToEnt(knife, null);
        NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");


        //player.GetScriptScope().level = score;

        if(!isMotherZM)
        {
            ::PowerUpLimitTab[name] += 1;
        }

        if(::PowerUpLimitTab[name] == limit)
        {
            local indicator = Entities.FindByName(null, indicatorName);

            if(indicator)
            {
                indicator.__KeyValueFromInt("rendermode", 2);
                indicator.__KeyValueFromInt("renderamt", 127);
            }
        }

        

        if("shield_prop" in player.GetScriptScope())
        {
            if(player.GetScriptScope().shield_prop)
            {
                if(player.GetScriptScope().shield_prop.IsValid())
                {
                    player.GetScriptScope().shield_prop.Destroy();
                }

                player.GetScriptScope().shield_prop = null;
            }
        }

        

        player.GetScriptScope().powerup <- name;

        if(player.GetTeam() == 2)
        {
            ::itemgtext.GetScriptScope().printqueue.push({message=name+"\n"+description,handle=player});
        }
        else
        {
            ::itemgtext2.GetScriptScope().printqueue.push({message=name+"\n"+description,handle=player});
        }

        if(damage)
        {
            player.GetScriptScope().knife_damage = damage;
        }

        if(model)
        {
            player.ValidateScriptScope();
            if(player.GetTeam() == 3)
            {
                player.GetScriptScope().lastctskin = model;
            }

            player.SetModel(model);
        }
        else if(player.GetTeam() == 3)
        {
            //player.SetModel(GetRandomCtModel());
            player.SetModel(player.GetScriptScope().lastctskin);
            //player.SetModel(::LeetModel);//need to get default zm model tooo!!!!!!!!!!!!!!!!!!!!!!!!!
        }
        
        if(player.GetTeam() == 2 || knife.GetScriptScope().item_history_count > 1)
            player.SetHealth(hp);
        else
        {
            player.SetHealth(player.GetHealth() * hp / 100);
        }

        player.GetScriptScope().speed_mult = speed;
        //player.GetScriptScope().grav_mult = grav * player.GetScriptScope().grav_mult;
        player.GetScriptScope().grav_mult = grav;

        EntFire("speedmod","ModifySpeed",player.GetScriptScope().speed_mult.tostring(),0,player);
        player.SetGravity(player.GetScriptScope().grav_mult);

        //------------------------------------------------------------
        if(init_call)
            EntFire("manager","RunScriptCode",init_call, 0, player);
        
        //------------------------------------------------------------

        //player.GetScriptScope().is_mother_zm

        if(tick)
        {
            knife.GetScriptScope().cdtimer <- 0;

            knife.GetScriptScope()["ItemUpdate"] = function ()
            {
                //DevPrintL(player);
                //DevPrintL(knife);
                local player = knife.GetOwner();
                
                if(!player)
                {
                    //AddThinkToEnt(knife, null);
                    NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");
                    return 1;
                }
                if(!player.IsValid())
                {
                    NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");
                    return 1;
                }


                local team = player.GetTeam();
                if(knife.GetScriptScope().team != team)
                {

                    //if(team == 2 && player.GetScriptScope().is_mother_zm)
                    if(IsMotherZM(player))
                    {
                        EntFire("manager","RunScriptCode","RecordZombieSkin();", 0.33, player);
                        //player.GetScriptScope().is_mother_zm = false;
                        
                        EntFire("manager","RunScriptCode","ConvertPowerupUser(" + score.tostring() + ");", 0, player);
                        DevPrintL("Mother ZM found");
                        DevPrintL("Item Level : " + score.tostring());
                    }

                    return 1;
                }

                

                if(use_call && cd)
                {
                    if(::IsUseKeyPressed(player) && knife.GetScriptScope().cdtimer == 0 && player.GetScriptScope().use_freeze == 0)
                    {
                        EntFire("manager","RunScriptCode",use_call, ::item_use_delay, knife);

                        knife.GetScriptScope().cdtimer += tick;

                        //return cd;
                    }
                    if(knife.GetScriptScope().cdtimer > cd)
                    {
                        knife.GetScriptScope().cdtimer = 0;
                        ::SoundManager.PlaySoundClient("Chain.BulletImpact", player);
                        ::SoundManager.PlaySoundClient("Chain.BulletImpact", player);
                        ::SoundManager.PlaySoundClient("Chain.BulletImpact", player);
                    }
                    if(knife.GetScriptScope().cdtimer > 0)
                    {
                        knife.GetScriptScope().cdtimer += tick;
                    }
                }

                if(player.GetHealth() > hp && player.GetTeam() == 2)
                {
                    player.SetHealth(hp);
                }

                if(tick_call)
                {
                    EntFire("manager","RunScriptCode",tick_call, 0, knife);
                }
                
                return tick;
            }

            AddThinkToEnt(knife, "ItemUpdate");
        }
        else
        {
            knife.GetScriptScope()["ItemUpdate"] = function ()
            {
                //DevPrintL(player);
                //DevPrintL(knife);
                local player = knife.GetOwner();
                
                if(!player)
                {
                    //AddThinkToEnt(knife, null);
                    NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");
                    return 1;
                }
                if(!player.IsValid())// || !player.IsAlive())
                {
                    NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");
                    return 1;
                }


                local team = player.GetTeam();
                if(knife.GetScriptScope().team != team)
                {

                    //if(team == 2 && player.GetScriptScope().is_mother_zm)
                    if(IsMotherZM(player))
                    {
                        EntFire("manager","RunScriptCode","RecordZombieSkin();", 0.33, player);

                        player.GetScriptScope().is_mother_zm = false;
                        
                        EntFire("manager","RunScriptCode","ConvertPowerupUser(" + score.tostring() + ");", 0, player);
                        DevPrintL("Mother ZM found");
                        DevPrintL("Item Level : " + score.tostring());
                    }

                    return 1;
                }

                return 0.1;
            }

            AddThinkToEnt(knife, "ItemUpdate");
        }

        

        return true;
    }
    else
    {
        return false;
    }
}
function GetPlayerPuName(player)
{
    if(!player) return "";

    if(player.GetClassname() == "player")
    {
        player.ValidateScriptScope();

        return player.GetScriptScope().powerup;
    }

    return ""
}


::VomiterName <- "Sheriff"
::DestroyerName <- "Charger"
::FarterName <- "Boomette"
::JumperName <- "Hunter"

::VomiterLimit <- 8;
::FarterLimit <- 6;
::DestroyerLimit <- 6;
::JumperLimit <- 4;

::HealthPuLimit <- 8;
::AmmoPuLimit <- 2;
::ShieldPuLimit <- 2;
::ChickenPuLimit <- 2;

::VomiterIndicator <- "vomit_powerup_prop"
::FarterIndicator <- "farter_powerup_prop"
::DestroyerIndicator <- "destroyer_powerup_prop"
::JumperIndicator <- "jumper_powerup_prop"

::HealthPuIndicator <- "health_powerup_prop"
::AmmoPuIndicator <- "ammo_powerup_prop"
::ShieldPuIndicator <- "shield_powerup_prop"
::ChickenPuIndicator <- "chicken_powerup_prop"

function UseVomiter()
{
    if(!activator) return;
    local knife = activator;
    local player = knife.GetOwner();

    if(!player) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0) //helps to revert useag for buttons and doors
    {
        knife.GetScriptScope().cdtimer = 0;
        return;
    }
    
    EntFireByHandle(player.GetScriptScope().vomit_particle, "Start", "", 0, null, null );
    EntFireByHandle(player.GetScriptScope().vomit_particle, "Stop", "", ::VomitDuration, null, null );

    //player.EmitSound(::VomiterSound);
    //player.EmitSound(::VomiterSound);

    ::SoundManager.PlaySoundEntity(::VomiterSound, player, 85);
    ::SoundManager.PlaySoundEntity(::VomiterSound, player, 85);

    for(local x = 0.0; x < ::VomitDuration; x+= 0.1)
    {
        EntFire("manager","RunScriptCode","VomitAttack3();", x, player);
        //EntFire("manager","RunScriptCode","VomitAttack2();", x, player);
    }
    //EntFire("manager","RunScriptCode","EmitPowerupRefillSound()", ::VomitCD, player);
}
function InitVomiter()
{
    local player = activator;

    player.GetScriptScope().vomit_particle <- SpawnEntityFromTable("info_particle_system",
    {
        origin       = Vector(0, 0, 0)
        angles       = QAngle(0, 0, 0)
        effect_name  = "blood_advisor_shrapnel_spurt_2"
        start_active = false 
    })
    NetProps.SetPropBool(player.GetScriptScope().vomit_particle, "m_bForcePurgeFixedupStrings", true);

    player.GetScriptScope().vomit_particle.AcceptInput("SetParent", "!activator", player, null);
    player.GetScriptScope().vomit_particle.AcceptInput("SetParentAttachment", "mouth", null, null);

    player.GetScriptScope().vomit_particle.SetLocalOrigin(Vector(0, 0, -5));
}


function SetupVomiter()
{
    if(SetupPowerupUser(
        activator, 
        ::VomiterName,
        ::SheriffHID,
        "Press E to vomit\nEffect : blinds and deals damage to victims \nCooldown : " + ::VomitCD.tostring() + "s",
        ::VomiterIndicator,
        ::VomiterLimit,
        100,
        ::VomiterHealth, 
        ::VomiterKnifeDmg, 
        ::VomiterModel,
        1.0,
        1.0,
        ::ZombieItemTPOrigin,
        ::VomitCD,
        ::VomitTick,
        "InitVomiter()",
        "UseVomiter()"))
    {
        return true;
    }

    return false;
}

function UseDestroyer()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();

    if(!player) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0) //helps to revert useag for buttons and doors
    {
        knife.GetScriptScope().cdtimer = 0;
        return;
    }

    /*
    */
    local explosionPhy = Entities.CreateByClassname("env_physexplosion");
    {
        explosionPhy.SetAbsOrigin(player.GetOrigin());//magnitude
        explosionPhy.__KeyValueFromFloat( "magnitude", 100 );//1500
        explosionPhy.__KeyValueFromFloat( "radius", 500 );
        explosionPhy.__KeyValueFromFloat( "spawnflags", 1 );
        for(local i = 0; i < 5; i++)
        {
            EntFireByHandle(explosionPhy, "Explode", "", 0, null, null);
        }
        EntFireByHandle(explosionPhy, "kill", "", 1, null, null);
    }
    local explosionPhy4 = Entities.CreateByClassname("env_physexplosion");
    {
        explosionPhy4.SetAbsOrigin(player.GetOrigin());//magnitude
        explosionPhy4.__KeyValueFromFloat( "magnitude", 100 );//1500
        explosionPhy4.__KeyValueFromFloat( "radius", 64 );
        explosionPhy4.__KeyValueFromFloat( "spawnflags", 2 );
        EntFireByHandle(explosionPhy4, "Explode", "", 0, null, null);
        EntFireByHandle(explosionPhy4, "kill", "", 1, null, null);
        for(local i = 0; i < 3; i++)
        {
            EntFireByHandle(explosionPhy4, "Explode", "", 0, null, null);
        }
        EntFireByHandle(explosionPhy4, "kill", "", 1, null, null);
    }

    local explosion = Entities.CreateByClassname("env_explosion");
    {
        explosion.SetAbsOrigin(player.GetOrigin());//magnitude
        explosion.__KeyValueFromInt( "magnitude", 100 );
        explosion.__KeyValueFromInt( "radius", 300 );
        explosion.__KeyValueFromString( "fireballsprite", "sprites/heatwave.vmt");
        explosion.__KeyValueFromFloat( "spawnflags", 1 );
        //explosionWave.__KeyValueFromString( "ignoredEntity", player.GetName());
        EntFireByHandle(explosion, "Explode", "", 0, null, null);
        EntFireByHandle(explosion, "kill", "", 1, null, null);
    }

    local destruction_particle = SpawnEntityFromTable("info_particle_system",
    {
        origin       = Vector(0, 0, 0)
        angles       = QAngle(0, 0, 0)
        effect_name  = "explosion_huge_d"
        //effect_name  = "hunter_projectile_explosion_2i"
        start_active = true // set to false if you don't want particle to start initially
    });
    destruction_particle.SetAbsOrigin(player.GetOrigin() + player.GetForwardVector() * 80);
    EntFireByHandle(destruction_particle, "kill", "", 1, null, null);

    local explosionShake = SpawnEntityFromTable("env_shake",
    {
        amplitude   = 8
        duration    = 0.25
        frequency   = 2.5
        radius      = 500
    });
    explosionShake.SetAbsOrigin(player.GetOrigin());
    EntFireByHandle(explosionShake, "StartShake", "", 0, null, null);
    EntFireByHandle(explosionShake, "kill", "", 0.6, null, null);

    /*
    for(local h;h=Entities.FindByClassnameWithin(h,"prop_physics",player.GetOrigin(),200);)
    {
        //DestructionAttack(player, h);
        
        EntFireByHandle(explosion, "Explode", "", 0, null, null);
        EntFireByHandle(explosionPhy, "Explode", "", 0, null, null);
    }
    */
    for(local h;h=Entities.FindByClassnameWithin(h,"player",player.GetOrigin(),80);)
    {
        HurtPlayer(h, player, ::DestroyerHurtDamage);
    }

    //player.EmitSound(::DestroyerSound);
    //player.EmitSound(::DestroyerSound);

    ::SoundManager.PlaySoundEntity(::DestroyerSound, player, 85);
    ::SoundManager.PlaySoundEntity(::DestroyerSound, player, 85);
    //EntFire("manager","RunScriptCode","EmitPowerupRefillSound()", ::DestroyerCD, player);
}
function SetupDestroyer()
{
    if(SetupPowerupUser(
        activator, 
        ::DestroyerName, 
        ::ChargerHID,
        "Press E to push nearby props\nalso deals damage to humans at close range\nCooldown : " + ::DestroyerCD.tostring() + "s",
        ::DestroyerIndicator,
        ::DestroyerLimit,
        300,
        ::DestroyerHealth, 
        ::DestroyerKnifeDmg, 
        ::DestroyerModel,
        1.0,
        1.0,
        ::ZombieItemTPOrigin,
        ::DestroyerCD,
        ::DestroyerTick,
        null,
        "UseDestroyer()"))
    {
        return true;
    }

    return false;
}

function UseFarter()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();

    if(!player) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0) //helps to revert useag for buttons and doors
    {
        knife.GetScriptScope().cdtimer = 0;
        return;
    }

    local fart_smoke = SpawnEntityFromTable("env_smokestack",
    {
        BaseSpread      = 55//20
        EndSize         = 55
        InitialState    = 1
        JetLength       = ::FarterHeight//185//180
        //JetLength       = ::FarterRadius
        Rate            = 30//20
        rendercolor     = Vector(171, 201, 53)
        SmokeMaterial   = "particle/SmokeStack.vmt"
        Speed           = 50//30
        SpreadSpeed     = 15
        StartSize       = 80//20
    });

    fart_smoke.SetAbsOrigin(player.GetOrigin());
    //fart_smoke.SetAbsOrigin(player.GetOrigin() + Vector(0,0,40));

    EntFireByHandle(fart_smoke, "TurnOff", "", ::FarterDuration + 1, null, null);
    EntFireByHandle(fart_smoke, "kill", "", ::FarterDuration + 5, null, null);

    EntFire("speedmod","ModifySpeed","0",0.00,player);
    EntFire("speedmod","ModifySpeed",player.GetScriptScope().speed_mult.tostring(),4.00,player);

    player.ValidateScriptScope();
    player.GetScriptScope().fart_origin <- player.GetOrigin();
    
    local fartidx = RandomInt(0, ::FarterSounds.len() - 1);

    /*
    player.EmitSound(::FarterSounds[fartidx]);
    player.EmitSound(::FarterSounds[fartidx]);
    player.EmitSound(::FarterSounds[fartidx]);
    fart_smoke.EmitSound(::FarterSounds[fartidx]);
    fart_smoke.EmitSound(::FarterSounds[fartidx]);
    fart_smoke.EmitSound(::FarterSounds[fartidx]);
    */

    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], player, 85);
    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], player, 85);
    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], player, 85);
    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], fart_smoke, 85);
    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], fart_smoke, 85);
    ::SoundManager.PlaySoundEntity(::FarterSounds[fartidx], fart_smoke, 85);


    //FartAttack(player, player.GetOrigin());
    EntFire("manager","RunScriptCode","FartAttack()", 1, player);
    //EntFire("manager","RunScriptCode","EmitPowerupRefillSound()", ::FarterCD, player);
}
function SetupFarter()
{
    //printl("farter")
    if(SetupPowerupUser(
        activator, 
        ::FarterName,
        ::BoometteHID, 
        "Press E to let out a toxic fart\nCooldown : " + ::FarterCD.tostring() + "s",
        ::FarterIndicator,
        ::FarterLimit,
        200,
        ::FarterHealth, 
        ::FarterKnifeDmg, 
        ::FarterModel,
        ::FarterSpeed,
        ::FarterGrav,
        ::ZombieItemTPOrigin,
        ::FarterCD,
        ::FarterTick,
        null,
        "UseFarter()"))
    {
        return true;
    }

    return false;
}
//
function UseJumper()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();

    if(!player) return;

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0) //helps to revert useag for buttons and doors
    {
        knife.GetScriptScope().cdtimer = 0;
        return;
    }

    //player.EmitSound(::JumperSound);

    ::SoundManager.PlaySoundEntity(::JumperSound, player, 85);

    //EntFireByHandle(player,"AddOutput","movetype 4",0.00,null,null);

    local pos = player.GetOrigin()
    pos.z += 5;
    player.SetAbsOrigin(pos);

    //
    //EntFireByHandle(player,"AddOutput","movetype 2",::JumperDuration - 0.2,null,null);
    EntFire("manager","RunScriptCode","JumpLaunch(" + ::JumperDuration.tostring() + ");", 0.0, player);
    //local flydur = 0.5;
    //EntFireByHandle(player,"AddOutput","movetype 2",flydur,null,null);
    //DevPrintL("check 4rwfwff3");
    //EntFireByHandle(player,"AddOutput","movetype 2",0.1,null,null);
    //EntFire("manager","RunScriptCode","JumpAccent(" + ::JumperDuration.tostring() + ");", 0.0, player);

    //EntFire("manager","RunScriptCode","EmitPowerupRefillSound()", ::JumperCD, player);

}
function SetupJumper()
{
    if(SetupPowerupUser(
        activator, 
        ::JumperName, 
        ::HunterHID,
        "Press E to launch in your look direction\nCooldown : " + ::JumperCD.tostring() + "s",
        ::JumperIndicator,
        ::JumperLimit,
        400,
        ::JumperHealth, 
        ::JumperKnifeDmg, 
        ::JumperModel,
        ::JumperSpeed,
        ::JumperGrav,
        ::ZombieItemTPOrigin,
        ::JumperCD,
        ::JumperTick,
        null,
        "UseJumper()"))
    {
        return true;
    }

    return false;
}

::HealthPuName <- "Health" 
::HealthPuHealth <- 200  

function SetupHealthPU()
{
    if(SetupPowerupUser(
        activator, 
        ::HealthPuName, 
        ::HealthHID,
        "",
        ::HealthPuIndicator,
        ::HealthPuLimit,
        100,
        ::HealthPuHealth, 
        null, 
        null,
        1.0,
        1.0,
        ::HumanItemTPOrigin,
        null,
        null,
        null,
        null))
    {
        return true;
    }

    return false;
}

::AmmoPuName <- "Ammo" 
::AmmoPuHealth <- 135  
::AmmoPuTick <- 1.0  

function GivePlayerWeapon(player, weaponClassname) {
    // Create the equip entity
    local equipper = Entities.CreateByClassname("game_player_equip");
    
    // Set flags: 5 = "Use Only" + "Only Strip Same Weapon Type"
    //equipper.__KeyValueFromInt("spawnflags", 5);                
    equipper.__KeyValueFromInt("spawnflags", 1);                
    //equipper.__KeyValueFromInt("spawnflags", 3);                
    
    // Define the weapon to give (value 0 means 1 weapon with default ammo)
    //equipper.__KeyValueFromInt(weaponClassname, 0); 
    equipper.__KeyValueFromInt(weaponClassname, 1); 
    
    // Prepare entity for usage
    equipper.ValidateScriptScope();
    
    // Fire the 'Use' input to give the weapon to the target player
    EntFireByHandle(equipper, "Use", "", 0, player, null);
    
    // Remove the equipper entity after a short delay
    EntFireByHandle(equipper, "Kill", "", 0.1, null, null);
}

function SetupAmmoWeaponPU()
{
    if(!activator) return;

    local knife = activator;
    local player = activator;

    if(!player) return;
    if(player.GetClassname() != "player") return;
    if(GetPlayerPuName(player) != ::AmmoPuName) return;

    local weapon = GetPlayerTmp(player);

    if(weapon)
    {
        weapon.ValidateScriptScope();

        weapon.GetScriptScope()["ItemUpdate"] <- function ()
        {
            local player = weapon.GetOwner();

            if(!player)
            {
                //AddThinkToEnt(knife, null);
                NetProps.SetPropString(knife, "m_iszScriptThinkFunction", "");
                return 1;
            }

            if(GetPlayerPuName(player) == ::AmmoPuName)
            {
                NetProps.SetPropInt(weapon, "m_iClip1", 30);
            }
            
            return ::AmmoPuTick;
        }

        AddThinkToEnt(weapon, "ItemUpdate");
    }
    else
    {
        EntFire("manager","RunScriptCode","SetupAmmoWeaponPU();", 0.1, player)
    }
}
function InitAmmoPU()
{
    if(!activator) return;
    local player = activator;

    //GivePlayerWeapon(player, "weapon_tmp");
    EntFire("manager","RunScriptCode","SetupAmmoWeaponPU();", 0.1, player);
}
function TickAmmoPU()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();
    
    if(!player) return;

    local weapon = NetProps.GetPropEntity(player, "m_hActiveWeapon");

    NetProps.SetPropInt(weapon, "m_iClip1", 30);
}
function SetupAmmoPU()
{
    if(SetupPowerupUser(
        activator, 
        ::AmmoPuName, 
        ::AmmoHID,
        "Gives your primary weapon unlimited ammo",
        ::AmmoPuIndicator,
        ::AmmoPuLimit,
        200,
        ::AmmoPuHealth, 
        null, 
        null,
        1.0,
        1.0,
        ::HumanItemTPOrigin,
        null,
        ::AmmoPuTick,
        "InitAmmoPU()",
        null,
        "TickAmmoPU()"))
    {
        return true;
    }

    return false;
}

::ShieldPuName <- "Shield" 
::ShieldPuHealth <- 415  
::ShieldPuModel <- "models/arleitiss/riotshield/shield.mdl";
::ShieldPuSpeed <- 0.825;
::ShieldPuGrav <- 1.25;
//::ShieldPuSound <- "physics/metal/metal_sheet_impact_bullet1.wav";
::ShieldPuSound <- "Metal_Box.BulletImpact";
PrecacheModel(::ShieldPuModel);

function InitShieldPU()
{
    if(!activator) return;
    local player = activator;

    local orig = player.GetOrigin();
    local ang = player.GetAbsAngles();

    local knife = GetPlayerKnife(player);

    //ang.x = (ang.x + 90) % 360;
    ang.y = (ang.y + 180) % 360;

    local fwd = player.GetForwardVector();

    orig = orig - fwd * 16;

    player.GetScriptScope().shield_prop <- SpawnEntityFromTable("prop_dynamic_override", 
    {
        model = ::ShieldPuModel,
        origin = orig,//Vector(0, 0, 0),
        angles = ang,//QAngle(0, 0, 0),
        solid = 0
        //targetname = "scripted_prop"
    })

    NetProps.SetPropBool(player.GetScriptScope().shield_prop, "m_bForcePurgeFixedupStrings", true);

    //player.GetScriptScope().shield_prop.AcceptInput("SetParent", "!activator", player, null);
    player.GetScriptScope().shield_prop.AcceptInput("SetParent", "!activator", knife, null);

    //DevPrintL("Shield Init");
    //player.GetScriptScope().shield_prop.AcceptInput("SetParentAttachment", "bum", null, null);

    //player.EmitSound(::ShieldPuSound);
    //player.EmitSound(::ShieldPuSound);
    //player.EmitSound(::ShieldPuSound);

    ::SoundManager.PlaySoundEntity(::ShieldPuSound, player, 85);
    ::SoundManager.PlaySoundEntity(::ShieldPuSound, player, 85);
    ::SoundManager.PlaySoundEntity(::ShieldPuSound, player, 85);
}
function SetupShieldPU()
{
    if(SetupPowerupUser(
        activator, 
        ::ShieldPuName, 
        ::ShieldHID,
        "Gives infection immunity but reduced speed",
        ::ShieldPuIndicator,
        ::ShieldPuLimit,
        300,
        ::ShieldPuHealth, 
        null, 
        null,
        ::ShieldPuSpeed,
        ::ShieldPuGrav,
        ::HumanItemTPOrigin,
        null,
        null,
        "InitShieldPU()",
        null))
    {
        return true;
    }

    return false;
}

::ChickenPuName <- "Chicken";
::ChickenPuHealth <- 300;
::ChickenPuModel <- "models/player/techknow/chickenleetle/chicleet.mdl";
::ChickenPuTick <- 0.05  
::ChickenPuCD <- 0.05  
::ChickenPuSpeed <- 1.325
::ChickenPuGrav <- 0.675
::ChickenPuGlideGrav <- 0.025
::ChickenPuSound <- [
    "steroids!!!!/sfx/Chicken_clucking1.mp3",
    "steroids!!!!/sfx/Chicken_clucking2.mp3",
    "steroids!!!!/sfx/Chicken_clucking3.mp3",
    "steroids!!!!/sfx/Chicken_clucking4.mp3",
    "steroids!!!!/sfx/Cockerel_crowing.mp3",
    /*
    "Sfx.Clucking1",
    "Sfx.Clucking2",
    "Sfx.Clucking3",
    "Sfx.Clucking4",
    "Sfx.Crowing",
    */
];

PrecacheModel(::ChickenPuModel);
for(local s = 0; s < ::ChickenPuSound.len(); s++)
{
    PrecacheSound(::ChickenPuSound[s]);
}


//Chicken_clucking

function SustainChickenPU()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();

    if(!player) return;

    local myVel = player.GetAbsVelocity();

    player.ValidateScriptScope();
    if(!("isGliding" in player.GetScriptScope()))
    {
        player.GetScriptScope().isGliding <- false;
    }

    if(!("chickenSoundToggle" in player.GetScriptScope()))
    {
        player.GetScriptScope().chickenSoundToggle <- true;
    }

    if(::IsUseKeyPressed(player) && myVel.z <= 0 && player.GetScriptScope().isGliding == false)
    {
        player.GetScriptScope().isGliding = true;
        player.SetGravity(player.GetScriptScope().grav_mult * ::ChickenPuGlideGrav);

        local soundIdx = RandomInt(0, 2);
        
        /*

        if(player.GetScriptScope().chickenSoundToggle)
        {
            DevPrintL(player.GetScriptScope().chickenSound);
            player.EmitSound(::ChickenPuSound[soundIdx]);
            player.EmitSound(::ChickenPuSound[soundIdx]);

            player.GetScriptScope().chickenSoundToggle = false;
            //EntFire("manager","RunScriptCode","activator.GetScriptScope().chickenSoundToggle = true", 10.5, player);
        }


        if(!("chickenSound" in player.GetScriptScope()))
        {
            player.GetScriptScope().chickenSound <- "";
        }

        if(player.GetScriptScope().chickenSound == "")
        {
            DevPrintL(player.GetScriptScope().chickenSound);
            player.GetScriptScope().chickenSound = ::ChickenPuSound[soundIdx];
            player.EmitSound(::ChickenPuSound[soundIdx]);
            player.EmitSound(::ChickenPuSound[soundIdx]);
        }
        */
    }

    if(!(::IsUseKeyPressed(player) && myVel.z <= 0) && player.GetScriptScope().isGliding == true)
    {
        player.GetScriptScope().isGliding = false;
        player.SetGravity(player.GetScriptScope().grav_mult);
        //player.StopSound(player.GetScriptScope().chickenSound);
        //player.GetScriptScope().chickenSound = "";
        

        //player.StopSounds();
        return;
    }

    EntFire("manager","RunScriptCode","SustainChickenPU();", ::ChickenPuTick, knife);
}
function UseChickenPU()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();
    local myVel = player.GetAbsVelocity();

    player.ValidateScriptScope();

    if(player.GetScriptScope().use_freeze != 0) //helps to revert useag for buttons and doors
    {
        knife.GetScriptScope().cdtimer = 0;
        return;
    }

    if(!player.GetScriptScope().isGliding && myVel.z < 0)
    {
        EntFire("manager","RunScriptCode","SustainChickenPU();", 0, knife);
    }
}
function TickChickenPU()
{
    if(!activator) return;

    local knife = activator;
    local player = knife.GetOwner();
    
    if(!player) return;

    local myVel = player.GetAbsVelocity();

    player.ValidateScriptScope();
    if(!("isGliding" in player.GetScriptScope()))
    {
        player.GetScriptScope().isGliding <- false;
    }

    if(!("chickenSoundToggle" in player.GetScriptScope()))
    {
        player.GetScriptScope().chickenSoundToggle <- true;
    }

    if(::IsUseKeyPressed(player) && myVel.z < 0)
    {
        player.GetScriptScope().grav_mult = ::ChickenPuGlideGrav;
        player.SetGravity(player.GetScriptScope().grav_mult);

        local soundIdx = RandomInt(0, 2);

        if(player.GetScriptScope().chickenSoundToggle)
        {
            //DevPrintL(player.GetScriptScope().chickenSound);
            //player.EmitSound(::ChickenPuSound[soundIdx]);
            //player.EmitSound(::ChickenPuSound[soundIdx]);

            ::SoundManager.PlaySoundEntity(::ChickenPuSound[soundIdx], player, 85);
            ::SoundManager.PlaySoundEntity(::ChickenPuSound[soundIdx], player, 85);

            player.GetScriptScope().chickenSoundToggle = false;
            EntFire("manager","RunScriptCode","activator.GetScriptScope().chickenSoundToggle = true", 2.0, player);
        }

        player.GetScriptScope().isGliding = true;
    }
    else if(player.GetScriptScope().isGliding == true)
    {
        player.GetScriptScope().isGliding = false;

        player.GetScriptScope().grav_mult = ::ChickenPuGrav;
        player.SetGravity(player.GetScriptScope().grav_mult);

        //player.StopSound(player.GetScriptScope().chickenSound);
        //player.GetScriptScope().chickenSound = "";
    }
}
function RunChickenPU()
{
}

function InitChickenPU()
{
    if(!activator) return;
    local player = activator;

    player.ValidateScriptScope();
    if(!("isGliding" in player.GetScriptScope()))
    {
        player.GetScriptScope().isGliding <- false;
    }

    //player.EmitSound(::ChickenPuSound[4]);
    //player.EmitSound(::ChickenPuSound[4]);
    //player.EmitSound(::ChickenPuSound[4]);

    ::SoundManager.PlaySoundEntity(::ChickenPuSound[4], player, 85);
    ::SoundManager.PlaySoundEntity(::ChickenPuSound[4], player, 85);
    ::SoundManager.PlaySoundEntity(::ChickenPuSound[4], player, 85);
}

function SetupChickenPU()
{
    if(SetupPowerupUser(
        activator, 
        ::ChickenPuName, 
        ::ChickenHID,
        "Gives infection immunity and increased speed \nHold E to glide midair",
        ::ChickenPuIndicator,
        ::ChickenPuLimit,
        400,
        ::ChickenPuHealth, 
        null, 
        ::ChickenPuModel,
        ::ChickenPuSpeed,
        ::ChickenPuGrav,
        ::HumanItemTPOrigin,
        ::ChickenPuCD,
        ::ChickenPuTick,
        "InitChickenPU()",
        //"UseChickenPU()"))
        //null,
        null,
        "TickChickenPU()"
        ))
    {
        return true;
    }

    return false;
}

function ReapplyGravity()
{
    local player = activator;
    player.ValidateScriptScope();

    player.SetGravity(player.GetScriptScope().grav_mult)
}



/*
skyIdx += 1;
if(skyIdx >=  Skyboxes.len())
{
    skyIdx = 0;
}

EntFire(matLogicNames[skyIdx], "Enable");
worldspawn.__KeyValueFromString("skyname",Skyboxes[skyIdx])

*/

//matLog.ValidateScriptScope();


//local i = RandomInt(0,Skyboxes.len()-1);

//printl("Skybox is "+Skyboxes[skyIdx]);
//printl( worldspawn.__KeyValueFromString("skyname",Skyboxes[skyIdx]) );
//printl(skyIdx);

//::NetProps.SetPropInt(envLight,"m_fog.colorPrimary",color);

//local brColor = (envBrightness.z.tointeger() << 16) | (envBrightness.y.tointeger() << 8) | envBrightness.x.tointeger();
//local ambColor = (envAmbient.z.tointeger() << 16) | (envAmbient.y.tointeger() << 8) | envAmbient.x.tointeger();

//printl( envLight.__KeyValueFromInt("Brightness",0) );
//printl( envLight.__KeyValueFromInt("Ambient",0) );

HumanItemTriggeres <- [
    "health_item_trigger",
    "sheild_item_trigger",
    "chicleet_item_trigger",
    "sword_item_trigger",
    "human_mystery_item_trigger"
]

ZombieItemTriggeres <- [
    "tracker_item_trigger",
    "charger_item_trigger",
    "charpel_item_trigger",
    "fatty_item_trigger",
    "smoker_item_trigger",
    "hunter_item_trigger",
    "farter_item_trigger",
    "witch_item_trigger",
    "zombie_mystery_trigger"
]