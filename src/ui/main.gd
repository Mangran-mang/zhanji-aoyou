extends "res://src/ui/widgets.gd"
## Routes input, simulation and screens. Rendering belongs to the individual views.
const Store=preload("res://src/game/storage.gd")
const Shop=preload("res://src/ui/shop.gd")
const Hangar=preload("res://src/ui/hangar.gd")
const Armory=preload("res://src/ui/armory.gd")
const Galaxy=preload("res://src/ui/galaxy.gd")
const BondsPage=preload("res://src/ui/bonds_page.gd")
const HUD=preload("res://src/ui/hud.gd")
const Feedback=preload("res://src/ui/feedback.gd")
const SettingsData=preload("res://src/game/settings.gd")
const SettingsPage=preload("res://src/ui/settings_page.gd")
const MODALS=["bonds","bond_detail","odds","chest","equipment","check_merge","skill","new_skill","confirm","info","pause","offline","bag_upgrade","galaxy_detail"]
const LOCKED=["chest","new_skill"]
const PARENTS={"odds":"shop","chest":"shop","new_skill":"hangar","equipment":"hangar","feed":"equipment","check_merge":"feed","skill":"hangar","confirm":"prestige","master":"prestige","spec":"master","bag_upgrade":"hangar","galaxy_detail":"galaxy"}
# Holding a weapon upgrade button starts repeating after this delay.
const HOLD_DELAY=0.35
const HOLD_REPEAT=0.11
var store=Store.new()
var save_path=Store.MAIN
var shop
var hangar
var armory
var galaxy
var hud
var bonds
var feedback
var settings
var settings_page
var settings_path=SettingsData.PATH
var autosave=0.0
var acc=0.0
var touches={}
var pinch_distance=0.0
var had_pinch=false
var tap_start=Vector2.ZERO
var drag_start=""
var dragging=false
var on_cards=false
var scrolling=false
var scroll_origin=0.0
var flick_velocity=0.0
var last_motion=0
var swept=[]
var first_frame=true
var hold_action=""
var hold_time=0.0
var hold_next=0.0
var hold_fired=false
var hold_buys=0
var perk_drag=false
var perk_scrolling=false
var perk_origin=0.0

func _ready():
	var args=OS.get_cmdline_user_args()
	testing="--test" in args or "--trial" in args
	if OS.has_feature("mobile"): Engine.max_fps=60
	setup_art()
	settings=SettingsData.new()
	settings.path=settings_path
	if not testing: settings.load_file()
	feedback=Feedback.new()
	feedback.setup(self)
	feedback.apply_settings(settings)
	settings_page=SettingsPage.new(self)
	now=int(Time.get_unix_time_from_system())
	if testing:
		if "--trial" in args and "--bonds" in args:
			sim.stage=6
			sim.slots=B.MAX_SLOTS
			sim.levels={8:10,0:10,11:10,3:1,13:1,10:1}
			sim.offers=[4,12,9]
			page="choose"
			sim.coins=100000000000
			sim.points=3800
		elif "--trial" in args and "--growth" in args:
			# Trial stars let players compare ordinary damage upgrades with permanent ones.
			sim.stage=3
			sim.levels={0:1,9:1}
			sim.points=100000
			sim.coins=10000
		elif "--trial" in args and "--sweeps" in args:
			sim.stage=5
			sim.levels={B.TIDE:1,B.CRESCENT:1}
			sim.points=100000
			sim.coins=20000000
		elif "--trial" in args and "--galaxies" in args:
			sim.stage=B.PRESTIGE_STAGE
			sim.gold_investments=4
			sim.coins=20000000
			sim.points=100000
			sim.mastery[B.GRENADE]=9
			sim.mastery[B.MISSILE]=9
			page="galaxy"
		sim.generate()
		if "--trial" in args:
			if not OS.has_feature("mobile") and not OS.has_feature("web"):
				DisplayServer.window_set_title("战机遨游  ·  试玩模式（不存档）")
			sim.gems=1500
		if sim.levels.is_empty(): sim.begin_run()
	else:
		store.path=save_path
		sim=store.load_state()
		sim.settle_offline(now)
		if sim.fresh_start:
			sim.begin_run()
			sim.fresh_start=false
	sim.daily.update_day(now)
	sim.sync_collection_goal()
	weapons_y=FOLDED_TOP if sim.weapons_folded else WEAPONS_TOP
	field_bottom=weapons_y if sim.skills_folded else weapons_y-SKILL_HEIGHT
	shop=Shop.new(self)
	hangar=Hangar.new(self)
	armory=Armory.new(self)
	galaxy=Galaxy.new(self)
	hud=HUD.new(self)
	bonds=BondsPage.new(self)
	if page=="choose": hud.reveal_card(sim.levels.size())
	if not sim.bag.reveal.is_empty(): page="chest"
	elif sim.skill_reward>=0: page="new_skill"; hangar.tab=1
	elif sim.levels.is_empty(): page="choose"
	elif sim.offline_time>=60: page="offline"
	if sim.starter>=0 and page=="game": toast("初始武器  ·  "+B.WEAPONS[sim.starter])
	apply_window_size()
	reset_camera()

