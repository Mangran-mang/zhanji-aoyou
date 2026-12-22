extends RefCounted
## Append new IDs only. Saves store permanent unlocks by these IDs.
enum { LIGHTNING, DISASTER, GRAVITY, DUAL, PIERCE, TIDAL, LEGION, ROTORS, FALL, SIEGE, SALVO, MIRROR, TEMPEST }
const NAMES=["雷霆万钧","末日天灾","万有引力","日月双轮","超能贯穿","星海潮汐","幻影军团",
	"双刃共舞","引力星雨","破甲先锋","密集火力","镜月回旋","风暴潮"]
# 双刃共舞 is included with every pilot. Other prices are paid once in stars.
const COST=[300,800,500,300,300,300,800,0,100,100,100,100,100]
const MEMBERS=[[8,4],[3,13,12],[10,9],[1,7],[0,2],[6,5],[11,0,4],
	[1,9],[10,12],[2,13],[3,5],[7,11],[6,8]]
const EFFECTS=[
	["雷脉风暴可跨过一格空隙，电弧多弹跳 3 次"],
	["组内武器爆炸半径 +30%","每 20 次爆炸召唤一颗巨型陨石"],
	["每个黑洞附带两枚随它移动的环锯"],
	["刀轮结束时发射 6 枚小回刃，回刃返程伤害 +50%"],
	["额外穿透 2 层，每深入一层增伤 15%，上限 75%"],
	["主波扩至最大时向四周发射一圈星砂弹丸"],
	["组内武器攻速 +10%","增援一架全息战机，造成原分身 50% 的伤害"],
	["赤日刀轮和极光环锯攻速 +20%"],
	["质引塌缩和流星群伤害 +20%"],
	["贯星重钻和导弹轰炸伤害 +20%"],
	["陨火重炮和星砂霰炮攻速 +20%"],
	["弦月回刃和全息影像伤害 +20%"],
	["潮汐脉冲和雷脉风暴攻速 +20%"]]
const METEOR_EVERY=20
const GIANT_RADIUS=160.0
const BLAST_SCALE=1.3

static func count(levels:Dictionary,id:int)->int:
	var n=0
	for i in MEMBERS[id]:
		if levels.has(i): n+=1
	return n

static func for_weapon(weapon:int)->Array:
	var result=[]
	for id in MEMBERS.size():
		if weapon in MEMBERS[id]: result.append(id)
	return result

static func speed(s,i:int)->float:
	var rate=1.0
	if i in MEMBERS[LEGION] and s.bonded(LEGION): rate*=1.1
	for id in [ROTORS,SALVO,TEMPEST]:
		if i in MEMBERS[id] and s.bonded(id): rate*=1.2
	return rate

static func power(s,i:int)->float:
	for id in [FALL,SIEGE,MIRROR]:
		if i in MEMBERS[id] and s.bonded(id): return 1.2
	return 1.0

static func pierce_scale(layer:int)->float:
	return 1.0+0.15*clampi(layer,0,5)
