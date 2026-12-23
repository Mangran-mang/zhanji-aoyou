extends SceneTree
var game
var s

func _initialize(): run.call_deferred()

func finish_ui():
	game.feedback.set_music_enabled(false)
	game.feedback.set_sfx_enabled(false)
	# Let the audio mixer release its last voices before the screenshot process exits.
	await create_timer(0.12).timeout
	game.free()
	quit()

func run():
	game=load("res://main.tscn").instantiate()
	assert("--test" in OS.get_cmdline_user_args())
	root.add_child(game)
	assert(game.feedback and game.feedback.ready and game.feedback.sounds.has("w0") and game.feedback.sounds.has("diamond"))
	assert(game.feedback.players.size()==game.feedback.MAX_VOICES and game.feedback.music_player!=null)
	assert(game.settings and game.settings.music_on and game.settings.music_volume==50 and game.settings.sfx_on and game.settings.sfx_volume==100)
	game.set_process(false)
	s=game.sim
	if "--bonds" in OS.get_cmdline_user_args():
		assert(s.points==3800 and s.unlocked_bonds==[s.Bonds.ROTORS])
		assert(game.testing and s.offers==[4,12,9] and s.slots==7 and game.page=="choose")
		game.act("back")
		await snap("bonds_trial")
		assert(game.hit_at(Vector2(39,299))=="bonds")
		game.act("bonds")
		await snap("bonds")
		assert(game.hit_at(Vector2(10,300))=="back")
		game.act(game.hit_at(Vector2(205,192)))
		assert(game.page=="bond_detail")
		await snap("bond_detail")
		assert(game.bonds.selected==s.Bonds.DISASTER and not s.bonded(s.Bonds.DISASTER))
		assert(game.hit_at(Vector2(318,674))=="unlock_bond/1")
		game.act("unlock_bond/6")
		assert(s.points==3800)
		game.act(game.hit_at(Vector2(318,674)))
		assert(s.bonded(s.Bonds.DISASTER) and s.points==3000)
		game.act("unlock_bond/1")
		assert(s.points==3000)
		await snap("bond_owned")
		game.act("back")
		assert(game.page=="bonds")
		game.act("bond_page/1")
		game.act("bond_page/1")
		await snap("bonds_last")
		assert(game.bonds.index==2)
		game.act("back")
		game.act("choose")
		await snap("bond_draft")
		var action=game.hit_at(Vector2(89,555))
		assert(action.begins_with("bond_detail/"))
		var before=s.coins
		game.act(action)
		await snap("bond_preview")
		assert(not s.bond_unlocked(0) and s.points==3000)
		s.points=299
		await snap("bond_poor")
		assert(game.hit_at(Vector2(318,674))=="")
		game.act("unlock_bond/0")
		assert(s.points==299 and not s.bond_unlocked(0))
		s.points=3000
		await snap("bond_preview")
		game.act(game.hit_at(Vector2(318,674)))
		assert(s.bond_unlocked(0) and not s.bonded(0) and s.points==2700)
		game.act("back")
		await snap("bond_mixed")
		game.act(game.hit_at(Vector2(89,591)))
		await snap("bond_legion")
		game.act(game.hit_at(Vector2(318,674)))
		assert(s.points==1900 and s.bonded(s.Bonds.LEGION) and not s.bonded(s.Bonds.LEGION,3))
		game.act("back")
		assert(game.page=="choose" and s.offers==[4,12,9] and s.coins==before)
		await snap("bond_draft")
		game.act(game.hit_at(Vector2(89,642)))
		assert(game.page=="game" and game.bonds.notice.size()==2 and s.bonded(s.Bonds.LEGION,3))
		for k in 35: game._process(1.0/60)
		await snap("bond_activated",true)
		for k in 98: game._process(1.0/60)
		assert(game.bonds.remaining<=0 and not s.wing.is_empty())
		await snap("bond_flight")
		game.act("bonds")
		await snap("bonds_active")
		print("Bonds trial PASS")
		await finish_ui()
		return
	if "--galaxies" in OS.get_cmdline_user_args():
		assert(game.testing and game.page=="galaxy" and s.gold_investments==4)
		await snap("galaxy_trial")
		game.act("galaxy_detail/1")
		game.act("invest/1")
		assert(s.galaxy_unlocked(1) and not s.galaxy_unlocked(2) and s.coins==10000000)
		game.act("galaxy_detail/2")
		for i in 10: game.act("invest/2")
		assert(s.galaxy_unlocked(3) and s.gems==500)
		game.act("galaxy_detail/3")
		await snap("galaxy_trial_lava")
		game.act("travel/3")
		game.act("nav/4")
		game.act("confirm")
		game.act("restart/0")
		assert(s.galaxy_kind==3 and s.starter in s.B.GALAXY_WEAPONS[3] and s.points==100030)
		print("Galaxy trial PASS")
		await finish_ui()
		return
	if "--sweeps" in OS.get_cmdline_user_args():
		assert(game.testing and game.page=="game" and s.stage==5 and s.levels=={6:1,7:1})
		assert(s.coins==20000000 and s.gems==1500 and s.offers.is_empty())
		await snap("sweep_trial")
		for i in [6,7]:
			for j in 4: game.act("buy/"+str(i))
			assert(s.levels[i]==5 and game.message_time<=0 and s.feature_rank(i)==0)
			game.act("info/"+str(i))
			await snap("sweep_base_"+str(i))
			game.act("spec/"+str(i))
			await snap("sweep_spec_"+str(i))
			var before=s.points
			game.act("train/0")
			assert(s.feature_rank(i)==1 and s.points==before-s.B.spec_cost(i,0))
			game.act("nav/2")
		s.intro=0
		for j in 13: game._process(1.0/60)
		assert(s.sweeps.waves.size()==2)
		await snap("sweep_out")
		for j in 20: game._process(1.0/60)
		await snap("sweep_back")
		for j in 24: game._process(1.0/60)
		assert(s.sweeps.waves.is_empty() and s.combat_log.has(6) and s.combat_log.has(7))
		for i in [6,7]:
			game.act("info/"+str(i))
			await snap("sweep_info_"+str(i))
			assert(game.hit_at(Vector2(240,829))=="spec/"+str(i))
			game.act("back")
		for i in [6,7]:
			for j in 44: game.act("buy/"+str(i))
			assert(s.levels[i]==49)
		game.act("info/7")
		await snap("sweep_late")
		game.act("back")
		for i in [6,7]:
			game.act("buy/"+str(i))
			assert(s.levels[i]==50 and s.feature_rank(i)==1)
		print("Sweep trial PASS")
		await finish_ui()
		return
	if "--growth" in OS.get_cmdline_user_args():
		assert(game.testing and game.page=="game" and s.stage==3 and s.levels=={0:1,9:1})
		assert(s.coins==10000 and s.gems==1500 and s.offers.is_empty())
		await snap("growth_trial")
		for i in [0,9]:
			for j in 4: game.act("buy/"+str(i))
			assert(s.levels[i]==5 and s.feature_rank(i)==0 and game.message_time<=0)
			game.act("info/"+str(i))
			await snap("base_"+str(i))
			game.act("spec/"+str(i))
			await snap("permanent_"+str(i))
			game.act("train/0")
			assert(s.feature_rank(i)==1)
			game.act("nav/2")
		assert(s.feature(0)==2 and s.saw_radius()==24)
		for j in 120: game._process(1.0/60)
		assert(game.message_time<=0 and s.combat_log.has(0) and s.map.size()<s.total)
		print("Growth trial PASS")
		await finish_ui()
		return
	if "--record-blade" in OS.get_cmdline_user_args():
		await record_blade()
		await finish_ui()
		return
	if "--record-flight" in OS.get_cmdline_user_args():
		await record_flight()
		await finish_ui()
		return
	if "--record-transfer" in OS.get_cmdline_user_args():
		await transfer(true)
		await finish_ui()
		return
	s.gems=1500
	assert(game.page=="game" and s.levels.size()==1 and s.offers.is_empty() and s.starter in s.levels)
	assert(game.message.contains("初始武器"))
	await snap("start")
	s.coins=499
	await snap("locked")
	assert(game.hit_at(Vector2(229,740))=="")
	s.coins=500
	await snap("unlocked")
	assert(game.hit_at(Vector2(229,740))=="choose" and game.hit_at(Vector2(390,740))=="")
	game.act("choose")
	assert(game.page=="choose" and s.offers.size()==3)
	await snap("draft")
	game.act("reroll")
	await snap("rerolled")
	game.act("equip/"+str(s.offers[0]))
	assert(game.page=="game" and s.levels.size()==2 and s.offers.is_empty() and game.message_time>0)
	s.levels={9:1}
	s.coins=0
	for j in 380: game._process(1.0/60)
	await snap("saw")
	s.levels={0:10,3:10,4:10}
	s.coins=323510
	await snap("weapon_costs")
	for i in [0,3]:
		game.act("info/"+str(i))
		await snap("weapon_info_"+str(i))
		game.act("back")
	s.levels={9:1}
	s.coins=s.earned
	game.act("nav/0")
	await snap("shop")
	# Shop 2x speed card: 50 diamonds for 5 minutes, stackable, refused when short.
	var shop_wallet=s.gems
	s.gems=160
	game.act("shop_tab/1")
	game.act("shop_tab/0")
	assert(game.hit_at(Vector2(380,724))=="speed_up")
	game.act("speed_up")
	assert(is_equal_approx(s.speed_boost,300.0) and s.gems==110 and s.game_speed()==2.0 and game.message.contains("2 倍速"))
	await snap("shop_boost")
	game.act("speed_up")
	assert(is_equal_approx(s.speed_boost,600.0) and s.gems==60)
	s.gems=49
	game.act("speed_up")
	assert(s.gems==49 and is_equal_approx(s.speed_boost,600.0) and game.message.contains("钻石不足"))
	s.gems=shop_wallet
	s.speed_boost=0.0
	game.message_time=0.0
	game.act("odds/2")
	await snap("odds")
	assert(game.decimal(s.B.PROBS[2][5])=="0.1")
	game.act("back")
	game.act("box/2")
	assert(s.bag.reveal.size()==6)
	await snap("closed")
	assert(game.hit_at(Vector2(240,845))=="advance")
	game.act("advance")
	await snap("open")
	for i in 6:
		game.anim=1
		game.act("advance")
	await snap("backshop")
	game.act("shop_tab/1")
	await snap("daily")
	game.act("nav/1")
	for k in 12: s.bag.add(0,k%6,k%5)
	s.bag.wear(8)
	await snap("inventory")
	assert(game.hit_at(Vector2(240,782))=="" and s.bag.worn[0]==8)
	game.act("item/7")
	await snap("detail")
	game.act("feed")
	game.act("filter/-1")
	await snap("feed")
	game.act("merge")
	await snap("check")
	var materials=game.hangar.selected.duplicate()
	game.begin_pointer(Vector2(240,840))
	game.end_pointer(Vector2(240,840))
	assert(game.page=="feed" and game.hangar.selected==materials and s.bag.items[7].level==1)
	game.act("merge")
	game.act("commit")
	assert(s.bag.items[7].level>1)
	game.act("back")
	game.act("hangar_tab/1")
	await snap("skills_starter")
	assert(game.hit_at(Vector2(51,443))=="skill_info/0")
	assert(game.hit_at(Vector2(51,525))=="")
	game.act("skill_info/8")
	assert(game.page=="hangar")
	s.counts[0]=s.B.THRESHOLDS[-1]
	game.act("draw_skill")
	assert(game.page=="new_skill" and s.counts[s.skill_reward]==1)
	await snap("newskill")
	game.act("receive")
	game.act("back")
	# Repeated skills never open a modal, even on a free draw or at max level.
	s.counts.fill(s.B.THRESHOLDS[-1])
	s.counts[0]=3
	s.skill_upgrades[0]=1
	s.supplies[0]=0
	s.bonus[s.B.LUCKY-1]=99
	var gems_before=s.gems
	game.act("draw_skill")
	assert(game.page=="hangar" and game.message.contains("推进器") and game.message.contains("可升级"))
	assert(game.message.contains("免单") and s.gems==gems_before and s.saved_gems==0)
	assert(s.skill_level(0)==2 and s.skill_strength(0)==55)
	game.act("skill_info/0")
	await snap("skill_upgrade")
	assert(game.hit_at(Vector2(330,675))=="upgrade_skill")
	game.act("upgrade_skill")
	assert(s.skill_level(0)==3 and s.skill_strength(0)==60 and s.counts[0]==4)
	await snap("skill_upgraded")
	assert(game.hit_at(Vector2(330,675))=="")
	game.act("back")
	s.bonus[s.B.LUCKY-1]=0
	s.counts[0]=s.B.THRESHOLDS[-1]-1
	game.act("draw_skill")
	assert(game.page=="hangar" and game.message.contains("可升级") and s.skill_reward==-1)
	assert(s.collection_full() and s.gems==gems_before-s.B.SKILL_PRICE and s.skill_level(0)==3)
	s.counts=[1,1,3,6,8,11,46,1,2]
	s.skill_upgrades=[0,0,1,1,2,4,9,0,0]
	s.equipped=[0,1,2,6,7,8]
	await snap("skills")
	assert(game.hit_at(Vector2(45,770))=="skill_info/8")
	game.act("skill_info/8")
	await snap("meteor_info")
	game.act("back")
	game.act("skill_info/1")
	await snap("skill")
	game.act("back")
	game.act("nav/2")
	s.levels={0:9,1:4,8:2,9:4}
	s.slots=4
	s.energy=s.capacity()
	s.coins=8442
	s.points=37
	game.act("activate/1")
	for j in 395: game._process(1.0/60)
	await snap("game")
	game.act("fold_skills")
	for j in 12: game._process(1.0/60)
	await snap("folded")
	assert(game.hit_at(Vector2(138,660))=="cards/1" and game.hit_at(Vector2(414,660))=="fold_weapons")
	game.act("fold_weapons")
	for j in 12: game._process(1.0/60)
	await snap("both_folded")
	assert(game.field_bottom==789 and game.hit_at(Vector2(80,780))=="")
	assert(game.hit_at(Vector2(406,810))=="fold_weapons" and game.hit_at(Vector2(240,810))=="fold_skills")
	game.act("fold_skills")
	for j in 12: game._process(1.0/60)
	await snap("weapons_folded")
	assert(game.field_bottom==729 and game.hit_at(Vector2(110,750))=="activate/0")
	game.act("fold_weapons")
	for j in 12: game._process(1.0/60)
	game.act("info/0")
	await snap("info")
	game.act("back")
	game.act("tasks")
	await snap("tasks")
	assert(game.hit_at(Vector2(356,243))=="collect/0")
	assert(game.hit_at(Vector2(380,102))=="")
	s.stage=3
	s.earned=23000
	s.bonus=[1,1,1,1,0,0,0,0,0,0]
	s.generate()
	game.reset_camera()
	game.act("nav/4")
	await snap("prestige_locked")
	assert(game.hit_at(Vector2(372,135))=="")
	game.act("confirm")
	assert(game.page=="prestige" and s.daily.ready(40))
	s.stage=4
	s.generate()
	game.reset_camera()
	await snap("prestige")
	assert(game.hit_at(Vector2(388,298))=="master")
	assert(game.hit_at(Vector2(385,770))=="perk/5")
	assert(game.hit_at(Vector2(372,135))=="confirm")
	game.act("master")
	await snap("master")
	assert(game.hit_at(Vector2(345,760))=="spec/13")
	game.act("spec/1")
	await snap("blade_spec")
	game.act("back")
	game.act("spec/8")
	await snap("spec")
	game.act("back")
	game.act("back")
	game.act("confirm")
	await snap("confirm")
	game.begin_pointer(Vector2(240,810))
	game.end_pointer(Vector2(240,810))
	assert(game.page=="prestige" and s.stage==4 and s.points==37)
	game.act("confirm")
	game.act("restart/1")
	assert(s.points==97 and s.stage==1 and game.page=="game" and s.levels.size()==1 and s.starter in s.levels)
	# The free daily double is spent; the same popup now offers a 200-diamond double.
	var wallet=s.gems
	s.stage=4
	s.generate()
	game.reset_camera()
	game.act("nav/4")
	game.act("confirm")
	assert(game.page=="confirm" and not s.daily.ready(40))
	s.gems=199
	await snap("confirm_paid_poor")
	assert(game.hit_at(Vector2(344,688))=="")
	s.gems=250
	await snap("confirm_paid")
	assert(game.hit_at(Vector2(344,688))=="restart/2")
	game.act("restart/2")
	assert(s.points==157 and s.gems==50 and s.stage==1 and game.page=="game" and not s.daily.ready(40))
	s.gems=wallet
	await transfer(false)
	await weapon_previews()
	await diamond_preview()
	await new_effects()
	await expansion_previews()
	await galaxy_and_perk_previews()
	for j in 299: s.bag.add(j%3,0,0)
	game.act("nav/0")
	game.act("shop_tab/0")
	await snap("bag_limit")
	game.act("box/0")
	assert(game.page=="shop" and game.message.contains("腾出 1 格") and s.bag.items.size()==299)
	assert(game.hit_at(Vector2(228,797))=="bag_upgrade")
	game.act("bag_upgrade")
	assert(game.page=="bag_upgrade" and game.hangar.tab==0)
	game.act("back")
	assert(game.hangar.bag.items.size()==299)
	await snap("bag_near_limit")
	game.act("bag_upgrade")
	await snap("bag_upgrade")
	game.act("expand_bag")
	await snap("bag_expanded")
	assert(s.bag.capacity==310 and game.page=="hangar")
	s.bag.capacity=600
	await snap("bag_max")
	assert(game.hit_at(Vector2(220,162))=="")
	await affix_previews()
	await growth_previews()
	await new_spec_previews()
	await extra_spec_previews()
	await settings_previews()
	await lod_preview()
	print("UI PASS")
	await finish_ui()

