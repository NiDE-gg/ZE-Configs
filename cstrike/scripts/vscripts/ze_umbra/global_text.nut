// global_text.nut - lore, location and secret messages

gold_faded        <- "\x07DFCE34";
gold_ancient      <- "\x07C2A536";
gold_pale         <- "\x07E0D79B";
gold_dusky        <- "\x07B6952E";
gold_ashen        <- "\x07A8832A";

rot_scarlet       <- "\x07B33A3A";
rot_decayed       <- "\x07712626";
rot_rotten        <- "\x074A2A1F";
arcane_abyss      <- "\x074B2E57";
arcane_cursed     <- "\x077A3E6F";

void_black        <- "\x070A0A0A";
void_ash          <- "\x076D6A6A";
void_iron         <- "\x075B5955";
void_umbral       <- "\x07243043";
void_grave        <- "\x073B3D42";

rune_elden        <- "\x07F1D66E";
rune_spirit       <- "\x07B9E4DF";
rune_arcane       <- "\x074F6BDA";
rune_faith        <- "\x07D8C88F";
rune_ghostflame   <- "\x0794B5C0";

white             <- "\x07FFFFFF";
grey_light        <- "\x07C4C9CF";
orange_soft       <- "\x07ECE37A";
info_green        <- "\x0740FF3D";

white_pure        <- "\x07FFFFFF";
white_silk        <- "\x07F7F7F7";
white_pearl       <- "\x07EFEFEF";
white_moon        <- "\x07E6E6E6";
white_ashen       <- "\x07DCDCDC";
white_mist        <- "\x07D1D1D1";
white_bone        <- "\x07C8C6C4";
white_dust        <- "\x07BFBFBF";
white_frost       <- "\x07EAE8E3";
white_sunlight    <- "\x07F5EEDB";
white_ethereal    <- "\x07F9F6EE";

lore1 <- "\x07F9F6EE[LORE]\x07DFCE34 Long ago, Umbra was a realm of light and wisdom. Now, it lies beneath an eternal dusk. A cursed kingdom devoured by its own shadows.";

lore2 <- "\x07F9F6EE[LORE]\x07DFCE34 Beneath the Bastion lies the Umbral Dungeon. A labyrinth drowned in rot and sorrow.";

lore3 <- "\x07F9F6EE[LORE]\x07DFCE34 Shadows coil along the ramparts, hiding the secrets of a kingdom long devoured by darkness.";

lore4 <- "\x07F9F6EE[LORE]\x07DFCE34 Once a place of strategy and might, now abandoned, the court trembles under the weight of forgotten wars.";

lore5 <- "\x07F9F6EE[LORE]\x07DFCE34 Echoes of the past linger here, whispers of scholars lost to the darkness that consumes this place.";

lore5_boss <- "\x07F9F6EE[LORE]\x07DFCE34 Echoes of the Grim Archive awaken something ancient, a protector forged from memory and bone.";

lore6 <- "\x07F9F6EE[LORE]\x07DFCE34 Stones slick with moisture form a narrow path, leading deeper into the heart of the forgotten underground.";

lore6_boss <- "\x07F9F6EE[LORE]\x07DFCE34 Shadows twist as an ancient warrior returns, eager to test those who dare approach.";

lore7 <- "\x07F9F6EE[LORE]\x07DFCE34 Rusted bars and chained echoes mark the halls where countless souls once screamed.";

lore8 <- "\x07F9F6EE[LORE]\x07DFCE34 The air reeks of iron and rot, a graveyard unmarked by time.";

lore8_boss <- "\x07F9F6EE[LORE]\x07DFCE34 A low growl echoes through the stone, heralding what waits beyond.";

lore9 <- "\x07F9F6EE[LORE]\x07DFCE34 Ancient whispers resonate here, telling of those who vanished without a trace.";

lore9_boss <- "\x07F9F6EE[LORE]\x07DFCE34 A damp, fungal stench fills the cavern, heralding something monstrous."

