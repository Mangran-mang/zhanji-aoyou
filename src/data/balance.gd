extends RefCounted
## IDs used in saves are append-only. Weapon order in the UI is independent.
const WEAPONS=["破晓光矛","赤日刀轮","贯星重钻","陨火重炮","跃迁电弧","星砂霰炮","潮汐脉冲","弦月回刃","雷脉风暴","极光环锯","质引塌缩","全息影像","流星群","导弹轰炸"]
const ORDER=[0,1,2,3,9,4,5,6,7,8,10,11,12,13]
const TINT=["64fff0","ff797d","ffb34f","ff9058","ad9aff","ffcd72","71d9ff","86ffad","b691ff","65ead3","df96ff","70ccff","ffd08c","ff748d"]
const PERIOD=[0.5,1.1,1.05,1.0,1.4,1.35,2.0,1.7,0.95,0.255,2.1,0.5,1.7,1.25]
# Split sustained output across targets. Coverage is a card estimate, never a hit multiplier.
const DAMAGE_SPLIT=[1.0,4.0,3.0,6.9,4.0,5.0,14.0,3.0,3.0,1.0,7.0,1.0,9.0,7.0]
const COVERAGE=[1.0,4.5,3.0,6.8,4.0,5.5,20.0,3.2,3.0,1.1,7.0,1.0,9.0,7.0]
const SPLASH=[1.0,0.92,1.0,1.0,1.0,0.70,1.0,0.65,0.85,1.0,1.0,1.0,1.0,1.0]
const GRENADE_RADIUS_STEP=12.5
const SHOTGUN_REACH=200.0
const SHOTGUN_HALF_ANGLE=PI/3.0
const BLADE_TURNS=3
const BLADE_PERIOD=0.30
const BLADE_RADIUS=54.0
const SAW_ORBIT=120.0
const LASER_THROUGH=0.5
const HINTS=["锁定矿石\n快速连射","投向密集矿区\n刀臂连续旋切三圈","沿着射线\n钻入矿层","瞄准密集矿区\n落地爆炸","闪电跳跃\n串联矿石","分散锁定\n齐射穿透","扩散波环\n震碎矿石","折返飞行\n沿途切割","击中表层\n向内分叉传导","环绕战机\n锯开矿层","发射引力核心\n持续吞噬周围矿石","投射战机分身\n最多复制前三把武器","随机锁定矿区\n召唤流星轰击","追踪矿石\n命中后范围爆炸"]
const LEGACY_LEVEL_CAP=50
const MAX_LEVEL=999999 # Save validation bound only; gameplay has no level cap.
const MAX_COST=9000000000000000000
# Damage doubles at 10 and 25, then at 50 and every doubled threshold (50, 100, 200, ...).
static func breakthrough_tier(level:int)->int:
	if level<10: return 0
	if level<25: return 1
	var tier=2
	var need=50.0
	while level>=need:
		tier+=1
		need*=2.0
	return tier

static func damage_multiplier(level:int)->float:
	return pow(2.0,breakthrough_tier(level))

static func next_breakthrough(level:int)->int:
	if level<10: return 10
	if level<25: return 25
	var need=50
	while level>=need: need*=2
	return need
const TIDE=6
const CRESCENT=7
const SWEEP_TIME=0.4
const TIDE_STEP=28.0
const TIDE_FULL=0.55
const CRESCENT_ANGLE=0.48
const START_SLOTS=3
const SLOT_COST=[100,570,1500,3500]
const MAX_SLOTS=7
const PERKS=["武器槽位","额外伤害","额外金币","幸运儿","黄金矿工","钻石达人","地脉探测","先驱补给","能源回充","临界核心","休眠采集"]
const LUCKY=3
const MINER=4
const PROSPECTOR=5
const SURVEY=6
const GRANT=7
const RECHARGE=8
const CRIT=9
const REST=10
const PERK_LIMIT=[MAX_SLOTS-START_SLOTS,0,0,9,10,5,5,5,5,5,5]
const PERK_BASE=[0,10,20,30,40,50,60,30,40,80,50]
const PERK_HINT=["增加可装配的武器数量","提高每把武器的固定伤害","增加每块矿石的金币收益",
	"使用钻石时有概率免单","采矿时有概率获得双倍金币","额外钻石矿概率 / 每星上限",
	"每颗新星球 +1 金矿、+1 能量矿","转生后携带启动金币","提高能量恢复速度",
	"武器命中概率暴击，暴击伤害 ×2","提高离线采矿收益"]