func growth_previews():
	game.go("game")
	game.hud.scroll_to(0,true)
	s.levels={0:4,9:9,3:24}
	s.slots=3
	s.stage=5
	s.generate()
	s.mastery.fill(0)
	s.bonus.fill(0)
	s.durations.fill(0)
	s.coins=20000
	s.intro=0
	game.reset_camera()
	s.acquire()
	await snap("growth_ready")
	assert(game.hit_at(Vector2(80,788))=="buy/0")
	var before=s.elapsed
	game.act("buy/0")
	assert(s.levels[0]==5 and s.feature(0)==1 and game.message_time<=0)
	game._process(1.0/60)
	assert(game.page=="game" and s.elapsed>before)
	await snap("growth_split",true)
	game.act("buy/0")
	assert(s.levels[0]==6 and s.feature(0)==1 and game.message_time<=0)
	game.act("info/0")
	await snap("growth_route")
	assert(game.hit_at(Vector2(80,788))=="" and game.hit_at(Vector2(240,829))=="spec/0")
	game.act("back")
	game.act("buy/9")
	assert(s.levels[9]==10 and s.saw_radius()==18 and game.message_time>0 and game.message.contains("伤害翻倍"))
	await snap("growth_saw",true)
	game._process(0.1)
	game.act("buy/3")
	assert(s.levels[3]==24 and game.message.contains("金币不足"))
	s.levels={0:49,9:25,3:50}
	s.coins=s.price(0)
	await snap("growth_late")
	game.act("buy/0")
	assert(s.levels[0]==50 and s.feature(0)==1 and game.message_time>0 and game.message.contains("伤害翻倍"))
	assert(game.feedback.slow_time>0.0 and game.feedback.trauma>0.0 and game.shake_offset.length()>0.0)
	game.act("info/0")
	await snap("growth_complete")

