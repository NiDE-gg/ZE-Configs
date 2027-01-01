// Event rounds - nothing is said about them in the chat.
// EVENT_CHANCE of the rounds get one random event:
//   chinese - every text of the map is Chinese: chat messages, special thanks, item texts, "map modified"
//   hebrew  - the same in Hebrew (written in the order CS:S has to draw it, so it reads right to left)
//   arabic  - the same in Arabic (joined letter forms + drawing order, CS:S can't do either by itself)
//   overlay - everybody (humans and zombies) gets the Djinnz overlay (grass + Serbian cam) for the whole round,
//             given again when a player spawns or dies (ZR infection counts as a death)
//   house   - the Simpsons house (house.nut): 7 random layers, find the stairs down, zombies follow 30 s later.
//             Locked at first: it joins the random events (same chance) once normal mode is beaten (trigger_win in a
//             normal or santa round, or the santa true ending), and is locked again when the house is beaten.
//             Never in a santa round; an extreme round becomes a house round instead. Admin room HOUSE button =
//             house next round (locked or not).
// Loaded by thanks.nut (on thanks_timer), so it rolls again every round.

EVENT_CHANCE <- 0.20;
EVENT_HOUSE_CHANCE <- 0.30;  // the house, once unlocked: 30% of the rounds (10% more than santa, SANTA_CHANCE 0.20)
EVENTS <- ["chinese", "hebrew", "arabic", "overlay"];
// Santa mode (santa_mode.nut) rolls on its own, so a santa round can also be any of these.

// testing: sm_forceinput event_next_arabic Trigger (or _chinese / _hebrew / _overlay / _house) = that event next round
if (!("SIMP_EVENT_NEXT" in getroottable()))
	::SIMP_EVENT_NEXT <- "";
// the admin room HOUSE button: every round is a house round until an admin presses another mode button
// (any other event, extreme, normal, santa: they all set ::SIMP_HOUSE_STAY back to false)
if (!("SIMP_HOUSE_STAY" in getroottable()))
	::SIMP_HOUSE_STAY <- false;
if (!("SIMP_SANTA_STAY" in getroottable()))         // santa_mode.nut: the admin santa buttons stay on the same way
	::SIMP_SANTA_STAY <- false;
function EventNext(name)
{
	::SIMP_EVENT_NEXT = name;
	::SIMP_HOUSE_STAY <- (name == "house");
	::SIMP_SANTA_STAY <- false;                     // another mode: no more santa every round
	printl("[events] next round: " + name + (::SIMP_HOUSE_STAY ? " (and every round after it, until an admin picks another mode)" : ""));
}
function EventNextChinese() { EventNext("chinese"); }
function EventNextHebrew()  { EventNext("hebrew"); }
function EventNextArabic()  { EventNext("arabic"); }
function EventNextOverlay() { EventNext("overlay"); }
function EventNextHouse()   { EventNext("house"); }
// house unlocked: extreme.nut ExtremeUnlock -> house.nut HouseUnlock, locked again by HouseWin
if (!("SIMP_HOUSE" in getroottable()))
	::SIMP_HOUSE <- false;
EVENT_POOL <- clone EVENTS;                 // the house has a chance of its own (EVENT_HOUSE_CHANCE)

SimpEvent <- "none";
if (::SIMP_EVENT_NEXT != "")
	SimpEvent = ::SIMP_EVENT_NEXT;
else if (::SIMP_HOUSE_STAY)
	SimpEvent = "house";
else if (::SIMP_HOUSE && !::SIMP_SANTA_STAY && RandomFloat(0.0, 1.0) < EVENT_HOUSE_CHANCE)
	SimpEvent = "house";
else if (RandomFloat(0.0, 1.0) < EVENT_CHANCE)
	SimpEvent = EVENT_POOL[RandomInt(0, EVENT_POOL.len() - 1)];
::SIMP_EVENT_NEXT = "";
::HOUSE_ROUND <- (SimpEvent == "house");    // extreme.nut reads this (no extreme in a house round)
EVENT_LANG <- { chinese = "zh", hebrew = "he", arabic = "ar" };
if (SimpEvent in EVENT_LANG)
	THANKS_LANGUAGES = [EVENT_LANG[SimpEvent]];

