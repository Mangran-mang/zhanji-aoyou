extends RefCounted
const B=preload("res://src/data/balance.gd")
var u
var s
const CARD_STEP=154.0
const CARD_BAND=Rect2(0,680,480,146)
var card_scroll=0.0
var scroll_goal=0.0
var info_id=0

func _init(view):
	u=view
	s=u.sim

func scroll_limit()->float:
	return maxf(0,(s.slots-3)*CARD_STEP)

func cards_interactive()->bool:
	return not s.weapons_folded and u.weapons_y==u.WEAPONS_TOP

func scroll_to(x:float,immediate:bool=false):
	scroll_goal=clampf(x,0.0,scroll_limit())
	if immediate: card_scroll=scroll_goal

func advance_scroll(dt:float):
	card_scroll=lerpf(card_scroll,scroll_goal,1.0-exp(-13.0*dt))
	if absf(card_scroll-scroll_goal)<0.2: card_scroll=scroll_goal

func reveal_card(index:int):
	scroll_to(clampf(card_scroll,(index-2)*CARD_STEP,index*CARD_STEP),true)

func navigation():
	u.draw_rect(Rect2(0,829,480,71),u.SKY)
	u.divider(830,0,480)
	for i in 5:
		var x=48+96*i
		var selected=u.page==["shop","hangar","game","galaxy","prestige"][i] or (i==4 and u.page in ["master","spec"])
		var c=u.CYAN if selected else u.SOFT
		if selected:
			u.panel(x-43,830,86,70,u.CARD,0)
			u.line(Vector2(x-42,831),Vector2(x+42,831),c,2)
			u.light(Vector2(x,855),60,Color(c,0.12))
		if i==2:
			u.part_icon(s.bag.active_hull(),Vector2(x,857),0.6)
		elif i==3: u.glyph(9,Vector2(x,856),c)
		else: u.glyph(i,Vector2(x,856),c)
		u.label(["商店","机库","采矿","跨越星系","转生"][i],x,888,14,c,1,selected)
		u.region(96*i,829,96,71,"nav/"+str(i))
		if (i==1 and s.bag.unread()) or (i==0 and shop_ready()):
			u.circle(Vector2(x+18,844),4,u.RED)

func shop_ready()->bool:
	if s.daily.ready(10): return true
	for i in s.vouchers.size():
		if s.bag.space_needed(i)==0 and (s.vouchers[i]>0 or (i==0 and s.bag.next_free<=u.now)): return true
	return false

func supply_ready()->bool:
	for key in [10,11,12,13,20,21]:
		if s.daily.ready(key): return true
	return false