func new_spec_previews():
	game.go("game")
	s.slots=3
	s.points=100000
	s.mastery[10]=26
	game.act("spec/10")
	await snap("spec_collapse_move")
	assert(game.page=="spec" and game.armory.weapon==10 and game.armory.offset==24)
	assert(game.hit_at(Vector2(365,370))=="train/26")
	var final_node=game.armory.spec_change(10,26)
	assert(final_node[0]=="黑洞半径" and final_node[1].contains("146") and final_node[1].contains("158"))
	assert(game.armory.spec_change(10,2)[0]=="黑洞移动" and game.armory.spec_change(10,2)[1]=="解锁移动")
	assert(game.armory.spec_change(10,5)[0]=="黑洞移动速度" and game.armory.spec_change(10,5)[1].contains("56") and game.armory.spec_change(10,5)[1].contains("84"))
	var life_node=game.armory.spec_change(10,8)
	assert(life_node[0]=="黑洞存在时间" and life_node[1].contains("1.2") and life_node[1].contains("1.6") and life_node[2].contains("6") and life_node[2].contains("8"))
	game.act("train/26")
	assert(s.mastery[10]==27 and s.gravity_ticks()==12 and s.points==100000-s.B.spec_cost(10,26))
	await snap("spec_collapse_max")
	game.act("nav/2")
	s.mastery[0]=8
	game.act("spec/0")
	await snap("spec_laser_pierce")
	assert(game.page=="spec" and game.armory.weapon==0 and game.armory.offset==6)
	assert(game.hit_at(Vector2(365,359))=="train/8")
	var laser_node=game.armory.spec_change(0,8)
	assert(laser_node[0]=="穿透矿石数" and laser_node[1]=="1 → 2 块")
	game.act("train/8")
	assert(s.mastery[0]==9 and s.laser_pierce()==1 and s.points==100000-s.B.spec_cost(10,26)-s.B.spec_cost(0,8))
	game.act("nav/2")
	s.mastery[10]=0
	s.mastery[0]=0

