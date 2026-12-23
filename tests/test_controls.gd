extends SceneTree
var game

func _initialize():
	run.call_deferred()

func click(x:int,y:int):
	await process_frame
	await process_frame
	var e=InputEventMouseButton.new()
	e.pressed=true
	e.position=Vector2(x,y)
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func run():
	var project=load("res://main.tscn")
	var path="user://test_"+str(Time.get_ticks_usec())+".dat"
	game=project.instantiate()
	game.save_path=path
	root.add_child(game)
	assert(game.page=="game" and game.sim.levels.size()==1 and game.sim.offers.is_empty() and game.sim.starter in game.sim.levels)
	assert(game.message.contains("初始武器"))
	var first=game.sim.starter
	game.set_process(false)
	game.sim.coins=499
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(game.hit_at(Vector2(229,740))=="")
	await click(229,740)
	assert(game.page=="game" and game.sim.levels.size()==1)
	game.set_process(true)
	game.sim.coins=2000
	await click(72,780)
	assert(game.sim.levels[first]==2)
	await click(229,740)
	assert(game.page=="choose" and game.sim.offers.size()==3)
	var offers=game.sim.offers.duplicate()
	await click(240,850)
	assert(game.page=="game" and game.sim.offers==offers)
	await click(229,740)
	assert(game.page=="choose" and game.sim.offers==offers)
	await click(86,642)
	assert(game.sim.levels.size()==2 and game.page=="game")
	await check_card_scroll()
	assert(game.hit_at(Vector2(387,154))=="")
	await click(441,153)
	assert(game.overview)
	var before=game.manual_zoom
	await click(441,153)
	for j in 2:
		var press=InputEventScreenTouch.new()
		press.index=j
		press.position=Vector2(120+120*j,300)
		press.pressed=true
		root.push_input(press,true)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=Vector2(320,300)
	root.push_input(drag,true)
	for j in 2:
		var lift=InputEventScreenTouch.new()
		lift.index=j
		lift.pressed=false
		root.push_input(lift,true)
	await process_frame
	assert(game.manual_zoom>before and game.world(game.sim.pilot)==Vector2(240,352))
	await click(440,32)
	assert(game.page=="pause")
	await click(240,385)
	assert(game.page=="pause")
	# Tapping the dimmed navigation area resumes without opening the shop.
	var touch=InputEventScreenTouch.new()
	touch.position=Vector2(45,858)
	touch.pressed=true
	root.push_input(touch,true)
	touch.pressed=false
	root.push_input(touch,true)
	assert(game.page=="game")
	await click(440,32)
	await click(286,597)
	assert(game.page=="game")
	game.sim.energy=100.0
	await process_frame
	await process_frame
	assert(game.hit_at(Vector2(110,600))=="activate/0")
	await click(239,660)
	assert(game.sim.skills_folded)
	for k in 12: game._process(1.0/60)
	await process_frame
	await process_frame
	assert(game.field_bottom==640 and game.world(game.sim.pilot)==Vector2(240,382))
	assert(game.hit_at(Vector2(110,600))=="")
	assert(game.hit_at(Vector2(70,780)).begins_with("buy/"))
	await click(239,660)
	for k in 12: game._process(1.0/60)
	assert(game.field_bottom==580)
	await click(406,660)
	for k in 12: game._process(1.0/60)
	assert(game.sim.weapons_folded and game.field_bottom==729)
	await click(110,750)
	assert(game.sim.boost>0)
	await click(239,809)
	for k in 12: game._process(1.0/60)
	assert(game.sim.skills_folded and game.field_bottom==789)
	await click(70,780)
	assert(game.hit_at(Vector2(70,780))=="" and game.page=="game")
	await click(45,858)
	assert(game.page=="shop")
	await click(237,220)
	assert(game.page=="odds")
	await click(240,450)
	assert(game.page=="odds")
	game.begin_pointer(Vector2(240,185))
	game.end_pointer(Vector2(240,205))
	assert(game.page=="odds")
	await click(139,853)
	assert(game.page=="shop")
	await click(237,220)
	await click(433,241)
	await click(358,221)
	assert(game.page=="chest")
	for _k in 3:
		game.anim=1
		await click(249,710)
	assert(game.page=="shop" and game.sim.bag.items.size()==2)
	game.sim.supplies=[0,0,0]
	await click(139,853)
	assert(game.page=="hangar")
	game.hangar.part=0
	var bag=game.sim.bag
	game.sim.gems=50
	await click(225,164)
	assert(game.page=="bag_upgrade")
	await click(100,583)
	assert(game.page=="hangar" and bag.capacity==300 and game.sim.gems==50)
	await click(225,164)
	await click(325,583)
	assert(game.page=="hangar" and bag.capacity==310 and game.sim.gems==0)
	await click(225,164)
	await click(325,583)
	assert(game.page=="bag_upgrade" and bag.capacity==310 and game.sim.gems==0)
	await click(100,583)
	assert(bag.active_hull()==bag.DEFAULT_HULL and bag.worn[0]==-1)
	var alternate=bag.add(0,2,1)
	bag.wear(alternate)
	assert(bag.active_hull()==bag.items[alternate])
	bag.wear(alternate)
	assert(bag.active_hull()==bag.DEFAULT_HULL and bag.gold_percent==0)
	var target_id=bag.add(0,0,4)
	for i in 4: bag.add(0,i,0)
	await click(70,312)
	assert(game.page=="equipment" and game.hangar.item==target_id)
	await click(342,706)
	assert(game.page=="feed")
	await process_frame
	await process_frame
	var click_event=InputEventMouseButton.new()
	click_event.button_index=MOUSE_BUTTON_LEFT
	click_event.position=Vector2(82,403)
	click_event.pressed=true
	root.push_input(click_event,true)
	for x in [233,391]:
		var motion=InputEventMouseMotion.new()
		motion.position=Vector2(x,400)
		root.push_input(motion,true)
	click_event.pressed=false
	click_event.position=Vector2(391,400)
	root.push_input(click_event,true)
	assert(game.hangar.selected.size()==3)
	await click(225,839)
	if game.page=="check_merge": await click(326,533)
	assert(game.page=="equipment")
	await click(132,702)
	assert(target_id in bag.worn and bag.active_hull()==bag.items[target_id])
	await click(360,110)
	# Leave one eligible skill to exercise the real draw button deterministically.
	game.sim.counts.fill(game.sim.B.THRESHOLDS[-1])
	game.sim.counts[1]=0
	game.sim.supplies=[0,0,0]
	game.sim.gems=100
	await click(240,320)
	assert(game.page=="new_skill" and game.sim.skill_reward==1 and game.sim.gems==0)
	await click(240,680)
	assert(game.page=="skill")
	await click(240,810)
	game.sim.supplies[0]=2
	await click(240,320)
	assert(game.page=="hangar" and game.sim.skill_reward==-1 and game.sim.counts[1]==2)
	assert(game.message.contains("共鸣") and game.message.contains("可升级"))
	assert(game.sim.skill_level(1)==1 and game.sim.skill_strength(1)==3.0)
	await click(306,441)
	assert(game.page=="skill" and game.hangar.current_skill==1)
	await click(330,673)
	assert(game.sim.skill_level(1)==2 and game.sim.skill_strength(1)==3.5)
	await click(330,673)
	assert(game.sim.skill_level(1)==2 and game.sim.supplies[0]==1)
	await click(240,810)
	await click(240,320)
	assert(game.page=="hangar" and game.hangar.tab==1 and game.sim.supplies[0]==0)
	assert(game.message.contains("共鸣") and game.message.contains("3/4") and game.message_time>0)
	game._process(2.0)
	assert(game.message_time<=0 and game.page=="hangar")
	await check_weapon_pages()
	game.persist()
	assert(not game.save_error)
	var packed=game.sim.pack()
	game.free()
	game=project.instantiate()
	game.save_path=path
	root.add_child(game)
	assert(game.page=="game" and game.sim.skill_reward==-1 and game.sim.counts[1]==3)
	assert(game.sim.skill_level(1)==2 and game.sim.skills_folded and game.sim.weapons_folded and game.field_bottom==789)
	assert(game.sim.bag.pack()==packed.inventory and game.sim.counts==packed.counts)
	assert(game.sim.bag.capacity==310)
	assert(game.sim.bag.active_hull().id==target_id)
	assert(game.sim.coins==packed.coins and game.sim.levels==packed.levels and game.sim.map==packed.map)
	await click(403,810)
	for k in 12: game._process(1.0/60)
	assert(game.sim.skills_folded and not game.sim.weapons_folded and game.field_bottom==640)
	await check_hold_upgrade()
	game.free()
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Controls and disk save PASS")
	quit()