# Window size follows the saved resolution preset. The logical canvas stays
# 480x900; when a preset cannot fit the screen it shrinks to the largest
# 480:900 window that does, so the window never opens out of view.
# Editor-embedded runs are sized by the editor Game bar instead; skip them.
func is_embedded_window()->bool:
	var window=get_window()
	return window!=null and window.is_embedded()

func apply_window_size():
	if testing or DisplayServer.get_name()=="headless" or is_embedded_window(): return
	# Mobile and web hosts own the surface size; resizing the window there is a no-op or disruptive.
	if OS.has_feature("mobile") or OS.has_feature("web"): return
	var usable=DisplayServer.screen_get_usable_rect()
	var index=clampi(settings.resolution,0,SettingsData.RESOLUTIONS.size()-1)
	var wanted=SettingsData.RESOLUTIONS[index]
	var target=Vector2i(1080,1920) if wanted==Vector2i.ZERO else wanted
	var size=target
	if size.x>usable.size.x or size.y>usable.size.y:
		var height=mini(target.y,floori(usable.size.y*0.94))
		var width=mini(mini(target.x,usable.size.x),roundi(height*480.0/900.0))
		height=mini(height,roundi(width*900.0/480.0))
		size=Vector2i(width,height)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(usable.position+Vector2i(usable.size-size)/2)

func reset_camera():
	trail.clear()
	star_scroll=sim.pilot*0.045
	zoom=manual_zoom
	follow_ship()

func follow_ship():
	cam=sim.pilot+Vector2.DOWN*38.0*sim.transfer_thrust()/zoom

func change_zoom(factor:float):
	if page!="game" or factor<=0: return
	var start=zoom if overview else manual_zoom
	overview=false
	manual_zoom=clampf(start*factor,0.05,1.85)

func persist():
	autosave=0
	sim.save_due=false
	if testing or not is_node_ready(): return
	save_error=not store.store(sim,int(Time.get_unix_time_from_system()))

func _notification(what):
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if is_node_ready(): persist()