func extra_spec_previews():
	game.go("game")
	s.points=1000000
	s.mastery[8]=8
	game.act("spec/8")
	await snap("spec_storm_fork")
	assert(game.armory.offset==6 and game.hit_at(Vector2(365,359))=="train/8")
	var fork=game.armory.spec_change(8,8)
	assert(fork[0]=="分叉数量" and fork[1].contains("2") and fork[1].contains("3"))
	game.act("train/8")
	assert(s.mastery[8]==9 and s.storm_branches()==3)
	game.act("nav/2")
	s.mastery[9]=5
	game.act("spec/9")
	await snap("spec_saw_size")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,653))=="train/5")
	var saw_node=game.armory.spec_change(9,5)
	assert(saw_node[0]=="锯片尺寸" and saw_node[1].contains("96") and saw_node[1].contains("108") and saw_node[1].contains("米") and not saw_node[1].contains("像素"))
	game.act("train/5")
	assert(s.mastery[9]==6 and is_equal_approx(s.saw_radius(),30.0))
	game.act("nav/2")
	s.mastery[2]=5
	game.act("spec/2")
	await snap("spec_drill_width")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,664))=="train/5")
	var drill_node=game.armory.spec_change(2,5)
	assert(drill_node[0]=="钻头宽度" and drill_node[1].contains("20") and drill_node[1].contains("32") and drill_node[1].contains("米"))
	game.act("train/5")
	assert(s.mastery[2]==6 and s.drill_width()==32.0)
	game.act("nav/2")
	s.mastery[1]=5
	game.act("spec/1")
	await snap("spec_blade_length")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,664))=="train/5")
	var blade_node=game.armory.spec_change(1,5)
	assert(blade_node[0]=="刀身长度" and blade_node[1].contains("108") and blade_node[1].contains("118") and blade_node[1].contains("米"))
	game.act("train/5")
	assert(s.mastery[1]==6 and is_equal_approx(s.blade_radius(),82.0))
	game.act("nav/2")
	s.mastery[3]=5
	game.act("spec/3")
	await snap("spec_grenade_afterwave")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,653))=="train/5")
	var wave_node=game.armory.spec_change(3,5)
	assert(wave_node[0]=="爆炸余波" and wave_node[1].contains("17%"))
	game.act("train/5")
	assert(s.mastery[3]==6 and s.grenade_afterwave())
	await snap("spec_grenade_afterwave_bought")
	game.act("nav/2")
	game.act("info/9")
	await snap("info_saw_meters")
	game.act("back")
	game.act("info/3")
	await snap("info_grenade_afterwave")
	game.act("back")
	var echo_node=game.armory.spec_change(6,1)
	assert(echo_node[0]=="回潮" and echo_node[1].contains("解锁"))
	assert(not game.armory.spec_change(6,0)[2].contains("解锁回潮"))
	s.mastery[6]=1
	s.points=1000000
	game.act("spec/6")
	await snap("spec_tide_echo")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,272))=="train/1")
	assert(game.hit_at(Vector2(330,294))=="") # 回潮说明文字不应落入升级按钮。
	game.act("train/1")
	assert(s.mastery[6]==2 and s.tide_echo_unlocked())
	game.act("nav/2")
	s.mastery[1]=0
	s.mastery[2]=0
	s.mastery[3]=0
	s.mastery[6]=0
	s.mastery[8]=0
	s.mastery[9]=0