func check_hold_upgrade():
	var s=game.sim
	game.go("game")
	game.set_process(false)
	s.slots=3
	s.levels={0:1}
	s.coins=1000000
	s.skills_folded=false
	game.field_bottom=game.WEAPONS_TOP-game.SKILL_HEIGHT
	game.reset_camera()
	game.hud.scroll_to(0,true)
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(game.hit_at(Vector2(70,790))=="buy/0")
	# A short press still buys exactly one level on release.
	game.begin_pointer(Vector2(70,790))
	game.end_pointer(Vector2(70,790))
	assert(s.levels[0]==2 and game.hold_buys==0)
	# Holding buys repeatedly after the delay and adds no extra release click.
	game.begin_pointer(Vector2(70,790))
	for k in 20: game.advance_hold(1.0/60)
	assert(s.levels[0]==2 and game.hold_action=="buy/0")
	for k in 40: game.advance_hold(1.0/60)
	assert(game.hold_buys>=4 and game.hold_buys<=7 and s.levels[0]==2+game.hold_buys and game.hold_fired)
	var held_to=s.levels[0]
	game.end_pointer(Vector2(70,790))
	assert(s.levels[0]==held_to)
	# Moving off the button cancels the hold without buying.
	game.begin_pointer(Vector2(70,790))
	game.move_pointer(Vector2(70,680))
	for k in 60: game.advance_hold(1.0/60)
	assert(game.hold_action=="" and s.levels[0]==held_to)
	game.end_pointer(Vector2(70,680))
	assert(s.levels[0]==held_to)
	# Repeats stop as soon as coins cannot pay the next level.
	s.levels={0:1}
	s.coins=25
	assert(s.price(0)==10)
	game.begin_pointer(Vector2(70,790))
	for k in 120: game.advance_hold(1.0/60)
	assert(s.levels[0]==3 and s.coins==3 and game.hold_action=="")
	game.end_pointer(Vector2(70,790))
	assert(s.levels[0]==3 and s.coins==3)
	game.set_process(true)
	print("Weapon press-and-hold upgrades PASS")

