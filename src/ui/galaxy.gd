extends RefCounted
const B=preload("res://src/data/balance.gd")
var u
var s
var selected=0

func _init(view):
	u=view
	s=u.sim

func handle(a:String,i:int)->bool:
	match a:
		"galaxy_detail":
			if i not in range(B.GALAXIES.size()): return true
			selected=i
			u.go("galaxy_detail")
		"invest":
			if u.page!="galaxy_detail" or i!=selected: return true
			var before=s.galaxy_level(i)
			var lava=s.galaxy_level(3)
			if not s.invest_galaxy(i): return true
			if s.galaxy_level(i)>before:
				var msg=B.GALAXIES[i]+("已解锁" if before==0 else "升至 %d 级"%(before+1))
				if s.galaxy_level(3)>lava: msg+="  ·  熔岩星系已解锁"
				u.go("galaxy")
				u.toast(msg)
			else:
				u.toast("投资成功  ·  "+permanent(i,s.galaxy_steps(i)))
		"travel":
			if s.travel_galaxy(i):
				u.go("galaxy")
				u.toast("已取消航线" if s.pending_galaxy<0 else "下一颗星球前往"+B.GALAXIES[i])
		_: return false
	return true

func tint(k:int)->Color:
	return u.CYAN if k==0 else Color(B.GALAXY_PALETTE[k])

func resource(k:int,lv:int)->String:
	var n=B.galaxy_resource(k,lv)
	match k:
		0: return "无额外加成"
		1: return "金币收益 +%d%%"%n
		2: return "清星获得 %d 钻石"%n
	return "转生星星 +%d%%"%n

func permanent(k:int,n:int)->String:
	match k:
		1: return "金币收益 +%d%%"%(n*5)
		2:
			var count=floori(n/10.0)
			if n%10==0: return "每星钻石矿 +%d"%count
			var prefix="每星 +%d 块，"%count if count else ""
			return prefix+"%d%% 概率多 1 块钻石矿"%(n%10*10)
		3: return "所有武器伤害 +%d%%"%(n*5)
	return ""

func price(k:int,amount:int)->String:
	if k==2: return "%d 钻石"%amount
	if amount==0: return "0 金币"
	return "%d 亿金币"%roundi(amount/100000000.0) if amount>=100000000 else "%d 万金币"%roundi(amount/10000.0)

func progress(k:int)->String:
	var lv=s.galaxy_level(k)
	if k==0: return "初始开放"
	if not s.galaxy_unlocked(k-1): return "先解锁"+B.GALAXIES[k-1]
	if lv==B.GALAXY_CAP: return "已满级"
	var total=B.GALAXY_STEPS[k]
	var caption="武器" if k==3 else "投资"
	if lv>0: caption="升 %d 级"%(lv+1)
	return "%s  %d/%d"%[caption,s.galaxy_steps(k)%total,total]

# Standalone miniature worlds, drawn in the same palette as the live ore field.
func planet(p:Vector2,k:int):
	var c=tint(k)
	u.light(p,58,Color(c,0.28))
	u.circle(p,32,Color(c,0.24),1)
	u.circle(p,25,u.SKY.lerp(c,0.22))
	for j in 7:
		u.circle(p+Vector2(-j*1.1,-j*1.1),25-j*1.6,Color(c,0.085))
	u.circle(p,25,c,1.3)
	match k:
		0:
			for j in [-1,0,1]:
				var y=10*j
				u.path(p,[-19,y-4,-6,y+1,7,y-2,19,y+3],c,2.2)
		1:
			u.path(p,[-20,6,-9,-9,0,2,9,-14,20,6],c,2)
			u.spark(p+Vector2(-5,-8),u.WHITE,0.74)
		2:
			u.path(p,[0,-20,12,-4,7,11,0,19,-12,3,-9,-10,0,-20],c,2)
			u.path(p,[-12,3,4,-3,12,-4,0,19,4,-3,0,-20],u.WHITE,1.3)
		3:
			u.path(p,[-15,-19,-3,-7,-9,2,8,10,12,21],c,3)
			u.path(p,[-3,-7,6,-4,15,-16,20,-13],u.GOLD,1.6)
			u.path(p,[2,7,14,2,23,5],c,2)
	var arc=PackedVector2Array()
	for j in 33:
		var angle=PI*j/32.0
		arc.append(p+Vector2(38*cos(angle),10*sin(angle)).rotated(-0.42))
	u.draw_polyline(arc,Color(c,0.8),1.7,true)
	u.circle(arc[7],2.3,u.WHITE)
	u.spark(p+Vector2(24,-22),c,0.48)

