extends RefCounted
const B=preload("res://src/data/balance.gd")
const Inv=preload("res://src/game/inventory.gd")
var u
var s
var bag
var part=0
var tab=0
var item=-1
var upgraded_from=0
var selected=[]
var inventory_page=0
var feed_page=0
var current_skill=0
var drag_add=false
var use_dust=false

func _init(view):
	u=view
	s=u.sim
	bag=s.bag

func dust_amount()->int:
	return s.supplies[2] if use_dust else 0

func handle(a:String,i:int)->bool:
	match a:
		"hangar_tab": tab=i
		"bag_upgrade":
			if bag.expansion_cost()>0:
				tab=0
				u.go("bag_upgrade")
		"expand_bag":
			if u.page!="bag_upgrade": return true
			var ticket=s.supplies[1]>0
			if s.expand_bag():
				u.go("hangar")
				u.toast("使用扩容券扩容至 %d 件"%bag.capacity if ticket else "背包已永久扩容至 %d 件"%bag.capacity)
			else: u.toast("钻石不足或背包已达上限")
		"part": part=i; inventory_page=0
		"item":
			if not bag.items.has(i): return true
			item=i
			upgraded_from=0
			bag.items[i].fresh=false
			u.go("equipment")
		"wear":
			bag.wear(item)
			s.energy=minf(s.energy,s.capacity())
			inventory_page=0
			u.go("hangar")
		"feed":
			selected=[]
			feed_page=0
			use_dust=false
			u.go("feed")
		"dust":
			if s.supplies[2]>0: use_dust=not use_dust
		"material": toggle(i,i not in selected)
		"filter":
			var list=bag.list(part,item).filter(func(id): return i<0 or bag.items[id].quality==i)
			var add=not list.all(func(id): return id in selected)
			for id in list: toggle(id,add)
		"merge":
			var dust=dust_amount()
			var p=bag.preview(item,selected,dust)
			if selected.is_empty() and dust<=0: u.toast("请选择要消耗的材料")
			elif selected.any(func(id): return bag.items[id].quality>=2) or (p.level==B.MAX_GEAR and p.xp>0):
				u.go("check_merge")
			else: commit()
		"commit": commit()
		"invpage": inventory_page=i
		"feedpage": feed_page=i
		"skill_info":
			if i not in range(s.counts.size()) or s.counts[i]<=0: return true
			current_skill=i
			u.go("skill")
		"toggle":
			if s.toggle_skill(current_skill): u.go("hangar")
			else: u.toast("六个槽位已满，请先卸下一项技能")
		"upgrade_skill":
			if u.page=="skill" and s.upgrade_skill(current_skill):
				u.toast("%s  ·  升至 %d 级"%[B.SKILLS[current_skill],s.skill_level(current_skill)])
		"draw_skill":
			var drawn=s.draw_skill()
			if drawn<0:
				u.toast("技能已全部收集完毕" if s.collection_full() else "需要 %d 钻石"%B.SKILL_PRICE)
			elif s.skill_reward>=0:
				u.go("new_skill")
			else:
				var count=s.counts[drawn]
				var lv=s.skill_level(drawn)
				var result=B.SKILLS[drawn]+" +1  ·  "
				if s.can_upgrade_skill(drawn): result+="可升级"
				else: result+="收集 %d/%d"%[count,B.THRESHOLDS[lv]]
				u.toast(result)
		"receive":
			current_skill=s.skill_reward
			s.skill_reward=-1
			u.go("skill")
		_: return false
	return true

func toggle(id,add):
	if id==item or id in bag.worn or not bag.items.has(id) or bag.items[id].part!=part: return
	if add and id not in selected: selected.append(id)
	elif not add: selected.erase(id)

func commit():
	var before=bag.items[item].level
	var dust=dust_amount()
	if bag.merge(item,selected,dust):
		if dust>0: s.supplies[2]-=dust
		use_dust=false
		upgraded_from=before
		var rolls=Inv.roll_count(bag.items[item].level)-Inv.roll_count(before)
		selected.clear()
		inventory_page=0
		u.go("equipment")
		u.toast("升级成功   ·   副属性强化 %d 次"%rolls if rolls else "升级成功   ·   经验已计入")

