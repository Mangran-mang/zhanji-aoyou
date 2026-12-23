extends RefCounted
const B=preload("res://src/data/balance.gd")
var u
var s
var tab=0
var chest_id=0

func _init(view):
	u=view
	s=u.sim

func handle(a:String,i:int)->bool:
	match a:
		"shop_tab": tab=i
		"odds": chest_id=i; u.go("odds")
		"box":
			if i not in range(B.ITEMS.size()): return true
			var needed=s.bag.space_needed(i)
			if needed>0: u.toast("背包空间不足，请在机库扩容或腾出 %d 格"%needed if s.bag.expansion_cost()>0 else "请在机库升级装备腾出 %d 格"%needed)
			elif s.buy_box(i,u.now): u.go("chest")
			else: u.toast("钻石不足，可在每日补给中领取")
		"advance":
			if u.anim<0.14: return true
			s.bag.advance()
			u.anim=0
			if s.bag.reveal.is_empty(): u.go("shop")
		"collect":
			var result=s.collect(i)
			u.toast(result if result!="" else "尚未满足领取条件")
		"speed_up":
			var was=s.speed_boost>0.0
			if s.buy_speed_boost():
				u.toast(("2 倍速已延长 · 剩余 " if was else "2 倍速已启用 · 剩余 ")+u.duration(s.speed_boost))
			else: u.toast("钻石不足，需要 %d 钻石"%B.SPEED_BOOST_COST)
		_: return false
	return true

func draw():
	u.head("商店")
	for i in 2: u.btn(20+i*223,86,217,42,["装备宝箱","每日补给"][i],"shop_tab/"+str(i),u.CYAN if i==tab else u.SOFT,i==tab)
	if tab==0:
		u.label("宝箱",20,166,18,u.WHITE,0,true)
		u.label("背包 %d / %d"%[s.bag.items.size(),s.bag.capacity],80,165,14,u.RED if s.bag.space_needed(0)>0 else u.CYAN)
		u.label("点击 ⓘ 查看每件装备的概率",456,166,13,u.SOFT,2)
		for i in 3:
			var c=u.BOX_COLORS[i]
			var y=185+i*126
			var free=i==0 and s.bag.next_free<=u.now
			var ticket=s.vouchers[i]
			u.panel(20,y,440,112,u.SKY.lerp(c,0.04),9,Color(c,0.7))
			u.chest(Vector2(71,y+56),i,1.24)
			u.label(B.CHESTS[i],128,y+43,19,c,0,true)
			u.label("%d 件装备"%B.ITEMS[i],128,y+74,15,u.SOFT)
			u.circle(Vector2(234,y+36),10,u.SOFT,1.4)
			u.label("i",234,y+41,14,u.WHITE,1,true)
			u.region(20,y,261,110,"odds/"+str(i))
			var text="免费开启" if free else ("开箱 ×%d"%ticket if ticket>0 else "%d 钻石"%B.PRICES[i])
			var needed=s.bag.space_needed(i)
			var can=needed==0 and (free or ticket>0 or s.gems>=B.PRICES[i])
			if needed>0: text="背包空间不足"
			u.btn(300,y+22,144,45,text,"box/"+str(i),c if can else u.DIM,can)
			var hint="每 4 小时免费" if free else (u.duration(s.bag.next_free-u.now)+" 后免费" if i==0 else "最高可得"+B.QUALITY[B.highest_quality(i)])
			if needed>0: hint="还需腾出 %d 格"%needed
			u.label(hint,372,y+90,13,u.RED if needed>0 else u.SOFT,1)
		u.label("限时加成",20,590,18,u.WHITE,0,true)
		u.label("金币可叠加至 ×10",458,590,13,u.SOFT,2)
		for j in 3:
			var x=20+j*150
			if j<2:
				var c=[u.CYAN,u.GOLD][j]
				u.panel(x,610,140,158,u.CARD,8,u.LINE)
				u.coin(Vector2(x+24,640),1.0)
				u.label("×%d 金币"%B.SHOP_MULTIPLIERS[j],x+42,647,16,c,0,true)
				u.label("持续 5 分钟",x+70,678,13,u.SOFT,1)
				var active=s.daily.timers[j]
				var used=s.daily.taken.has(30+j)
				u.btn(x+9,703,122,43,u.duration(active) if active>0 else ("今日已用" if used else "立即启用"),"" if used else "collect/"+str(30+j),u.DIM if used else c,false,14)
			else:
				var sc=u.GOLD
				var active=s.speed_boost
				u.panel(x,610,140,158,u.SKY.lerp(sc,0.05 if active>0 else 0.0),8,sc if active>0 else u.LINE)
				u.jewel(Vector2(x+24,640))
				u.label("2 倍速",x+42,647,16,sc,0,true)
				u.label(("剩余 "+u.duration(active)) if active>0 else ("%d 钻石 · 5 分钟"%B.SPEED_BOOST_COST),x+70,678,13,u.CYAN if active>0 else u.SOFT,1)
				var can=s.gems>=B.SPEED_BOOST_COST
				u.btn(x+9,703,122,43,"延长 5 分钟" if active>0 else "启用 50 钻","speed_up",sc if can else u.DIM,false,14)
		if s.bag.space_needed(1)>0 and s.bag.expansion_cost()>0:
			u.btn(20,778,440,40,"前往机库扩容    ›","bag_upgrade",u.CYAN,false,15)
		else: u.label("获得的装备可在机库中查看、穿戴和升级。",240,805,14,u.SOFT,1)
	else:
		u.label("每日钻石",20,170,18,u.WHITE,0,true)
		u.label("今日活跃  "+u.duration(s.daily.activity),455,170,14,u.CYAN,2)
		for i in 4:
			var y=188+i*75
			u.panel(20,y,440,66,u.CARD,6,u.LINE)
			u.jewel(Vector2(46,y+32))
			u.label("%d 钻石"%B.DAILY_GEMS[i],73,y+39,16,u.WHITE,0,true)
			u.label("登录即领" if i==0 else "活跃 %d 分钟"%B.DAILY_MINUTES[i],170,y+39,14,u.SOFT)
			claim_btn(i+10,y+12)
		u.label("活跃礼包",20,526,18,u.WHITE,0,true)
		for i in 2:
			var y=546+i*105
			u.panel(20,y,440,94,u.CARD,6,u.LINE)
			u.label("活跃 %d 分钟"%B.PACK_MINUTES[i],36,y+35,17,u.WHITE,0,true)
			var loot=B.PACK_LOOT[i]
			var contents="小型宝箱 ×%d"%loot[0]
			if loot[1]>0: contents+="   大型宝箱 ×%d"%loot[1]
			u.label(contents,36,y+68,14,u.SOFT)
			claim_btn(i+20,y+26)
		u.label("每天北京时间 00:00 刷新，礼包中的宝箱可在商店开启。",240,808,13,u.SOFT,1)
		u.label("持有补给   技能券 ×%d    扩容券 ×%d    星尘 ×%d"%s.supplies,240,776,13,u.GOLD,1)