// The map's chat messages: the outputs call MapSay(number) on thanks_timer.  [English, Chinese, Hebrew, Arabic]
MAP_SAYS <- [
	["**Kwik-E-Mart Opens In 10 Seconds**", "**Kwik-E-Mart 将在10秒后开门**", "**תוינש 10 דועב חתפנ Kwik-E-Mart**", "**ﻥﺍﻮﺛ 10 ﺪﻌﺑ Kwik-E-Mart ﺢﺘﻔﻴﺳ**"],
	["**Door One Opens In 30 Seconds**", "**一号门将在30秒后打开**", "**תוינש 30 דועב תחתפנ הנושארה תלדה**", "**ﺔﻴﻧﺎﺛ 30 ﺪﻌﺑ ﺢﺘﻔﻳ ﻝﻭﻷﺍ ﺏﺎﺒﻟﺍ**"],
	["**Door One Opens In 15 Seconds**", "**一号门将在15秒后打开**", "**תוינש 15 דועב תחתפנ הנושארה תלדה**", "**ﺔﻴﻧﺎﺛ 15 ﺪﻌﺑ ﺢﺘﻔﻳ ﻝﻭﻷﺍ ﺏﺎﺒﻟﺍ**"],
	["**Door One Opens In 5 Seconds**", "**一号门将在5秒后打开**", "**תוינש 5 דועב תחתפנ הנושארה תלדה**", "**ﻥﺍﻮﺛ 5 ﺪﻌﺑ ﺢﺘﻔﻳ ﻝﻭﻷﺍ ﺏﺎﺒﻟﺍ**"],
	["***Door Opens in 20 Seconds***", "***门将在20秒后打开***", "***תוינש 20 דועב תחתפנ תלדה***", "***ﺔﻴﻧﺎﺛ 20 ﺪﻌﺑ ﺢﺘﻔﻳ ﺏﺎﺒﻟﺍ***"],
	["**Elevator Leaves In 10 Seconds**", "**电梯将在10秒后离开**", "**תוינש 10 דועב תאצוי תילעמה**", "**ﻥﺍﻮﺛ 10 ﺪﻌﺑ ﺭﺩﺎﻐﻳ ﺪﻌﺼﻤﻟﺍ**"],
	["**Kwik-E-Mart Backdoor Opens In 25 Seconds**", "**Kwik-E-Mart 后门将在25秒后打开**", "**תוינש 25 דועב תחתפנ Kwik-E-Mart לש תירוחאה תלדה**", "**ﺔﻴﻧﺎﺛ 25 ﺪﻌﺑ ﺢﺘﻔﻳ Kwik-E-Mart ـﻟ ﻲﻔﻠﺨﻟﺍ ﺏﺎﺒﻟﺍ**"],
	["**ze_simpsons_extreme_xmas**", "**ze_simpsons_extreme_xmas**", "**ze_simpsons_extreme_xmas**", "**ze_simpsons_extreme_xmas**"],
	["**Based off the original map by Prosom**", "**基于 Prosom 的原版地图**", "**Prosom לש תירוקמה הפמה לע ססובמ**", "**Prosom ـﻟ ﺔﻴﻠﺻﻷﺍ ﺔﻄﻳﺮﺨﻟﺍ ﻰﻠﻋ ﺔﻴﻨﺒﻣ**"],
	["**Xmas retexture by Almaa**", "**圣诞贴图重制：Almaa**", "**Almaa :דלומה גח תורוטסקט**", "**Almaa :ﺩﻼﻴﻤﻟﺍ ﺪﻴﻋ ﺕﺎﻣﺎﺧ**"],
	["**Final Door Unlocks In 15 Seconds**", "**最终之门将在15秒后解锁**", "**תוינש 15 דועב תחתפנ הנורחאה תלדה**", "**ﺔﻴﻧﺎﺛ 15 ﺪﻌﺑ ﺢﺘﻔﻳ ﺮﻴﺧﻷﺍ ﺏﺎﺒﻟﺍ**"],
	["*** UFO Will Leave in 20 seconds ***", "*** UFO 将在20秒后离开 ***", "*** תוינש 20 דועב בוזעי ם״בעה ***", "*** ﺔﻴﻧﺎﺛ 20 ﺪﻌﺑ ﺭﺩﺎﻐﻴﺳ ﺮﺋﺎﻄﻟﺍ ﻦﺤﺼﻟﺍ ***"],
	["*** SPRINGFIELD SHIELD ***", "*** 春田护盾 ***", "*** דליפגנירפס לש ןגמה ***", "*** ﺪﻠﻴﻔﻐﻨﻳﺮﺒﺳ ﻉﺭﺩ ***"],
	["*** THE FLAMING HOMER ***", "*** 火焰荷马 ***", "*** רעובה רמוה ***", "*** ﻞﻌﺘﺸﻤﻟﺍ ﺮﻣﻮﻫ ***"],
	["*** One Must Stand In The Zone ***", "*** 必须有一人站在区域内 ***", "*** רוזאב דומעל בייח והשימ ***", "*** ﺔﻘﻄﻨﻤﻟﺍ ﻲﻓ ﺺﺨﺷ ﻒﻘﻳ ﻥﺃ ﺐﺠﻳ ***"],
	["*** BART BURST ***", "*** 巴特爆发 ***", "*** טראב ץרפ ***", "*** ﺕﺭﺎﺑ ﺭﺎﺠﻔﻧﺍ ***"],
	["*** DUFF STUPOR ***", "*** 达夫啤酒醉倒 ***", "*** ףאד תורכש ***", "*** ﻑﺍﺩ ﺓﺮﻜﺳ ***"],
	["*** HOMERS GLUTTONY ***", "*** 荷马的暴食 ***", "*** רמוה לש הלילזה ***", "*** ﺮﻣﻮﻫ ﺔﻫﺍﺮﺷ ***"],
	["*** HOMER IS FULL ***", "*** 荷马吃饱了 ***", "*** עבש רמוה ***", "*** ﻊﺒﺷ ﺮﻣﻮﻫ ***"],
	["*** POWER PLANT FALLOUT ***", "*** 核电站辐射尘 ***", "*** חוכה תנחתמ תרושנ ***", "*** ﺔﻗﺎﻄﻟﺍ ﺔﻄﺤﻣ ﻉﺎﻌﺷﺇ ***"],
	["*** Holy crap Lois I'm in Westersand ***", "*** 天哪露易丝，我到 Westersand 了 ***", "*** Westersand-ב ינא ,סיול ואוו ***", "*** Westersand ﻲﻓ ﺎﻧﺃ ،ﺲﻳﻮﻟ ﺎﻳ ﻲﻬﻟﺇ ﺎﻳ ***"],
	["*** Frickin' sweet. ***", "*** 太爽了。 ***", "*** .ףוריטב בינגמ ***", "*** .ﺍﺪﺟ ﻊﺋﺍﺭ ***"],
	["*** Doors open in 20 seconds ***", "*** 门将在20秒后打开 ***", "*** תוינש 20 דועב תוחתפנ תותלדה ***", "*** ﺔﻴﻧﺎﺛ 20 ﺪﻌﺑ ﺢﺘﻔﺗ ﺏﺍﻮﺑﻷﺍ ***"],
	["*** Door opens in 20 seconds. ***", "*** 门将在20秒后打开。 ***", "*** .תוינש 20 דועב תחתפנ תלדה ***", "*** .ﺔﻴﻧﺎﺛ 20 ﺪﻌﺑ ﺢﺘﻔﻳ ﺏﺎﺒﻟﺍ ***"],
	["*** Bonus stage now playable after ZM mode! ***", "*** ZM模式结束后可以玩奖励关卡！ ***", "*** !ZM בצמ ירחא וישכע ןימז סונובה בלש ***", "*** !ZM ﺭﻮﻃ ﺪﻌﺑ ﻥﻵﺍ ﺔﺣﺎﺘﻣ ﺔﻴﻓﺎﺿﻹﺍ ﺔﻠﺣﺮﻤﻟﺍ ***"],
	["*** The Griffin's have been freed! ***", "*** 格里芬一家被解救了！ ***", "*** !הררחוש ןיפירג תחפשמ ***", "*** !ﻦﻔﻳﺮﻏ ﺔﻠﺋﺎﻋ ﺮﻳﺮﺤﺗ ﻢﺗ ***"],
	["*** Be inside the arena in 15 seconds. ***", "*** 15秒内进入竞技场。 ***", "*** .תוינש 15 ךות הריזה ךותב ויה ***", "*** .ﺔﻴﻧﺎﺛ 15 ﻝﻼﺧ ﺔﺣﺎﺴﻟﺍ ﻞﺧﺍﺩ ﻦﻛ ***"],
	["***Door opens in 25 seconds.***", "***门将在25秒后打开。***", "***.תוינש 25 דועב תחתפנ תלדה***", "***.ﺔﻴﻧﺎﺛ 25 ﺪﻌﺑ ﺢﺘﻔﻳ ﺏﺎﺒﻟﺍ***"],
	["***Final door opens in 15 seconds,***", "***最终之门将在15秒后打开。***", "***.תוינש 15 דועב תחתפנ הנורחאה תלדה***", "***.ﺔﻴﻧﺎﺛ 15 ﺪﻌﺑ ﺢﺘﻔﻳ ﺮﻴﺧﻷﺍ ﺏﺎﺒﻟﺍ***"],
	["***UFO Leaving in 6-7 seconds.***", "***UFO 将在6-7秒后离开。***", "***.תוינש 6-7 דועב אצוי ם״בעה***", "***.ﻥﺍﻮﺛ 6-7 ﺪﻌﺑ ﺭﺩﺎﻐﻳ ﺮﺋﺎﻄﻟﺍ ﻦﺤﺼﻟﺍ***"],
	["***OG DJINNZ IS PRAYING FOR THE TRUTH***", "***OG DJINNZ 正在为真相祈祷***", "***תמאה ןעמל ללפתמ OG DJINNZ***", "***ﺔﻘﻴﻘﺤﻟﺍ ﻞﺟﺃ ﻦﻣ ﻲﻠﺼﻳ OG DJINNZ***"],
	["***SERBIAN EAGLE IS PRAYING FOR THE TRUTH***", "***塞尔维亚之鹰正在为真相祈祷***", "***תמאה ןעמל ללפתמ יברסה רשנה***", "***ﺔﻘﻴﻘﺤﻟﺍ ﻞﺟﺃ ﻦﻣ ﻲﻠﺼﻳ ﻲﺑﺮﺼﻟﺍ ﺮﺴﻨﻟﺍ***"],
	["***HAGGARA IS PRAYING FOR THE TRUTH***", "***HAGGARA 正在为真相祈祷***", "***תמאה ןעמל ללפתמ HAGGARA***", "***ﺔﻘﻴﻘﺤﻟﺍ ﻞﺟﺃ ﻦﻣ ﻲﻠﺼﻳ HAGGARA***"],
	["***THE TRUE PATH IS CLEAR NOW***", "***真相之路已经打开***", "***וישכע החותפ תמאה ךרד***", "***ﻥﻵﺍ ﺡﻮﺘﻔﻣ ﺔﻘﻴﻘﺤﻟﺍ ﻖﻳﺮﻃ***"],
	["***YOU SUDDENLY FEEL UNEASY ABOUT FACING HOMER...***", "***面对荷马，你突然感到不安……***", "***...רמוה םע דדומתהל םכל םיענ אל םואתפ***", "***...ﺮﻣﻮﻫ ﺔﻬﺟﺍﻮﻣ ﻦﻣ ﻖﻠﻘﻟﺎﺑ ﺓﺄﺠﻓ ﺮﻌﺸﺗ***"],
	["***IT FEELS LIKE YOU MISSED SOMETHING***", "***你好像错过了什么***", "***והשמ םתספספש הארנ***", "***ﺎﻣ ﺎﺌﻴﺷ ﻢﺗﻮﻓ ﻢﻜﻧﺃ ﻭﺪﺒﻳ***"],
	["***THE PIZZA IS AGGRESSIVE***", "***披萨很暴躁***", "***תיביסרגא הציפה***", "***ﺔﻴﻧﺍﻭﺪﻋ ﺍﺰﺘﻴﺒﻟﺍ***"],
	["***EXTREME MODE***", "***极限模式***", "***םירטסקא בצמ***", "***ﻑﺮﻄﺘﻤﻟﺍ ﻊﺿﻮﻟﺍ***"],
	["***THE METEOR DESTROYED SPRINGFIELD***", "***陨石摧毁了春田***", "***דליפגנירפס תא דימשה רואטמה***", "***ﺪﻠﻴﻔﻐﻨﻳﺮﺒﺳ ﺮﻣﺩ ﻙﺰﻴﻨﻟﺍ***"],
	["***THE METEOR DESTROYED SPRINGFIELD - NOBODY GOT AWAY***", "***陨石摧毁了春田 - 没有人逃出来***", "***חרב אל דחא ףא - דליפגנירפס תא דימשה רואטמה***", "***ﺪﺣﺃ ﺞﻨﻳ ﻢﻟ - ﺪﻠﻴﻔﻐﻨﻳﺮﺒﺳ ﺮﻣﺩ ﻙﺰﻴﻨﻟﺍ***"],
	["***NORMAL MODE BEATEN - EXTREME MODE IS NEXT***", "***普通模式已通关 - 下一回合是极限模式***", "***םירטסקא בצמב אבה בוביסה - חצונ ליגרה בצמה***", "***ﻑﺮﻄﺘﻤﻟﺍ ﻊﺿﻮﻟﺍ ﻲﻓ ﺔﻣﺩﺎﻘﻟﺍ ﺔﻟﻮﺠﻟﺍ - ﻱﺩﺎﻌﻟﺍ ﻊﺿﻮﻟﺍ ﻰﻠﻋ ﺐﻠﻐﺘﻟﺍ ﻢﺗ***"],
	["***FIND THE HOLE IN THE LASERS***", "***找到激光中的空洞***", "***םירזיילב רוחה תא ואצמ***", "***ﺭﺰﻴﻠﻟﺍ ﻦﻴﺑ ﺔﺤﺘﻔﻟﺍ ﻦﻋ ﺍﻮﺜﺤﺑﺍ***"],
	["***RTV - STAY ON THE BOX***", "***RTV - 留在箱子上***", "***הספוקה לע וראשיה - RTV***", "***ﻕﻭﺪﻨﺼﻟﺍ ﻰﻠﻋ ﺍﻮﻘﺑﺍ - RTV***"],
	["*** WARNING Stage Contains Flashing Lights***", "*** 警告：本关卡含有闪烁画面 ***", "*** םיבהבהמ תורוא ליכמ בלשה :הרהזא ***", "*** ﺔﻀﻣﺍﻭ ﺀﺍﻮﺿﺃ ﻰﻠﻋ ﻱﻮﺘﺤﺗ ﺔﻠﺣﺮﻤﻟﺍ :ﺮﻳﺬﺤﺗ ***"],
	["***YOU SURVIVED THE RTV - EXTREME MODE BEATEN***", "***你们在 RTV 中活下来了 - 极限模式通关***", "***חצונ םירטסקא בצמ - RTV-ה תא םתדרש***", "***ﻑﺮﻄﺘﻤﻟﺍ ﻊﺿﻮﻟﺍ ﻰﻠﻋ ﺐﻠﻐﺘﻟﺍ ﻢﺗ - RTV ﻦﻣ ﻢﺗﻮﺠﻧ***"],
	["***YOU HAVE WON EXTREME MODE!***", "***你们赢得了极限模式！***", "***!םירטסקא בצמב םתחצינ***", "***!ﻑﺮﻄﺘﻤﻟﺍ ﻊﺿﻮﻟﺎﺑ ﻢﺗﺰﻓ ﺪﻘﻟ***"],
	["***YOU ARE EXTREMELY LEGENDARY!***", "***你们是极限传奇！***", "***!םירטסקא תודגא םתא***", "***!ﻑﺮﻄﺘﻤﻟﺍ ﻊﺿﻮﻟﺍ ﺮﻴﻃﺎﺳﺃ ﻢﺘﻧﺃ***"]
];
SAY_COLUMN <- { chinese = 1, hebrew = 2, arabic = 3 };

