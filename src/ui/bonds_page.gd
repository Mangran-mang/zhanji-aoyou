extends RefCounted
const Bonds=preload("res://src/data/bonds.gd")
const B=preload("res://src/data/balance.gd")
const ROWS=5
var u
var s
var index=0
var selected=0
var source="bonds"
var preview=-1
var notice=[]
var remaining=0.0

func _init(view):
	u=view
	s=u.sim

func page_count()->int:
	return ceili(Bonds.NAMES.size()/float(ROWS))

func select(id:int,weapon:int=-1):
	source=u.page
	selected=id
	preview=weapon
	u.go("bond_detail")

func activated(weapon:int):
	notice.clear()
	for id in Bonds.for_weapon(weapon):
		var n=Bonds.count(s.levels,id)
		if s.bonded(id): notice.append([id,n])
	remaining=2.0 if not notice.is_empty() else 0.0

func unlock(id:int):
	if u.page!="bond_detail" or id!=selected or s.bond_unlocked(id): return
	if not s.unlock_bond(id): return
	u.buttons.clear()
	u.toast(Bonds.NAMES[id]+("   已永久解锁，本局已激活" if s.bonded(id) else "   已永久解锁"))

func banner():
	if remaining<=0 or u.page!="game": return
	var y=roundi((u.FIELD_TOP+u.field_bottom)*0.5)-34*notice.size()
	for entry in notice:
		var id=entry[0]
		var n=entry[1]
		u.panel(74,y,332,62,Color("101b1ef5"),9,u.GOLD)
		u.label(("羁绊激活" if n==2 else "羁绊强化")+"   ·   "+Bonds.NAMES[id],240,y+25,17,u.GOLD,1,true)
		u.label(Bonds.EFFECTS[id][n-2],240,y+48,13,u.WHITE,1)
		y+=68

func shortcut():
	var active=0
	for id in Bonds.NAMES.size():
		if s.bonded(id): active+=1
	var c=u.GOLD if active else u.CYAN
	u.panel(17,280,44,39,u.CARD,5,u.LINE)
	var center=Vector2(39,299)
	for side in [-1,1]:
		u.path(center+Vector2(side*5,-side*5),[-7,-4,-4,-7,4,-7,7,-4,7,4,4,7,-4,7,-7,4,-7,-4],c,2.1,0.88,PI/4)
	u.line(center-Vector2(5,-5),center+Vector2(5,-5),c,2.1)
	if active:
		u.circle(Vector2(59,282),9,u.GOLD)
		u.label(str(active),59,286,11,u.INK,1,true)
	u.region(10,276,60,49,"bonds")

func draw():
	u.popup("武器羁绊",46,808)
	var groups=[[],[],[],[],[],[]]
	for id in Bonds.NAMES.size():
		var n=Bonds.count(s.levels,id)
		var group=0 if n>=2 else (2 if n else 4)
		if not s.bond_unlocked(id): group+=1
		groups[group].append(id)
	var order=[]
	for group in groups: order.append_array(group)
	u.label("已激活 %d"%groups[0].size(),36,143,15,u.GOLD,0,true)
	u.label("永久解锁 %d / %d"%[s.unlocked_bonds.size(),order.size()],146,143,15,u.WHITE)
	u.spark(Vector2(348,137),u.CYAN,0.83)
	u.label(u.number(s.points),442,143,16,u.CYAN,2,true)
	for row in ROWS:
		var j=index*ROWS+row
		if j>=order.size(): break
		var id=order[j]
		var n=Bonds.count(s.levels,id)
		var y=162+row*119
		var owned=s.bond_unlocked(id)
		var c=(u.GOLD if n>=2 else (u.CYAN if n else u.WHITE)) if owned else u.SOFT
		var state="已激活" if n>=2 else ("收集中" if n else "已解锁")
		u.panel(34,y,412,109,u.SKY.lerp(c,0.07),8,Color(c,0.52))
		u.label(Bonds.NAMES[id],49,y+27,18,c,0,true)
		if owned:
			u.label("%s   %d / %d"%[state,n,Bonds.MEMBERS[id].size()],406,y+26,14,c,2)
		else:
			u.glyph(8,Vector2(142,y+20),u.SOFT,0.70)
			u.label("满足激活条件" if n>=2 else "未解锁",323,y+26,14,u.GREEN if n>=2 else u.SOFT,2)
			u.spark(Vector2(347,y+20),u.CYAN,0.72)
			u.label(str(Bonds.COST[id]),406,y+26,15,u.CYAN,2,true)
		u.label("›",426,y+28,21,u.SOFT,1)
		var x=52
		for i in Bonds.MEMBERS[id]:
			var has=s.levels.has(i)
			if has: u.weapon_icon(i,Vector2(x+9,y+55),0.71)
			else: u.circle(Vector2(x+9,y+55),6,u.DIM,1.4)
			u.label(B.WEAPONS[i],x+26,y+61,15,u.WHITE if has else u.DIM)
			x+=127
		var effect=Bonds.EFFECTS[id][maxi(0,n-2)]
		if Bonds.MEMBERS[id].size()==3: effect=("%d 件   "%maxi(2,n))+effect
		u.label(effect,50,y+91,14,u.SOFT)
		u.region(34,y,412,109,"bond_detail/"+str(id))
	u.btn(34,764,119,47,"上一页","bond_page/-1" if index>0 else "",u.CYAN if index>0 else u.DIM)
	u.label("%d   /   %d"%[index+1,page_count()],240,794,16,u.WHITE,1,true)
	u.btn(327,764,119,47,"下一页","bond_page/1" if index+1<page_count() else "",u.CYAN if index+1<page_count() else u.DIM)
	u.label("花星星永久解锁，集齐武器后本局自动激活",240,837,13,u.SOFT,1)

