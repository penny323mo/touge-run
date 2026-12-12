class_name Loc
extends RefCounted
## UI text. Source strings are English; `t()` returns Traditional Chinese (Hong Kong usage) unless
## the language is "en" (?lang=en). Unknown strings pass through unchanged.
## After adding entries run tools/subset_font.sh so the bundled font contains the new characters.

static var lang: String = "zh"
## Label of the button that switches back to Chinese (kept here so the font subset includes it).
const NAME_ZH := "中文"
## Game title on the title screen (kept here so the font subset includes it).
const NAME_GAME_ZH := "山道疾走"

## Roadside advertising in the city: invented brands only (no real company, product or slogan).
## [brand, line underneath, board colour, text colour]
const AD_BOARDS: Array = [
	["山道汽水", "TOUGE SODA  ·  冰凍先好飲", Color(0.05, 0.35, 0.75), Color(1, 1, 1)],
	["疾走輪胎", "SHISSOU TYRES  ·  抓地靠我", Color(0.08, 0.08, 0.09), Color(1.0, 0.82, 0.1)],
	["夜霧咖啡", "NIGHT MIST COFFEE  ·  24 小時", Color(0.3, 0.16, 0.08), Color(1.0, 0.93, 0.8)],
	["峠茶餐廳", "PASS CAFE  ·  菠蘿包出爐", Color(0.78, 0.1, 0.08), Color(1, 1, 1)],
	["極速快遞", "KYOKUSOKU EXPRESS  ·  即日送達", Color(0.95, 0.6, 0.05), Color(0.08, 0.08, 0.09)],
	["豆腐日日鮮", "FRESH TOFU DAILY  ·  山水製造", Color(0.92, 0.92, 0.88), Color(0.1, 0.3, 0.2)],
	["霧谷電台", "FM 86.3  ·  深夜山道頻道", Color(0.35, 0.08, 0.45), Color(1.0, 0.9, 1.0)],
	["髮夾彎機油", "HAIRPIN OIL  ·  引擎至愛", Color(0.05, 0.3, 0.2), Color(1.0, 0.85, 0.2)],
]