// game_text messages in language rounds (set once at round start)
GAME_TEXTS <- {
	chinese = {
		chris_text = "克里斯·格里芬 \n --------------------- \n 推开僵尸的电子烟雾 \n 冷却：90秒 \n 对僵尸没有额外血量",
		lois_text = "露易丝·格里芬 \n --------------------- \n 把人类的血量回复到250 \n 冷却：80秒 \n 对僵尸有额外血量",
		stewie_text = "斯图威·格里芬 \n --------------------- \n 用射线枪射击僵尸 \n 造成伤害并减速 \n 冷却：0.2秒 \n 对僵尸有额外血量",
		peter_text = "彼得·格里芬 \n ---------------- \n 攻击前方的僵尸 \n 造成伤害并减速 \n 对僵尸有额外血量 \n 可以连续使用",
		brian_text = "布莱恩·格里芬 \n ------------------------- \n 用他无聊的书 \n 让僵尸减速最多8秒 \n 冷却：90秒 \n 对僵尸没有额外血量",
		map_modified_text = "地图由 THE CRIB 修改",
		rtv_gametext = "< ! RTV ! > \n< 本关卡含有闪烁画面 >",
		exhole_text = "!!! 找到激光中的空洞 !!!"
	},
	hebrew = {
		chris_text = "ןיפירג סירכ \n --------------------- \n םיבמוז ףחודש םידא ןנע \n תוינש 90 :הניעט ןמז \n םיבמוז לומ ףסונ HP ילב",
		lois_text = "ןיפירג סיול \n --------------------- \n 250 HP דע םדא ינב תאפרמ \n תוינש 80 :הניעט ןמז \n םיבמוז לומ ףסונ HP",
		stewie_text = "ןיפירג יאוטס \n --------------------- \n םיבמוז לע ןרק הבורב הרוי \n טאמו קזנ םרוג \n תוינש 0.2 :הניעט ןמז \n םיבמוז לומ ףסונ HP",
		peter_text = "ןיפירג רטיפ \n ---------------- \n םינפלמ םיבמוז ףקות \n טאמו קזנ םרוג \n םיבמוז לומ ףסונ HP \n ףצרב שמתשהל רשפא",
		brian_text = "ןיפירג ןאירב \n ------------------------- \n ולש םמעשמה רפסב שמתשמ \n תוינש 8 דע םיבמוז טאהל ידכ \n תוינש 90 :הניעט ןמז \n םיבמוז לומ ףסונ HP ילב",
		map_modified_text = "THE CRIB ידי לע התנוש הפמה",
		rtv_gametext = "< ! RTV ! > \n< םיבהבהמ תורוא ליכמ בלשה >",
		exhole_text = "!!! םירזיילב רוחה תא ואצמ !!!"
	},
	arabic = {
		chris_text = "ﻦﻔﻳﺮﻏ ﺲﻳﺮﻛ \n --------------------- \n ﻲﺒﻣﻭﺰﻟﺍ ﻊﻓﺪﺗ ﺐﻴﻓ ﺔﺑﺎﺤﺳ \n ﺔﻴﻧﺎﺛ 90 :ﺭﺎﻈﺘﻧﻻﺍ ﺖﻗﻭ \n ﻲﺒﻣﻭﺰﻟﺍ ﺪﺿ ﻲﻓﺎﺿﺇ HP ﻥﻭﺪﺑ",
		lois_text = "ﻦﻔﻳﺮﻏ ﺲﻳﻮﻟ \n --------------------- \n 250HP ﻰﺘﺣ ﺮﺸﺒﻟﺍ ﺞﻟﺎﻌﺗ \n ﺔﻴﻧﺎﺛ 80 :ﺭﺎﻈﺘﻧﻻﺍ ﺖﻗﻭ \n ﻲﺒﻣﻭﺰﻟﺍ ﺪﺿ ﻲﻓﺎﺿﺇ HP",
		stewie_text = "ﻦﻔﻳﺮﻏ ﻱﻮﻴﺘﺳ \n --------------------- \n ﻲﺒﻣﻭﺰﻟﺍ ﻰﻠﻋ ﺭﺰﻴﻠﻟﺍ ﻖﻠﻄﻳ \n ﺊﻄﺒﻳﻭ ﺍﺭﺮﺿ ﺐﺒﺴﻳ \n ﺔﻴﻧﺎﺛ 0.2 :ﺭﺎﻈﺘﻧﻻﺍ ﺖﻗﻭ \n ﻲﺒﻣﻭﺰﻟﺍ ﺪﺿ ﻲﻓﺎﺿﺇ HP",
		peter_text = "ﻦﻔﻳﺮﻏ ﺮﺘﻴﺑ \n ---------------- \n ﻪﻣﺎﻣﺃ ﻲﺒﻣﻭﺰﻟﺍ ﻢﺟﺎﻬﻳ \n ﺊﻄﺒﻳﻭ ﺍﺭﺮﺿ ﺐﺒﺴﻳ \n ﻲﺒﻣﻭﺰﻟﺍ ﺪﺿ ﻲﻓﺎﺿﺇ HP \n ﻒﻗﻮﺗ ﻼﺑ ﻪﻣﺍﺪﺨﺘﺳﺍ ﻦﻜﻤﻳ",
		brian_text = "ﻦﻔﻳﺮﻏ ﻦﻳﺍﺮﺑ \n ------------------------- \n ﻞﻤﻤﻟﺍ ﻪﺑﺎﺘﻛ ﻡﺪﺨﺘﺴﻳ \n ﻥﺍﻮﺛ 8 ﻰﺘﺣ ﻲﺒﻣﻭﺰﻟﺍ ﺀﺎﻄﺑﻹ \n ﺔﻴﻧﺎﺛ 90 :ﺭﺎﻈﺘﻧﻻﺍ ﺖﻗﻭ \n ﻲﺒﻣﻭﺰﻟﺍ ﺪﺿ ﻲﻓﺎﺿﺇ HP ﻥﻭﺪﺑ",
		map_modified_text = "THE CRIB ﺔﻄﺳﺍﻮﺑ ﺔﻄﻳﺮﺨﻟﺍ ﻞﻳﺪﻌﺗ ﻢﺗ",
		rtv_gametext = "< ! RTV ! > \n< ﺔﻀﻣﺍﻭ ﺀﺍﻮﺿﺃ ﻰﻠﻋ ﻱﻮﺘﺤﺗ ﺔﻠﺣﺮﻤﻟﺍ >",
		exhole_text = "!!! ﺭﺰﻴﻠﻟﺍ ﻦﻴﺑ ﺔﺤﺘﻔﻟﺍ ﻦﻋ ﺍﻮﺜﺤﺑﺍ !!!"
	}
};