func draw():
	u.sky()
	u.planet()
	u.effects()
	u.saws()
	u.ship()
	if u.page=="game" and (s.warp>0 or s.intro>1.0 or s.approach>0):
		var title="抵达  ·  "+s.galaxy_name()
		if s.warp>0:
			title="开采完成   ·   +%d 钻石"%s.clear_gems()
		elif s.approach>0:
			title="飞往 %s   ·   第 %d 星"%[s.galaxy_name(),s.stage]
		elif s.planet_id()==1 and s.stage>1: title="进入新星区   ·   武器已保留"
		var y=u.field_bottom-60
		u.panel(94,y,292,42,Color("05191be8"),6,u.LINE)
		u.label(title,240,y+27,16,u.WHITE,1,true)
	u.draw_rect(Rect2(0,0,480,124),u.SKY)
	u.jewel(Vector2(32,35),1.1)
	u.label(u.number(s.gems),55,42,18,u.CYAN,0,true)
	u.region(10,8,125,56,"nav/0")
	u.coin(Vector2(179,33),1.14)
	u.label(u.number(s.coins),257,41,23,u.WHITE,1,true)
	u.label("普通矿 "+u.decimal(s.ore_value())+" ×%.2f"%s.gold_multiplier(),240,64,14,u.CYAN,1)
	u.spark(Vector2(352,35),u.CYAN,0.93)
	u.label(u.number(s.points),368,41,15,u.SOFT)
	u.region(325,10,87,49,"nav/4")
	u.panel(420,16,40,39,u.CARD,6,u.LINE)
	for x in [435,443]: u.panel(x,27,3,16,u.WHITE,1)
	u.region(416,8,60,55,"pause")
	u.divider(76,0,480)
	u.label("%s  /  第 %d 星"%[s.galaxy_name(),s.stage],20,103,14,u.WHITE,0,true)
	u.label(s.galaxy_summary(),239,103,14,u.SOFT,1)
	var ratio=1.0-s.map.size()/float(s.total)
	u.label("已开采  %.1f%%"%(ratio*100),458,103,14,u.CYAN,2)
	u.meter(0,120,480,4,ratio)
	u.panel(17,139,44,39,u.CARD,5,u.LINE)
	u.gear_icon(Vector2(39,158),u.CYAN,0.88)
	u.region(10,129,60,57,"settings")
	u.panel(17,186,44,39,u.CARD,5,u.LINE)
	u.glyph(3,Vector2(39,205),u.CYAN,0.88)
	u.region(10,176,60,57,"tasks")
	if s.daily.has_task(): u.circle(Vector2(60,187),4,u.RED)
	u.panel(17,233,44,39,u.CARD,5,u.LINE)
	u.chest(Vector2(39,252),0,0.62)
	u.region(10,223,60,57,"supply")
	if supply_ready(): u.circle(Vector2(60,234),4,u.RED)
	u.panel(419,139,44,39,u.CARD,5,u.LINE)
	u.glyph(5,Vector2(441,158),u.CYAN if u.overview else u.WHITE,0.85)
	u.region(415,129,62,57,"overview")
	u.bonds.shortcut()
	if s.resonance_bonus()>0:
		u.panel(22,329,108,30,Color("081316e6"),5,u.LINE)
		u.label("共鸣 +%s%%"%u.decimal(s.resonance_bonus()),76,350,14,u.CYAN,1,true)
	skill_strip()
	var top=u.weapons_y
	u.draw_rect(Rect2(0,top,480,829-top),u.SKY)
	u.divider(top,0,480)
	skill_toggle()
	u.panel(336,top+5,132,30,u.CARD,15,u.LINE)
	u.label("展开武器栏" if s.weapons_folded else "收起武器栏",394,top+25,13,u.CYAN,1)
	u.path(Vector2(446,top+20),[-5,-2,0,3,5,-2],u.CYAN,1.7,1.0,PI if s.weapons_folded else 0.0)
	u.region(330,top,144,40,"fold_weapons")
	if s.slots>3 and cards_interactive():
		u.label("‹",25,top+27,23,u.CYAN if card_scroll>0 else u.DIM,1)
		u.label("武器 %d/%d"%[s.levels.size(),s.slots],82,top+25,14,u.WHITE,1,true)
		u.label("›",139,top+27,23,u.CYAN if card_scroll<scroll_limit() else u.DIM,1)
		u.region(2,top,45,40,"cards/-1")
		u.region(117,top,45,40,"cards/1")
	else:
		u.label("武器   %d / %d"%[s.levels.size(),s.slots],17,top+26,15,u.WHITE,0,true)
	if top>=u.FOLDED_TOP: return
	u.draw_set_transform(Vector2(0,top-u.WEAPONS_TOP))
	draw_cards()
	u.draw_set_transform(Vector2.ZERO)

func draw_cards():
	for index in s.slots:
		var x=12+CARD_STEP*index-card_scroll
		if x>480 or x< -146: continue
		if index<s.levels.size(): weapon_card(x,s.levels.keys()[index])
		else:
			var next=index==s.levels.size()
			var enabled=next and s.can_unlock()
			var c=u.CYAN if enabled else u.DIM
			u.panel(x,681,146,133,u.CARD,6,u.LINE)
			u.glyph(7,Vector2(x+73,713),c)
			u.label("解锁武器" if next else "空闲槽位",x+73,750,16,c,1,true)
			if next:
				u.coin(Vector2(x+40,782),0.95,enabled)
				u.label(u.number(s.unlock_cost()),x+58,788,15,u.GOLD if enabled else u.DIM)
			if enabled and cards_interactive(): u.region(x,681,146,133,"choose")
	if s.slots>3:
		var width=456.0*3/s.slots
		var left=12+(456.0-width)*card_scroll/scroll_limit()
		u.line(Vector2(12,821),Vector2(468,821),u.LINE,2)
		u.line(Vector2(left,821),Vector2(left+width,821),u.CYAN,3)