func claim_btn(key,y):
	var taken=s.daily.taken.has(key)
	var can=s.daily.ready(key)
	u.btn(322,y,122,42,"已领取" if taken else ("领取" if can else "进行中"),"collect/"+str(key) if can else "",u.CYAN if can else u.DIM,can)

func odds():
	var k=chest_id
	u.popup(B.CHESTS[k],196,515)
	u.label("每件装备独立抽取",240,306,15,u.SOFT,1)
	for j in B.QUALITY.size():
		var y=350+40*j
		u.label(B.QUALITY[j],74,y,18,u.quality(j),0,true)
		u.label(u.decimal(B.PROBS[k][j])+"%",406,y,19,u.quality(j),2,true)
	u.btn(54,590,372,48,"返回商店","back")
	u.label("稀有及以上有概率附带词缀；同型号三部位可触发套装",240,672,13,u.SOFT,1)

func opening():
	var k=s.bag.reward_type
	var pending=s.bag.reveal
	var open=s.bag.opened
	var t=clampf(u.anim*3.8,0,1)
	var c=u.BOX_COLORS[k]
	u.panel(26,106,428,675,u.SKY,12,u.LINE)
	u.label("获得装备" if open else "宝箱开启",240,161,24,u.WHITE,1,true)
	u.divider(185,50,380)
	if open:
		var it=s.bag.items[pending[0]]
		var tint=u.quality(it.quality)
		var center=Vector2(240,316+140*pow(1-t,3))
		u.light(center,202,Color(tint,0.28))
		for j in 24:
			var dir=Vector2.from_angle(j*2.4)
			var p=center+dir*(60+t*(50+4*(j%8)))
			u.line(p,p+dir*(1-t)*37,Color(tint,1-t),2)
		u.panel(176,center.y-64,128,128,u.SKY.lerp(tint,0.06),8,tint)
		u.part_icon(it,center,1.88)
		if it.affix>0: u.affix_badge(center+Vector2(53,-51),it.affix,1.05)
		u.label("新",283,center.y+52,14,u.GOLD,1,true)
		u.label(B.MODELS[it.part][it.model],240,422,22,tint,1,true)
		u.label("%s    /    %s    /    等级 1"%[B.QUALITY[it.quality],B.PARTS[it.part]],240,457,15,u.SOFT,1)
		if it.affix>0: u.label("词缀 · %s：%s"%[B.AFFIX_NAMES[it.affix],B.affix_text(it.affix,it.quality)],240,487,15,u.GOLD,1,true)
	else:
		u.light(Vector2(240,388),238,Color(c,0.19))
		u.label(B.CHESTS[k],240,326,28,c,1,true)
		u.label("内含 %d 件装备"%pending.size(),240,378,17,u.SOFT,1)
	u.chest(Vector2(240,591+4*sin(3*u.anim)),k,2.55,open)
	var remaining=pending.size()-int(open)
	u.label("剩余 %d"%remaining,361,526,16,c,1,true)
	u.btn(68,685,344,54,("点击继续" if remaining else "收下全部") if open else "点击打开","advance",c,true)
	if s.bag.supply_drop>=0: u.label("附带补给：%s"%B.supply_drop_text(s.bag.supply_drop),240,764,15,u.GOLD,1,true)
	u.region(0,0,480,900,"advance")

func tasks():
	u.head("每日任务",true)
	u.panel(20,92,440,102,u.CARD,8,u.LINE)
	u.label("每日奖励   %d / 7"%s.daily.complete(),37,132,18,u.GOLD,0,true)
	u.label("领取全部任务奖励，额外获得 25 钻石",37,166,14,u.SOFT)
	claim_btn(7,122)
	for i in B.TASKS.size():
		var y=208+i*81
		u.label(B.TASKS[i],25,y+26,16,u.WHITE,0,true)
		u.label("%d / %d     ·     5 钻石"%[mini(s.daily.tasks[i],B.GOALS[i]),B.GOALS[i]],25,y+53,14,u.SOFT)
		claim_btn(i,y+15)
		u.divider(y+71)
	u.label("每天北京时间 00:00 刷新",240,802,14,u.SOFT,1)