WIN_TEXT <- { chinese = "***圣诞快乐！你们赢了！***", hebrew = "***!םתחצינ !חמש דלומ גח***", arabic = "***!ﻢﺗﺰﻓ ﺪﻘﻟ !ﺪﻴﺠﻣ ﺩﻼﻴﻣ ﺪﻴﻋ***" };

function MapSay(id)
{
	if (id < 0 || id >= MAP_SAYS.len())
		return;
	local text = MAP_SAYS[id][(SimpEvent in SAY_COLUMN) ? SAY_COLUMN[SimpEvent] : 0];
	ThanksPrint("\x01" + text, text);
}

// trigger_win OnStartTouch -> MapSayWin() (0 s). In a language round the English win line (console say at
// 0.05 s) is stopped by removing "console" for the rest of the round, and the translated one is shown instead.
function MapSayWin()
{
	if (!(SimpEvent in WIN_TEXT))
		return;
	local c = Entities.FindByName(null, "console");
	if (c != null)
		EntFireByHandle(c, "Kill", "", 0.0, null, null);
	ThanksPrint("\x01" + WIN_TEXT[SimpEvent], WIN_TEXT[SimpEvent]);
}

function EventGameTexts()
{
	foreach (name, text in GAME_TEXTS[SimpEvent])
	{
		local e = null;
		while ((e = Entities.FindByName(e, name)) != null)
			e.KeyValueFromString("message", text);
	}
}

