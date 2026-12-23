extends RefCounted
const B=preload("res://src/data/balance.gd")
const PAGE_SIZE=6
var u
var s
var weapon=0
var offset=0
# Permanent upgrades scroll as one continuous list inside the prestige page.
const PERK_TOP=326.0
const PERK_ROW=80.0
const PERK_BOTTOM=829.0
var perk_scroll=0.0
var perk_goal=0.0

func _init(view):
	u=view
	s=u.sim

func handle(a:String,i:int)->bool:
	match a:
		"choose":
			if s.can_unlock():
				s.draw_offers()
				u.go("choose")
			elif s.levels.size()>=s.slots:
				u.toast("武器槽位已满" if s.slots>=B.MAX_SLOTS else "请先在转生页增加槽位")
		"reroll":
			if not s.reroll(): u.toast("暂无可替换的候选武器")
		"equip":
			if u.page=="choose" and s.equip(i):
				u.hud.reveal_card(s.levels.size()-1)
				u.go("game")
				u.toast(B.WEAPONS[i]+" 已装配")
				u.bonds.activated(i)
			else: u.toast("金币不足，开采仍在继续")
		"buy":
			var before=s.levels.get(i,0)
			if not s.upgrade(i): u.toast("金币不足，开采仍在继续")
			elif B.breakthrough_tier(before)!=B.breakthrough_tier(s.levels[i]):
				u.toast("%s 达到 %d 级  ·  伤害翻倍 ×%d"%[B.WEAPONS[i],s.levels[i],roundi(B.damage_multiplier(s.levels[i]))])
		"perk":
			if not s.perk_unlocked(i): u.toast("请先升级前一项属性")
			elif not s.buy_perk(i): u.toast("星星不足或已达上限")
			elif s.rank(i)==1 and i+1<B.PERKS.size(): u.toast("已解锁「%s」"%B.PERKS[i+1])
			else: u.toast("永久升级成功")
		"master": u.go("master")
		"spec":
			weapon=i
			var next=mini(B.spec_limit(weapon)-1,s.mastery[weapon])
			offset=next-next%PAGE_SIZE
			u.go("spec")
		"step":
			var start=offset+signi(i)*PAGE_SIZE
			if start>=0 and start<B.spec_limit(weapon): offset=start
		"train":
			if u.page!="spec" or i<offset or i>=offset+PAGE_SIZE or i!=s.mastery[weapon]: return true
			var old_lava=s.lava_progress()
			if s.train(weapon,i):
				var change=spec_change(weapon,i)
				if s.lava_progress()>old_lava:
					u.toast("熔岩星系  ·  %s    全武器永久 +%d%%"%["等级 %d"%s.galaxy_level(3) if s.galaxy_unlocked(3) else "达标 1/2",5*s.lava_progress()])
				else: u.toast("永久升级  ·  "+change[0]+"  "+change[1])
			else: u.toast("星星不足")
		"confirm":
			if s.prestige_value()>0: u.go("confirm")
		"restart":
			if u.page!="confirm": return true
			var doubled=i in [1,2]
			var gain=s.prestige_value()*(2 if doubled else 1)
			if s.prestige(doubled,i==2):
				u.hud.scroll_to(0,true)
				u.overview=false
				u.reset_camera()
				u.go("game")
				u.bonds.remaining=0.0
				u.toast("转生完成    +%d 星星"%gain+("    初始武器  "+B.WEAPONS[s.starter] if s.starter>=0 else ""))
			elif i==2:
				u.toast("钻石不足，需要 %d 钻石"%B.PRESTIGE_DOUBLE_COST)
		_: return false
	return true