func draw():
	u.head("机库")
	for j in 2:
		u.btn(20+j*223,85,217,42,["装备","技能"][j],"hangar_tab/"+str(j),u.CYAN if tab==j else u.SOFT,tab==j)
	if tab==1:
		skills()
		return
	u.label("背包 %d / %d"%[bag.items.size(),bag.capacity],21,170,16,u.RED if bag.space_needed(0)>0 else u.WHITE,0,true)
	var full=bag.capacity>=B.INVENTORY_LIMIT
	u.btn(168,144,126,39,"已达上限" if full else "扩容 +%d"%B.INVENTORY_STEP,"" if full else "bag_upgrade",u.DIM if full else u.CYAN,not full,15)
	u.btn(306,144,154,39,"前往商店    ›","nav/0",u.CYAN,false,15)
	for j in 3:
		var x=20+147*j
		u.label(B.PARTS[j],x+73,227,17,u.CYAN if j==part else u.WHITE,1,true)
		if bag.unread(j): u.circle(Vector2(x+118,210),4,u.RED)
		u.region(x,190,145,55,"part/"+str(j))
		u.line(Vector2(x,243),Vector2(x+145,243),u.CYAN if j==part else u.LINE,3 if j==part else 1)
	var ids=bag.list(part)
	var pages=maxi(1,ceili(ids.size()/12.0))
	inventory_page=clampi(inventory_page,0,pages-1)
	for j in mini(12,ids.size()-inventory_page*12):
		card(ids[j+12*inventory_page],20+j%4*112,261+floori(j/4.0)*117,false)
	if ids.is_empty():
		u.glyph(1,Vector2(240,385),u.DIM,2.2)
		u.label("还没有"+B.PARTS[part]+"，去商店开启宝箱吧",240,455,16,u.SOFT,1)
	pager(616,inventory_page,pages,"invpage")
	u.panel(20,672,440,134,u.CARD,6,u.LINE)
	var bonuses=[bag.gold_percent,bag.attributes[0],bag.attributes[3]]
	for j in 3:
		var x=94+146*j
		u.label(["金币","伤害","移速"][j],x,698,14,u.SOFT,1)
		u.label("+%d%%"%bonuses[j],x,728,21,u.CYAN,1,true)
	u.divider(746,40,400)
	u.label("能量上限  %d"%s.capacity(),130,782,15,u.WHITE,1)
	u.label("回能  %.2f / 秒"%s.recharge(),350,782,15,u.WHITE,1)

func bag_upgrade():
	var cost=bag.expansion_cost()
	var ticket=s.supplies[1]>0
	var can=(ticket or s.gems>=cost) and cost>0
	u.popup("背包扩容",222,424)
	u.label("装备容量",240,330,15,u.SOFT,1)
	u.label("%d   →   %d"%[bag.capacity,bag.capacity+B.INVENTORY_STEP],240,379,32,u.CYAN,1,true)
	u.label("转生后保留，容量上限 %d 件"%B.INVENTORY_LIMIT,240,415,14,u.SOFT,1)
	u.divider(439,42,396)
	u.label("本次消耗",43,469,16,u.WHITE)
	if ticket:
		u.label("扩容券 ×1",434,469,18,u.GOLD,2,true)
	else:
		u.jewel(Vector2(348,463))
		u.label(str(cost),434,469,18,u.WHITE,2,true)
	u.label("扩容后剩余钻石" if can else "还差钻石",43,501,16,u.SOFT)
	if ticket: u.label("钻石不变",434,501,17,u.CYAN,2,true)
	else: u.label(str(abs(s.gems-cost)),434,501,17,u.CYAN if can else u.RED,2,true)
	var last=bag.capacity+B.INVENTORY_STEP==B.INVENTORY_LIMIT
	u.label("本次扩容后达到上限" if last else "下次扩容需 %d 钻石"%(cost+B.EXPAND_COST_STEP),43,533,14,u.SOFT)
	u.btn(43,557,151,54,"取消","back",u.SOFT)
	u.btn(206,557,231,54,("使用扩容券扩容" if ticket else "确认扩容") if can else "钻石不足","expand_bag" if can else "",u.CYAN if can else u.DIM,can)

func pager(y,n,pages,action):
	if pages<=1: return
	if n>0: u.btn(24,y,92,38,"上一页",action+"/"+str(n-1),u.SOFT,false,14)
	if n<pages-1: u.btn(364,y,92,38,"下一页",action+"/"+str(n+1),u.SOFT,false,14)
	u.label("%d / %d"%[n+1,pages],240,y+25,15,u.SOFT,1)