DJINNZ_OVERLAY_EVENT <- "simpsonsxmas/djinnz_overlay2";
function EventCmd()
{
	return Entities.FindByName(null, "djinnz_clientcmd");
}
function EventOverlayOne(p, delay)
{
	local cmd = EventCmd();
	if (cmd != null)
		EntFireByHandle(cmd, "Command", "r_screenoverlay " + DJINNZ_OVERLAY_EVENT, delay, p, p);
}
function EventOverlayAll()
{
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() >= 2)                      // not spectators / people still picking a team
			EventOverlayOne(p, 0.0);
}
// checked when it's sent: in a team -> overlay, in spec -> cleared
function EventOverlayCheck(uid)
{
	local p = GetPlayerFromUserID(uid);
	local cmd = EventCmd();
	if (p == null || cmd == null)
		return;
	if (p.GetTeam() >= 2)
		EntFireByHandle(cmd, "Command", "r_screenoverlay " + DJINNZ_OVERLAY_EVENT, 0.0, p, p);
	else
		EntFireByHandle(cmd, "Command", "r_screenoverlay \"\"", 0.0, p, p);
}

// Overlay round: humans and zombies both get it (spectators don't). It goes to everybody 2 s into the round (after the
// overlay clear at 1 s), and again to a player each time they spawn or die. ZR fires a death event when
// someone gets infected, so infected players get it back too (after ZR's own zombie overlay).
function EventPlayer(params)
{
	if (SimpEvent != "overlay" || !("userid" in params))
		return;
	EntFire("thanks_timer", "RunScriptCode", "EventOverlayCheck(" + params.userid + ")", 0.5);
	EntFire("thanks_timer", "RunScriptCode", "EventOverlayCheck(" + params.userid + ")", 1.5);
}