func draw():
	u.head("跨越星系",true)
	var destination="下一站  "+B.GALAXIES[s.pending_galaxy] if s.pending_galaxy>=0 else "未安排航线"
	u.label("当前  %s  ·  第 %d 星"%[s.galaxy_name(),s.stage],21,102,15,u.WHITE,0,true)
	u.label(destination,458,102,14,u.CYAN,2)
	u.label("投资收益永久保留，航线在下一颗星球或转生时生效",21,128,13,u.SOFT)
	for k in B.GALAXIES.size():
		var y=144+167*k
		var c=tint(k)
		var lv=s.galaxy_level(k)
		var active=k==s.galaxy_kind
		var queued=k==s.pending_galaxy
		var open=lv>0
		u.panel(18,y,444,154,u.CARD.lerp(c,0.055 if active else 0.014),10,c if active or queued else u.LINE)
		planet(Vector2(74,y+57),k)
		var title=B.GALAXIES[k]
		if open and k>0: title+="   Lv.%d"%lv
		u.label(title,130,y+34,19,c,0,true)
		var status="当前" if active else ("下一站" if queued else ("已解锁" if open else "未解锁"))
		u.label(status,442,y+33,14,c if active or queued else u.SOFT,2)
		u.label(resource(k,maxi(1,lv)),130,y+62,16,u.WHITE,0,true)
		var text="无额外加成 · 全部武器自由搭配"
		if k:
			var pair=B.GALAXY_WEAPONS[k]
			text="%s、%s  +%d%%"%[B.WEAPONS[pair[0]],B.WEAPONS[pair[1]],B.galaxy_damage(k,maxi(1,lv))]
		u.label(text,130,y+87,14,u.SOFT)
		u.divider(y+101,36,408)
		u.label(progress(k),36,y+134,14,u.WHITE)
		var label="查看详情"
		if k==1 and s.gold_invested: label="本轮已投"
		elif s.investment_cost(k)>0: label="投资详情"
		elif k==3 and not open and s.galaxy_unlocked(2): label="查看条件"
		u.label(label+"  ›",442,y+134,15,c,2,true)
		u.region(18,y,444,154,"galaxy_detail/"+str(k))