func card(id,x,y,feed):
	var it=bag.items[id]
	var c=u.quality(it.quality)
	var chosen=id in selected if feed else id in bag.worn
	var w=138 if feed else 104
	var center=x+w/2.0
	u.panel(x,y,w,109,u.SKY.lerp(c,0.09 if chosen else 0.025),6,u.CYAN if chosen else u.LINE)
	if chosen:
		u.label("已选择" if feed else "已装备",center,y+18,12,u.CYAN,1,true)
	elif it.fresh: u.label("新",x+w-10,y+19,13,u.GOLD,2,true)
	if it.affix>0: u.affix_badge(Vector2(x+14,y+15),it.affix,0.85)
	u.part_icon(it,Vector2(center,y+51),1.15)
	u.label("%s  Lv.%d"%[B.QUALITY[it.quality],it.level],center,y+96,13,c,1)
	u.region(x,y,w,109,("material/" if feed else "item/")+str(id))

func attr(key,value):
	return ["+%d%%","+%d","+%.2f/秒","+%d%%","-%d%%"][key]%value

func next_affix(level:int)->String:
	if level>=B.MAX_GEAR: return "已满级"
	return "%d 级随机强化 1 项副属性"%((Inv.roll_count(level)+1)*B.AFFIX_INTERVAL)

func equipment():
	var it=bag.items[item]
	var c=u.quality(it.quality)
	u.popup(B.MODELS[part][it.model],125,640)
	u.label("%s    /    %s    /    等级 %d"%[B.QUALITY[it.quality],B.PARTS[part],it.level],240,226,17,c,1,true)
	if it.affix>0:
		u.label("词缀 · %s：%s"%[B.AFFIX_NAMES[it.affix],B.affix_text(it.affix,it.quality)],240,250,14,u.GOLD,1,true)
	u.light(Vector2(240,306),104,Color(c,0.24))
	u.part_icon(it,Vector2(240,310),2.0)
	var compare=bag.worn[part] not in [-1,item]
	var previous=bag.items[bag.worn[part]] if compare else it
	var recent=upgraded_from>0 and it.level>upgraded_from
	var gains=Inv.rolled_attributes(it,Inv.roll_count(upgraded_from) if recent else 0)
	var show_gains=recent or not it.rolls.is_empty()
	u.label("装备属性",41,397,16,u.WHITE,0,true)
	if show_gains: u.label("本次提升" if recent else "强化加成",215,397,14,u.GREEN,2)
	if compare: u.label("当前穿戴",324,397,14,u.SOFT,2)
	u.label("此装备",437,397,14,c,2)
	u.divider(413,40,398)
	var vals=Inv.attributes_for(it)
	var other=Inv.attributes_for(previous)
	for j in B.AFFIX.size()+1:
		var y=432+35*j
		u.label("金币倍率" if j==0 else B.AFFIX[j-1],42,y,15,u.SOFT)
		if show_gains:
			var gain="+%d%%"%(it.level-upgraded_from) if j==0 and recent else "—"
			if j>0 and gains[j-1]>0: gain=attr(j-1,gains[j-1])
			u.label(gain,215,y,14,u.GREEN if gain!="—" else u.DIM,2)
		if compare:
			u.label("+%d%%"%Inv.gold(previous) if j==0 else (attr(j-1,other[j-1]) if other[j-1] else "—"),324,y,15,u.SOFT,2)
		u.label("+%d%%"%Inv.gold(it) if j==0 else (attr(j-1,vals[j-1]) if vals[j-1] else "—"),437,y,15,c,2,true)
	u.label("副属性已强化 %d 次    ·    "%it.rolls.size()+next_affix(it.level),240,630,13,u.CYAN,1)
	var model=it.model
	var pieces=1
	for wid in bag.worn:
		if wid!=item and bag.items.has(wid) and bag.items[wid].model==model: pieces+=1
	var settext="套装 · %s   %d / 3"%[B.SET_NAMES[model],pieces]
	if pieces>=2: settext+="   ·   "+B.effect_text(B.SET_BONUS[model][pieces-2])
	u.label(settext,240,655,13,u.CYAN if pieces>=2 else u.SOFT,1,pieces>=2)
	var worn=item in bag.worn
	u.btn(40,680,192,54,"卸下" if worn else "装备","wear",u.RED if worn else u.CYAN)
	u.btn(246,680,192,54,"升级" if it.level<B.MAX_GEAR else "已满级","feed" if it.level<B.MAX_GEAR else "",u.CYAN,it.level<B.MAX_GEAR)