func draft():
	var n=s.offers.size()
	var cost=s.unlock_cost()
	var afford=s.coins>=cost
	var title="选择初始武器" if not cost else "装配新武器"
	if cost: u.dismiss_outside(8,140,464,670)
	u.label(title,240,203,24,u.WHITE,1,true)
	u.label("免费选择一把武器出航" if not cost else "选中后扣除 "+u.number(cost)+" 金币    ·    余额 "+u.number(s.coins),240,236,15,u.SOFT,1)
	if cost: u.close_mark(443,190)
	for k in n:
		var i=s.offers[k]
		var x=240-n*76+152*k+4
		var c=Color(B.TINT[i])
		var ready=false
		for id in s.Bonds.for_weapon(i):
			if s.bonded(id,1): ready=true
		u.panel(x,270,144,408,u.SKY.lerp(c,0.045),8,u.GOLD if ready else Color(c,0.76))
		if ready:
			u.panel(x+22,258,100,24,u.GOLD,6)
			u.label("可激活羁绊",x+72,275,13,u.INK,1,true)
		u.label(B.WEAPONS[i],x+72,309,19,u.WHITE,1,true)
		u.line(Vector2(x,329),Vector2(x+144,329),Color(c,0.44),1)
		u.weapon_icon(i,Vector2(x+72,384),2.34+0.08*sin(2*u.anim+k))
		var hints=B.HINTS[i].split("\n")
		for l in 2: u.label(hints[l],x+72,450+l*22,15,u.SOFT,1)
		u.label("预估秒伤 "+u.decimal(s.dps(i)),x+72,500,13,c,1)
		u.label("永久强化 %d / %d"%[s.mastery[i],B.spec_limit(i)],x+72,522,13,u.SOFT,1)
		u.btn(x+11,618,122,47,"选择" if afford else "金币不足","equip/"+str(i),c if afford else u.DIM,afford)
		u.region(x,270,144,408,"equip/"+str(i))
		if cost:
			u.region(x,532,144,84,"")
			u.bonds.draft_badges(i,x)
	if n+s.levels.size()<B.WEAPONS.size():
		u.btn(103,708,274,51,"本次已刷新" if s.rerolled else "重新随机    ·    免费 1 次","" if s.rerolled else "reroll",u.DIM if s.rerolled else u.GREEN)
	if cost: u.label("点击羁绊可永久解锁，金色表示选择后生效",240,793,14,u.SOFT,1)

func current_planet()->String:
	return "%s  ·  第 %d 星"%[s.galaxy_name(),s.stage]

func next_reward()->String:
	var next=s.prestige_stars(s.stage+1)
	return "%s 星（+%s）"%[u.number(next),u.number(next-s.prestige_value())]

func perk_first_locked()->int:
	for i in B.PERKS.size():
		if not s.perk_unlocked(i): return i
	return -1

func perk_limit()->float:
	var locked=perk_first_locked()
	var rows=(locked+1) if locked>=0 else B.PERKS.size()
	var bottom=PERK_TOP+6.0+(rows-1)*PERK_ROW+73.0
	return maxf(0.0,bottom+12.0-PERK_BOTTOM)

func scroll_to(x:float,immediate:bool=false):
	perk_goal=clampf(x,0.0,perk_limit())
	if immediate: perk_scroll=perk_goal

func advance_scroll(dt:float):
	perk_goal=clampf(perk_goal,0.0,perk_limit())
	perk_scroll=lerpf(perk_scroll,perk_goal,1.0-exp(-13.0*dt))
	if absf(perk_scroll-perk_goal)<0.2: perk_scroll=perk_goal

func prestige():
	u.head("转生",false,"stars")
	# List first, then mask its overflow and redraw the fixed header on top.
	_perk_list()
	u.draw_rect(Rect2(0,71,480,PERK_TOP-71),u.SKY)
	_prestige_header()

func _prestige_header():
	var gain=s.prestige_value()
	var ready=gain>0
	u.panel(20,91,440,177,u.CARD,8,u.LINE)
	u.label(current_planet(),38,128,19,u.WHITE,0,true)
	var hint="到达星球 %02d 可转生，获得 %d 星"%[B.PRESTIGE_STAGE,s.prestige_stars(B.PRESTIGE_STAGE)]
	if ready: hint="下一颗星球可得 "+next_reward()
	u.label(hint,38,157,14,u.SOFT)
	u.btn(303,110,138,50,"转生  +%s"%u.number(gain) if ready else "未解锁","confirm" if ready else "",u.CYAN if ready else u.DIM,ready)
	u.divider(180,40,400)
	u.label("保留    星星、永久升级、钻石、装备、技能",39,214,15,u.WHITE)
	u.label("重置    金币、本轮武器、深度与星球进度（所选星系保留）",39,243,15,u.RED)
	u.label("战机永久升级",21,306,20,u.WHITE,0,true)
	u.btn(326,278,134,42,"武器升级  ›","master",u.CYAN,true,16)
	u.divider(PERK_TOP-2,20,440)