func lod_preview():
	game.go("game")
	s.stage=5
	s.levels={0:10,9:10}
	s.slots=3
	s.generate()
	game.reset_camera()
	game.overview=true
	game.zoom=0.18
	game.planet_cache={}
	game.planet_cache_builds=0
	await snap("lod_far")
	assert(game.planet_cache_builds==1 and not game.planet_cache.is_empty())
	assert(game.planet_cache.tri_indices.size()==s.map.size()*12)
	assert(game.planet_cache.core_colors.size()*2==game.planet_cache.core_points.size())
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(game.planet_cache_builds==1)
	var cell=s.map.keys().filter(func(a): return not s.richness.has(a))[0]
	s.hit(cell,1.0e9,Color.WHITE)
	await snap("lod_far_mined")
	assert(game.planet_cache_builds==2 and game.planet_cache.tri_indices.size()==s.map.size()*12)
	game.overview=false
	game.zoom=game.manual_zoom
	await snap("lod_back_near")

func settings_previews():
	game.go("game")
	game.hud.scroll_to(0,true)
	s.levels={0:10,9:10,3:10}
	s.slots=3
	game.reset_camera()
	await snap("hud_buttons")
	assert(game.hit_at(Vector2(39,158))=="settings")
	assert(game.hit_at(Vector2(39,205))=="tasks")
	assert(game.hit_at(Vector2(39,252))=="supply")
	game.act("supply")
	assert(game.page=="shop" and game.shop.tab==1)
	await snap("shop_daily_supply")
	game.go("game")
	game.act("settings")
	assert(game.page=="settings")
	await snap("settings_default")
	assert(game.hit_at(Vector2(380,178))=="music_toggle")
	assert(game.hit_at(Vector2(58,266))=="music_vol/10")
	assert(game.hit_at(Vector2(380,356))=="sfx_toggle")
	assert(game.hit_at(Vector2(58,449))=="sfx_vol/10")
	assert(game.settings.music_on and game.settings.music_volume==50)
	assert(game.settings.sfx_on and game.settings.sfx_volume==100)
	game.act("music_toggle")
	assert(not game.settings.music_on and not game.feedback.music_on)
	await snap("settings_music_off")
	game.act("music_vol/30")
	assert(game.settings.music_volume==30 and is_equal_approx(game.feedback.music_volume,0.3))
	game.act("music_toggle")
	assert(game.settings.music_on and game.feedback.music_on)
	await snap("settings_music_on")
	game.act("sfx_vol/70")
	assert(game.settings.sfx_volume==70 and is_equal_approx(game.feedback.sfx_volume,0.7))
	game.act("sfx_toggle")
	assert(not game.settings.sfx_on and not game.feedback.sfx_on)
	await snap("settings_sfx_off")
	assert(game.hit_at(Vector2(71,587))=="resolution/0")
	assert(game.settings.resolution==0)
	game.act("resolution/2")
	assert(game.settings.resolution==2)
	await snap("settings_resolution")
	game.act("resolution/0")
	assert(game.settings.resolution==0)
	# Restore defaults for any later checks; test mode never writes settings.cfg.
	game.settings.music_on=true
	game.settings.music_volume=50
	game.settings.sfx_on=true
	game.settings.sfx_volume=100
	game.apply_audio_settings()
	game.act("back")
	assert(game.page=="game")