lore10 <- "\x07F9F6EE[LORE]\x07DFCE34 Scorched ruins mark the passage of two Dragonlords: one of living flame, one of bone and shadow.";

lore10_boss <- "\x07F9F6EE[LORE]\x07DFCE34 Ancient scales scrape stone as twin dragons awaken, guardians of forgotten dominions."

secret1 <- "\x0794B5C0[BOOK]\x07F9F6EE A player has discovered a mystic book";

secret2 <- "\x07B33A3A[RELIC]\x07F5EEDB A player has collected a dragon relic";

grace <- "\x07E0D79B Grace is now available! You can buy weapons and equipment, and get healed for 60 seconds; infinite ammo is available nearby";

boss1 <- "\x07712626[BOSS]\x07FFFFFF EIDOLON, WARDEN OF THE GRIM ARCHIVE";
boss2 <- "\x07712626[BOSS]\x07FFFFFF CHAMPION GUNDYR";
boss3 <- "\x07712626[BOSS]\x07FFFFFF VERMISANGUIS, THE CRIMSON PARASITE";
boss4 <- "\x07712626[BOSS]\x07FFFFFF MYCELAR, THE DROWNED GUARDIAN";
boss5 <- "\x07712626[BOSS]\x07FFFFFF VAELTHAR & SKELVRYN, KEEPERS OF THE DRAGONLORD RUINS";

location1 <- "\x07ECE37A[LOCATION]\x07FFFFFF CURSED BASTION";
location2 <- "\x07ECE37A[LOCATION]\x07FFFFFF SIEGEBOUND COURT";
location3 <- "\x07ECE37A[LOCATION]\x07FFFFFF GRIM ARCHIVE";
location4 <- "\x07ECE37A[LOCATION]\x07FFFFFF THE HIDDEN HOLLOW";
location5 <- "\x07ECE37A[LOCATION]\x07FFFFFF UMBRAL DUNGEON";
location6 <- "\x07ECE37A[LOCATION]\x07FFFFFF LAKE OF BLOOD";
location7 <- "\x07ECE37A[LOCATION]\x07FFFFFF CAVERN OF ECHOES";
location8 <- "\x07ECE37A[LOCATION]\x07FFFFFF DRAGONLORDS RUINS";

potion_heal <- "\x07A8832A[POTION]\x07B6952E A player has discovered a healing potion";

potion_ammo <- "\x07A8832A[POTION]\x07B6952E A player has discovered an ammo potion";

potion_speed <- "\x07A8832A[POTION]\x07B6952E A player has discovered a speed potion";

item_firemagic <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up fire magic spell";

item_icemagic <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up ice magic spell";

item_electro <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up ice stormcallers wrath";

item_holy <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up holy heal";

item_bow <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up bow";

item_exp_bow <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up explosive bow";

item_bow_exp <- item_exp_bow;

item_ice_bow <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up ice bow";

item_barrel <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up explosive barrel";

item_ammo <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up nade box";

item_wind <- "\x074F6BDA[ITEM]\x07E0D79B A player has picked up Howling Tempest";

zombie_orb <- "\x07A8832A[ITEM]\x07D9C1FF A zombie has picked up toxic orb";

zombie_frozen_skull <- "\x07A8832A[ITEM]\x07D9C1FF A zombie has picked up frozen skull";

zombie_fire_skull <- "\x07A8832A[ITEM]\x07D9C1FF A zombie has picked up burning curse skull";

zombie_mist <- "\x07A8832A[ITEM]\x07D9C1FF A zombie has picked up plague mist";

zombie_frostbite <- "\x07A8832A[ITEM]\x07D9C1FF A zombie has picked up frosbite storm";

special_thanks <- "\x07FFFFFF Special thanks to Moltard, Xehanort, Hobbiten, x1aofu, Vndrew, mini, koen, Kaemon, toasty, cron, harley, NiDE, Unloze";