// ---- overlays stay on ----
// Something else on the server (ZR class overlays / plugins) clears r_screenoverlay some seconds into the round, so it is
// sent again every second: overlay round = everybody, otherwise the players who shot Djinnz (djinnz.nut).
::SIMP_OVERLAY_ON <- {};                       // entindex -> true, new every round
OVERLAY_HOLD <- {};                            // entindex -> time: another overlay is on that player's screen until then
function OverlayHoldOne(p, sec) { OVERLAY_HOLD[p.entindex()] <- Time() + sec; }
function OverlayHold(sec)                      // diddlefriend_relay (activator = the player)
{
	if (activator != null && activator.IsValid() && activator.GetClassname() == "player")
		OverlayHoldOne(activator, sec);
}
function OverlayHoldAll(sec)                   // diddle_manager.nut, the "humans win" overlay
{
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		OverlayHoldOne(p, sec);
}
function OverlayKeep()
{
	EntFire("thanks_timer", "RunScriptCode", "OverlayKeep()", 1.0);
	local all = (SimpEvent == "overlay");
	if (!all && ::SIMP_OVERLAY_ON.len() == 0)
		return;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		local id = p.entindex();
		if (p.GetTeam() < 2 || (!all && !(id in ::SIMP_OVERLAY_ON)))
			continue;
		if ((id in OVERLAY_HOLD) && Time() < OVERLAY_HOLD[id])
			continue;
		EventOverlayOne(p, 0.0);
	}
}
EntFire("thanks_timer", "RunScriptCode", "OverlayKeep()", 3.0);