func skill_strip():
	var y=u.field_bottom
	if y>=u.weapons_y: return
	var interactive=not s.skills_folded and y<=u.weapons_y-u.SKILL_HEIGHT
	u.draw_rect(Rect2(0,y,480,u.weapons_y-y),u.SKY)
	u.divider(y,0,480)
	u.bolt(Vector2(42,y+16),u.CYAN,0.8)
	u.label("%d/%d"%[s.energy,s.capacity()],42,y+39,12,u.CYAN,1,true)
	u.meter(11,y+47,62,3,s.energy/s.capacity())
	if interactive: u.region(0,y,80,u.SKILL_HEIGHT,"energy")
	for j in mini(B.SKILL_SLOTS,s.equipped.size()+1):
		var x=112+65*j
		if j>=s.equipped.size():
			var p=Vector2(x,y+21)
			u.circle(p,16,u.LINE,1.25)
			u.glyph(7,p,u.DIM,0.65)
			u.label("装配",x,y+53,12,u.SOFT,1)
			if interactive: u.region(x-31,y,62,u.SKILL_HEIGHT,"skills")
			continue
		var i=s.equipped[j]
		var pos=Vector2(x,y+21)
		var c=u.quality(B.SKILL_TIER[i]) if s.energy>=s.skill_cost(i) else u.DIM
		var active=s.durations[i]>0
		u.circle(pos,16,u.CARD)
		u.circle(pos,16,u.CYAN if active else c,1.25)
		if active: u.draw_arc(pos,18,-PI/2,TAU*s.durations[i]/B.SKILL_TIME[i]-PI/2,48,u.CYAN,2,true)
		u.skill_icon(i,pos,u.CYAN if active else c,0.78)
		u.label(str(ceili(s.durations[i]))+"s" if active else str(roundi(s.skill_cost(i))),x,y+53,12,u.CYAN if active else c,1,true)
		if interactive: u.region(x-31,y,62,u.SKILL_HEIGHT,"activate/"+str(i))

func skill_toggle():
	var folded=s.skills_folded
	var y=u.weapons_y+20
	var w=146 if folded else 112
	u.panel(240-w/2.0,y-15,w,30,u.CARD,15,u.LINE)
	if folded:
		u.bolt(Vector2(183,y),u.CYAN,0.65)
		u.label(str(int(s.energy)),194,y+5,13,u.CYAN,0,true)
	u.label("展开技能" if folded else "收起技能",260 if folded else 230,y+5,13,u.CYAN,1)
	u.path(Vector2(295 if folded else 273,y),[-5,-2,0,3,5,-2],u.CYAN,1.7,1.0,PI if folded else 0.0)
	u.region(240-w/2.0-4,u.weapons_y,w+8,40,"fold_skills")