func check_weapon_pages():
	var s=game.sim
	game.set_process(false)
	s.points=49
	game.act("spec/3")
	await click(365,174)
	assert(game.hit_at(Vector2(365,174))=="train/0" and s.mastery[3]==0 and s.points==49)
	s.points=10000
	await click(365,174)
	assert(s.mastery[3]==1 and s.points==9950 and game.armory.offset==0)
	game.act("train/0")
	game.act("train/2")
	await click(365,370)
	assert(game.hit_at(Vector2(365,174))=="" and game.hit_at(Vector2(365,272))=="train/1")
	assert(s.mastery[3]==1 and s.points==9950)
	await click(365,272)
	assert(s.mastery[3]==2 and s.points==9886)
	await click(398,763)
	await click(365,174)
	assert(game.armory.offset==6 and s.mastery[3]==2 and game.hit_at(Vector2(365,174))=="")
	await click(76,763)
	for j in range(2,6): await click(365,174+j*98)
	assert(s.mastery[3]==6 and game.armory.offset==0)
	await click(398,763)
	await click(365,174)
	assert(s.mastery[3]==7 and game.armory.offset==6)
	game.act("back")
	game.act("spec/3")
	assert(game.armory.offset==6)
	game.act("spec/11")
	await click(365,174)
	assert(s.feature(11)==2 and s.holo_range()==64)
	await click(365,272)
	assert(s.feature(11)==2 and s.holo_range()==88)
	s.mastery[11]=18
	game.act("spec/11")
	s.points=100000
	await click(365,174)
	await click(365,272)
	await click(365,370)
	assert(s.mastery[11]==20 and game.armory.offset==18)
	assert(game.hit_at(Vector2(398,763))=="" and game.hit_at(Vector2(365,272))=="")
	print("Sequential upgrades, fixed pages, star costs and partial final page PASS")