// ---- no telehop ----
// CS:S keeps the speed of a player through a trigger_teleport: every one of them stops him now
function TeleHook()
{
	local e = null;
	while ((e = Entities.FindByClassname(e, "trigger_teleport")) != null)
		EntFireByHandle(e, "AddOutput", "OnStartTouch thanks_timer:RunScriptCode:TeleStop():0:-1", 0.0, null, null);
}
function TeleStop()
{
	if (activator == null || !activator.IsValid() || activator.GetClassname() != "player")
		return;
	activator.SetAbsVelocity(Vector(0, 0, 0));
	try { NetProps.SetPropFloat(activator, "m_Local.m_flFallVelocity", 0.0); } catch (err) {}
}
EntFire("thanks_timer", "RunScriptCode", "TeleHook()", 0.3);

// ---- boss arena: POWER PLANT FALLOUT (green clouds) ----
// The map swept a 2400 units long trigger around the arena and dropped a cloud on every human it touched = nearly everybody.
// Now: FALLOUT_MAX random humans, never two clouds closer than FALLOUT_GAP (they would overlap and hit twice).
FALLOUT_MAX <- 5;
FALLOUT_GAP <- 320.0;
function FalloutDrop()
{
	local list = [], used = [], p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (!p.IsValid() || p.GetTeam() != 3 || p.GetHealth() <= 0)
			continue;
		local o = p.GetOrigin();
		local x = o.x - 3072.0, y = o.y - 8960.0;
		if (x * x + y * y < 1216.0 * 1216.0 && o.z > 3200.0 && o.z < 3700.0)
			list.append(p);
	}
	while (list.len() > 0 && used.len() < FALLOUT_MAX)
	{
		local i = RandomInt(0, list.len() - 1);
		local who = list[i], o = who.GetOrigin(), ok = true;
		list.remove(i);
		foreach (u in used)
			if ((u - o).Length() < FALLOUT_GAP)
				ok = false;
		if (!ok)
			continue;
		used.append(o);
		EntFire("homerboss_fallout_maker", "ForceSpawnAtEntityOrigin", "!activator", 0.0, who);
	}
}

// ---- item health ----
// picking up a Griffin item and the Lois heal: max health and health to hp (activator = the player)
function ItemHP(hp)
{
	if (activator == null || !activator.IsValid() || activator.GetClassname() != "player"
		|| activator.GetTeam() != 3 || activator.GetHealth() <= 0)
		return;
	try { activator.SetMaxHealth(hp); }
	catch (err) { EntFireByHandle(activator, "AddOutput", "max_health " + hp, 0.0, null, null); }
	if (activator.GetHealth() < hp)
		activator.SetHealth(hp);
}

// Round start, run once from the outputs below (no timers):
//   language rounds: item / "map modified" texts are translated before the first one shows (2 s)
//   overlay round:   everybody gets the overlay
function EventStart()
{
	// no overlay event in santa rounds (shooting Djinnz still gives it)
	if (SimpEvent == "overlay" && ("SANTA_ROUND" in getroottable()) && ::SANTA_ROUND)
	{
		SimpEvent = "none";
		return;
	}
	// house round: not in santa rounds, otherwise house.nut takes over the whole round
	if (SimpEvent == "house")
	{
		if (("SANTA_ROUND" in getroottable()) && ::SANTA_ROUND)
		{
			SimpEvent = "none";
			::HOUSE_ROUND = false;
			return;
		}
		EntFire("house_script", "RunScriptCode", "HouseStart()", 0.0);
		return;
	}
	if (SimpEvent in GAME_TEXTS)
		EventGameTexts();
	else if (SimpEvent == "overlay")
		EventOverlayAll();
}
if (SimpEvent in GAME_TEXTS)
	EntFire("thanks_timer", "RunScriptCode", "EventStart()", 0.5);
else if (SimpEvent == "overlay")
	EntFire("thanks_timer", "RunScriptCode", "EventStart()", 2.0);
else if (SimpEvent == "house")
	EntFire("thanks_timer", "RunScriptCode", "EventStart()", 0.0);     // before ExtremeStart (0.1 s)

// Homer laughs at you: a human killed by the boss (trigger / world damage, not infected) in the boss arena
BOSS_ARENA_MIN <- Vector(1928, 7389, 2904);
BOSS_ARENA_MAX <- Vector(4224, 10493, 4400);
if (!("SimpBossKillLast" in getroottable()))
	::SimpBossKillLast <- -100.0;