func affix_previews():
	var bag=s.bag
	var id=bag.add(2,1,3)
	bag.wear(id)
	game.act("part/2")
	game.act("item/"+str(id))
	game.act("feed")
	for q in [4,4,4,1]:
		game.act("material/"+str(bag.add(2,0,q)))
	await snap("affix_preview")
	game.act("merge")
	assert(game.page=="check_merge" and bag.items[id].rolls.is_empty())
	game.act("back")
	assert(game.page=="feed" and bag.items[id].rolls.is_empty())
	game.act("merge")
	game.act("commit")
	assert(game.page=="equipment" and bag.items[id].level==12 and bag.items[id].rolls.size()==2)
	assert(bag.gold_percent==32 and game.hangar.upgraded_from==1)
	await snap("affix_result")
	game.act("back")
	bag.wear(bag.add(2,4,4))
	game.act("item/"+str(id))
	assert(game.hangar.upgraded_from==0)
	await snap("affix_compare")

func galaxy_and_perk_previews():
	var old_bonus=s.bonus.duplicate()
	var old_slots=s.slots
	var old_points=s.points
	var old_best=s.best_stage
	var old_galaxy=s.galaxy_kind
	var old_levels=s.levels.duplicate()
	var old_stage=s.stage
	game.go("game")
	s.stage=8
	s.galaxy_kind=0
	s.best_stage=12
	s.levels={0:10}
	s.slots=3
	s.generate()
	game.reset_camera()
	game.act("nav/3")
	assert(game.page=="galaxy")
	var wallet=[s.coins,s.gems]
	s.coins=12345678
	s.gems=1200
	s.gold_investments=3
	await snap("galaxy")
	assert(game.hit_at(Vector2(382,353))=="galaxy_detail/1" and game.hit_at(Vector2(382,519))=="galaxy_detail/2")
	game.act("galaxy_detail/0")
	await snap("galaxy_balanced")
	game.act("back")
	game.act("galaxy_detail/2")
	await snap("galaxy_locked")
	assert(game.hit_at(Vector2(230,690))=="")
	game.act("back")
	game.act("galaxy_detail/1")
	await snap("galaxy_invest")
	assert(game.hit_at(Vector2(230,690))=="invest/1")
	game.begin_pointer(Vector2(230,690))
	game.end_pointer(Vector2(230,690))
	assert(s.gold_investments==4 and s.gold_invested and s.coins==2345678)
	await snap("galaxy_paid")
	assert(game.hit_at(Vector2(230,690))=="")
	game.act("back")
	s.gold_invested=false
	s.coins=10000000
	game.act("galaxy_detail/1")
	game.act("invest/1")
	assert(game.page=="galaxy" and s.galaxy_unlocked(1))
	game.act("galaxy_detail/1")
	await snap("galaxy_travel")
	assert(game.hit_at(Vector2(240,762))=="travel/1")
	game.act("travel/1")
	assert(game.page=="galaxy" and s.pending_galaxy==1 and s.galaxy_kind==0 and s.stage==8)
	s.generate()
	assert(s.galaxy_kind==1 and s.richness.values().count(s.GOLD_ORE)==30)
	s.intro=0
	game.act("nav/2")
	await snap("galaxy_gold")
	game.act("nav/3")
	game.act("galaxy_detail/2")
	await snap("galaxy_crystal")
	for j in 10: game.act("invest/2")
	assert(game.page=="galaxy" and s.galaxy_level(2)==1 and s.gems==200)
	game.act("galaxy_detail/3")
	await snap("galaxy_lava")
	game.begin_pointer(Vector2(240,854))
	game.end_pointer(Vector2(240,854))
	assert(game.page=="galaxy")
	await snap("galaxy_route")
	s.gold_investments=0
	s.crystal_investments=0
	s.gold_invested=false
	s.galaxy_kind=0
	s.coins=wallet[0]
	s.gems=wallet[1]
	s.generate()
	s.best_stage=12
	s.bonus=[1,1,1,1,1,1,1,1,1,1]
	s.slots=4
	s.points=100000
	game.act("nav/4")
	game.armory.scroll_to(0,true)
	await snap("prestige_perks_top")
	assert(game.hit_at(Vector2(385,770))=="perk/5")
	assert(game.armory.perk_limit()>300.0)
	assert(game.hit_at(Vector2(383,530))=="perk/2")
	assert(game.hit_at(Vector2(385,368))=="perk/0")
	for j in 3: game.act("perk/0")
	await snap("prestige_slots_full")
	assert(s.slots==7 and game.hit_at(Vector2(385,368))=="")
	# Drag upward scrolls the continuous list, header stays fixed and clickable.
	game.begin_pointer(Vector2(240,620))
	game.move_pointer(Vector2(240,420))
	assert(game.armory.perk_scroll>150.0 and game.armory.perk_scroll<260.0 and game.page=="prestige")
	game.end_pointer(Vector2(240,420))
	await snap("prestige_perks_mid")
	# Wheel input moves the target, the visible offset eases toward it.
	game.armory.scroll_to(9999.0)
	game._process(1.0/60)
	assert(game.armory.perk_scroll<game.armory.perk_goal)
	game.armory.scroll_to(9999.0,true)
	assert(is_equal_approx(game.armory.perk_scroll,game.armory.perk_limit()))
	await snap("prestige_perks_end")
	assert(game.hit_at(Vector2(383,780))=="perk/10")
	game.armory.scroll_to(0,true)
	s.bonus=old_bonus
	s.slots=old_slots
	s.points=old_points
	s.best_stage=old_best
	s.galaxy_kind=old_galaxy
	s.levels=old_levels
	s.stage=old_stage
	s.generate()