const START_COINS=[0,500,1500,4000,10000,25000]
const CRIT_CHANCE_STEP=3
const CRIT_MULTIPLIER=2.0
const RECHARGE_STEP=0.1
const OFFLINE_STEP=10
const PRESTIGE_STAGE=4
const STAR_BASE=30
# Stronger late-game weapons start at a higher star price; every other weapon keeps its base.
const STAR_PRICE=[20,40,55,50,45,50,70,45,70,60,90,110,80,80]
const DMG=[1.0,1.1,1.5,2.0,4.0,8.0,16.0]
const RATE=[1.0,1.1,1.2,1.3,1.5,1.7,2.0]
const FEATURE=["激光束数","刀臂数量","穿透层数","爆炸半径","弹跳次数","弹丸数量","波环半径","飞镖数量","分叉深度","锯刀数量","黑洞半径","复制武器数","流星数量","导弹数量"]
const FEATURES=[
	[1,2,3,4,5,6,7,8,9],[3,4,5,6,7,8,9],[3,4,5,6,7,8,10],[5,6,7,8,9,10,12,13,14],
	[4,6,8,10,12,13,14,16,18],[5,6,8,10,12,14,16,18,20],[6,8,10,12,14,16,18,20,22],
	[1,2,3,4,5,6,7,8,9],[1,2,3,4,5,6,7,8,9],[2,3,4,5,6,7,8,9,10],
	[62,74,86,98,110,122,134,146,158],[1,2,3],[2,3,4,5,6,7,8],[1,2,3,4,5,6,7]]