func _process(dt):
	if feedback: 	feedback.update(dt)
	message_time-=dt
	bonds.remaining-=dt
	anim+=dt
	hud.advance_scroll(dt)
	if armory: armory.advance_scroll(dt)
	advance_hold(dt)
	var skill_height=move_toward(weapons_y-field_bottom,0.0 if sim.skills_folded else SKILL_HEIGHT,dt*SKILL_HEIGHT/0.16)
	weapons_y=move_toward(weapons_y,FOLDED_TOP if sim.weapons_folded else WEAPONS_TOP,dt*(FOLDED_TOP-WEAPONS_TOP)/0.16)
	field_bottom=weapons_y-skill_height
	now=int(Time.get_unix_time_from_system())
	sim.daily.update_day(now)
	sim.sync_collection_goal()
	if page not in ["pause","confirm","offline"] and not sim.levels.is_empty():
		var real_dt=minf(dt,0.2)
		sim.daily.step(real_dt)
		sim.advance_boost(real_dt)
		acc+=minf(dt,0.1)*feedback.time_scale()*sim.game_speed()
		var steps=0
		while acc>=1.0/60.0 and steps<8:
			steps+=1
			var previous=sim.pilot
			sim.tick(1.0/60.0)
			acc-=1.0/60.0
			if sim.origin_shift!=Vector2.ZERO:
				for j in trail.size(): trail[j]+=sim.origin_shift
				previous+=sim.origin_shift
			star_scroll+=(sim.pilot-previous)*(0.045+0.56*sim.transfer_thrust())
			trail.append(sim.pilot-Vector2.from_angle(sim.heading)*12)
			if trail.size()>45: trail.pop_front()
		if steps==8: acc=minf(acc,1.0/60.0)
		var fit=minf(240.0,(field_bottom-FIELD_TOP)*0.5)-18.0
		var far=clampf(fit/(sim.radius+sim.pilot.length()+24),0.05,0.42)
		zoom=lerpf(zoom,far if overview else manual_zoom,1.0-exp(-14*dt))
		follow_ship()
		autosave+=dt
	if feedback:
		feedback.drain(sim,page=="game")
		shake_offset=feedback.shake_offset
	if first_frame or sim.save_due or autosave>5:
		first_frame=false
		persist()
	queue_redraw()

func back():
	if page=="bond_detail":
		go(bonds.source)
		return
	if page in LOCKED or sim.levels.is_empty(): return
	go(PARENTS.get(page,"game"))

func act(action:String,repeat:bool=false):
	if action=="": return
	var cmd=action.split("/")
	var a=cmd[0]
	message_time=0 if not repeat else message_time
	var i=int(cmd[1]) if cmd.size()>1 else 0
	if sim.levels.is_empty() and a not in ["equip","reroll"]: return
	if page=="new_skill" and a=="back":
		sim.skill_reward=-1
		go("hangar")
		persist()
		return
	if (page=="chest" and a!="advance") or (page=="new_skill" and a!="receive"): return
	match a:
		"nav":
			go("galaxy" if i==3 else ["shop","hangar","game","","prestige"][i])
		"settings": go("settings")
		"resolution":
			settings.resolution=clampi(i,0,SettingsData.RESOLUTIONS.size()-1)
			apply_window_size()
			if not testing: settings.save_file()
		"supply": shop.tab=1; go("shop")
		"music_toggle":
			settings.music_on=not settings.music_on
			apply_audio_settings()
		"music_vol":
			settings.music_volume=clampi(i,0,100)
			apply_audio_settings()
		"sfx_toggle":
			settings.sfx_on=not settings.sfx_on
			apply_audio_settings()
		"sfx_vol":
			settings.sfx_volume=clampi(i,0,100)
			apply_audio_settings()
		"skills": hangar.tab=1; go("hangar")
		"fold_skills": sim.skills_folded=not sim.skills_folded
		"fold_weapons":
			sim.weapons_folded=not sim.weapons_folded
			hud.scroll_to(hud.card_scroll,true)
			hold_action=""
			buttons.clear()
		"back": back()
		"tasks": go("tasks")
		"info": hud.info_id=i; go("info")
		"bonds": bonds.index=0; go("bonds")
		"bond_detail": bonds.select(i,int(cmd[2]) if cmd.size()>2 else -1)
		"unlock_bond": bonds.unlock(i)
		"bond_page": bonds.index=clampi(bonds.index+i,0,bonds.page_count()-1)
		"cards": hud.scroll_to(hud.scroll_goal+i*HUD.CARD_STEP)
		"pause": go("pause")
		"overview": overview=not overview
		"energy": toast("每秒恢复 %.2f 点能量，装备可提高恢复速度"%sim.recharge())
		"activate":
			if sim.durations[i]>0: toast("该技能正在生效")
			elif not sim.activate(i): toast("需要 %d 点能量，在矿区释放"%roundi(sim.skill_cost(i)))
			else: toast(B.SKILLS[i]+" 已启动")
		_:
			if not shop.handle(a,i) and not hangar.handle(a,i) and not galaxy.handle(a,i): armory.handle(a,i)
	if sim.saved_gems>0:
		if a=="draw_skill" and message_time>0:
			toast(message+"  ·  免单 %d 钻石"%sim.saved_gems)
		else:
			toast("幸运儿触发，省下 %d 钻石"%sim.saved_gems)
		sim.saved_gems=0
	if feedback:
		feedback.drain(sim,page=="game")
		shake_offset=feedback.shake_offset
	if not repeat and a not in ["bonds","bond_detail","bond_page","overview","energy","info","cards","filter","material","dust","step","feedpage","invpage","part","shop_tab","hangar_tab","back","nav","tasks","resolution","music_toggle","music_vol","sfx_toggle","sfx_vol"]:
		persist()
	queue_redraw()