func weapon_card(x,i):
	var lv=s.levels[i]
	var c=Color(B.TINT[i])
	var mult=B.damage_multiplier(lv)
	var cost=s.price(i)
	var can=s.coins>=cost
	u.panel(x,681,146,133,u.CARD,6,Color(c,0.5) if can else u.LINE)
	u.label(B.WEAPONS[i],x+9,705,15,u.WHITE,0,true)
	u.label("%d 级"%lv,x+109,705,13,u.GOLD if mult>1.0 else u.SOFT,2)
	u.circle(Vector2(x+127,700),9,u.SOFT,1)
	u.label("i",x+127,705,13,u.SOFT,1,true)
	var damage="秒伤 "+u.decimal(s.dps(i))+" → "+u.decimal(s.dps(i,lv+1))
	var size=15
	while size>10 and u.bold.get_string_size(damage,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>136:
		size-=1
	u.label(damage,x+73,732,size,c,1,true)
	var hit="单体秒伤 "+u.decimal(s.single_dps(i)) if i==B.HOLOGRAM else "每击伤害 "+u.decimal(s.per_hit(i))
	if mult>1.0: hit+="  ×%d"%roundi(mult)
	u.label(hit,x+73,755,13,u.SOFT,1)
	u.divider(766,x+1,144)
	if can: u.panel(x+5,770,136,39,Color(c,0.09),5)
	u.coin(Vector2(x+21,789),0.82,can)
	u.label(u.number(cost,true),x+36,795,15,u.WHITE if can else u.RED,0,true)
	u.label("升级",x+133,795,14,c if can else u.DIM,2,true)
	if cards_interactive():
		u.region(x,681,146,133,"buy/"+str(i))
		u.region(x+102,681,44,42,"info/"+str(i))

func upgrade_summary(i:int,lv:int):
	u.divider(389,42,396)
	u.label("本局升级",43,418,16,u.WHITE,0,true)
	u.label("仅增加攻击伤害",436,418,14,u.SOFT,2)
	var doubling=lv+1==B.next_breakthrough(lv)
	var preview=u.decimal(s.dps(i))+" → "+u.decimal(s.dps(i,lv+1))
	var label="下一级预估总秒伤" if i==B.HOLOGRAM else "下一等级每击伤害"
	u.label(label+("（翻倍）" if doubling else ""),43,448,14,u.GOLD if doubling else u.SOFT)
	if i!=B.HOLOGRAM:
		preview=u.decimal(s.per_hit(i))+" → "+u.decimal(s.force(i,lv+1)/s.hits_per_volley(i))
	u.label(preview,436,448,16,u.CYAN,2,true)
	u.divider(467,42,396)
	var n=s.mastery[i]
	var limit=B.spec_limit(i)
	u.label("永久升级",43,496,16,u.WHITE,0,true)
	u.label("已强化 %d / %d  ·  转生保留"%[n,limit],436,496,14,u.SOFT,2)
	if n==limit:
		u.label("已完成全部永久升级",240,551,16,u.GREEN,1)
		return
	var change=u.armory.spec_change(i,n)
	u.panel(37,510,406,73,u.CARD,6,u.LINE)
	u.label("下项  "+change[0],49,536,14,u.WHITE,0,true)
	u.label(change[1],430,536,15,u.CYAN,2,true)
	u.label(change[2] if change[2] else "使用星星永久强化",49,565,13,u.SOFT)
	u.label("%d 星"%B.spec_cost(i,n),430,565,14,u.GOLD,2,true)

func info():
	var i=info_id
	var lv=s.levels[i]
	var c=Color(B.TINT[i])
	var rank=s.feature_rank(i)
	var share=s.damage_share(i)
	var record=s.combat_log.get(i,{"damage":0.0,"best":0.0,"kills":0})
	u.popup(B.WEAPONS[i],24,852)
	u.weapon_icon(i,Vector2(85,59),1.35)
	var hint=B.HINTS[i].replace("\n","，")
	if i==0: hint="每束独立锁定，同一次发射不会重复击中同一块矿石"
	if i==B.TIDE: hint=("蓝色主波向外扩散，紫色回潮向锁定点收拢" if s.tide_echo_unlocked() else "主波从战机向外扩散，永久升级可解锁回潮")
	if i==B.CRESCENT: hint="绿刃向外飞出，金刃沿原路返回，每程只切一次"
	u.label(hint,240,116,15,u.SOFT,1)
	u.label("本局等级 %d  ·  伤害 ×%d"%[lv,roundi(B.damage_multiplier(lv))],43,146,16,u.WHITE,0,true)
	u.label("永久等级 %d"%(s.mastery[i]+1),436,146,15,c,2,true)
	u.panel(36,160,408,77,u.CARD,7,u.LINE)
	var output=[s.single_dps(i),s.dps(i)]
	for k in 2:
		var x=138+204*k
		u.label(["单体秒伤","预估总秒伤"][k],x,185,14,u.SOFT,1)
		u.label(u.decimal(output[k]),x,221,24,c,1,true)
	u.line(Vector2(240,174),Vector2(240,223),u.LINE,1)
	var rows=[
		["每击伤害",u.decimal(s.per_hit(i))],
		["攻击速度","%.2f 次 / 秒"%(1.0/s.interval(i))],
		["每次脉冲" if i==0 else "每次爆破段数",str(s.hits_per_volley(i))],
		[B.FEATURE[i],u.decimal(s.grenade_radius())+" 米" if i==3 else str(s.feature(i))],
		["预估有效目标",u.decimal(s.coverage_estimate(i))+" 块"]]
	if i==0:
		var layers=1+s.laser_layers()
		rows[0]=["正面 / 穿透伤害",u.decimal(s.per_hit(0))+" / "+(u.decimal(s.per_hit(0)*B.LASER_THROUGH*(1.15 if s.bonded(s.Bonds.PIERCE) else 1.0)) if layers>1 else "未解锁")]
		rows[1]=["发射频率","%.2f 次 / 秒"%(s.hits_per_volley(0)/s.interval(0))]
		rows[2]=["每轮发射","%d 次"%s.hits_per_volley(0)]
		rows[3]=["每次激光束数","%d 束"%s.feature(0)]
		rows[4]=["每次最多命中","%d 块"%(s.feature(0)*layers)]
	elif i==1:
		rows[0]=["单次伤害（中心 / 周围）",u.decimal(s.per_hit(1))+" / "+u.decimal(s.per_hit(1,false))]
		rows[1]=["投放速度","%.2f 盘 / 秒"%(1.0/s.interval(1))]
		rows[2]=["每块矿石最多命中","%d 圈 × %d 次 = %d 次"%[B.BLADE_TURNS,s.feature(1),s.hits_per_volley(1)]]
		rows[3]=["刀臂数量 / 刀身长度","%d 臂 / %d 米"%[s.feature(1),s.blade_radius()]]
	elif i==5: rows[2]=["单发最多穿透","%d 块"%s.shotgun_layers()]
	elif i==B.TIDE:
		var echo=B.echo_radius(rank) if s.tide_echo_unlocked() else 0.0
		rows=[["主波伤害（目标 / 周围）",u.decimal(s.per_hit(i))+" / "+u.decimal(s.per_hit(i,false))],
			["主波半径 / 边缘伤害","%d 米 / %d%%"%[s.tide_radius(),roundi(100*B.tide_edge(rank))]],
			["回潮半径 / 伤害","%d 米 / %d%%"%[echo,roundi(100*B.echo_scale(rank))] if echo else "未解锁"],
			["攻击间隔 / 每段用时","%.2f 秒 / %.1f 秒"%[s.interval(i),B.SWEEP_TIME]]]
	elif i==B.CRESCENT:
		var hit=s.per_hit(i)
		rows=[["目标伤害（去程 / 返程）",u.decimal(hit)+" / "+(u.decimal(hit*s.return_damage(rank)) if rank>0 else "未解锁")],
			["飞镖数量 / 周围伤害","%d 枚 / %d%%"%[s.feature(i),roundi(100*B.SPLASH[i])]],
			["飞行距离 / 切割宽度","%d / %d 米"%[B.crescent_reach(rank),2*B.crescent_width(rank)]],
			["攻击间隔 / 单程用时","%.2f 秒 / %.1f 秒"%[s.interval(i),B.SWEEP_TIME]]]
	elif i==8:
		rows[2]=["每路最多传导","%d 格"%(s.feature(8)+1)+("（可跨空隙）" if s.bonded(s.Bonds.LIGHTNING) else "（仅相邻矿石）")]
		rows[3]=["分叉深度 / 分叉数量","%d 层 / %d 路"%[s.feature(8),s.storm_branches()]]
	elif i==4: rows[3]=["弹跳次数",str(s.feature(i)+(3 if s.bonded(s.Bonds.LIGHTNING) else 0))]
	elif i==B.DRILL:
		rows[2]=["钻头宽度","%d 米"%roundi(s.drill_width())]
		rows[3]=["穿透层数",str(s.feature(i)+(2 if s.bonded(s.Bonds.PIERCE) else 0))]
	elif i==B.GRENADE:
		var wave_text="未解锁"
		if s.grenade_afterwave(): wave_text="%d%% 伤害（%.2f 秒后）"%[roundi(B.GRENADE_AFTERWAVE*100),B.AFTERWAVE_DELAY]
		rows[2]=["爆炸余波",wave_text]
	elif i==9: rows[2]=["轨道半径 / 锯片直径","%d / %d 米"%[s.saw_orbit(),2*s.saw_radius()]]
	elif i==B.COLLAPSE:
		rows[2]=["持续吸收","%d 次 / %.1f 秒"%[s.gravity_ticks(),s.gravity_duration()]]
		var move=s.gravity_move_speed()
		rows[3]=["黑洞半径 / 移动速度","%d 米 / %s"%[s.feature(i),("%d 米/秒"%roundi(move)) if move>0.0 else "未解锁"]]
	elif i==B.HOLOGRAM:
		var copies=s.copied_weapons()
		var names=[]
		for id in copies: names.append(B.WEAPONS[id])
		var patterns="、".join(names)
		if s.levels.size()==1: patterns="基础激光（暂无其他武器）"
		var damage_bonus=B.DMG[B.spec_rank(i,s.mastery[i],B.Spec.DAMAGE)]-1.0
		var speed_bonus=B.RATE[B.spec_rank(i,s.mastery[i],B.Spec.SPEED)]-1.0
		rows=[["当前攻击方式",patterns],["复制上限","按装配顺序取前 %d 把"%s.feature(i)],
			["离机距离","自由寻矿" if is_inf(s.holo_range()) else "%d 米"%s.holo_range()],
			["永久伤害加成 / 攻速加成","+%d%% / +%d%%"%[roundi(damage_bonus*100),roundi(speed_bonus*100)]]]
	elif i in [B.SHOWER,B.MISSILE]:
		rows[2]=["撞击半径" if i==B.SHOWER else "爆炸半径",u.decimal(s.impact_radius(i))+" 米"]
		if i==B.MISSILE: rows[4]=["每枚导弹可穿透","%d 次"%s.missile_pierce()]
	else: rows.remove_at(2)
	for k in rows.size():
		var y=264+k*27
		u.label(rows[k][0],43,y,15,u.SOFT)
		u.label(rows[k][1],436,y,16,u.WHITE,2,true)
	upgrade_summary(i,lv)
	u.divider(596,42,396)
	u.label("近 8 秒实测",43,627,16,u.WHITE,0,true)
	u.label(u.decimal(s.measured_dps(i))+" / 秒",436,627,17,c,2,true)
	u.meter(42,640,396,5,share/100.0,c)
	u.label("武器伤害占比",43,670,15,u.SOFT)
	u.label("%.1f%%"%share,436,670,16,c,2,true)
	var totals=[record.damage,record.best,record.kills]
	for k in 3:
		var y=698+k*28
		u.label(["累计有效伤害","单次最高伤害","累计击碎矿块"][k],43,y,15,u.SOFT)
		u.label(u.decimal(totals[k]),436,y,16,u.GREEN,2,true)
	var boost=s.galaxy_weapon_bonus(i)
	var note="实测只计直接扣除的矿石生命，累计记录跨转生保留"
	if boost>0: note="%s  ·  本武器伤害 +%d%%    /    熔岩永久 +%d%%"%[s.galaxy_name(),boost,s.lava_progress()*5]
	u.label(note,240,786,13,u.SOFT,1)
	u.btn(43,804,394,51,"查看永久升级","spec/"+str(i))

func dialog():
	var pause=u.page=="pause"
	u.popup("巡航已暂停" if pause else "离线采矿报告",239,418)
	if pause:
		u.label("战机沿空隙巡航，所有已装配武器自动攻击。",240,360,15,u.WHITE,1)
		u.label("双指或滚轮缩放，Tab 切换全景。",240,405,15,u.SOFT,1)
		u.label("数字 1–6 释放技能，空格使用第一个技能。",240,446,15,u.SOFT,1)
		u.label("点击或长按武器升级，左右拖动浏览武器栏。",240,487,15,u.SOFT,1)
		u.label("试玩模式，进度不保存" if u.testing else ("存档失败" if u.save_error else "进度已保存"),240,533,14,u.CYAN,1)
	else:
		u.label("结算时长  "+u.duration(s.offline_time),240,364,16,u.SOFT,1)
		u.label("+"+u.number(s.offline_coins)+" 金币",240,427,27,u.GOLD,1,true)
		u.label("恢复能量  +%d"%s.offline_energy,240,482,16,u.CYAN,1)
		u.label("收益已入账，单次最多结算 8 小时",240,531,15,u.SOFT,1)
	u.btn(56,566,368,56,"继续巡航","back",u.CYAN,true)