func feed():
	var it=bag.items[item]
	var dust=dust_amount()
	var p=bag.preview(item,selected,dust)
	u.head("装备升级",true)
	var c=u.quality(it.quality)
	u.panel(20,86,440,164,u.CARD,8,u.LINE)
	u.part_icon(it,Vector2(75,148),1.65)
	u.label(B.MODELS[part][it.model]+"    ·    "+B.QUALITY[it.quality],136,123,18,c,0,true)
	if it.affix>0: u.affix_badge(Vector2(452,112),it.affix,0.95)
	u.label("金币倍率   +%d%%  →  +%d%%"%[Inv.gold(it),Inv.gold(p)],136,157,16,u.WHITE)
	u.label("等级 %d  →  %d"%[it.level,p.level],136,190,15,u.CYAN)
	var full=p.level>=B.MAX_GEAR
	u.label("已满级" if full else "%d / %d XP"%[p.xp,B.xp_need(p.level)],440,190,14,u.SOFT,2)
	u.meter(39,202,402,6,1.0 if full else p.xp/float(B.xp_need(p.level)))
	var rolls=Inv.roll_count(p.level)-Inv.roll_count(it.level)
	var hint="本次随机强化副属性 %d 次"%rolls if rolls else next_affix(it.level)
	u.label(hint+"    ·    五项等概率，可重复",240,236,14,u.GREEN if rolls else u.SOFT,1,rolls>0)
	u.label("选择同部位材料",21,283,17,u.WHITE,0,true)
	u.label("可按住拖选",457,283,14,u.SOFT,2)
	for k in B.QUALITY.size()+1:
		var name="全部" if k==0 else B.QUALITY[k-1]
		var color=u.CYAN if k==0 else u.quality(k-1)
		u.btn(20+63*k,302,60,39,name,"filter/"+str(k-1),color,false,13)
	var ids=bag.list(part,item)
	var pages=maxi(1,ceili(ids.size()/9.0))
	feed_page=clampi(feed_page,0,pages-1)
	for j in mini(9,ids.size()-feed_page*9):
		card(ids[j+9*feed_page],20+j%3*150,358+floori(j/3.0)*116,true)
	if ids.is_empty(): u.label("没有可用材料，已穿戴装备会自动排除。",240,503,15,u.SOFT,1)
	pager(709,feed_page,pages,"feedpage")
	var options=[]
	for key in B.AFFIX.size():
		options.append(["伤害","上限","回能","移速","耗能"][key]+attr(key,B.AFFIX_GAIN[key][it.quality]))
	u.label("每次随机一项    "+"   ".join(options),240,770,12,u.SOFT,1)
	var have=s.supplies[2]>0
	u.btn(20,780,150,34,("已投入 星尘 ×%d"%s.supplies[2] if use_dust else "投入 星尘 ×%d"%s.supplies[2]) if have else "暂无星尘","dust" if have else "",u.CYAN if use_dust else u.SOFT,use_dust,13)
	u.label("每份 +%d 经验，任意部位可用"%B.STARDUST_XP if have else "开启宝箱有概率附带星尘",190,803,13,u.SOFT)
	var title="消耗 %d 件并升级"%selected.size()
	if dust>0: title=("消耗 %d 件 + 星尘 ×%d 并升级"%[selected.size(),dust]) if not selected.is_empty() else "投入 星尘 ×%d 并升级"%dust
	u.btn(20,820,440,46,title,"merge",u.CYAN if (not selected.is_empty() or dust>0) else u.DIM,true)

func confirm():
	u.popup("确认消耗材料",271,330)
	var dust=dust_amount()
	var line="将消耗 %d 件装备，此操作无法撤销。"%selected.size()
	if dust>0: line="将消耗 %d 件装备与星尘 ×%d，此操作无法撤销。"%[selected.size(),dust]
	u.label(line,240,392,16,u.WHITE,1)
	if selected.any(func(id):return bag.items[id].quality>=2):
		u.label("材料中包含史诗或更高品质装备",240,434,16,u.RED,1,true)
	var p=bag.preview(item,selected,dust)
	if p.level==B.MAX_GEAR and p.xp>0: u.label("满级后有 %d 点经验溢出"%p.xp,240,470,15,u.GOLD,1)
	u.btn(40,511,185,54,"取消","back",u.SOFT)
	u.btn(251,511,185,54,"确认升级","commit",u.RED)