# Press-and-hold upgrades: after HOLD_DELAY a held buy/<id> card buys once,
# then repeats every HOLD_REPEAT while the pointer stays put and coins last.
func advance_hold(dt:float):
	if hold_action=="" or not dragging: return
	if page!="game" or not hold_action.begins_with("buy/"):
		hold_action=""
		return
	hold_time+=dt
	if hold_time<hold_next: return
	var id=int(hold_action.split("/")[1])
	if not sim.levels.has(id) or sim.coins<sim.price(id):
		hold_action=""
		return
	hold_fired=true
	hold_buys+=1
	hold_next=hold_time+HOLD_REPEAT
	act(hold_action,true)

func apply_audio_settings():
	if feedback: feedback.apply_settings(settings)
	if not testing: settings.save_file()

func begin_pointer(p):
	tap_start=p
	drag_start=hit_at(p)
	dragging=true
	hold_action=""
	hold_time=0.0
	hold_next=HOLD_DELAY
	hold_fired=false
	hold_buys=0
	perk_drag=page=="prestige" and p.y>=armory.PERK_TOP and p.y<armory.PERK_BOTTOM
	perk_scrolling=false
	if perk_drag: perk_origin=armory.perk_scroll
	on_cards=page=="game" and hud.cards_interactive() and HUD.CARD_BAND.has_point(p) and sim.slots>3
	scrolling=false
	if on_cards:
		scroll_origin=hud.card_scroll
		flick_velocity=0.0
		# A tap during a flick stops it without buying the card underneath.
		if absf(hud.scroll_goal-scroll_origin)>4.0: drag_start=""
		hud.scroll_to(scroll_origin,true)
	if page=="game" and drag_start.begins_with("buy/"): hold_action=drag_start
	swept=[]
	if page=="feed" and drag_start.begins_with("material/"):
		hangar.drag_add=int(drag_start.split("/")[1]) not in hangar.selected

func move_pointer(p,velocity_x:float=0.0):
	if not dragging or had_pinch: return
	if hold_action!="" and p.distance_to(tap_start)>10: hold_action=""
	if perk_drag and dragging and not had_pinch:
		var dy=p.y-tap_start.y
		if not perk_scrolling and absf(dy)>7 and absf(dy)>=absf(p.x-tap_start.x):
			perk_scrolling=true
			drag_start=""
		if perk_scrolling:
			armory.scroll_to(perk_origin-dy,true)
			return
	if on_cards:
		var d=p-tap_start
		if not scrolling and absf(d.x)>7 and absf(d.x)>absf(d.y): scrolling=true
		if scrolling:
			hud.scroll_to(scroll_origin-d.x,true)
			flick_velocity=clampf(-velocity_x,-3000.0,3000.0)
			last_motion=Time.get_ticks_msec()
		return
	if page=="feed" and drag_start.begins_with("material/") and p.distance_to(tap_start)>9:
		for action in [drag_start,hit_at(p)]:
			if action.begins_with("material/") and action not in swept:
				hangar.toggle(int(action.split("/")[1]),hangar.drag_add)
				swept.append(action)