const ZH := {
	"CHASE CAMERA": "追車鏡頭", "DISTANCE": "跟車距離", "HEIGHT": "離地高度", "LOOK AHEAD": "前望距離",
	"SHAKE ON": "鏡頭震動　開", "SHAKE OFF": "鏡頭震動　關", "DEFAULTS": "還原預設",
	"CANCEL": "取消", "RETRY SAVE": "重試儲存",
	"CLEAR FAILED": "未能清除紀錄", "SAVE FAILED  /  RETRY SAVE": "本局未能儲存　按此重試",
	"DOWNLOAD FAILED": "未能下載賽道或車輛", "Check your connection and retry.": "請檢查網絡連線，再試一次。",
	"LEFT T%d": "第 %d 彎・左", "RIGHT T%d": "第 %d 彎・右", "PRACTISE  %s": "練習 %s",
	"LEFT": "左彎", "RIGHT": "右彎", "TIGHT LEFT": "左急彎", "TIGHT RIGHT": "右急彎", "LIFT": "收油",
	"ENTRY": "入彎", "MINIMUM": "最低速", "EXIT": "出彎", "CORNER BEST": "單彎練習最佳",
	"CORNER CUES ON": "入彎提示　開", "CORNER CUES OFF": "入彎提示　關",
	"VS PERSONAL BEST  (km/h)": "與個人最佳比較  (km/h)",
	"BRAKE TEST": "煞車對比試跑", "APPLY": "套用", "ENTRY SPEED": "入彎速度",
	"GT  /  120 km/h  /  35 m radius": "GT  /  120 km/h 起步  /  彎道半徑 35 米",
	"BRAKE LEVEL": "輔助級別", "CURRENT": "現時", "TRIAL": "試用", "Approach simulation": "全油門入彎模擬",

	"DAILY RALLY": "每日拉力挑戰", "FREE RALLY": "自由拉力賽",
	"SHARE CHALLENGE": "分享挑戰", "COPY LINK": "複製連結", "CLOSE": "關閉",
	"I drove %d m in the Touge Run daily rally. Your turn!": "我喺山道疾走每日拉力挑戰跑咗 %d 米，到你！",
	"FRIEND'S TARGET  %d m": "朋友目標  %d 米", "%d m TO TIE": "差 %d 米追平", "TIED": "打和", "AHEAD BY %d m": "領先 %d 米", "%d m": "%d 米",
	"DISTANCE  %d m": "距離  %d 米",
	"PRACTISE SECTOR %d": "重練第 %d 段", "LOST %.2f s": "慢咗 %.2f 秒",
	"PRACTICE BEST": "分段練習最佳", "VS BEST LAP": "對個人最佳一轉",
	"TIMING STARTS IN %d m": "距離開始計時 %d 米", "FULL RACE": "完整賽道",
	# menu
	"TIME ATTACK": "計時賽",
	"COURSE": "賽道",
	"CAR": "車輛",
	"START": "開始",
	"DIRECTION:  FORWARD": "方向：順行",
	"DIRECTION:  REVERSE": "方向：逆行",
	"VS CPU": "VS 電腦", "MODE:  TIME ATTACK": "模式：計時賽",  "MODE:  VS CPU  EASY": "模式：VS 電腦（易）", "MODE:  VS CPU  NORMAL": "模式：VS 電腦（中）", "MODE:  VS CPU  HARD": "模式：VS 電腦（難）",
	"LEADING  %.1f s": "領先 %.1f 秒", "BEHIND  %.1f s": "落後 %.1f 秒", "RIVAL FINISHED": "對手已衝線",
	"MODE:  CHASE": "模式：追逐戰（後追）", "CHASE": "後追", "MODE:  LEAD": "模式：追逐戰（先行）", "LEAD": "先行", "ON YOUR TAIL!  %d m": "貼尾！ %d 米", "OVERTAKEN!  %d m": "被扒！ %d 米", "under pressure %.1f s": "被貼尾 %.1f 秒", "GAP  %d m": "距離 %d 米", "LEADING  %d m": "領先 %d 米", "LOSING THEM!  %d m": "危險！ %d 米",
	"%s got away": "畀 %s 甩開咗", "on its tail %.1f s": "貼尾 %.1f 秒", "battle over - not recorded": "追逐戰結束（唔計紀錄）",
	"MODE:  RALLY": "模式：無限拉力賽", "ENDLESS RALLY": "無限拉力賽", "TIME  %.1f     %.2f km": "剩餘 %.1f 秒   %.2f 公里", "CHECKPOINT  +%.1f s": "檢查站 +%.1f 秒",
	"WOODS": "樹林", "SNOW": "雪地", "DUSK": "黃昏", "NIGHT": "夜晚",
	"DRIFT ATTACK": "甩尾挑戰", "MODE:  DRIFT": "模式：甩尾挑戰", "Score by sliding: reach the medal points before time runs out": "靠甩尾攞分，時限內達到獎牌分數",
	"%d / %d     TIME  %.1f": "%d / %d 分   剩餘 %.1f 秒", "%d pts": "%d 分", "NEW BEST SCORE": "新最高分", "%s REACHED": "%s達成！", "BEST  %d pts": "最佳 %d 分", "best chain %d": "最長連段 %d",
	"SELECT DIFFICULTY": "選擇難度", "EASY": "簡單", "NORMAL": "普通", "HARD": "困難", "Slower rival: learn the course": "對手慢啲，適合熟習賽道", "An even fight": "勢均力敵", "Fast rival: only a clean run wins": "對手好快，跑得乾淨先贏到",
	"Wide and low: very fast, needs room": "又闊又矮：好快，但要位", "Narrow and nimble": "車身窄，靈活", "Big wing: grips hard, slides late": "大尾翼：抓地強，遲甩尾",
	"COLOUR": "顏色", "GREY": "銀灰", "RED": "紅", "YELLOW": "黃", "BLUE": "藍", "WHITE": "白", "BLACK": "黑", "ORANGE": "橙", "GREEN": "綠", "PURPLE": "紫", "TEAL": "湖水藍", "PINK": "粉紅",
	"Long and slippery: top speed king, slow to turn": "又長又流線：極速之王，轉彎慢",
	"SAKURA PASS": "櫻花嶺", "Long stage: climbs, tunnels, blossom": "長賽段：上落坡、隧道、櫻花",
	"GRAND RING": "大環賽車場", "CITY CIRCUIT": "市區賽車場", "HILL CIRCUIT": "山丘賽車場", "LAP %d / %d": "第 %d / %d 圈", "FINAL LAP": "最後一圈",
	"Circuit, 3 laps: fast sweepers": "賽車場 3 圈：高速大彎", "Circuit, 2 laps: hairpins and a chicane": "賽車場 2 圈：髮夾彎同減速彎", "Circuit, 2 laps: climb, crest, esses": "賽車場 2 圈：上坡、過頂、連續彎",
	"LENGTH:  SHORT": "長度：短途", "LENGTH:  LONG": "長度：長途", "LENGTH:  FIXED": "長度：固定", " (LONG)": "（長途）",
	"TIME UP": "時間到", "BEST  %.2f km": "最佳 %.2f 公里", "NEW BEST DISTANCE": "新最遠紀錄", "checkpoints %d     stage %d": "通過檢查站 %d 個     賽段編號 %d", "%.2f km": "%.2f 公里",
	"TAP TO START": "撳任何位置開始", "QUICK PLAY": "快速試玩", "CUSTOM RACE": "自選模式", "SETTINGS": "設定", "NEXT": "下一步", "MAIN MENU": "主選單", "SELECT MODE": "選擇模式", "SELECT CAR": "選擇車輛", "SELECT COURSE": "選擇賽道",
	"VS CPU  EASY": "VS 電腦（易）", "VS CPU  NORMAL": "VS 電腦（中）", "VS CPU  HARD": "VS 電腦（難）", "CHASE BATTLE (CHASER)": "追逐戰（後追）", "CHASE BATTLE (LEADER)": "追逐戰（先行）",
	"Alone against the clock": "獨自跑，刷新最佳時間", "Side by side start, first to the flag": "同電腦車並排起步，鬥快到終點", "Weave through ordinary traffic": "喺車流中穿插，扒車計數",
	"Rival starts ahead: catch it": "對手喺前面起步，追上佢", "Rival hunts you: stay in front": "對手喺後面追你，守住領先", "Random road, no finish: go as far as you can": "隨機賽道冇終點，過檢查站加時，鬥遠",
	"LANGUAGE:  %s": "語言：%s", "Enter = next   Esc = back   arrows = choose": "Enter 下一步　Esc 返回　方向鍵選擇",
	"YOU WIN": "你贏咗！", "YOU LOSE": "你輸咗", "beat %s by %.2f s": "贏 %s %.2f 秒", "%s was %.2f s ahead": "%s 快你 %.2f 秒",
	"BEST": "最佳",
	"RANDOM": "隨機",
	"CLEAR RECORDS": "清除紀錄", "TAP AGAIN TO CLEAR": "再撳一次確認", "RECORDS CLEARED": "已清除",
	"F": "順", "R": "逆",
	"%d corners": "%d 個彎",
	"Enter / START to drive   -   arrows change course / car": "Enter／開始 出發　　方向鍵 揀賽道／車輛",
	"SPEED": "極速", "ACCEL": "加速", "GRIP": "抓地", "DRIFT": "甩尾",
	"GOLD": "金牌", "SILVER": "銀牌", "BRONZE": "銅牌",
	# courses
	"MOUNTAIN PASS": "山道", "FOREST RUN": "森林", "SNOW RIDGE": "雪嶺", "DOWNTOWN DUSK": "黃昏市區", "SUNSET HAIRPINS": "夕陽髮夾", "COAST HIGHWAY": "海岸公路", "MIDNIGHT PASS": "午夜山道",
	"Downhill, 3 hairpins": "落山，三個髮夾彎",
	"Misty, flowing bends": "晨霧，連續彎",
	"Low grip, brake early": "路滑，早啲煞車",
	"Street circuit, 90-degree turns": "街道賽，直角彎",
	"Five stacked hairpins": "五連髮夾彎",
	"Fast sweepers above the sea": "臨海高速彎",
	"Dark climb, headlights only": "夜間爬坡，全靠車頭燈",
	"TIDAL ASCENT": "海岸爬坡", "CEDAR RUN": "森林連彎", "GLACIER DESCENT": "雪谷下坡",
	"Uphill hairpin above the sea": "沿海爬坡，山腰髮夾彎",
	"Tunnel straight into switchbacks": "穿過隧道，連接兩個急彎",
	"Downhill esses, tightening right": "落斜連彎，尾段右彎越轉越急",
	# cars
	"Supercar: fastest, most grip": "超跑：最快、抓地最好",
	"Balanced all-rounder": "平衡全能",
	"Slides early, big angles": "易甩尾、角度大",
	"Light and easy": "輕巧易揸",
	"Light 80s hatch, born for the downhill": "八十年代輕量掀背，為落山而生",
	# race HUD
	"TIME": "時間", "FINISH": "完成",
	"NEW RECORD  ": "新紀錄  ", "BEST  ": "最佳  ",
	"DRIFT  %d": "甩尾  %d",
	"DRIFT BEST  %d": "甩尾最佳  %d",
	"CHAIN LOST": "連段中斷",
	"BOOST!": "出彎加速！",
	"CLOSE!  x1.6": "貼欄！ x1.6",
	"SECTOR %d   %s": "第 %d 段   %s",
	"PACE": "配速車", "GHOST": "幽靈車",
	"GAS": "油門", "BRAKE": "煞車",
	# first-run help
	"Left thumb: steer   -   Right thumb: gas / brake": "左手拇指：轉向　　右手拇指：油門／煞車",
	"Tap DRIFT in a corner to slide the tail": "入彎時撳「甩尾」令車尾滑出去",
	"Top right: reset to the road, pause": "右上角：復位返路面、暫停",
	"Arrows / WASD: steer, gas, brake": "方向鍵／WASD：轉向、油門、煞車",
	"Space: drift   -   R: reset to the road": "空白鍵：甩尾　　R：復位返路面",
	"C: camera view   -   Esc: pause": "C：切換視角　　Esc：暫停",
	# pause / results
	"PAUSED": "暫停", "RESUME": "繼續", "RESTART": "重新開始", "MENU": "選單", "RETRY": "再嚟一次", "NEXT COURSE": "下一條",
	"MUSIC: ON": "音樂：開", "MUSIC: OFF": "音樂：關",
	"VIEW: CHASE": "視角：車尾", "VIEW: BONNET": "視角：車頭",
	"QUALITY: AUTO": "畫質：自動", "QUALITY: LOW": "畫質：低",
	"CONTROLS": "控制設定", "BACK": "返回",
	"MODE:  TRAFFIC": "模式：車流（扒車）", "TRAFFIC": "車流",
	"OVERTAKE  %d": "扒車  %d", "CONTACT!": "撞車！",
	"overtakes %d / %d     contacts %d": "扒車 %d / %d     碰撞 %d",
	"STEERING: STICK": "轉向：搖桿", "STEERING: TILT": "轉向：傾側手機",
	"TILT SENSITIVITY: LOW": "傾側靈敏度：低", "TILT SENSITIVITY: MID": "傾側靈敏度：中", "TILT SENSITIVITY: HIGH": "傾側靈敏度：高",
	"AUTO GAS: ON": "自動油門：開", "AUTO GAS: OFF": "自動油門：關",
	"AUTO BRAKE": "自動煞車", "STEER ASSIST": "轉向輔助", "OFF": "關",
	"LOADING": "載入中",
	"Downloading course data  %d%%": "下載賽道資料  %d%%",
	"DRIFT ASSIST: ON": "甩尾輔助：開", "DRIFT ASSIST: OFF": "甩尾輔助：關",
	"STEERING SENSITIVITY: LOW": "方向靈敏度：低", "STEERING SENSITIVITY: MID": "方向靈敏度：中", "STEERING SENSITIVITY: HIGH": "方向靈敏度：高",
	"ONLINE BATTLE": "網上對戰", "Two players in one room: first in is PLAYER 1": "兩人同一間房，先入嘅係玩家一",
	"ONLINE ROOM": "網上房間", "ROOM %d": "房間 %d", "Empty: tap to open it": "空房：撳入去開房", "1 / 2  waiting: tap to join": "1 / 2 等緊人：撳入去加入",
	"Full": "已滿", "Racing": "比賽中", "CHANGE CAR": "換車", "CHOOSE COURSE": "揀賽道", "READY": "準備", "CANCEL READY": "取消準備",
	"NOT READY": "未準備", "  (HOST)": "（房主）", "  · YOU": " · 你", "DONE": "完成", "REVERSE": "逆行", "FORWARD": "順行",
	"TIME: COURSE DEFAULT": "時間：賽道預設", "TIME: DAY": "時間：日間", "TIME: DUSK": "時間：黃昏", "TIME: NIGHT": "時間：夜間",
	"WEATHER: CLEAR": "天氣：晴", "WEATHER: RAIN": "天氣：落雨", "WEATHER: SNOW": "天氣：落雪",
	"ASSISTS: NORMAL (same for both)": "轉向輔助 5/10、甩尾輔助開、方向靈敏度中（兩人統一）", "AUTO GAS / AUTO BRAKE: OFF (same for both)": "自動油門／自動煞車：關（兩人統一）",
	"Pick a room. The first one in is PLAYER 1 and chooses the course.": "揀一間房。先入嘅係玩家一（房主），由佢揀賽道同設定。",
	"Waiting for PLAYER 2 to join": "等玩家二加入", "Both ready: press START RACE": "齊人準備好！撳「開始對戰」",
	"Waiting for PLAYER 2 to get ready": "等玩家二撳準備", "Ready: waiting for PLAYER 1 to start": "已準備，等玩家一開始",
	"Press READY when you are set": "揀好車就撳「準備」",
	"START RACE": "開始對戰", "ROOM CODE": "房號", "Make a room and tell the other player its code": "開新房間，再將房號話畀對手知",
	"Cannot reach the room server": "連唔到房間伺服器", "Entering the room...": "入緊房間…", "This room already has two players": "呢間房已經有兩個人",
	"PLAYER 1": "玩家一", "PLAYER 2": "玩家二", "YOU": "你", "waiting...": "等緊加入…", "(PLAYER 1 chooses)": "（玩家一揀）",
	"Tell the other player the room code": "將房號話畀對手知", "Both here: press START RACE": "齊人！撳「開始對戰」",
	"Waiting for PLAYER 1 to start": "等玩家一開始", "(test mode: only tabs of this browser can meet)": "（測試模式：只限同一個瀏覽器嘅分頁）",
	"Waiting for the other player...": "等緊對手…", "Waiting for %s to finish...": "確認緊%s位置…", "%s left the race": "%s離開咗比賽", "First across the line: %s is still racing": "第一個衝線！%s仲未到", "FINISH!": "衝線！", "DRAW": "平手", "Same time as %s to the millisecond": "同%s時間一樣（精確到千分一秒）", "The other player has left": "對手已離開",
	"Loading car  %d%%": "載入車款中  %d%%", "Loading car...": "載入車款中…",
	"EASY MODE: ON": "簡易模式：開（自動油門＋煞車＋轉向輔助）", "EASY MODE: OFF": "簡易模式：關",
	
	"Tilt: active": "傾側感應：運作中",
	"Tilt: tap the screen once to allow motion access": "傾側感應：請再撳一下畫面，然後允許動作感應",
	"Tilt: access refused. Allow Motion & Orientation for this site, then reload": "傾側感應：權限被拒。請允許呢個網站用「動作與方向」，再重新載入",
	"Tilt: waiting for the sensor": "傾側感應：等緊感應器",
	"Tilt: no motion sensor on this device": "傾側感應：呢部裝置冇動作感應器",
	"Rotate your phone to landscape": "請將手機打橫",
	"NEW RECORD": "新紀錄",
	"includes +%.1f s reset penalty": "已包括復位罰時 +%.1f 秒",
	"%.3f s faster than before": "比之前快 %.3f 秒",
	"practice start - not recorded": "練習起步 — 唔計紀錄",
	"NEW BEST": "新最佳",
	"NEW!": "新獲得！",
	"best %d": "最佳 %d",
	"DRIFT  %d pts   (%s)": "甩尾  %d 分   （%s）",
	"%s MEDAL": "%s",
	" (REVERSE)": "（逆行）",
	"%s target  %s": "%s目標  %s",
	"vs pace car  %s%.3f s": "對配速車  %s%.3f 秒",
}


## Language for this session: ?lang=en / ?lang=zh in the URL wins, otherwise the saved choice.
static func resolve(query_lang: String, saved_en: bool) -> String:
	if query_lang == "en" or query_lang == "zh":
		return query_lang
	return "en" if saved_en else "zh"


static func t(s: String) -> String:
	if lang == "en":
		return s
	return ZH.get(s, s)