func detail():
	var k=selected
	var c=tint(k)
	var lv=s.galaxy_level(k)
	var full=lv>=B.GALAXY_CAP
	var ready=k==0 or s.galaxy_unlocked(k-1)
	var action="travel/"+str(k)
	u.popup(B.GALAXIES[k],60,780)
	planet(Vector2(93,186),k)
	var state="初始开放" if k==0 else ("未解锁" if lv==0 else "星系等级  %d / %d"%[lv,B.GALAXY_CAP])
	u.label(state,157,177,18,c,0,true)
	u.label(progress(k) if k else "适合自由搭配武器",157,205,15,u.SOFT)
	if k==0:
		u.divider(250,40,400)
		u.label("均衡星系加成",42,296,18,c,0,true)
		u.label("无额外加成",432,296,18,u.SOFT,2,true)
		u.label("不会提升武器伤害、金币收益或能量恢复",42,345,15,u.WHITE)
		u.label("无专属武器，开局随机获得一把初始武器",42,383,15,u.WHITE)
		u.divider(470,40,400)
		u.label("所有星系的永久收益",42,512,17,u.WHITE,0,true)
		for j in range(1,4): u.label(permanent(j,s.galaxy_steps(j)),43,520+j*38,15,tint(j))
		u.label("转生时随机获得一把初始武器",240,703,14,u.SOFT,1)
	else:
		var total=B.GALAXY_STEPS[k]
		var steps=s.galaxy_steps(k)
		var target=mini(lv+1,B.GALAXY_CAP)
		var done=total if full else steps%total
		for j in total:
			var width=400.0/total
			u.panel(42+j*width,239,width-4,7,c if j<done else u.LINE,3)
		if k==3:
			for j in 2:
				var id=B.GALAXY_WEAPONS[k][j]
				var need=B.LAVA_LEVELS[target-1]
				var have=s.mastery[id]+1
				u.label("%s    永久等级 %d / %d"%[B.WEAPONS[id],have,need],43,278+27*j,15,u.GREEN if have>=need else u.WHITE)
		else:
			var prices=B.GOLD_COSTS if k==1 else B.CRYSTAL_COSTS
			u.label("本级已投  "+price(k,done*prices[target-1]),42,279,15,u.WHITE)
			u.label("余额  "+u.number(s.coins if k==1 else s.gems),436,279,15,c,2)
			var rule="每轮限一次" if k==1 else "可连续投资"
			u.label("%s，每次 %s"%[rule,price(k,prices[target-1])],42,307,14,u.SOFT)
		u.divider(326,40,400)
		u.label("永久收益",42,360,17,u.WHITE,0,true)
		u.label("所有星系生效",436,360,13,u.SOFT,2)
		u.label("当前    "+permanent(k,steps),42,391,15,c)
		if not full: u.label(("每把达标 +5%    " if k==3 else "下次    ")+permanent(k,steps+1),42,419,15,u.GREEN)
		u.divider(439,40,400)
		u.label("专属加成" if lv else "解锁后专属加成",42,475,17,u.WHITE,0,true)
		var now=maxi(lv,1)
		var bonus=resource(k,now)
		var damage="+%d%%"%B.galaxy_damage(k,now)
		if lv and not full:
			if k!=2: bonus+="  →  "+resource(k,target)
			damage+=" → +%d%%"%B.galaxy_damage(k,target)
		u.label(bonus,42,508,15,c,0,true)
		for j in 2:
			var id=B.GALAXY_WEAPONS[k][j]
			var x=42+201*j
			u.weapon_icon(id,Vector2(x+18,546),0.85)
			u.label(B.WEAPONS[id],x+44,551,15,u.WHITE)
		u.label("两把专属武器伤害  "+damage,42,586,15,c)
		u.label(["","金矿 30 块，每块 20 倍金币、2 钻石","基础钻石矿 6–10 块，晶爆造成邻矿 50% 伤害","爆破矿 20 块，灼烧造成邻矿 25% 伤害"][k],42,616,14,u.WHITE)
		u.label("转生随机获得其中一把，首次选购必出另一把",42,645,13,u.SOFT)
		if not ready:
			u.label("请先解锁"+B.GALAXIES[k-1],240,704,16,u.SOFT,1)
		elif full:
			u.label("星系已满级",240,704,16,u.GREEN,1)
		elif k==3:
			u.btn(42,668,396,54,"前往武器永久升级  ›","master",c,true)
		else:
			var cost=s.investment_cost(k)
			var paid=k==1 and s.gold_invested
			var can=not paid and (s.coins if k==1 else s.gems)>=cost
			var label="投资  "+price(k,cost)
			if paid: label="本轮已投资，转生后继续"
			elif not can: label=price(k,cost)+"  ·  余额不足"
			u.btn(42,668,396,54,label,"invest/"+str(k) if can else "",c if can else u.SOFT,can)
	var current=k==s.galaxy_kind
	var queued=k==s.pending_galaxy
	if not lv: u.btn(42,741,396,53,"返回星系","back",u.SOFT)
	elif queued or (current and s.pending_galaxy>=0):
		u.btn(42,741,396,53,"取消航线","travel/"+str(s.galaxy_kind),u.SOFT)
	elif current: u.btn(42,741,396,53,"当前星系  ·  返回","back",c)
	else: u.btn(42,741,396,53,"设为下一站",action,c,true)
	u.label("航线在下一颗星球或转生时生效",240,820,13,u.SOFT,1)