func _perk_list():
	var limit=perk_limit()
	perk_goal=clampf(perk_goal,0.0,limit)
	perk_scroll=clampf(perk_scroll,0.0,limit)
	var locked=perk_first_locked()
	var rows=(locked+1) if locked>=0 else B.PERKS.size()
	for i in rows:
		var y=PERK_TOP+6.0+i*PERK_ROW-perk_scroll
		if y+73.0<PERK_TOP or y>PERK_BOTTOM: continue
		if i==locked:
			u.label("首次升级「%s」后解锁下一项属性"%B.PERKS[i-1],240,y+23,14,u.SOFT,1)
			continue
		var rank=s.rank(i)
		var cost=B.perk_cost(i,rank)
		var value=perk_text(i,rank)
		if cost: value+="  →  "+perk_text(i,rank+1)
		u.panel(20,y,440,73,u.CARD,7,u.LINE)
		u.label(B.PERKS[i],35,y+28,17,u.WHITE,0,true)
		u.label(value,119,y+28,15,u.CYAN,0,true)
		u.label(B.PERK_HINT[i],35,y+55,14,u.SOFT)
		var level="等级 %d"%rank
		if B.PERK_LIMIT[i]>0: level+=" / %d"%B.PERK_LIMIT[i]
		u.label(level,305,y+55,13,u.SOFT,2)
		u.btn(321,y+14,124,45,"%s 星星"%u.number(cost) if cost else "已满级","perk/"+str(i) if cost else "",u.CYAN if cost and cost<=s.points else u.DIM)
		# Keep scrolled rows from leaving hidden click targets above the mask.
		if not u.buttons.is_empty() and u.buttons[-1][1]=="perk/"+str(i):
			var r:Rect2=u.buttons[-1][0]
			var top=maxf(r.position.y,PERK_TOP)
			var bottom=minf(r.end.y,PERK_BOTTOM)
			if bottom-top<2.0: u.buttons.pop_back()
			else: u.buttons[-1]=[Rect2(r.position.x,top,r.size.x,bottom-top),"perk/"+str(i)]
	if limit>0.0:
		var track_top=PERK_TOP+8.0
		var track_h=PERK_BOTTOM-track_top-8.0
		var visible=minf(1.0,track_h/(track_h+limit))
		var thumb=maxf(28.0,track_h*visible)
		var pos=track_top+(track_h-thumb)*perk_scroll/limit
		u.panel(467,track_top,3,track_h,u.LINE,2)
		u.panel(467,pos,3,thumb,u.CYAN,2)

func perk_text(i:int,rank:int)->String:
	match i:
		B.SURVEY: return "金+%d 能+%d"%[rank,rank]
		B.GRANT: return "%s 金币"%u.number(B.perk_value(i,rank))
		B.RECHARGE: return "+%.1f/秒"%B.perk_value(i,rank)
		B.CRIT: return "暴击%d%% ×2"%int(B.perk_value(i,rank))
		B.REST: return "离线 +%d%%"%int(B.perk_value(i,rank))
	var text=u.decimal(B.perk_value(i,rank))
	if i>=B.LUCKY: text+="%"
	if i==B.PROSPECTOR: text+=" / %d 块"%(B.DIAMOND_COUNT.y+rank)
	return text

func confirm():
	u.popup("转生结算",144,615)
	var gain=s.prestige_value()
	u.label("按本轮到达的星球结算",240,257,16,u.SOFT,1)
	u.spark(Vector2(165,306),u.CYAN,1.55)
	u.label(u.number(gain),265,320,37,u.CYAN,1,true)
	for i in 3:
		var y=385+i*39
		u.label(["当前进度","下一颗星球可得","本轮累计金币"][i],46,y,16,u.SOFT)
		u.label([current_planet(),next_reward(),u.number(s.earned)][i],434,y,18,u.WHITE,2,true)
	u.divider(490,42,396)
	u.label("保留    星星、永久升级、钻石、装备和技能",42,535,15,u.WHITE)
	u.label("重置    金币、本轮武器和深度，星系投资保留",42,572,15,u.RED)
	var double_ok=s.daily.ready(40)
	var note="每日一次免费双倍，或花 %d 钻石双倍本次转生"%B.PRESTIGE_DOUBLE_COST if not double_ok else "每日一次双倍转生，按北京时间零点刷新"
	if s.pending_galaxy>=0: note="转生后前往"+B.GALAXIES[s.pending_galaxy]
	if not s.gold_invested and s.investment_cost(1)>0 and s.coins>=s.investment_cost(1):
		note="本轮仍可投资黄金星系，转生后金币清零"
	u.label(note,240,623,14,u.GOLD,1)
	u.btn(36,657,196,62,"转生 +"+u.number(gain),"restart/0")
	if double_ok:
		u.btn(245,657,198,62,"双倍 +"+u.number(gain*2),"restart/1",u.GOLD,true)
	elif s.gems>=B.PRESTIGE_DOUBLE_COST:
		u.btn(245,657,198,62,"双倍 +%s · %d 钻"%[u.number(gain*2),B.PRESTIGE_DOUBLE_COST],"restart/2",u.GOLD,true,15)
	else:
		u.btn(245,657,198,62,"双倍需 %d 钻石"%B.PRESTIGE_DOUBLE_COST,"",u.DIM,false,15)