const LASER=0
const BLADE=1
const DRILL=2
const GRENADE=3
const STORM=8
const SAW=9
const COLLAPSE=10
const HOLOGRAM=11
const SHOWER=12
const MISSILE=13
const GRAVITY_TICKS=6
const GRAVITY_INTERVAL=0.2
# Movement and lifetime are appended after the original 18-node route.
const GRAVITY_SPEEDS=[56.0,84.0,116.0,152.0]
const GRAVITY_DURATIONS=[1.2,1.6,2.0,2.4]
const LASER_PIERCE_COUNT=2
const STORM_BRANCHES=[2,3]
const SAW_SIZE_BONUS=[0.0,6.0,12.0,18.0]
const DRILL_WIDTHS=[20.0,32.0,44.0,56.0,68.0,80.0]
const BLADE_LENGTH_BONUS=[0.0,10.0,20.0,30.0,40.0,50.0]
const GRENADE_AFTERWAVE=0.17
const AFTERWAVE_DELAY=0.18
const LASER_EXTRA_NODES=1
const COLLAPSE_EXTRA_NODES=7
const GRENADE_EXTRA_NODES=1
const BLADE_EXTRA_NODES=3
const DRILL_EXTRA_NODES=3
const STORM_EXTRA_NODES=1
const SAW_EXTRA_NODES=3
const HOLO_RANGE=[64,88,112,144,184,240,INF]
const SPEC_COUNT=18
const METEOR_RADII=[36,40,45,50,56,62,70,80,92]
const MISSILE_RADII=[40,46,52,60,68,76,84,92,100]
const MISSILE_PIERCE=[0,1,2,3]
enum Spec { FEATURE, RANGE, RADIUS, PIERCE, DAMAGE, SPEED, LASER_PIERCE, MOVE, MOVE_SPEED, LIFETIME, STORM_BRANCH, SAW_SIZE, DRILL_WIDTH, BLADE_LENGTH, AFTERWAVE, TIDE_ECHO }
# Single-node permanent routes. Qualitative nodes sit mid-route instead of
# piling up at the end, and two extra range/size nodes are appended at the end.
# HOLOGRAM (multi-part feature/range steps), SHOWER and MISSILE (impact bundles)
# keep their legacy per-step grouping in spec_parts below.
const ROUTE_LASER=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.LASER_PIERCE,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_BLADE=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.BLADE_LENGTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.BLADE_LENGTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.BLADE_LENGTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.BLADE_LENGTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.BLADE_LENGTH,Spec.SPEED]
const ROUTE_DRILL=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.DRILL_WIDTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.DRILL_WIDTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.DRILL_WIDTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.DRILL_WIDTH,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.DRILL_WIDTH,Spec.SPEED]
const ROUTE_GRENADE=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.AFTERWAVE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_ARC=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_SHOTGUN=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_TIDE=[Spec.FEATURE,Spec.TIDE_ECHO,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_CRESCENT=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_STORM=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.STORM_BRANCH,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.SPEED,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_SAW=[Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SAW_SIZE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SAW_SIZE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SAW_SIZE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTE_COLLAPSE=[Spec.FEATURE,Spec.DAMAGE,Spec.MOVE,Spec.SPEED,Spec.DAMAGE,Spec.MOVE_SPEED,Spec.SPEED,Spec.FEATURE,Spec.LIFETIME,Spec.SPEED,Spec.FEATURE,Spec.MOVE_SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.LIFETIME,Spec.SPEED,Spec.FEATURE,Spec.MOVE_SPEED,Spec.DAMAGE,Spec.FEATURE,Spec.LIFETIME,Spec.DAMAGE,Spec.SPEED,Spec.DAMAGE,Spec.SPEED,Spec.FEATURE,Spec.FEATURE]
const ROUTES={0:ROUTE_LASER,1:ROUTE_BLADE,2:ROUTE_DRILL,3:ROUTE_GRENADE,4:ROUTE_ARC,5:ROUTE_SHOTGUN,6:ROUTE_TIDE,7:ROUTE_CRESCENT,8:ROUTE_STORM,9:ROUTE_SAW,10:ROUTE_COLLAPSE}
const QUALITY=["普通","稀有","史诗","传说","终极","远古"]
const COLOR=["c3ced2","a7f777","f08ce9","ffe464","ff675b","9ff3ff"]
const CHESTS=["小型宝箱","大型宝箱","神级宝箱"]
const PRICES=[40,200,250]
const ITEMS=[2,6,6]
# Percent per item, in QUALITY order. Each draw uses 1,000 equally likely slots.
const PROBS=[[75,20,5,0,0,0],[50,30,15,5,0,0],[46.9,28,16,6,3,0.1]]
const FREE_WAIT=14400
const PARTS=["船体","反应堆","推进器"]
const MODELS=[
	["强袭船体","再生装甲","电容外壳","巡航舰体","储能装甲","轻型舰体","猎隼舰体","圣盾舰体","谐振舰体","滑翔舰体"],
	["过载核心","聚变核心","裂变核心","循环核心","恒星核心","引力核心","湮灭核心","奇点核心","潮汐核心","曲率核心"],
	["猛攻推进器","脉冲推进器","爆发推进器","离子推进器","永动推进器","曲速推进器","疾风推进器","虚空推进器","流光推进器","星跃推进器"]]
# All C(n,2) pairs of the five affixes: 0 damage, 1 capacity, 2 recharge, 3 speed, 4 skill cost.
const PAIRS=[[0,3],[0,2],[0,1],[3,2],[1,2],[3,1],[0,4],[1,4],[2,4],[3,4]]
const AFFIX=["伤害","能量上限","能量恢复","移动速度","技能耗能"]
const ATTR=[[10,25,50,100,200,400],[30,60,100,150,250,400],[0.1,0.2,0.4,0.7,1.2,2.0],[5,10,15,25,40,60],[4,8,12,18,28,40]]
const AFFIX_INTERVAL=5
# One roll per milestone. Rows follow AFFIX, columns follow QUALITY.
const AFFIX_GAIN=[[2,3,5,10,20,40],[4,6,10,15,25,40],[0.02,0.03,0.04,0.07,0.12,0.2],[1,1,2,3,4,6],[1,1,2,3,4,6]]
const GOLD=[3,9,15,21,27,33]
const FEED=[3,9,18,36,72,144]
const SKILL_DISCOUNT_CAP=0.75
# Ten sets share the model index across the three parts. [two pieces, three pieces] as [stat, value].
const SET_NAMES=["强袭套","聚变套","电容套","巡航套","储能套","轻型套","猎隼套","圣盾套","谐振套","滑翔套"]
const SET_BONUS=[
	[["dmg",10],["blast",8]],
	[["regen",0.25],["siphon",2]],
	[["cap",120],["dmg",15]],
	[["speed",8],["lucky",0.5]],
	[["gold",12],["offline",25]],
	[["speed",8],["gold",18]],
	[["dmg",10],["skill",10]],
	[["cap",120],["regen",0.4]],
	[["regen",0.25],["skill",10]],
	[["speed",8],["dmg",15]]]
# Optional equipment affixes. Row 0 is reserved for items without one.
const AFFIX_NAMES=["","爆裂","寻宝","聚能","夜航","收获"]
const AFFIX_KEYS=["","blast","lucky","siphon","offline","harvest"]
const AFFIX_TEXT=["","破矿 %s%% 概率引爆相邻矿格","破矿 %s%% 概率额外 +1 钻石","每块矿石回复 %s 能量","离线收益 +%s%%","清完星球额外 +%s 钻石"]
const AFFIX_CHANCE=[0,2,5,10,15,25]
const AFFIX_VALUE=[
	[0,0,0,0,0,0],
	[0,3,4,6,8,11],
	[0,0.5,0.75,1.0,1.5,2.0],
	[0,1,1.5,2,3,4],
	[0,6,10,15,22,30],
	[0,1,1,2,3,5]]
# Chest bonus supplies stored outside the bag. Drop index 3 adds one large chest voucher.
const SUPPLY_NAMES=["技能券","扩容券","星尘"]
const SUPPLY_DROP_NAMES=["技能券","扩容券","星尘","大型宝箱券"]
const SUPPLY_AMOUNT=[1,1,5,1]
const SUPPLY_CHANCE=[10,25,35]
const SUPPLY_WEIGHTS=[40,6,54]
const STARDUST_XP=20
const MAX_GEAR=50
const INVENTORY_BASE=300
const INVENTORY_LIMIT=600
const INVENTORY_STEP=10
const EXPAND_COST=50
const EXPAND_COST_STEP=10
const SKILL_SLOTS=6
const SIPHON=6
const RADAR=7
const METEORS=8
const SKILLS=["推进器","共鸣","火力全开","黄金狂潮","连锁爆破","超新星","能量虹吸","探矿雷达","陨星雨"]
const SKILL_TIER=[0,0,1,1,2,3,1,2,3]
const SKILL_COST=[100,140,150,180,220,300,80,160,260]
const SKILL_TIME=[60,180,60,90,60,0,90,60,5]
const SKILL_PRICE=100
const SKILL_WEIGHTS=[30,30,14,14,8,4,14,8,4]
const THRESHOLDS=[1,2,4,7,11,16,22,29,37,46]
const STACK_EVERY=5
const SKILL_TEXT=["提升巡航速度","每击碎 5 块矿石，叠加一层伤害","提高所有武器的攻击速度","提高每块矿石的金币收益","击碎矿石时有概率引爆相邻矿石","瞬间摧毁战机周围的矿石",
	"每击碎一块矿石就恢复能量","显示隐藏矿种，自动开采范围内的特殊矿","每秒轰击一处密集矿区，摧毁范围内的矿石"]
const SKILL_DETAIL=["速度 +%s%%","每层伤害 +%s%%   ·   上限 +100%%","攻速 +%s%%","金币 ×%s","爆破概率 %s%%","冲击半径 %s",
	"每块矿石恢复 %s 能量","开采半径 %s 米","轰击半径 %s 米"]
const TASKS=["今日登录","击碎矿石","升级或装配武器","使用技能","开启宝箱","抽取技能","采完一颗星球"]
const GOALS=[1,100,5,2,1,1,1]
const BONUS_SECONDS=300
const SPEED_BOOST_COST=50
const SPEED_BOOST_TIME=300.0
const SPEED_BOOST_MULT=2.0
const PRESTIGE_DOUBLE_COST=200
const DAILY_GEMS=[10,30,50,80]
const DAILY_MINUTES=[0,10,30,60]
const PACK_MINUTES=[15,45]
const PACK_LOOT=[[5,0],[10,5]] # Small and large chest vouchers.

static func num(v)->String:
	var f=float(v)
	return str(int(roundi(f))) if is_equal_approx(f,roundf(f)) else String.num(f,2)

static func highest_quality(type:int)->int:
	for j in range(PROBS[type].size()-1,-1,-1):
		if PROBS[type][j]>0: return j
	return 0

static func effect_text(pair:Array)->String:
	match pair[0]:
		"gold": return "金币 +%d%%"%pair[1]
		"dmg": return "伤害 +%d%%"%pair[1]
		"cap": return "能量上限 +%d"%pair[1]
		"regen": return "回能 +%.2f/秒"%pair[1]
		"speed": return "移速 +%d%%"%pair[1]
		"skill": return "技能耗能 -%d%%"%pair[1]
		"blast": return "破矿 %s%% 引爆相邻矿"%num(pair[1])
		"lucky": return "破矿 %s%% 得钻石"%num(pair[1])
		"siphon": return "破矿回复 %s 能量"%num(pair[1])
		"offline": return "离线收益 +%d%%"%pair[1]
		"harvest": return "清星 +%d 钻石"%pair[1]
	return ""

static func affix_text(affix:int,quality:int)->String:
	if affix<=0 or affix>=AFFIX_TEXT.size(): return ""
	return AFFIX_TEXT[affix]%num(AFFIX_VALUE[affix][quality])

static func supply_drop_text(drop:int)->String:
	if drop<0 or drop>=SUPPLY_DROP_NAMES.size(): return ""
	return "%s ×%d"%[SUPPLY_DROP_NAMES[drop],SUPPLY_AMOUNT[drop]]

static func perk_value(id:int,rank:int)->float:
	if id==0: return START_SLOTS+rank
	if id==LUCKY: return rank+1 if rank>0 else 0
	if id==MINER: return rank*5
	if id==PROSPECTOR: return rank*4
	if id==SURVEY: return float(rank)
	if id==GRANT: return float(START_COINS[clampi(rank,0,START_COINS.size()-1)])
	if id==RECHARGE: return RECHARGE_STEP*rank
	if id==CRIT: return float(CRIT_CHANCE_STEP*rank)
	if id==REST: return float(OFFLINE_STEP*rank)
	if rank<=1: return float(rank)
	return (2.66 if id==1 else 25.75)*pow(rank-1,1.5)

static func perk_cost(id:int,rank:int)->int:
	if PERK_LIMIT[id]>0 and rank>=PERK_LIMIT[id]: return 0
	if id==0: return SLOT_COST[rank]
	return PERK_BASE[id]*(rank+1)*(1+floori(rank/3.0))

static func stars_for_stage(stage:int)->int:
	var n=stage-PRESTIGE_STAGE
	if n<0: return 0
	# Steeper depth curve: 30, 42, 58, 78, 102, ... across galaxy boundaries.
	return STAR_BASE+12*n+2*n*(n-1)

static func spec_steps(count:int)->int:
	return floori((count+2)/3.0)

static func gravity_ticks(rank:int)->int:
	var r=clampi(rank,0,GRAVITY_DURATIONS.size()-1)
	return roundi(GRAVITY_DURATIONS[r]/GRAVITY_INTERVAL)

static func route_length(id:int)->int:
	if ROUTES.has(id): return ROUTES[id].size()
	if id==HOLOGRAM: return SPEC_COUNT
	if id in [SHOWER,MISSILE]: return SPEC_COUNT+2
	return SPEC_COUNT

# Each entry is one purchase step. Multi-part steps (hologram/impact bundles)
# expand into several sequential nodes at the same step price.
static func spec_parts(id:int,step:int)->Array:
	if ROUTES.has(id): return [ROUTES[id][step]]
	if id==HOLOGRAM:
		if step%3==1: return [Spec.DAMAGE]
		if step%3==2: return [Spec.SPEED]
		return [Spec.FEATURE,Spec.RANGE] if step<6 else [Spec.RANGE]
	if step>=SPEC_COUNT: return [Spec.RADIUS]
	if step%3==1: return [Spec.DAMAGE]
	if step%3==2: return [Spec.SPEED]
	if id==SHOWER: return [Spec.FEATURE,Spec.RADIUS]
	# MISSILE: penetration only improves in rounds 2, 4 and 6.
	if step%6==3: return [Spec.FEATURE,Spec.RADIUS,Spec.PIERCE]
	return [Spec.FEATURE,Spec.RADIUS]

static func blade_radius_max()->float:
	return BLADE_RADIUS+9.0*(FEATURES[BLADE][-1]-FEATURES[BLADE][0])+BLADE_LENGTH_BONUS[-1]

# Build one shared lookup for UI rows, combat stats, prices and save migration.
static var spec_routes=build_spec_routes()

static func build_spec_routes()->Array:
	var routes=[]
	for id in WEAPONS.size():
		var ranks=[]
		ranks.resize(Spec.size())
		ranks.fill(0)
		var route={"nodes":[],"ranks":[ranks],"legacy":[0]}
		for step in route_length(id):
			var parts=spec_parts(id,step)
			var price=roundi(STAR_PRICE[id]*pow(1.28,step))
			var share=floori(float(price)/parts.size())
			for j in parts.size():
				var kind=parts[j]
				# Allocate leftover stars to the first parts, keeping the exact total.
				var cost=share+(1 if j<price%parts.size() else 0)
				route.nodes.append({"kind":kind,"rank":ranks[kind],"cost":cost})
				ranks=ranks.duplicate()
				ranks[kind]+=1
				route.ranks.append(ranks)
			if step<SPEC_COUNT: route.legacy.append(route.nodes.size())
		routes.append(route)
	return routes

static func spec_limit(id:int)->int:
	return spec_routes[id].nodes.size()

static func spec_rank(id:int,count:int,kind:Spec)->int:
	return spec_routes[id].ranks[count][kind]

static func spec_cost(id:int,step:int)->int:
	return spec_routes[id].nodes[step].cost

static func unlock(count:int)->int:
	return 0 if not count else 500*int(pow(3,count-1))

static func xp_need(level:int)->int:
	return 8+level*2

static func roll(weights:Array,r:int=randi_range(1,1000))->int:
	for i in weights.size():
		r-=roundi(weights[i]*10)
		if r<=0: return i
	return 0


# Campaign & simulation tuning. World seed/geometry must remain compatible with saved maps.
const SYSTEM_SIZE=10
const PLANET_RADIUS_SCALE=1.8
const WORLDS=["翡翠潮汐","紫晶迷雾","熔金之环","极地辉光","蔷薇星云"]
# Investment tiers. A completed set of payments unlocks the next level.
const GALAXIES=["均衡星系","黄金星系","水晶星系","熔岩星系"]
const GALAXY_WEAPONS=[[],[DRILL,SAW],[LASER,STORM],[GRENADE,MISSILE]]
const GALAXY_STEPS=[0,5,10,2]
const GOLD_COSTS=[10000000,100000000,1000000000,10000000000,100000000000]
const CRYSTAL_COSTS=[100,200,400,800,1600]
const LAVA_LEVELS=[10,12,14,16,18]
const GALAXY_CAP=5
const GALAXY_SPECIALS=[[5,3,2],[30,3,2],[2,3,2],[5,20,1]]
const OLD_SPECIALS=[[5,3,2],[12,3,2],[2,3,2],[5,9,1]]
const GALAXY_DIAMONDS=[Vector2i(1,3),Vector2i(1,2),Vector2i(6,10),Vector2i(1,3)]
const GALAXY_GOLD_GEMS=[1,2,1,1]
const GALAXY_PALETTE=["","ffc94a","b07cff","ff5a3c"]
const BALANCED_BONUS=0 # The starter galaxy grants no stat bonus.
const CRYSTAL_CLEAR_GEMS=20
const GOLD_ORE_MULT=[8,20,8,8]

static func galaxy_damage(kind:int,lv:int)->int:
	if kind==0: return BALANCED_BONUS
	return (200 if kind==3 else 150)+50*(lv-1)

static func galaxy_resource(kind:int,lv:int)->int:
	match kind:
		1: return 200+50*(lv-1) # Extra gold, percent.
		2: return CRYSTAL_CLEAR_GEMS # Total before equipment bonuses.
		3: return 50+10*(lv-1) # Extra prestige stars, percent.
	return BALANCED_BONUS
const CRYSTAL_BURST=0.5
const LAVA_BURN=0.25
const CRUISE=75.0
const DEPARTURE_TIME=1.8
const APPROACH_TIME=2.1
const TRANSFER_SPEED=320.0
const APPROACH_GAP=100.0
const SCAN_INTERVAL=0.16
const TARGET_RANGE=165.0
const SPECIAL_COUNTS=[5,3,2]
const DIAMOND_COUNT=Vector2i(1,3)
const DIAMOND_REWARD=Vector2i(5,20)
const LEGACY_DIAMOND_REWARD=Vector2i(1,150)
const SPECIAL_CUTOFF=[0.036,0.059,0.078] # Keep the original candidate positions for existing saves.
const CAPACITY=400.0
const CHARGE_RATE=0.5
const OFFLINE_LIMIT=8*3600
const OFFLINE_RATE=0.25
const OFFLINE_MAX_BLOCKS=4.0
const SKILL_START=[50.0,3.0,50.0,2.0,12.0,220.0,2.0,180.0,76.0]
const SKILL_STEP=[5.0,0.5,5.0,0.15,2.0,20.0,0.25,20.0,8.0]
const SHOP_MULTIPLIERS=[2,5]
const UPGRADE_RATE=1.20
# The first laser reaches four damage at level 10. Later upgrades add progressively more base damage.
const STARTER_LASER_HIT=[1.0,1.5,1.75,2.0,2.25,2.5,2.75,3.0,3.5,4.0]
const SLOT_DAMAGE_RATE=5.0
const SLOT_COST_RATE=6.0
const PAID_COST_AT_10=2580.0

static func upgrade_cost(slot:int,level:int)->int:
	var cost:float
	if slot==0: cost=10.0*pow(UPGRADE_RATE,level-1)
	else: cost=PAID_COST_AT_10*pow(SLOT_COST_RATE,slot-1)*pow(UPGRADE_RATE,level-10)
	if not is_finite(cost) or cost>=float(MAX_COST): return MAX_COST
	return floori(cost) if slot==0 else roundi(cost)

# Special effects depend only on the number of purchased FEATURE nodes.
const SAW_RADII=[18.0,24.0,24.0,30.0,30.0,30.0,36.0,42.0,48.0]
const ECHO_RADII=[0.0,84.0,112.0,112.0,112.0,112.0,140.0,154.0,168.0]
const ECHO_SCALE=[0.0,0.5,0.5,0.5,0.75,0.75,0.75,0.75,0.75]
const RETURN_SCALE=[0.0,0.5,0.5,0.5,0.75,0.75,1.0,1.0,1.0]
const CRESCENT_REACH=[225.0,225.0,265.0,265.0,265.0,265.0,265.0,295.0,325.0]
const CRESCENT_WIDTH=[32.0,32.0,32.0,38.0,38.0,38.0,38.0,42.0,46.0]

static func echo_radius(rank:int)->float:
	return ECHO_RADII[rank]

static func echo_scale(rank:int)->float:
	return ECHO_SCALE[rank]

static func tide_edge(rank:int)->float:
	return 0.75 if rank>=3 else 0.45

static func crescent_reach(rank:int)->float:
	return CRESCENT_REACH[clampi(rank,0,CRESCENT_REACH.size()-1)]

static func crescent_width(rank:int)->float:
	return CRESCENT_WIDTH[clampi(rank,0,CRESCENT_WIDTH.size()-1)]

static func return_scale(rank:int)->float:
	return RETURN_SCALE[rank]

static func pulses(i:int,rank:int,arms:int)->int:
	if i==0 and rank>=3: return 2
	if i==1: return BLADE_TURNS*arms
	if i==COLLAPSE: return GRAVITY_TICKS
	return 1

# Damage to one rock from a full volley before upgrades and equipment.
static func weapon_hit(i:int,slot:int,level:int)->float:
	if i==0 and slot==0:
		if level<=STARTER_LASER_HIT.size(): return STARTER_LASER_HIT[level-1]
		var extra=level-STARTER_LASER_HIT.size()
		return STARTER_LASER_HIT[-1]+0.5*extra+0.1*extra*extra
	# Each purchase adds a flat amount to the weapon's base damage budget.
	# The increment starts at 1.63 and grows by 0.5 per level.
	var budget=(1.38*level+0.25*(level-1)*(level-1))*pow(SLOT_DAMAGE_RATE,slot)
	if slot==0: budget=maxf(2.0,roundf(budget))
	# A lone starter grenade must be able to finish isolated rocks.
	var split=4.8 if slot==0 and i==3 else DAMAGE_SPLIT[i]
	return budget*PERIOD[i]/split

# Only the aimed rock receives this starter bonus, never the entire blast.
static func focus_hit(i:int,slot:int)->float:
	if slot>0 or i==9: return 0.0
	return maxf(0.0,0.9-2.0/DAMAGE_SPLIT[i])*PERIOD[i]

static func rings(stage:int,scale:float=PLANET_RADIUS_SCALE)->float:
	var base=10.75+0.9375*mini(7,stage-1)+0.18*mini(24,maxi(0,stage-8))
	return base*scale

static func ore_health(stage:int)->int:
	if stage==1: return 4
	if stage==2: return 10
	var early=4.0*pow(2,mini(2,stage-1))*pow(1.55,clampi(stage-3,0,7))
	return roundi(early*pow(1.12,clampi(stage-10,0,24))*(1.0+0.05*maxi(0,stage-34)))

static func ore_price(stage:int)->int:
	return roundi(4.0*pow(1.48,mini(30,stage-1))*(1.0+0.08*maxi(0,stage-31)))