func end_pointer(p):
	if not dragging: return
	dragging=false
	var held=hold_fired
	var scrolled=perk_scrolling
	hold_action=""
	hold_fired=false
	perk_drag=false
	perk_scrolling=false
	if held:
		persist()
		return
	if scrolled: return
	if had_pinch or not swept.is_empty(): return
	var d=p-tap_start
	if on_cards and (scrolling or absf(d.x)>7):
		hud.scroll_to(scroll_origin-d.x,true)
		if scrolling and Time.get_ticks_msec()-last_motion<80:
			hud.scroll_to(hud.card_scroll+flick_velocity/13.0)
		return
	if absf(d.x)>42 and absf(d.x)>absf(d.y):
		var direction=1 if d.x<0 else -1
		if page=="hangar" and hangar.tab==0: hangar.inventory_page+=direction
		elif page=="shop": shop.tab=1-shop.tab
		return
	if page=="spec" and absf(d.y)>45: act("step/6" if d.y<0 else "step/-6")
	elif d.length()<24 and hit_at(p)==drag_start: act(drag_start)

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE: act("pause" if page=="game" else "back")
		elif page=="game":
			if event.keycode==KEY_TAB: act("overview")
			if event.keycode==KEY_K: act("fold_skills")
			var j=0 if event.keycode==KEY_SPACE else event.keycode-KEY_1
			if j in range(sim.equipped.size()): act("activate/"+str(sim.equipped[j]))
		return
	if event is InputEventMagnifyGesture: change_zoom(event.factor)
	elif event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index]=event.position
			if touches.size()==1:
				had_pinch=false
				begin_pointer(event.position)
			elif touches.size()==2:
				had_pinch=true
				dragging=false
				pinch_distance=touches.values()[0].distance_to(touches.values()[1])
		else:
			touches.erase(event.index)
			if event.canceled: dragging=false
			elif touches.is_empty(): end_pointer(event.position)
	elif event is InputEventScreenDrag and touches.has(event.index):
		touches[event.index]=event.position
		if touches.size()==2:
			var d=touches.values()[0].distance_to(touches.values()[1])
			if pinch_distance>1: change_zoom(d/pinch_distance)
			pinch_distance=d
		else: move_pointer(event.position,event.velocity.x)
	elif event is InputEventMouseMotion and dragging: move_pointer(event.position,event.velocity.x)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: had_pinch=false; begin_pointer(event.position)
			else: end_pointer(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var dir=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if page=="spec": act("step/"+str(dir*2))
			elif page=="bonds": act("bond_page/"+str(dir))
			elif page=="prestige": armory.scroll_to(armory.perk_goal+dir*armory.PERK_ROW)
			elif page=="hangar": hangar.inventory_page+=dir
			elif page=="feed": hangar.feed_page+=dir
			elif page=="shop": shop.tab=clampi(shop.tab+dir,0,1)
			elif FIELD_TOP<=event.position.y and event.position.y<field_bottom: change_zoom(1.15 if dir<0 else 1/1.15)
			elif page=="game" and hud.cards_interactive() and WEAPONS_TOP<=event.position.y and event.position.y<829:
				hud.scroll_to(hud.scroll_goal+dir*HUD.CARD_STEP*event.factor)

func _draw():
	if not hud: return
	buttons.clear()
	var parent=PARENTS.get(page,"game") if page in MODALS else page
	match parent:
		"game","choose": hud.draw()
		"hangar": hangar.draw()
		"feed": hangar.feed()
		"shop": shop.draw()
		"galaxy": galaxy.draw()
		"tasks": shop.tasks()
		"prestige": armory.prestige()
		"master": armory.master()
		"spec": armory.spec()
		"settings": settings_page.draw()
	if parent!="feed": hud.navigation()
	if page in MODALS or page=="choose":
		buttons.clear()
		draw_rect(Rect2(0,0,480,900),Color("010609f0") if page=="choose" else Color("010609dc"))
		match page:
			"choose": armory.draft()
			"galaxy_detail": galaxy.detail()
			"confirm": armory.confirm()
			"odds": shop.odds()
			"chest": shop.opening()
			"equipment": hangar.equipment()
			"bag_upgrade": hangar.bag_upgrade()
			"check_merge": hangar.confirm()
			"skill","new_skill": hangar.skill_details(page=="new_skill")
			"info": hud.info()
			"bonds": bonds.draw()
			"bond_detail": bonds.detail()
			_: hud.dialog()
	bonds.banner()
	if message_time>0 or save_error:
		panel(36,14,408,44,Color("112e33"),6,CYAN)
		label("存档读写失败，原文件已保留" if save_error else message,240,42,15,WHITE,1,true)