func expansion_previews():
	s.levels={0:1}
	s.slots=3
	s.points=150
	game.act("nav/4")
	await snap("first_perk")
	assert(game.hit_at(Vector2(388,447))=="")
	game.act("perk/0")
	await snap("second_perk")
	assert(game.hit_at(Vector2(388,447))=="perk/1" and game.hit_at(Vector2(388,527))=="")
	for i in range(10,14):
		game.act("spec/"+str(i))
		await snap("spec_"+str(i))
		game.act("nav/2")
		s.levels={i:1}
		s.generate()
		s.intro=0
		game.reset_camera()
		s.acquire()
		s.fire(i)
		if i==10: s.ordnance.advance(s,s.ordnance.shots[0].delay+0.18)
		if i==12:
			game.zoom=0.28
			game.cam=Vector2.ZERO
			s.ordnance.advance(s,0.28)
		if i==13: s.ordnance.advance(s,0.12)
		await snap("combat_"+str(i))
		game.act("info/"+str(i))
		await snap("info_"+str(i))
		game.act("back")

	s.levels={13:1,11:1,10:1,0:1,3:1}
	s.points=800
	assert(s.unlock_bond(s.Bonds.DISASTER))
	s.slots=5
	s.mastery[11]=s.B.spec_limit(11)
	game.act("info/11")
	await snap("holo_max")
	game.act("spec/11")
	await snap("holo_max_spec")
	game.act("spec/3")
	s.points=1000
	game.act("train/0")
	await snap("cannon_next")
	assert(game.hit_at(Vector2(365,272))=="train/1")
	for j in range(1,6): game.act("train/"+str(j))
	await snap("cannon_page_end")
	assert(game.armory.offset==0 and game.hit_at(Vector2(365,174))=="")
	for i in [12,13]:
		game.act("spec/"+str(i))
		s.points=1000
		game.act("train/0")
		await snap("radius_"+str(i))
		assert(game.hit_at(Vector2(365,272))=="train/1" and s.points==1000-s.B.spec_cost(i,0))
		assert(is_equal_approx(s.impact_radius(i),36.0 if i==12 else 40.0*1.3))
		game.act("train/1")
		assert(is_equal_approx(s.impact_radius(i),40.0 if i==12 else 46.0*1.3))
	for j in range(2,6): game.act("train/"+str(j))
	assert(s.missile_pierce()==0 and game.armory.offset==0)
	game.act("step/6")
	await snap("missile_pierce")
	assert(game.hit_at(Vector2(365,174))=="train/6")
	game.act("train/6")
	assert(s.missile_pierce()==1 and s.feature(13)==3 and is_equal_approx(s.impact_radius(13),52.0*1.3))
	game.act("nav/2")