function BossKill(params)
{
	if (!("userid" in params))
		return;
	if ("attacker" in params && params.attacker != 0 && params.attacker != params.userid)
		return;                                            // a player did it (or an infection): not the boss
	if (Entities.FindByName(null, "homerboss_Boss_Break") == null)
		return;                                            // no boss fight right now
	local p = GetPlayerFromUserID(params.userid);
	if (p == null || p.GetTeam() != 3)
		return;
	local o = p.GetOrigin();
	if (o.x < BOSS_ARENA_MIN.x || o.y < BOSS_ARENA_MIN.y || o.z < BOSS_ARENA_MIN.z || o.x > BOSS_ARENA_MAX.x || o.y > BOSS_ARENA_MAX.y || o.z > BOSS_ARENA_MAX.z)
		return;
	if (Time() - ::SimpBossKillLast < 2.0)
		return;                                            // not over itself when several die at once
	::SimpBossKillLast = Time();
	EntFire("homer_boss_kill_snd", "PlaySound", "", 0.0);
}

// Game events (player_spawn / player_death). They are hooked once per map and always go to the current
// round's EventPlayer, so they don't pile up round after round, and do nothing on other maps.
::SimpEventPlayerNow <- EventPlayer.bindenv(this);
::SimpBossKillNow <- BossKill.bindenv(this);
::SimpDeathRelay <- function(params)
{
	if (Entities.FindByName(null, "djinnz_clientcmd") == null)
		return;
	::SimpEventPlayerNow(params);
	::SimpBossKillNow(params);
}
::SimpEventRelay <- function(params)
{
	if (Entities.FindByName(null, "djinnz_clientcmd") == null)
		return;
	::SimpEventPlayerNow(params);
}

// ---- round end clean up (edict limit) ----
// SIMP_CLEAN_EARLY s before the next round starts (mp_round_restart_delay after round_end), everything this round
// made is killed: house layers, extreme lasers / boss parts / rocks, items nobody holds, dropped guns. Freed slots
// can only be used again 1 s later, so they are free when the map comes back and every player spawns at once.
// Map entities (they come back by themselves at the restart), func_brush and other kept classes, and anything on a
// player (held guns and items, plugin hats / trails) are left alone.
::SIMP_CLEAN_EARLY <- 1.5;
::SIMP_CLEAN_CLASS <- {};
foreach (c in ["prop_dynamic", "prop_dynamic_override", "prop_physics", "prop_physics_multiplayer", "prop_physics_override",
               "func_breakable", "func_door", "func_door_rotating", "func_movelinear", "func_tracktrain", "func_rotating",
               "func_physbox", "func_physbox_multiplayer", "func_precipitation", "func_ladder", "func_button",
               "trigger_hurt", "trigger_multiple", "trigger_once", "trigger_teleport", "trigger_push",
               "info_particle_system", "env_sprite", "env_spritetrail", "light_dynamic", "point_tesla", "path_track",
               "env_entity_maker", "ambient_generic", "phys_thruster", "phys_motor", "phys_keepupright", "env_shake",
               "env_explosion", "info_teleport_destination", "point_teleport", "env_screenoverlay", "point_worldtext",
               "env_beam", "env_laser", "env_steam", "env_fire"])
	::SIMP_CLEAN_CLASS[c] <- true;

// what is there 1 s after the round starts = the map: never killed by the clean up
::SimpSnap <- function()
{
	::SIMP_MAPENTS <- {};
	for (local e = Entities.First(); e != null; e = Entities.Next(e))
		::SIMP_MAPENTS[e] <- true;
}
::SimpOnPlayer <- function(e)
{
	for (local k = 0; k < 8 && e != null; k++)
	{
		if (e.GetClassname() == "player")
			return true;
		e = e.GetMoveParent();
	}
	return false;
}
::SimpRoundClean <- function()
{
	if (!("SIMP_MAPENTS" in getroottable()))
		return;
	local e = Entities.First();
	while (e != null)
	{
		local nx = Entities.Next(e);
		if (e.IsValid() && !(e in ::SIMP_MAPENTS))
		{
			local c = e.GetClassname();
			local wpn = (c.find("weapon_") == 0);
			if ((wpn || (c in ::SIMP_CLEAN_CLASS)) && e.GetOwner() == null && !::SimpOnPlayer(e))
			{
				EntFireByHandle(e, wpn ? "KillHierarchy" : "Kill", "", 0.0, null, null);
			}
		}
		e = nx;
	}
}
::SimpRoundEnd <- function(params)
{
	local d = 5.0;
	try { d = Convars.GetFloat("mp_round_restart_delay").tofloat(); } catch (err) { d = 5.0; }
	d -= ::SIMP_CLEAN_EARLY;
	if (d < 0.3)
		d = 0.3;
	// on a map entity: if the next round comes first, CS:S cancels it with every other queued input
	EntFire("house_script", "RunScriptCode", "::SimpRoundClean()", d);
}
EntFire("house_script", "RunScriptCode", "::SimpSnap()", 1.0);

if (!("SimpEventHooks" in getroottable()) && ("__CollectGameEventCallbacks" in getroottable()))
{
	::SimpEventHooks <- {
		function OnGameEvent_player_spawn(params) { ::SimpEventRelay(params); }
		function OnGameEvent_player_death(params) { ::SimpDeathRelay(params); }
		function OnGameEvent_round_end(params) { if ("SimpRoundEnd" in getroottable()) ::SimpRoundEnd(params); }
	};
	__CollectGameEventCallbacks(::SimpEventHooks);
}