func master():
	u.head("武器升级",true,"stars")
	u.label("选择武器，查看永久升级路线",22,113,15,u.SOFT)
	u.label("共 %d 把"%B.ORDER.size(),455,113,15,u.CYAN,2,true)
	for k in B.ORDER.size():
		var i=B.ORDER[k]
		var x=20+(k%2)*224
		var y=129+floori(k/2.0)*99
		var c=Color(B.TINT[i])
		u.panel(x,y,216,90,u.CARD,8,u.LINE)
		u.weapon_icon(i,Vector2(x+36,y+41),1.3)
		u.label(B.WEAPONS[i],x+70,y+32,18,u.WHITE,0,true)
		u.label("等级 %d"%(s.mastery[i]+1),x+70,y+59,15,c)
		u.label("›",x+195,y+49,22,u.SOFT,1)
		u.meter(x+17,y+74,182,4,float(s.mastery[i])/B.spec_limit(i),c)
		u.region(x,y,216,90,"spec/"+str(i))

func spec():
	u.head(B.WEAPONS[weapon],true,"stars")
	var n=s.mastery[weapon]
	var total=B.spec_limit(weapon)
	var end=mini(offset+PAGE_SIZE,total)
	u.label("永久等级 %d"%(n+1),22,108,17,u.CYAN,0,true)
	u.label("按顺序强化，转生后保留",458,108,14,u.SOFT,2)
	for index in range(offset,end):
		var y=130+98*(index-offset)
		var change=spec_change(weapon,index)
		var active=index==n
		var c=u.CYAN if active else (u.GREEN if index<n else u.DIM)
		u.panel(20,y,440,89,u.CARD,6,c if active else u.LINE)
		var bonus=change[2]!=""
		u.label("%02d   "%(index+1)+change[0],35,y+(23 if bonus else 31),16,u.WHITE,0,true)
		u.label(change[1],36,y+(49 if bonus else 65),18,c,0,true)
		if bonus: u.label(change[2],36,y+75,13,u.GOLD if active else u.SOFT)
		if active:
			var cost=B.spec_cost(weapon,index)
			u.btn(319,y+(13 if bonus else 24),124,40,"升级  %d 星"%cost,"train/"+str(index),u.CYAN if s.points>=cost else u.RED,false,15)
		else: u.label("已强化" if index<n else "未解锁",430,y+52,15,c,2)
	if offset>0: u.btn(20,741,116,46,"上一组","step/-6")
	if end<total: u.btn(344,741,116,46,"下一组","step/6")
	var off_page=n<total and (n<offset or n>=end)
	u.label("%d – %d  /  %d"%[offset+1,end,total],240,758 if off_page else 770,16,u.SOFT,1)
	if off_page:
		u.label("第 %d 项 · %d 星"%[n+1,B.spec_cost(weapon,n)],240,782,14,u.CYAN,1)