func skills():
	u.label("已装备技能",20,171,18,u.WHITE,0,true)
	u.label("%d / %d"%[s.equipped.size(),B.SKILL_SLOTS],455,171,16,u.SOFT,2)
	if s.equipped.is_empty():
		u.label("点击下方已解锁的技能进行装备",240,236,15,u.SOFT,1)
	for j in s.equipped.size():
		var x=20+j*74
		u.panel(x,189,69,82,u.CARD,6,u.LINE)
		var i=s.equipped[j]
		u.skill_icon(i,Vector2(x+34,219),u.quality(B.SKILL_TIER[i]))
		u.label(B.SKILLS[i],x+34,258,13,u.WHITE,1)
		u.region(x,189,69,82,"skill_info/"+str(i))
	var can_draw=s.can_draw_skill()
	var draw_text="随机抽取技能    ·    技能券 ×%d"%s.supplies[0] if s.supplies[0]>0 else "随机抽取技能    ·    %d 钻石"%B.SKILL_PRICE
	u.btn(20,293,440,54,draw_text if not s.collection_full() else "技能已全部收集完毕","draw_skill" if can_draw else "",u.CYAN if can_draw else u.DIM,true)
	var unlocked=range(s.counts.size()).filter(func(i): return s.counts[i]>0)
	u.label("已解锁技能   %d"%unlocked.size(),20,389,17,u.WHITE,0,true)
	u.label("点击技能查看并升级",458,389,13,u.SOFT,2)
	var columns=2 if unlocked.size()>5 else 1
	var w=215 if columns==2 else 440
	for j in unlocked.size():
		var i=unlocked[j]
		var x=20+(j%columns)*225
		var y=407+floori(float(j)/columns)*82
		var lv=s.skill_level(i)
		var c=u.quality(B.SKILL_TIER[i])
		var ready=s.can_upgrade_skill(i)
		u.panel(x,y,w,73,u.CARD,6,u.GREEN if ready else u.LINE)
		u.skill_icon(i,Vector2(x+26,y+36),c)
		u.label(B.SKILLS[i]+"  Lv.%d"%lv,x+49,y+28,14,c,0,true)
		var goal=B.THRESHOLDS[mini(B.THRESHOLDS.size()-1,lv)]
		if columns==1: u.label(B.SKILL_TEXT[i],x+49,y+55,13,u.SOFT)
		if ready:
			u.label("可升级 ↑",x+w-12,y+55,14,u.GREEN,2,true)
		elif lv==B.THRESHOLDS.size():
			u.label("已满级",x+w-12,y+55,13,c,2)
		else:
			u.meter(x+w-142,y+48,71,5,s.counts[i]/float(goal),c)
			u.label("%d / %d"%[s.counts[i],goal],x+w-12,y+55,12,u.SOFT,2)
		if i in s.equipped: u.label("已装备",x+w-10,y+28,12,u.CYAN,2)
		u.region(x,y,w,73,"skill_info/"+str(i))

func skill_details(reward=false):
	var i=s.skill_reward if reward else current_skill
	var lv=s.skill_level(i)
	var c=u.quality(B.SKILL_TIER[i])
	u.popup("获得技能" if reward else "技能详情",134,615)
	var center=Vector2(240,284)
	u.light(center,106,Color(c,0.32))
	u.skill_icon(i,center,c,2.6)
	u.label(B.SKILLS[i]+"   ·   "+B.QUALITY[B.SKILL_TIER[i]],240,366,22,c,1,true)
	var maxed=lv==B.THRESHOLDS.size()
	var progress="等级 %d    ·    已收集 %d 份"%[lv,s.counts[i]]
	if not maxed: progress+="    ·    升级需 %d 份"%B.THRESHOLDS[lv]
	u.label(progress,240,401,15,u.SOFT,1)
	u.label(B.SKILL_TEXT[i],240,453,16,u.WHITE,1)
	var power=u.decimal(s.skill_strength(i))
	var detail=B.SKILL_DETAIL[i]%power
	u.label(detail,240,498,18,u.CYAN,1,true)
	u.label("消耗 %d 能量    ·    "%roundi(s.skill_cost(i))+("持续 %d 秒"%B.SKILL_TIME[i] if B.SKILL_TIME[i] else "瞬发"),240,546,16,u.WHITE,1)
	if reward:
		u.label("已加入收藏，集齐后可在技能详情中升级",240,602,14,u.SOFT,1)
		u.btn(52,647,376,57,"查看技能","receive",c,true)
	else:
		var worn=i in s.equipped
		var ready=s.can_upgrade_skill(i)
		if not maxed:
			var next_power=u.decimal(B.SKILL_START[i]+B.SKILL_STEP[i]*lv)
			u.label("下一级    "+B.SKILL_DETAIL[i]%next_power,240,589,15,u.GREEN if ready else u.SOFT,1)
		if s.durations[i]>0: u.label("卸下将结束当前增益",240,621,14,u.RED,1)
		u.btn(42,647,152,57,"卸下" if worn else "装备","toggle",u.RED if worn else u.CYAN)
		var caption="已满级" if maxed else ("升级至 %d 级"%(lv+1) if ready else "还需 %d 份"%(B.THRESHOLDS[lv]-s.counts[i]))
		u.btn(208,647,230,57,caption,"upgrade_skill" if ready else "",u.GREEN if ready else u.DIM,ready)