func check_card_scroll():
	game.set_process(false)
	var levels=game.sim.levels
	var coins=game.sim.coins
	game.sim.slots=6
	game.sim.levels={0:1,1:1,2:1,3:1,4:1,5:1}
	var hud=game.hud
	game.queue_redraw()
	await process_frame
	await process_frame
	var button=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=true
	button.position=Vector2(225,750)
	root.push_input(button,true)
	var motion=InputEventMouseMotion.new()
	motion.position=Vector2(162,750)
	root.push_input(motion,true)
	assert(hud.card_scroll==63)
	button.position=motion.position
	button.pressed=false
	root.push_input(button,true)
	hud.advance_scroll(1.0)
	assert(hud.card_scroll==63 and game.sim.coins==coins)
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(game.hit_at(Vector2(114,740))=="buy/1")
	await click(227,699)
	assert(game.page=="info" and hud.info_id==1)
	game.act("back")
	var touch=InputEventScreenTouch.new()
	touch.pressed=true
	touch.position=Vector2(240,730)
	root.push_input(touch,true)
	var drag=InputEventScreenDrag.new()
	drag.position=Vector2(110,730)
	drag.velocity=Vector2(-850,0)
	root.push_input(drag,true)
	touch.position=drag.position
	touch.pressed=false
	root.push_input(touch,true)
	assert(hud.card_scroll==193)
	hud.advance_scroll(0.02)
	assert(hud.card_scroll>193 and hud.card_scroll<hud.scroll_goal)
	for j in 4: game.act("cards/1")
	hud.advance_scroll(1.0)
	assert(hud.card_scroll==462)
	button.button_index=MOUSE_BUTTON_WHEEL_UP
	button.pressed=true
	button.factor=0.5
	root.push_input(button,true)
	hud.advance_scroll(1.0)
	assert(hud.card_scroll==385)
	game.begin_pointer(Vector2(50,735))
	game.move_pointer(Vector2(460,735))
	game.end_pointer(Vector2(460,735))
	assert(hud.card_scroll==0 and game.sim.coins==coins)
	game.begin_pointer(Vector2(70,740))
	game.move_pointer(Vector2(50,740))
	game.end_pointer(Vector2(70,740))
	assert(game.sim.coins==coins and game.sim.levels[0]==1)
	game.sim.slots=3
	game.sim.levels=levels
	# Main loop runs the simulation at 2x while the shop boost is active.
	game.set_process(false)
	game.acc=0.0
	var elapsed_before=game.sim.elapsed
	game.sim.speed_boost=300.0
	for k in 30: game._process(1.0/60)
	assert(absf(game.sim.elapsed-elapsed_before-1.0)<0.08 and game.sim.speed_boost<300.0 and game.sim.speed_boost>299.0)
	game.acc=0.0
	game.sim.speed_boost=0.0
	elapsed_before=game.sim.elapsed
	for k in 30: game._process(1.0/60)
	assert(absf(game.sim.elapsed-elapsed_before-0.5)<0.08)
	game.sim.speed_boost=0.0
	game.set_process(true)
	print("Weapon strip drag, flick, bounds and click regions PASS")