func spec_change(id:int,index:int)->Array:
	var node=B.spec_routes[id].nodes[index]
	var key=B.FEATURE[id]
	var values=B.FEATURES[id]
	var unit=""
	var bonus=""
	var rank=node.rank+1
	match node.kind:
		B.Spec.FEATURE:
			match id:
				0:
					if rank==1: bonus="穿透 1 块，后方伤害 50%"
					if rank==3: bonus="每轮伤害分两次发射"
				1: bonus="旋切半径增至 %d 米"%(B.BLADE_RADIUS+9*rank)
				3:
					values=values.map(func(v): return v*B.GRENADE_RADIUS_STEP)
					unit=" 米"
				5:
					if rank%2==0: bonus="单发最多穿透 %d 块"%(2+floori(rank/2.0))
				B.TIDE:
					values=values.map(func(v): return v*B.TIDE_STEP)
					unit=" 米"
					match rank:
						1: bonus="主波范围扩大，回潮需单独解锁"
						2,6: bonus="回潮半径增至 %d 米"%B.echo_radius(rank)
						3: bonus="主波边缘保留 75% 伤害"
						4: bonus="回潮伤害增至 75%"
				B.CRESCENT:
					match rank:
						1: bonus="返程切割额外造成 50% 伤害"
						2: bonus="飞行距离增至 %d 米"%B.crescent_reach(rank)
						3: bonus="切割宽度增至 %d 米"%(2*B.crescent_width(rank))
						4,6: bonus="返程伤害增至 %d%%"%roundi(100*B.return_scale(rank))
						7: bonus="飞行距离增至 %d 米"%B.crescent_reach(rank)
						8: bonus="切割宽度增至 %d 米"%(2*B.crescent_width(rank))
				9: bonus="轨道半径 %d，锯片直径 %d 米"%[B.SAW_ORBIT+4*rank,2*B.SAW_RADII[rank]]
				B.COLLAPSE: unit=" 米"
		B.Spec.RANGE:
			key="离机距离"
			values=B.HOLO_RANGE
			unit=" 米"
		B.Spec.RADIUS:
			key="撞击半径" if id==B.SHOWER else "爆炸半径"
			values=B.METEOR_RADII if id==B.SHOWER else B.MISSILE_RADII
			unit=" 米"
		B.Spec.PIERCE:
			key="穿透次数"
			values=B.MISSILE_PIERCE
			unit=" 次"
		B.Spec.MOVE:
			return ["黑洞移动","解锁移动","黑洞会追逐附近矿石并持续吸收"]
		B.Spec.MOVE_SPEED:
			key="黑洞移动速度"
			values=B.GRAVITY_SPEEDS
			unit=" 米/秒"
		B.Spec.LIFETIME:
			key="黑洞存在时间"
			values=B.GRAVITY_DURATIONS
			unit=" 秒"
			bonus="吸收次数 %d → %d 次"%[roundi(values[rank-1]/B.GRAVITY_INTERVAL),roundi(values[rank]/B.GRAVITY_INTERVAL)]
		B.Spec.LASER_PIERCE:
			return ["穿透矿石数","1 → 2 块","每束激光最多命中 3 块，后方每块 50% 伤害"]
		B.Spec.STORM_BRANCH:
			key="分叉数量"
			values=B.STORM_BRANCHES
			unit=" 路"
			bonus="每个分叉点最多分出 %d 路"%B.STORM_BRANCHES[rank]
		B.Spec.SAW_SIZE:
			key="锯片尺寸"
			var saw_diameters=[]
			for extra in B.SAW_SIZE_BONUS:
				saw_diameters.append(2.0*(B.SAW_RADII[-1]+extra))
			values=saw_diameters
			unit=" 米"
		B.Spec.DRILL_WIDTH:
			key="钻头宽度"
			values=B.DRILL_WIDTHS
			unit=" 米"
		B.Spec.BLADE_LENGTH:
			key="刀身长度"
			var blade_lengths=[]
			for extra in B.BLADE_LENGTH_BONUS:
				blade_lengths.append(B.BLADE_RADIUS+9.0*(B.FEATURES[B.BLADE][-1]-B.FEATURES[B.BLADE][0])+extra)
			values=blade_lengths
			unit=" 米"
		B.Spec.AFTERWAVE:
			return ["爆炸余波","再次造成 17% 伤害","爆炸 %.2f 秒后触发"%B.AFTERWAVE_DELAY]
		B.Spec.TIDE_ECHO:
			return ["回潮","解锁回潮","主波结束后紫色回潮从外缘收向目标，造成 50% 伤害"]
		B.Spec.DAMAGE,B.Spec.SPEED:
			key="伤害加成" if node.kind==B.Spec.DAMAGE else "攻速加成"
			values=B.DMG if node.kind==B.Spec.DAMAGE else B.RATE
			var percent="+%d%%  →  +%d%%"%[roundi((values[rank-1]-1)*100),roundi((values[rank]-1)*100)]
			return [key,percent,bonus]
	return [key,spec_value(values[rank-1],unit)+"  →  "+spec_value(values[rank],unit),bonus]

func spec_value(value:float,unit:String)->String:
	return "自由寻矿" if is_inf(value) else u.decimal(value)+unit