func detail():
	var ids=Bonds.MEMBERS[selected]
	var n=Bonds.count(s.levels,selected)
	u.popup(Bonds.NAMES[selected],172,556)
	var owned=s.bond_unlocked(selected)
	var status="已激活" if n>=2 else ("收集中" if n else "已解锁")
	if preview>=0: status="选中%s后"%B.WEAPONS[preview]
	if not owned: status="未解锁   ·   "+(status if preview>=0 else "已装配")
	u.label("%s    %d / %d"%[status,n+int(preview>=0),ids.size()],240,275,17,u.GOLD if owned and n>=2 else u.CYAN,1,true)
	for k in ids.size():
		var i=ids[k]
		var x=240+134*(k-(ids.size()-1)*0.5)
		var c=u.CYAN if s.levels.has(i) else (u.GOLD if i==preview else u.DIM)
		u.panel(x-60,299,120,134,u.CARD,8,Color(c,0.65))
		u.weapon_icon(i,Vector2(x,341),1.65)
		u.label(B.WEAPONS[i],x,391,16,u.WHITE,1,true)
		u.label("已装配" if s.levels.has(i) else ("候选" if i==preview else "未装配"),x,417,14,c,1)
	for k in Bonds.EFFECTS[selected].size():
		var y=475+k*78
		var stage="待激活"
		if n>=k+2: stage="已生效" if owned else "满足激活条件，解锁后立即生效"
		elif preview>=0 and n==k+1: stage="选择后生效" if owned else "解锁并选择后生效"
		var c=u.GOLD if owned and n+int(preview>=0)>=k+2 else u.SOFT
		u.label("%d 件   ·   "%(k+2)+stage,42,y,16,c,0,true)
		u.label(Bonds.EFFECTS[selected][k],42,y+30,15,u.WHITE)
	var back="返回选购" if preview>=0 else "返回列表"
	if owned:
		if selected==Bonds.DISASTER and n==3:
			u.label("巨型陨石   %d / %d"%[s.explosion_count,Bonds.METEOR_EVERY],240,622,15,u.GOLD,1)
		else:
			u.label("已永久解锁   ·   转生后保留",240,622,14,u.CYAN,1)
		u.btn(48,648,384,54,back,"back",u.CYAN,true)
	else:
		var cost=Bonds.COST[selected]
		var enough=s.points>=cost
		var balance="持有 %d 星"%s.points
		if not enough: balance+="   ·   还差 %d 星"%(cost-s.points)
		else: balance+="   ·   解锁后剩余 %d 星"%(s.points-cost)
		u.label(balance,240,622,15,u.CYAN if enough else u.RED,1,true)
		u.btn(42,648,126,54,back,"back",u.SOFT)
		u.btn(180,648,258,54,"永久解锁   ·   %d 星"%cost,"unlock_bond/"+str(selected) if enough else "",u.CYAN if enough else u.DIM,enough)

func draft_badges(i:int,x:int):
	var y=539
	for id in Bonds.for_weapon(i):
		var n=Bonds.count(s.levels,id)+1
		var owned=s.bond_unlocked(id)
		var c=(u.GOLD if n>=2 else u.CYAN) if owned else u.SOFT
		u.panel(x+7,y,130,33,u.SKY.lerp(c,0.10),5)
		u.label(Bonds.NAMES[id],x+15,y+22,14,c,0,owned and n>=2)
		if owned: u.label("%d/%d  ›"%[n,Bonds.MEMBERS[id].size()],x+129,y+22,14,c,2)
		else:
			u.glyph(8,Vector2(x+96,y+16),c,0.67)
			u.label("›",x+129,y+22,14,c,2)
		u.region(x+6,y,132,34,"bond_detail/%d/%d"%[id,i])
		y+=37