func new_effects():
	s.generate()
	s.levels={9:4}
	s.energy=s.capacity()
	s.intro=0
	s.pilot=Vector2(0,-s.radius-76)
	game.reset_camera()
	await snap("saw_early")
	game.act("info/9")
	await snap("saw_info")
	game.act("back")
	s.mastery[9]=16
	await snap("saw_large")
	assert(s.activate(6) and s.activate(7))
	await snap("radar")
	s.energy=s.capacity()
	assert(s.activate(8))
	await snap("meteors")
	s.levels={1:1}
	s.durations.fill(0.0)
	s.generate()
	s.intro=0
	game.reset_camera()
	s.acquire()
	s.fire(1)
	s.advance_blades(0.1)
	await snap("dense_blade")

func diamond_preview():
	s.levels={0:1}
	s.generate()
	s.intro=0
	var cell=s.diamonds.keys()[0]
	s.pilot=s.pos(cell)+Vector2.UP*98
	for a in s.rocks_in_radius(s.pilot,92): s.map.erase(a)
	game.hud.scroll_to(0,true)
	game.reset_camera()
	await snap("diamond")
	var previous=s.gems
	s.hit(cell,s.hp,Color.WHITE)
	assert(s.gems==previous+s.diamonds[cell])
	await snap("diamond_drop")

func weapon_previews():
	game.overview=false
	s.stage=5
	s.slots=5
	s.bonus.fill(0)
	assert(s.bag.restore(s.Inventory.new().pack()))
	for i in [5,3,8]:
		s.levels={i:1,0:1,1:1,2:1}
		s.generate()
		s.intro=0
		game.reset_camera()
		s.acquire()
		s.fire(i)
		if i==3: s.advance_grenades(0.30)
		if i==8: game.hud.scroll_to(85,true)
		await snap("aim_"+str(i))
		game.act("info/"+str(i))
		await snap("aim_info_"+str(i))
		game.act("back")

func record_blade():
	s.stage=5
	s.levels={1:10}
	s.offers=[]
	s.generate()
	s.coins=405
	s.gems=18
	s.intro=0
	s.heading=1.20
	s.pilot=Vector2(-120,-s.radius-125)
	game.go("game")
	game.reset_camera()
	var hulls=[s.bag.add(0,0,1),s.bag.add(0,2,3),s.bag.add(0,3,2)]
	for frame in 300:
		if frame%100==0: s.bag.wear(hulls[floori(frame/100.0)])
		if frame==140:
			s.points=40
			assert(s.train(1))
		for step in 2: game._process(1.0/60.0)
		await snap("blade_%03d"%frame)
	game.act("info/1")
	await snap("blade_info")

func record_flight():
	s.stage=5
	s.levels={0:10,3:10}
	s.offers=[]
	s.generate()
	s.coins=5770
	s.gems=18
	s.intro=0
	s.heading=1.20
	s.pilot=Vector2(-120,-s.radius-156)
	game.go("game")
	game.reset_camera()
	for frame in 300:
		for step in 2: game._process(1.0/60.0)
		await snap("flight_%03d"%frame)
	game.act("info/3")
	await snap("grenade")
	game.act("back")
	game.act("info/0")
	await snap("laser")

func transfer(record:bool):
	s.levels={0:10,2:6}
	s.offers=[]
	s.pilot=Vector2(-238,38)
	s.heading=0.12
	s.intro=0
	s.coins=2540
	s.map={Vector2i.ZERO:s.hp,Vector2i(1,0):s.hp,Vector2i(2,0):s.hp}
	game.go("game")
	game.overview=not record
	game.reset_camera()
	for frame in 195:
		for step in 2:
			var previous=game.star_scroll
			var before=game.zoom
			game._process(1.0/60)
			if s.origin_shift!=Vector2.ZERO:
				assert(game.trail.size()==45 and previous.distance_to(game.star_scroll)<4)
				assert(absf(game.zoom-before)<0.08)
				assert((game.world(Vector2(0,s.radius))+game.planet_offset()).y<game.FIELD_TOP)
				for j in range(1,game.trail.size()):
					assert(game.trail[j].distance_to(game.trail[j-1])<6)
		if record: await snap("transfer_%03d"%frame)
		elif frame in [62,108,150]: await snap("overview_%03d"%frame)
	assert(s.stage==2 and s.approach==0 and s.map.size()<s.total)

func snap(n,keep_message:bool=false):
	game.anim=0.8
	if not keep_message: game.message_time=0
	game.queue_redraw()
	if DisplayServer.get_name()=="headless":
		# The dummy renderer does not signal frame_post_draw.
		await process_frame
		await process_frame
		assert(not game.buttons.is_empty())
	else:
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		var folder=OS.get_environment("TEMP").path_join("战机遨游/预览")
		assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
		assert(img.save_png(folder.path_join(n+".png"))==OK)
