extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=preload("res://src/data/balance.gd")
const Inv=preload("res://src/game/inventory.gd")
const Store=preload("res://src/game/storage.gd")
var s=Sim.new()

func _initialize():
	seed(2111)
	s.generate()
	assert(s.reroll() and not s.reroll())
	s.equip(s.offers[0])
	s.daily.update_day(100000)
	verify_bag()
	verify_affix_growth()
	verify_chests()
	verify_chest_expansion()
	verify_inventory_limit()
	verify_expansion()
	verify_daily()
	verify_skills()
	verify_new_skills()
	verify_weapon_slots()
	verify_breakthroughs()
	verify_new_nodes()
	verify_extra_nodes()
	verify_tide_echo()
	verify_growth()
	verify_galaxy_perks()
	verify_depth_tracking()
	verify_shop_boost()
	verify_paid_prestige()
	verify_stars()
	print("V3 PASS")
	quit()

func verify_weapon_slots():
	var run=Sim.new()
	run.generate()
	run.slots=4
	run.points=1100
	assert(run.unlock_bond(Sim.Bonds.LEGION) and run.unlock_bond(Sim.Bonds.PIERCE))
	run.coins=6500
	for i in [0,3,4,2]:
		run.offers=[i]
		var preview=run.dps(i)
		assert(run.equip(i) and is_equal_approx(run.dps(i),preview))
	assert(run.coins==0 and run.price(0)==10)
	# Laser + arc give 10% fire rate. Laser + drill add two weighted layers.
	var beam_factor=1.0+0.5*(1.15+1.30)
	assert(is_equal_approx(run.dps(0),2.0*1.1*beam_factor) and run.per_hit(0)==1.0 and is_equal_approx(run.interval(0),0.5/1.1))
	for lv in [3,9]:
		run.levels[3]=lv
		var shot=(1.38*lv+0.25*(lv-1)*(lv-1))*5/6.9
		assert(is_equal_approx(run.per_hit(3),shot) and run.interval(3)==1.0)
		assert(is_equal_approx(run.dps(3),6.8*shot))
		assert(run.price(3)==(720 if lv==3 else 2150))
	for i in run.levels: run.levels[i]=10
	assert(run.price(0)==51 and run.price(3)==2580)
	assert(is_equal_approx(run.single_dps(0),16.0*1.1) and is_equal_approx(run.dps(0),16.0*1.1*beam_factor) and run.per_hit(0)==8.0)
	var grenade=2*34.05*5/6.9
	assert(is_equal_approx(run.dps(3),6.8*grenade) and is_equal_approx(run.per_hit(3),grenade))
	assert(run.price(4)==15480 and run.price(2)==92880)
	assert(is_equal_approx(run.dps(4),2*34.05*25*1.1) and is_equal_approx(run.dps(2),2*34.05*125*6.5/3.0))
	var loaded=Sim.new()
	assert(loaded.restore(bytes_to_var(var_to_bytes(run.pack()))))
	assert(loaded.levels.keys()==[0,3,4,2] and loaded.price(4)==15480)
	for i in [4,2]:
		var price=loaded.price(i)
		var preview=loaded.dps(i,11)
		assert(is_equal_approx(preview,loaded.dps(i)*40.18/34.05))
		loaded.coins=price-1
		assert(not loaded.upgrade(i) and loaded.coins==price-1 and loaded.levels[i]==10)
		loaded.coins+=1
		assert(loaded.upgrade(i) and loaded.coins==0 and is_equal_approx(loaded.dps(i),preview))
		loaded.map={Vector2i.ZERO:100000.0}
		loaded.target=Vector2i.ZERO
		loaded.fire(i)
		assert(is_equal_approx(100000.0-loaded.map[Vector2i.ZERO],loaded.single_dps(i)*loaded.interval(i)))
	run.slots=B.MAX_SLOTS
	for i in range(B.MAX_SLOTS):
		if not run.levels.has(i): run.levels[i]=1
	for lv in range(1,101):
		var last_dps=0.0
		var last_cost=0
		for i in run.levels:
			run.levels[i]=lv
			assert(run.dps(i)>last_dps and run.price(i)>last_cost)
			if lv>1:
				assert(run.price(i)>B.upgrade_cost(run.weapon_slot(i),lv-1))
				assert(run.force(i)>run.force(i,lv-1))
			if lv in [10,25,50,100]: assert(run.force(i)>1.9*run.force(i,lv-1))
			last_dps=run.dps(i)
			last_cost=run.price(i)
	var last=run.levels.keys()[-1]
	run.coins=run.price(last)-1
	assert(not run.upgrade(last) and run.coins==run.price(last)-1)
	assert(is_equal_approx(run.interval(0),B.PERIOD[0]/1.1))
	assert(is_equal_approx(run.dps(0,25),run.force(0,25)*beam_factor*1.1/B.PERIOD[0]))
	run.stage=4
	assert(run.prestige())
	assert(run.levels.size()==1 and run.offers.is_empty() and run.starter in run.levels and run.starter in range(B.WEAPONS.size()))
	run.levels={}
	run.offers=[2]
	assert(run.equip(2) and run.price(2)==10 and is_equal_approx(run.single_dps(2),0.9))
	run.offers=[9]
	run.coins=500
	assert(run.equip(9) and is_equal_approx(run.dps(9,10),2*34.05*5*1.1))
	print("Weapon slot prices, DPS, hits and save order PASS")

func verify_breakthroughs():
	assert(B.damage_multiplier(1)==1.0 and B.damage_multiplier(9)==1.0)
	assert(B.damage_multiplier(10)==2.0 and B.damage_multiplier(24)==2.0)
	assert(B.damage_multiplier(25)==4.0 and B.damage_multiplier(49)==4.0)
	assert(B.damage_multiplier(50)==8.0 and B.damage_multiplier(99)==8.0)
	assert(B.damage_multiplier(100)==16.0 and B.damage_multiplier(199)==16.0)
	assert(B.damage_multiplier(200)==32.0)
	assert(B.next_breakthrough(1)==10 and B.next_breakthrough(10)==25)
	assert(B.next_breakthrough(25)==50 and B.next_breakthrough(50)==100 and B.next_breakthrough(100)==200)
	var run=Sim.new()
	run.levels={4:9}
	var before=run.force(4)
	run.levels={4:10}
	assert(run.force(4)>1.9*before)
	run.generate()
	# Levels keep rising past the old level 50 cap.
	run.levels={4:50}
	run.coins=run.price(4)
	assert(run.upgrade(4) and run.levels[4]==51)
	for lv in [99,100,199,200]:
		run.levels={4:lv}
		run.coins=run.price(4)
		assert(run.upgrade(4) and run.levels[4]==lv+1)
	# Costs saturate at a finite int64 value instead of overflowing.
	run.levels={4:5000}
	assert(run.price(4)==B.MAX_COST and run.price(4)>0)
	var saved=run.pack()
	var loaded=Sim.new()
	assert(loaded.restore(saved) and loaded.levels[4]==5000)
	saved.levels[4]=0
	assert(not Sim.new().restore(saved))
	saved.levels[4]=B.MAX_LEVEL+1
	assert(not Sim.new().restore(saved))
	saved.levels[4]=B.MAX_LEVEL
	assert(Sim.new().restore(saved))
	print("Level breakthrough doubling, uncapped upgrades, cost saturation and save range PASS")

func attack_pattern(run,i:int)->Array:
	return [run.interval(i),run.feature(i),run.hits_per_volley(i),run.coverage_estimate(i),
		run.grenade_radius(),run.saw_radius(),run.saw_orbit(),run.tide_radius(),
		run.shotgun_layers(),run.blade_radius(),run.holo_range(),run.missile_pierce()]

func collapse_field(mastery:int):
	var run=Sim.new()
	run.levels={B.COLLAPSE:10}
	run.generate()
	run.map={}
	run.richness={}
	run.diamonds={}
	run.mastery[B.COLLAPSE]=mastery
	run.pilot=Vector2(-100,0)
	run.target=Vector2i.ZERO
	for x in 11: run.map[Vector2i(x,0)]=1000.0
	return run

func verify_new_nodes():
	# Reordered qualitative nodes stay inside the route; two extra radius nodes are appended.
	assert(B.spec_limit(B.LASER)==21 and B.spec_limit(B.COLLAPSE)==27)
	assert(B.spec_routes[B.LASER].nodes[8].kind==B.Spec.LASER_PIERCE)
	assert(B.spec_routes[B.LASER].nodes[20].kind==B.Spec.FEATURE)
	assert(B.spec_rank(B.LASER,8,B.Spec.LASER_PIERCE)==0 and B.spec_rank(B.LASER,9,B.Spec.LASER_PIERCE)==1)
	assert(B.spec_rank(B.LASER,21,B.Spec.FEATURE)==8)
	assert(B.spec_routes[B.COLLAPSE].nodes[2].kind==B.Spec.MOVE)
	var kinds=[]
	for k in [5,8,11,14,17,20]: kinds.append(B.spec_routes[B.COLLAPSE].nodes[k].kind)
	assert(kinds==[B.Spec.MOVE_SPEED,B.Spec.LIFETIME,B.Spec.MOVE_SPEED,B.Spec.LIFETIME,B.Spec.MOVE_SPEED,B.Spec.LIFETIME])
	assert(B.spec_rank(B.COLLAPSE,2,B.Spec.MOVE)==0 and B.spec_rank(B.COLLAPSE,3,B.Spec.MOVE)==1)
	assert(B.spec_rank(B.COLLAPSE,27,B.Spec.FEATURE)==8)
	for id in B.ROUTES.keys():
		for step in range(1,B.spec_limit(id)): assert(B.spec_cost(id,step)>B.spec_cost(id,step-1))
	assert(B.gravity_ticks(0)==6 and B.gravity_ticks(1)==8 and B.gravity_ticks(2)==10 and B.gravity_ticks(3)==12)
	# Laser: the relocated pierce node adds a second ore behind the front target.
	var laser=Sim.new()
	laser.levels={B.LASER:10}
	laser.generate()
	laser.richness={}
	laser.diamonds={}
	laser.pilot=Vector2(-100,0)
	laser.target=Vector2i.ZERO
	var row=[Vector2i.ZERO,Vector2i.RIGHT,Vector2i(2,0),Vector2i(3,0)]
	for mastery in [8,9]:
		laser.mastery[B.LASER]=mastery
		var direct=laser.per_hit(B.LASER)
		laser.map={}
		for c in row: laser.map[c]=1000.0
		laser.fire(B.LASER)
		assert(is_equal_approx(1000.0-laser.map[row[0]],direct))
		assert(is_equal_approx(1000.0-laser.map[row[1]],direct*B.LASER_THROUGH))
		if mastery==8:
			assert(laser.map[row[2]]==1000.0 and laser.map[row[3]]==1000.0)
		else:
			assert(is_equal_approx(1000.0-laser.map[row[2]],direct*B.LASER_THROUGH))
			assert(laser.map[row[3]]==1000.0)
	# Collapse: move unlock is the third node; speed/lifetime spread early, radius at the end.
	var fixed=collapse_field(2)
	fixed.map={Vector2i.ZERO:1000.0,Vector2i(3,0):1000.0}
	assert(not fixed.collapse_move_unlocked() and fixed.gravity_move_speed()==0.0 and fixed.gravity_ticks()==6 and is_equal_approx(fixed.gravity_duration(),1.2))
	fixed.fire(B.COLLAPSE)
	var fixed_shot=fixed.ordnance.shots[0]
	var start=fixed_shot.pos
	assert(fixed_shot.speed==0.0 and fixed_shot.ticks==6)
	fixed.ordnance.advance(fixed,fixed_shot.delay+0.65)
	assert(fixed_shot.pos==start and fixed.map[Vector2i(3,0)]==1000.0)
	var moving=collapse_field(3)
	moving.map={Vector2i.ZERO:1000.0,Vector2i(3,0):1000.0}
	assert(moving.gravity_move_speed()==56.0 and moving.collapse_move_unlocked() and moving.feature_rank(B.COLLAPSE)==1)
	moving.fire(B.COLLAPSE)
	var shot=moving.ordnance.shots[0]
	var origin_pos=shot.pos
	moving.ordnance.advance(moving,shot.delay+0.05)
	assert(shot.pos!=origin_pos and shot.pos.distance_to(origin_pos)<=56.0*0.05+0.0001)
	moving.ordnance.advance(moving,0.6)
	assert(moving.map[Vector2i(3,0)]<1000.0)
	# Movement speed nodes now sit at indices 5, 11 and 17: 84, 116, 152 px/s.
	for pair in [[6,84.0],[12,116.0],[18,152.0]]:
		var faster=collapse_field(pair[0])
		assert(is_equal_approx(faster.gravity_move_speed(),pair[1]))
	# Lifetime nodes sit at indices 8, 14 and 20: 1.6/2.0/2.4 s => 8/10/12 pulses.
	for pair in [[9,8,1.6],[15,10,2.0],[21,12,2.4]]:
		var longer=collapse_field(pair[0])
		assert(longer.gravity_ticks()==pair[1] and is_equal_approx(longer.gravity_duration(),pair[2]))
		if pair[0]==9:
			assert(is_equal_approx(longer.dps(B.COLLAPSE),collapse_field(8).dps(B.COLLAPSE)*8.0/6.0))
		longer.fire(B.COLLAPSE)
		var held=longer.ordnance.shots[0]
		longer.ordnance.advance(longer,held.delay+1.3)
		assert(longer.ordnance.shots.size()==1 and held.pulses==7)
		longer.ordnance.advance(longer,1.2)
		assert(longer.ordnance.shots.is_empty() and held.pulses==pair[1])
	# Two appended radius nodes: 134 -> 146 -> 158.
	assert(collapse_field(25).feature(B.COLLAPSE)==134 and collapse_field(26).feature(B.COLLAPSE)==146 and collapse_field(27).feature(B.COLLAPSE)==158)
	# Moving mid-effect state survives save/restore identically.
	var run=collapse_field(27)
	run.fire(B.COLLAPSE)
	run.ordnance.advance(run,run.ordnance.shots[0].delay+0.37)
	var saved=bytes_to_var(var_to_bytes(run.pack()))
	var copy=Sim.new()
	assert(copy.restore(saved))
	assert(copy.ordnance.shots.size()==1 and copy.ordnance.shots[0].ticks==12 and copy.ordnance.shots[0].speed==152.0)
	for k in 12:
		run.ordnance.advance(run,0.1)
		copy.ordnance.advance(copy,0.1)
		assert(copy.map==run.map and copy.ordnance.shots.size()==run.ordnance.shots.size())
	# Old saves without gravity_split still map 3..18 one rank later; counts above 25 stay invalid.
	var legacy=collapse_field(0).pack()
	legacy.erase("gravity_split")
	for pair in [[0,0],[1,1],[2,2],[3,4],[17,18],[18,19],[19,19],[25,25]]:
		legacy.mastery[B.COLLAPSE]=pair[0]
		var old=Sim.new()
		assert(old.restore(legacy) and old.mastery[B.COLLAPSE]==pair[1])
		if pair[0]<=2: assert(not old.collapse_move_unlocked())
		else: assert(old.collapse_move_unlocked())
	legacy.mastery[B.COLLAPSE]=18
	var old_full=Sim.new()
	assert(old_full.restore(legacy) and old_full.mastery[B.COLLAPSE]==19)
	assert(old_full.feature_rank(B.COLLAPSE)==5 and old_full.gravity_ticks()==10 and is_equal_approx(old_full.gravity_move_speed(),152.0))
	assert(B.spec_rank(B.COLLAPSE,19,B.Spec.DAMAGE)==4 and B.spec_rank(B.COLLAPSE,19,B.Spec.SPEED)==4)
	legacy.mastery[B.COLLAPSE]=26
	assert(not Sim.new().restore(legacy))
	var new_max=collapse_field(27).pack()
	assert(new_max.gravity_split==true and Sim.new().restore(new_max))
	var new_two=collapse_field(2).pack()
	var reloaded=Sim.new()
	assert(reloaded.restore(new_two) and reloaded.mastery[B.COLLAPSE]==2 and not reloaded.collapse_move_unlocked())
	var over=collapse_field(27).pack()
	over.mastery[B.COLLAPSE]=28
	assert(not Sim.new().restore(over))
	var laser_over=laser.pack()
	laser_over.mastery[B.LASER]=22
	assert(not Sim.new().restore(laser_over))
	print("Reordered laser pierce and collapse speed/lifetime nodes, appended radius nodes, saves and DPS PASS")

func unit_field(id:int,mastery:int):
	var run=Sim.new()
	run.levels={id:10}
	run.generate()
	run.map={}
	run.richness={}
	run.diamonds={}
	run.mastery[id]=mastery
	run.pilot=Vector2(-100,0)
	run.target=Vector2i.ZERO
	run.saw_angle=0.0
	return run

func verify_extra_nodes():
	# Extra nodes now sit mid-route, with two more radius/size nodes appended.
	assert(B.spec_limit(B.BLADE)==23 and B.spec_limit(B.DRILL)==23 and B.spec_limit(B.STORM)==21 and B.spec_limit(B.SAW)==23 and B.spec_limit(B.GRENADE)==21)
	assert(B.spec_limit(4)==20 and B.spec_limit(5)==20)
	assert(B.spec_routes[B.GRENADE].nodes[5].kind==B.Spec.AFTERWAVE)
	assert(B.spec_routes[B.STORM].nodes[8].kind==B.Spec.STORM_BRANCH)
	for k in [5,9,13,17,21]:
		assert(B.spec_routes[B.BLADE].nodes[k].kind==B.Spec.BLADE_LENGTH)
		assert(B.spec_routes[B.DRILL].nodes[k].kind==B.Spec.DRILL_WIDTH)
	for k in [5,9,13]:
		assert(B.spec_routes[B.SAW].nodes[k].kind==B.Spec.SAW_SIZE)
	assert(B.spec_routes[B.GRENADE].nodes[20].kind==B.Spec.FEATURE and B.spec_routes[B.STORM].nodes[20].kind==B.Spec.FEATURE)
	# Storm: branch node now at index 8 raises the fork limit from 2 to 3.
	var storm=unit_field(B.STORM,8)
	for y in range(-8,9):
		for x in range(-6,15): storm.map[Vector2i(x,y)]=1000.0
	var before_fire=storm.coverage_estimate(B.STORM)
	var storm_counts=[]
	for mastery in [8,9]:
		storm.mastery[B.STORM]=mastery
		storm_counts.append(storm.storm_targets(storm.pilot,Vector2i.ZERO,2,Color.WHITE,storm.storm_branches()).size())
		if mastery==9: storm.fire(B.STORM)
	assert(storm_counts==[12,20])
	assert(before_fire>0.0 and storm.coverage_estimate(B.STORM)>before_fire)
	var fixed_branches=unit_field(B.STORM,9)
	assert(fixed_branches.storm_branches()==3 and fixed_branches.feature(B.STORM)==4)
	assert(unit_field(B.STORM,B.spec_limit(B.STORM)).feature(B.STORM)==9)
	# Saw: size nodes at 5/9/13 add +6 radius each; two radius tiers at the end.
	var saw=unit_field(B.SAW,5)
	assert(saw.saw_radius()==24.0 and saw.saw_size_bonus()==0.0)
	var saw_coverage=[]
	for pair in [[5,24.0],[6,30.0],[10,42.0],[14,48.0]]:
		var probe=unit_field(B.SAW,pair[0])
		assert(is_equal_approx(probe.saw_radius(),pair[1]))
		saw_coverage.append(probe.coverage_estimate(B.SAW))
	assert(saw_coverage[3]>saw_coverage[0])
	assert(is_equal_approx(unit_field(B.SAW,B.spec_limit(B.SAW)).saw_radius(),66.0))
	var saw_hits=[]
	for mastery in [5,23]:
		var probe=unit_field(B.SAW,mastery)
		for y in range(-12,13):
			for x in range(-10,3): probe.map[Vector2i(x,y)]=1000.0
		probe.fire(B.SAW)
		var damaged=0
		for cell in probe.map:
			if probe.map[cell]<1000.0: damaged+=1
		saw_hits.append(damaged)
	assert(saw_hits[1]>saw_hits[0])
	# Drill: width nodes at 5/9/13/17/21 give 20 -> 32 -> 44 -> 56 -> 68 -> 80.
	for pair in [[5,20.0],[6,32.0],[10,44.0],[14,56.0],[18,68.0],[22,80.0]]:
		var probe=unit_field(B.DRILL,pair[0])
		assert(is_equal_approx(probe.drill_width(),pair[1]))
	assert(unit_field(B.DRILL,23).coverage_estimate(B.DRILL)>unit_field(B.DRILL,5).coverage_estimate(B.DRILL))
	var drill_rows=[]
	for mastery in [5,6,14]:
		var probe=unit_field(B.DRILL,mastery)
		for y in 3:
			for x in 7: probe.map[Vector2i(x,y)]=1000.0
		probe.fire(B.DRILL)
		var row1=0
		for x in 7:
			if probe.map[Vector2i(x,1)]<1000.0: row1+=1
			assert(probe.map[Vector2i(x,2)]==1000.0)
		drill_rows.append(row1)
		if mastery==5: assert(probe.map[Vector2i(0,0)]<1000.0)
	assert(drill_rows[0]==0 and drill_rows[1]>0 and drill_rows[2]>=drill_rows[1])
	# Blade: length nodes at 5/9/13/17/21 add +10 radius each, reaching 158 at full.
	for pair in [[5,72.0],[6,82.0],[10,101.0],[14,120.0],[18,139.0],[22,158.0]]:
		var probe=unit_field(B.BLADE,pair[0])
		assert(is_equal_approx(probe.blade_radius(),pair[1]))
	var contacts=[]
	for mastery in [5,22]:
		var probe=unit_field(B.BLADE,mastery)
		for y in range(-6,7):
			for x in range(-6,7): probe.map[Vector2i(x,y)]=1000.0
		probe.deploy_blade(Vector2.ZERO,false)
		assert(is_equal_approx(probe.blades[0].radius,probe.blade_radius()))
		contacts.append(probe.blades[0].contacts.size())
		if mastery==22:
			var data=bytes_to_var(var_to_bytes(probe.pack()))
			var copy=Sim.new()
			assert(copy.restore(data) and is_equal_approx(copy.blades[0].radius,158.0))
			data.blades[0].radius=158.1
			assert(not Sim.new().restore(data))
	assert(contacts[1]>contacts[0])
	# Grenade: afterwave at index 5, radius tiers continue to 162.5 and 175.
	assert(not unit_field(B.GRENADE,5).grenade_afterwave() and unit_field(B.GRENADE,6).grenade_afterwave())
	var plain=unit_field(B.GRENADE,5)
	var wave_sim=unit_field(B.GRENADE,6)
	plain.map={Vector2i.ZERO:1000.0}
	wave_sim.map={Vector2i.ZERO:1000.0}
	var center=Sim.pos(Vector2i.ZERO)
	plain.launch_grenade(center,center)
	wave_sim.launch_grenade(center,center)
	var blast=plain.force(B.GRENADE)
	assert(plain.afterwaves.is_empty() and wave_sim.afterwaves.is_empty())
	plain.advance_grenades(0.41)
	wave_sim.advance_grenades(0.41)
	assert(is_equal_approx(1000.0-plain.map[Vector2i.ZERO],blast))
	assert(is_equal_approx(1000.0-wave_sim.map[Vector2i.ZERO],blast))
	assert(plain.afterwaves.is_empty() and wave_sim.afterwaves.size()==1)
	var mid=Sim.new()
	assert(mid.restore(bytes_to_var(var_to_bytes(wave_sim.pack()))))
	assert(mid.afterwaves.size()==1)
	wave_sim.advance_grenades(0.1)
	mid.advance_grenades(0.1)
	assert(wave_sim.afterwaves.size()==1 and is_equal_approx(1000.0-wave_sim.map[Vector2i.ZERO],blast))
	wave_sim.advance_grenades(0.1)
	mid.advance_grenades(0.1)
	assert(wave_sim.afterwaves.is_empty() and mid.afterwaves.is_empty())
	assert(is_equal_approx(1000.0-wave_sim.map[Vector2i.ZERO],blast*(1.0+B.GRENADE_AFTERWAVE)))
	assert(is_equal_approx(wave_sim.map[Vector2i.ZERO],mid.map[Vector2i.ZERO]))
	assert(is_equal_approx(wave_sim.dps(B.GRENADE)/plain.dps(B.GRENADE),1.0+B.GRENADE_AFTERWAVE))
	assert(unit_field(B.GRENADE,19).feature(B.GRENADE)==12 and unit_field(B.GRENADE,20).feature(B.GRENADE)==13 and unit_field(B.GRENADE,21).feature(B.GRENADE)==14)
	assert(is_equal_approx(unit_field(B.GRENADE,20).grenade_radius(),162.5) and is_equal_approx(unit_field(B.GRENADE,21).grenade_radius(),175.0))
	# Arc and shotgun get two more feature tiers at the end too.
	assert(unit_field(4,B.spec_limit(4)).feature(4)==18 and unit_field(5,B.spec_limit(5)).feature(5)==20)
	# New max mastery saves load; one past the limit is rejected.
	for id in [B.BLADE,B.DRILL,B.GRENADE,B.STORM,B.SAW,4,5]:
		var top=unit_field(id,B.spec_limit(id)).pack()
		assert(Sim.new().restore(top))
		top.mastery[id]=B.spec_limit(id)+1
		assert(not Sim.new().restore(top))
	print("Storm forks, saw size, drill width, blade length, grenade afterwave and appended radius tiers PASS")

func verify_tide_echo():
	# Tide route: feature radius first, then a dedicated echo unlock node at step 2.
	assert(B.spec_limit(B.TIDE)==21)
	var kinds=[]
	for k in 4: kinds.append(B.spec_routes[B.TIDE].nodes[k].kind)
	assert(kinds==[B.Spec.FEATURE,B.Spec.TIDE_ECHO,B.Spec.DAMAGE,B.Spec.SPEED])
	var locked=unit_field(B.TIDE,0)
	assert(not locked.tide_echo_unlocked() and locked.feature_rank(B.TIDE)==0 and is_equal_approx(locked.tide_radius(),168.0))
	var feature_only=unit_field(B.TIDE,1)
	assert(not feature_only.tide_echo_unlocked() and feature_only.feature_rank(B.TIDE)==1 and is_equal_approx(feature_only.tide_radius(),224.0))
	var echo=unit_field(B.TIDE,2)
	assert(echo.tide_echo_unlocked() and echo.feature_rank(B.TIDE)==1 and is_equal_approx(echo.tide_radius(),224.0))
	assert(echo.dps(B.TIDE)>feature_only.dps(B.TIDE) and locked.dps(B.TIDE)<feature_only.dps(B.TIDE))
	# Main wave always works; the purple return wave only fires after the dedicated node.
	for sim in [feature_only,echo]:
		sim.map={Vector2i.ZERO:1000.0,Vector2i(2,0):1000.0}
		sim.richness={}
		sim.diamonds={}
		sim.pilot=Vector2(0,Sim.R+120)
		sim.target=Vector2i.ZERO
		sim.sweeps.waves.clear()
		sim.fire(B.TIDE)
	assert(feature_only.sweeps.waves[0].echo==false and echo.sweeps.waves[0].echo==true)
	assert(feature_only.sweeps.phases(feature_only.sweeps.waves[0])==1 and echo.sweeps.phases(echo.sweeps.waves[0])==2)
	var hit=echo.per_hit(B.TIDE)
	feature_only.sweeps.advance(feature_only,0.45)
	echo.sweeps.advance(echo,0.45)
	assert(is_equal_approx(1000.0-feature_only.map[Vector2i.ZERO],hit))
	assert(is_equal_approx(feature_only.map[Vector2i.ZERO],echo.map[Vector2i.ZERO]))
	feature_only.sweeps.advance(feature_only,0.6)
	echo.sweeps.advance(echo,0.6)
	assert(is_equal_approx(1000.0-feature_only.map[Vector2i.ZERO],hit))
	assert(is_equal_approx(1000.0-echo.map[Vector2i.ZERO],hit*1.5))
	assert((1000.0-echo.map[Vector2i(2,0)])>(1000.0-feature_only.map[Vector2i(2,0)]))
	# New wave echo flag survives save/restore, including mid-sweep.
	var mid=Sim.new()
	var echo_before=unit_field(B.TIDE,2)
	echo_before.map={Vector2i.ZERO:1000.0}
	echo_before.richness={}
	echo_before.diamonds={}
	echo_before.fire(B.TIDE)
	echo_before.sweeps.advance(echo_before,0.2)
	assert(mid.restore(bytes_to_var(var_to_bytes(echo_before.pack()))))
	echo_before.sweeps.advance(echo_before,1.0)
	mid.sweeps.advance(mid,1.0)
	assert(mid.map==echo_before.map and is_equal_approx(1000.0-mid.map[Vector2i.ZERO],hit*1.5))
	# Old saves without tide_split: old node 1 bundled the echo; it now lands on
	# feature rank 1 without echo and must buy the dedicated node. Old rank 2+
	# keep their old feature/damage/speed ranks and echo through legacy mapping.
	var legacy=unit_field(B.TIDE,0).pack()
	legacy.erase("tide_split")
	legacy.mastery[B.TIDE]=1
	var old=Sim.new()
	assert(old.restore(legacy))
	assert(old.mastery[B.TIDE]==1 and old.feature_rank(B.TIDE)==1 and not old.tide_echo_unlocked())
	legacy.mastery[B.TIDE]=2
	var old2=Sim.new()
	assert(old2.restore(legacy))
	assert(old2.mastery[B.TIDE]==3 and old2.feature_rank(B.TIDE)==1 and old2.tide_echo_unlocked())
	assert(B.spec_rank(B.TIDE,old2.mastery[B.TIDE],B.Spec.DAMAGE)==1 and B.spec_rank(B.TIDE,old2.mastery[B.TIDE],B.Spec.SPEED)==0)
	legacy.mastery[B.TIDE]=18
	var old18=Sim.new()
	assert(old18.restore(legacy) and old18.mastery[B.TIDE]==19 and old18.feature_rank(B.TIDE)==6 and old18.tide_echo_unlocked())
	legacy.mastery[B.TIDE]=19
	assert(not Sim.new().restore(legacy))
	var fresh=unit_field(B.TIDE,1).pack()
	assert(fresh.tide_split==true)
	var reloaded=Sim.new()
	assert(reloaded.restore(fresh) and reloaded.mastery[B.TIDE]==1 and not reloaded.tide_echo_unlocked())
	# Two appended radius nodes: 504 -> 560 -> 616.
	assert(is_equal_approx(unit_field(B.TIDE,19).tide_radius(),504.0) and is_equal_approx(unit_field(B.TIDE,20).tide_radius(),560.0) and is_equal_approx(unit_field(B.TIDE,21).tide_radius(),616.0))
	assert(unit_field(B.TIDE,21).feature_rank(B.TIDE)==8)
	print("Dedicated tide echo unlock node, wave gating, appended radius tiers, save migration and DPS PASS")

func verify_growth():
	for i in B.WEAPONS.size():
		for n in [0,1,B.spec_limit(i)]:
			var run=Sim.new()
			run.mastery[i]=n
			run.levels={i:1}
			var pattern=attack_pattern(run,i)
			var old_damage=run.per_hit(i)
			var old_dps=run.dps(i)
			for lv in range(2,101):
				var preview=run.dps(i,lv)
				run.coins=run.price(i)
				assert(run.upgrade(i) and run.coins==0 and run.mastery[i]==n)
				assert(run.per_hit(i)>old_damage and preview>old_dps)
				assert(attack_pattern(run,i)==pattern and is_equal_approx(run.dps(i),preview))
				old_damage=run.per_hit(i)
				old_dps=preview
			assert(not run.upgrade(i))
	var run=Sim.new()
	run.levels={0:50,9:50,3:50}
	run.generate()
	run.points=100000
	assert(run.feature(0)==1 and run.saw_radius()==18 and run.grenade_radius()==62.5)
	for i in run.levels:
		assert(run.train(i) and run.feature_rank(i)==1)
		var damage=run.force(i)
		var period=run.interval(i)
		assert(run.train(i) and is_equal_approx(run.force(i),damage*1.1) and run.interval(i)==period)
		assert(run.train(i) and is_equal_approx(run.interval(i),period/1.1))
	for j in 2:
		var loaded=Sim.new()
		assert(loaded.restore(bytes_to_var(var_to_bytes(run.pack()))))
		run=loaded
		assert(run.feature(0)==2 and run.grenade_radius()==75.0)
		assert(run.saw_radius()==24 and run.saw_orbit()==124 and run.feature(9)==3)
	run.stage=4
	assert(run.prestige())
	assert(run.levels.size()==1 and run.starter in run.levels)
	run.levels={0:1}
	assert(run.feature(0)==2 and run.grenade_radius()==75.0 and run.saw_radius()==24)
	assert(is_equal_approx(run.interval(0),0.5/1.1) and is_equal_approx(run.force(0),1.1))
	print("Damage-only gold upgrades, star nodes, reload and prestige PASS")

func verify_bag():
	var bag=s.bag
	assert(B.PAIRS.size()==10 and B.QUALITY.size()==6 and B.AFFIX.size()==5)
	for part in 3:
		for m in B.PAIRS.size():
			for q in B.QUALITY.size():
				var key=bag.add(part,m,q)
				var it=bag.items[key]
				assert(Inv.gold(it)==B.GOLD[q])
				assert(Inv.attributes_for(it).count(0.0)==3)
	assert(bag.items.size()==180)
	var base=bag.add(0,0,1)
	var low=bag.add(0,1,0)
	var mid=bag.add(0,2,0)
	bag.items[mid].level=3
	var high=bag.add(0,1,1)
	bag.wear(mid)
	assert(not bag.merge(base,[mid]) and bag.items.has(mid))
	bag.wear(mid)
	assert(not bag.merge(base,[low,low]))
	assert(not bag.merge(base,[base]))
	assert(not bag.merge(base,[61]))
	bag.wear(base)
	assert(is_equal_approx(s.gold_multiplier(),1.09))
	assert(bag.merge(base,[low,mid,high]))
	assert(bag.items[base].level==3 and bag.items[base].xp==4 and is_equal_approx(s.gold_multiplier(),1.11))
	assert(bag.attributes[0]==25 and bag.attributes[3]==10)
	bag.wear(61)
	bag.wear(121)
	assert(is_equal_approx(s.gold_multiplier(),1.17))
	for id in [5,65,125]: bag.wear(id)
	assert(bag.worn==[5,65,125])
	assert(is_equal_approx(s.gold_multiplier(),1.81))
	s.bag=Inv.new()
	print("Gear / fusion PASS")

func verify_affix_growth():
	var run=Sim.new()
	run.generate()
	run.offers=[0]
	assert(run.equip(0))
	var bag=run.bag
	var id=bag.add(2,1,3)
	bag.wear(id)
	assert(bag.merge(id,[bag.add(2,0,3)]))
	assert(bag.items[id].level==4 and bag.items[id].rolls.is_empty())
	var mat=bag.add(2,0,2)
	var before=bag.pack().duplicate(true)
	for j in 10: assert(bag.preview(id,[mat]).level==5)
	assert(not bag.merge(id,[mat,mat]) and bag.pack()==before)
	assert(bag.merge(id,[mat]) and bag.items[id].rolls.size()==1)
	var first=bag.items[id].rolls[0]
	assert(first in range(B.AFFIX.size()) and bag.gold_percent==25)
	var mats=[]
	for j in 6: mats.append(bag.add(2,0,4))
	assert(bag.preview(id,mats).level==19 and bag.items[id].rolls.size()==1)
	assert(bag.merge(id,mats) and bag.items[id].rolls.size()==3)
	assert(bag.items[id].rolls[0]==first and bag.attributes==Inv.attributes_for(bag.items[id]))
	var saved=run.pack().duplicate(true)
	var copy=Sim.new()
	assert(copy.restore(saved) and copy.bag.items==bag.items)
	# The legendary pulse engine starts with damage and regen only.
	saved.inventory.items[id].rolls=[1,1,3]
	assert(copy.restore(saved))
	assert(copy.bag.attributes==[100.0,30.0,0.7,3.0,0.0] and copy.capacity()==430)
	copy.bag.wear(id)
	assert(copy.bag.attributes==[0.0,0.0,0.0,0.0,0.0] and copy.capacity()==400)
	copy.bag.wear(id)
	copy.stage=4
	assert(copy.prestige() and copy.bag.items[id].rolls==[1,1,3])
	for bad in [[0,1],[0,1,5],[0,-1,3],[0,1,1.5],"bad"]:
		saved.inventory.items[id].rolls=bad
		assert(not Sim.new().restore(saved))
	saved.inventory.items[id].erase("rolls")
	saved.inventory.items[id].level=12
	var legacy=Sim.new()
	assert(legacy.restore(saved) and legacy.bag.items[id].rolls.size()==2)
	assert(not saved.inventory.items[id].has("rolls"))
	assert(copy.restore(saved) and copy.bag.items==legacy.bag.items)
	assert(copy.restore(legacy.pack()) and copy.bag.items==legacy.bag.items)
	mats=[]
	for j in 40: mats.append(bag.add(2,0,4))
	assert(bag.merge(id,mats) and bag.items[id].level==50 and bag.items[id].rolls.size()==10)
	assert(not bag.merge(id,[bag.add(2,0,0)]) and bag.items[id].rolls.size()==10)
	assert(copy.restore(run.pack()) and copy.bag.attributes==bag.attributes)
	print("Gear milestones, empty stats, stacking, preview, multi-level merge and legacy gear PASS")

func verify_chests():
	# Check every possible draw, including the single ancient slot.
	var expected=[[750,200,50,0,0,0],[500,300,150,50,0,0],[469,280,160,60,30,1]]
	for i in B.CHESTS.size():
		var counts=[0,0,0,0,0,0]
		for draw in range(1,1001):
			counts[B.roll(B.PROBS[i],draw)]+=1
		assert(counts==expected[i])
	s.gems=250
	assert(s.buy_box(0,100000) and s.gems==250)
	assert(not s.buy_box(1,100000))
	assert(s.bag.reveal.size()==2)
	s.bag.advance()
	var file=Store.new()
	file.path="user://chest_test_"+str(Time.get_ticks_usec())+".dat"
	assert(file.store(s,100000))
	var loaded=file.load_state()
	assert(loaded.bag.opened and loaded.bag.reveal==s.bag.reveal and loaded.bag.items==s.bag.items)
	while not s.bag.reveal.is_empty(): s.bag.advance()
	assert(s.buy_box(2,100010) and s.gems==0 and s.bag.reveal.size()==6)
	while not s.bag.reveal.is_empty(): s.bag.advance()
	assert(not s.buy_box(0,101000))
	assert(s.buy_box(0,100000+B.FREE_WAIT))
	while not s.bag.reveal.is_empty(): s.bag.advance()
	assert(file.store(s,120000))
	assert(file.load_state().bag.items.size()==10)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file.path))
	print("Chests / restore PASS")

func verify_chest_expansion():
	var run=Sim.new()
	run.generate()
	var bag=run.bag
	# Sixth quality tables, chest odds and highest drops.
	assert(B.QUALITY.size()==6 and B.QUALITY[5]=="远古" and B.COLOR.size()==6)
	assert(B.GOLD[5]==33 and B.FEED[5]==144)
	for row in B.ATTR: assert(row.size()==6)
	for row in B.AFFIX_GAIN: assert(row.size()==6)
	for i in 3:
		var sum=0
		for value in B.PROBS[i]: sum+=value
		assert(sum==100 and B.PROBS[i].size()==6)
	assert(B.highest_quality(0)==2 and B.highest_quality(1)==3 and B.highest_quality(2)==5)
	# Ten models cover all C(5,2)=10 affix pairs, including the new skill-cost affix.
	assert(B.PAIRS.size()==10 and B.AFFIX.size()==5 and B.AFFIX_NAMES.size()==6)
	for part in 3: assert(B.MODELS[part].size()==10)
	var seen={}
	for pair in B.PAIRS:
		assert(pair.size()==2 and pair[0]!=pair[1])
		seen["%d-%d"%[mini(pair[0],pair[1]),maxi(pair[0],pair[1])]]=true
	assert(seen.size()==10 and seen.has("3-4"))
	# Check affixes without relying on a rare ancient drop.
	var found_affix=false
	for k in 160:
		assert(bag.unbox(2))
		for id in bag.reveal:
			if bag.items[id].affix>0:
				found_affix=true
				assert(bag.items[id].affix in range(1,B.AFFIX_NAMES.size()))
		while not bag.reveal.is_empty(): bag.advance()
		bag.items.clear()
	assert(found_affix)
	# Sets: same model index on two or three parts.
	var a=bag.add(0,3,0)
	var b=bag.add(1,3,0)
	var c=bag.add(2,3,0)
	bag.wear(a)
	assert(is_equal_approx(bag.attributes[3],B.ATTR[3][0]))
	bag.wear(b)
	assert(is_equal_approx(bag.attributes[3],B.ATTR[3][0]*2+8) and is_equal_approx(bag.extras["lucky"],0.0))
	bag.wear(c)
	assert(is_equal_approx(bag.attributes[3],B.ATTR[3][0]*3+8) and is_equal_approx(bag.extras["lucky"],0.5))
	bag.wear(a); bag.wear(b); bag.wear(c)
	assert(bag.attributes[3]==0.0 and is_equal_approx(bag.extras["lucky"],0.0) and bag.set_counts.is_empty())
	# Affix bonuses only apply while worn and stack with sets.
	var siphon=bag.add(1,7,3,3)
	bag.wear(siphon)
	assert(is_equal_approx(bag.extras["siphon"],B.AFFIX_VALUE[3][3]))
	bag.wear(siphon)
	var night=bag.add(2,8,4,4)
	bag.wear(night)
	assert(is_equal_approx(bag.extras["offline"],B.AFFIX_VALUE[4][4]))
	bag.wear(night)
	var blast=bag.add(0,6,5,1)
	bag.wear(blast)
	assert(is_equal_approx(bag.extras["blast"],B.AFFIX_VALUE[1][5]))
	bag.wear(blast)
	var harvest=bag.add(2,9,2,5)
	bag.wear(harvest)
	assert(is_equal_approx(bag.extras["harvest"],B.AFFIX_VALUE[5][2]))
	bag.wear(harvest)
	assert(is_equal_approx(bag.extras["blast"],0.0) and is_equal_approx(bag.extras["harvest"],0.0))
	# Skill cost affix and the 75% cap.
	var skill_run=Sim.new()
	skill_run.generate()
	skill_run.levels={0:1}
	skill_run.counts[0]=1
	skill_run.equipped=[0]
	skill_run.bag=Inv.new()
	var core=skill_run.bag.add(2,8,5,0)
	skill_run.bag.wear(core)
	assert(is_equal_approx(skill_run.bag.attributes[4],40.0))
	assert(is_equal_approx(skill_run.skill_cost_multiplier(),0.6))
	skill_run.energy=60.0
	assert(skill_run.activate(0) and is_equal_approx(skill_run.energy,0.0))
	skill_run.durations[0]=0.0
	skill_run.energy=59.0
	assert(not skill_run.activate(0))
	skill_run.bag.attributes[4]=999.0
	assert(is_equal_approx(skill_run.skill_cost(0),B.SKILL_COST[0]*0.25))
	# Supply tickets and stardust.
	var sup=Sim.new()
	sup.generate()
	sup.gems=0
	sup.counts[0]=1
	sup.supplies=[1,0,0]
	assert(sup.can_draw_skill() and sup.draw_skill()>=0 and sup.supplies[0]==0 and sup.gems==0)
	assert(not sup.can_draw_skill())
	sup.supplies=[0,1,0]
	assert(sup.expand_bag() and sup.bag.capacity==B.INVENTORY_BASE+B.INVENTORY_STEP and sup.gems==0 and sup.supplies[1]==0)
	assert(not sup.expand_bag())
	sup.supplies=[0,0,5]
	sup.bag=Inv.new()
	var target=sup.bag.add(0,0,0)
	var preview=sup.bag.preview(target,[],2)
	assert(preview.level==4 and preview.xp==4)
	assert(not sup.bag.merge(target,[],0))
	assert(not sup.bag.merge(target,[target],2))
	assert(sup.bag.merge(target,[],2))
	assert(sup.bag.items[target].level==4 and sup.bag.items[target].xp==4)
	# Supply drops reach every supply type.
	var drops={}
	for k in 1200:
		sup.supplies=[0,0,0]
		sup.vouchers=[0,0,0]
		sup.roll_supply(2)
		if sup.bag.supply_drop>=0:
			drops[sup.bag.supply_drop]=drops.get(sup.bag.supply_drop,0)+1
			assert(sup.bag.supply_drop in [0,1,2])
			if sup.bag.supply_drop==2: assert(sup.supplies[2]==B.SUPPLY_AMOUNT[2])
			else: assert(sup.supplies[sup.bag.supply_drop]==1)
		assert(sup.vouchers==[0,0,0])
	assert(drops.get(0,0)>0 and drops.get(1,0)>0 and drops.get(2,0)>0)
	# Save round trip, old-save defaults and invalid fields.
	var file=Sim.new()
	file.generate()
	file.supplies=[2,1,7]
	var fid=file.bag.add(0,9,5,2)
	file.bag.wear(fid)
	assert(file.buy_box(0,100000))
	var saved=bytes_to_var(var_to_bytes(file.pack()))
	var loaded=Sim.new()
	assert(loaded.restore(saved))
	assert(loaded.supplies==[2,1,7] and loaded.bag.items[fid].affix==2 and loaded.bag.supply_drop==file.bag.supply_drop)
	assert(loaded.bag.attributes==file.bag.attributes and loaded.bag.extras==file.bag.extras)
	saved.erase("supplies")
	saved.inventory.erase("supply_drop")
	for id in saved.inventory.items: saved.inventory.items[id].erase("affix")
	var old=Sim.new()
	assert(old.restore(saved) and old.supplies==[0,0,0] and old.bag.items[fid].affix==0 and old.bag.supply_drop==-1)
	var bad=saved.duplicate(true)
	bad.supplies=[1,2]
	assert(not Sim.new().restore(bad))
	bad=saved.duplicate(true)
	bad.supplies=[0,-1,0]
	assert(not Sim.new().restore(bad))
	bad=bytes_to_var(var_to_bytes(file.pack()))
	bad.inventory.supply_drop=4
	assert(not Sim.new().restore(bad))
	bad=bytes_to_var(var_to_bytes(file.pack()))
	bad.inventory.items[fid].affix=6
	assert(not Sim.new().restore(bad))
	bad=bytes_to_var(var_to_bytes(file.pack()))
	bad.inventory.items[fid].quality=6
	assert(not Sim.new().restore(bad))
	print("Ancient quality, 10 models, sets, affixes and supplies PASS")

func verify_inventory_limit():
	var run=Sim.new()
	run.generate()
	var bag=run.bag
	for j in 298: assert(bag.add(j%3,0,0)>0)
	for id in [1,2,3]: bag.wear(id)
	run.gems=1000
	run.vouchers=[0,1,0]
	assert(bag.space_needed(1)==4 and bag.space_needed(0)==0)
	assert(not run.buy_box(1,100000) and not run.buy_box(2,100000))
	assert(run.vouchers[1]==1 and run.gems==1000 and bag.reveal.is_empty())
	assert(run.buy_box(0,100000) and bag.items.size()==300)
	while not bag.reveal.is_empty(): bag.advance()
	assert(bag.add(0,0,0)==-1 and bag.serial==300)
	var free_at=bag.next_free
	assert(not run.buy_box(0,free_at) and bag.next_free==free_at and run.daily.tasks[4]==1)
	assert(bag.merge(1,[4,7,10,13,16,19]) and bag.items.size()==294)
	assert(run.buy_box(1,free_at) and run.vouchers[1]==0 and bag.items.size()==300)
	# Preserve gear and pending chest contents from saves over the new cap.
	var data=run.pack().duplicate(true)
	data.inventory.serial+=1
	var extra=data.inventory.serial
	data.inventory.items[extra]=data.inventory.items[1].duplicate()
	data.inventory.items[extra].id=extra
	var old=Sim.new()
	assert(old.restore(data) and old.bag.items.size()==301 and old.bag.reveal.size()==6)
	while not old.bag.reveal.is_empty(): old.bag.advance()
	assert(not old.buy_box(0,free_at) and old.bag.space_needed(0)==3)
	print("Shared 300 equipment limit, payment safety, merging and legacy saves PASS")

func verify_expansion():
	var run=Sim.new()
	run.generate()
	var old=run.pack()
	old.inventory.erase("capacity")
	assert(run.restore(old) and run.bag.capacity==300)
	run.gems=49
	assert(not run.expand_bag() and run.gems==49 and run.bag.capacity==300)
	run.gems=5850
	for j in 30:
		assert(run.bag.expansion_cost()==50+10*j)
		var before=run.gems
		assert(run.expand_bag() and run.gems==before-(50+10*j))
		assert(run.bag.capacity==310+10*j)
		if j==0:
			for k in 305: assert(run.bag.add(k%3,0,0)>0)
			assert(run.bag.space_needed(2)==1 and run.buy_box(0,1000))
			while not run.bag.reveal.is_empty(): run.bag.advance()
			var copy=Sim.new()
			assert(copy.restore(bytes_to_var(var_to_bytes(run.pack()))))
			run=copy
			run.stage=4
			assert(run.prestige() and run.bag.capacity==310 and run.bag.items.size()==307)
	assert(run.gems==0 and run.bag.capacity==600 and run.bag.expansion_cost()==0)
	run.gems=9999
	assert(not run.expand_bag() and run.gems==9999)
	for j in range(307,600): assert(run.bag.add(0,0,0)>0)
	assert(run.bag.add(0,0,0)==-1 and not run.buy_box(1,1000))
	for bad in [290,305,610,300.5]:
		var invalid=run.bag.pack()
		invalid.capacity=bad
		assert(not Inv.new().restore(invalid))
	print("Backpack expansion, all 30 prices, legacy, reload, prestige and cap PASS")

func verify_daily():
	var day=s.daily
	var start=s.gems
	for i in 4:
		if i>0:
			day.activity=B.DAILY_MINUTES[i]*60.0-1
			assert(s.collect(10+i)=="")
		day.activity=B.DAILY_MINUTES[i]*60.0
		var before=s.gems
		assert(s.collect(10+i)!="" and s.collect(10+i)=="")
		assert(s.gems-before==[10,30,50,80][i])
	assert(s.gems==start+170)
	assert(s.collect(20)!="" and s.collect(20)=="" and s.vouchers==[5,0,0])
	assert(s.collect(21)!="" and s.collect(21)=="" and s.vouchers==[15,5,0])
	assert(s.gems==start+170)
	s.collect(30)
	s.collect(31)
	assert(s.gold_multiplier()==10.0)
	day.step(301)
	assert(s.gold_multiplier()==1.0)
	day.tasks=B.GOALS.duplicate()
	assert(not day.ready(7))
	for i in 7: s.collect(i)
	assert(day.ready(7))
	assert(s.collect(7)!="" and s.gems==start+170+60 and not day.has_task())
	assert(not s.has_method("claim_milestone"))
	day.update_day(143999)
	assert(not day.ready(10))
	day.update_day(144000)
	assert(day.ready(10) and day.activity==0)
	print("Daily / boost PASS")

func verify_skills():
	s.supplies=[0,0,0]
	var draws=B.SKILLS.size()*B.THRESHOLDS[-1]-1
	s.gems=(draws+1)*B.SKILL_PRICE
	for i in draws:
		var drawn=s.draw_skill()
		assert(drawn>=0 and s.skill_reward==(drawn if s.counts[drawn]==1 else -1))
	assert(s.draw_skill()==-1)
	assert(s.counts.size()==9 and s.counts.min()==46 and s.counts.max()==46)
	assert(s.gems==B.SKILL_PRICE)
	assert(s.collection_full() and s.skill_level(0)==1 and s.skill_strength(0)==50)
	assert(not s.upgrade_skill(-1) and not s.upgrade_skill(9))
	var manual=Sim.new()
	assert(manual.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(manual.can_upgrade_skill(0) and manual.skill_level(0)==1)
	for level in range(2,11):
		assert(manual.upgrade_skill(0) and manual.skill_level(0)==level)
		assert(manual.skill_strength(0)==50+5*(level-1) and manual.counts[0]==46)
	assert(not manual.upgrade_skill(0) and manual.gems==B.SKILL_PRICE)
	manual.stage=4
	assert(manual.prestige() and manual.skill_level(0)==10 and manual.skill_level(1)==1)
	var invalid=manual.pack().duplicate(true)
	invalid.skill_upgrades[0]=10
	assert(not Sim.new().restore(invalid))
	for i in range(1,6): assert(s.toggle_skill(i))
	assert(not s.toggle_skill(6))
	s.counts.fill(1)
	s.skill_reward=-1
	s.energy=400
	assert(s.activate(1))
	for j in 5: s.hit(s.map.keys()[0],s.hp,Color.WHITE)
	assert(s.resonance_bonus()==3.0)
	s.resonant=1000
	assert(s.resonance_bonus()==100.0)
	s.advance_buffs(180.0)
	assert(s.resonance_bonus()==0.0 and s.resonant==0)
	s.energy=400
	assert(s.activate(2) and s.activate(3))
	assert(is_equal_approx(s.interval(0),B.PERIOD[0]/1.5) and s.gold_multiplier()==2.0)
	assert(not s.activate(4))
	s.energy=400
	assert(s.activate(4))
	assert(s.toggle_skill(4) and s.durations[4]==0.0)
	s.energy=400
	var before=s.map.size()
	assert(s.activate(5) and s.map.size()<before)
	print("Skills PASS")

func verify_new_skills():
	var run=Sim.new()
	run.levels={0:1}
	run.generate()
	var legacy=run.pack()
	legacy.erase("skill_upgrades")
	legacy.counts=[2,0,4,0,0,0]
	legacy.skill_reward=0
	legacy.durations=[0.0,0.0,2.5,0.0,0.0,0.0]
	legacy.equipped=[2,0]
	assert(run.restore(legacy))
	assert(run.skill_reward==-1)
	assert(run.skill_level(0)==2 and run.skill_level(2)==3 and run.skill_level(1)==0)
	assert(not run.upgrade_skill(0) and not run.upgrade_skill(1))
	var first_unlock=legacy.duplicate(true)
	first_unlock.counts[0]=1
	var pending=Sim.new()
	assert(pending.restore(first_unlock) and pending.skill_reward==0)
	assert(run.counts==[2,0,4,0,0,0,0,0,0] and run.durations.size()==9)
	assert(run.equipped==[2,0] and run.durations[2]==2.5 and not run.toggle_skill(B.RADAR))
	assert(legacy.counts.size()==6 and legacy.durations.size()==6)
	for i in [B.SIPHON,B.RADAR,B.METEORS]:
		run.counts[i]=1
		assert(run.toggle_skill(i))
	run.pilot=Vector2(0,-75)
	var near=Vector2i.ZERO
	var far=Vector2i(7,0)
	run.map={near:4,Vector2i.RIGHT:4,far:4}
	run.richness={near:Sim.GOLD_ORE,far:Sim.GOLD_ORE}
	run.diamonds={}
	assert(run.activate(B.SIPHON) and run.activate(B.RADAR))
	assert(run.energy==162 and run.gems==1 and run.map.size()==2)
	assert(run.map.has(far) and run.map.has(Vector2i.RIGHT))
	run.pilot=run.pos(far)+Vector2.UP*80
	run.tick(1.0/60)
	assert(run.gems==2 and not run.map.has(far))
	assert(run.toggle_skill(B.RADAR) and run.toggle_skill(B.SIPHON))
	run.generate()
	run.energy=run.capacity()
	run.cooldown[0]=100.0
	assert(run.activate(B.METEORS) and not run.activate(B.METEORS))
	assert(run.map.size()<run.total and run.energy==140)
	for k in 30: run.tick(1.0/60)
	var saved=Sim.new()
	assert(saved.restore(bytes_to_var(var_to_bytes(run.pack()))))
	assert(saved.durations==run.durations and saved.equipped==run.equipped)
	var blasts=1
	for k in 300:
		var before=saved.map.size()
		saved.tick(1.0/60)
		if saved.map.size()<before: blasts+=1
	assert(blasts==5 and saved.durations[B.METEORS]==0)
	print("Legacy skill slots, siphon, radar and five meteor strikes across reload PASS")

func verify_galaxy_perks():
	# --- 跨越星系 ---
	assert(B.GALAXIES.size()==4 and B.GALAXY_CAP==5)
	var run=Sim.new()
	run.stage=1
	run.generate()
	assert(run.galaxy_kind==0 and run.best_stage==1 and run.galaxy_name()=="均衡星系")
	assert(run.galaxy_unlocked(0) and not run.galaxy_unlocked(1) and not run.galaxy_unlocked(3))
	assert(not run.travel_galaxy(1) and not run.travel_galaxy(9) and not run.travel_galaxy(0))
	assert(run.richness.values().count(Sim.GOLD_ORE)==5 and run.richness.values().count(Sim.EXPLOSIVE)==3 and run.richness.values().count(Sim.BATTERY)==2)
	assert(run.diamonds.size() in [1,2,3])
	run.stage=4
	run.generate()
	assert(run.best_stage==4 and not run.galaxy_unlocked(1))
	run.gold_investments=5
	assert(run.travel_galaxy(1) and run.galaxy_kind==0)
	run.generate()
	assert(run.galaxy_name()=="黄金星系")
	assert(run.richness.values().count(Sim.GOLD_ORE)==30 and run.richness.values().count(Sim.EXPLOSIVE)==3 and run.richness.values().count(Sim.BATTERY)==2)
	assert(run.diamonds.size() in [1,2])
	var gold_cell=run.richness.keys().filter(func(a): return run.richness[a]==Sim.GOLD_ORE)[0]
	var gems=run.gems
	run.hit(gold_cell,run.hp,Color.WHITE)
	assert(run.gems==gems+2)
	var copy=Sim.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(run.pack()))))
	assert(copy.galaxy_kind==1 and copy.best_stage==4 and copy.richness==run.richness and copy.bonus_specials==run.bonus_specials)
	run.stage=8
	run.generate()
	run.crystal_investments=10
	assert(run.galaxy_unlocked(2) and not run.galaxy_unlocked(3) and not run.travel_galaxy(3))
	assert(run.travel_galaxy(2) and run.galaxy_kind==1)
	run.generate()
	assert(run.galaxy_kind==2)
	assert(run.richness.values().count(Sim.GOLD_ORE)==2 and run.richness.values().count(Sim.EXPLOSIVE)==3 and run.richness.values().count(Sim.BATTERY)==2)
	assert(run.diamonds.size() in range(7,12))
	run.map={Vector2i.ZERO:float(run.hp),Vector2i.RIGHT:float(run.hp),Vector2i.LEFT:float(run.hp)*4}
	run.richness={Vector2i.ZERO:Sim.DIAMOND_ORE}
	run.diamonds={Vector2i.ZERO:15}
	run.gems=0
	run.hit(Vector2i.ZERO,float(run.hp),Color.WHITE)
	assert(run.gems==15 and not run.map.has(Vector2i.ZERO))
	assert(is_equal_approx(run.map[Vector2i.RIGHT],float(run.hp)*0.5) and is_equal_approx(run.map[Vector2i.LEFT],float(run.hp)*3.5))
	run.stage=12
	run.generate()
	run.mastery[B.GRENADE]=9
	run.mastery[B.MISSILE]=9
	assert(run.galaxy_unlocked(3) and run.travel_galaxy(3) and run.galaxy_kind==2)
	run.generate()
	assert(run.galaxy_kind==3)
	assert(run.richness.values().count(Sim.GOLD_ORE)==5 and run.richness.values().count(Sim.EXPLOSIVE)==20 and run.richness.values().count(Sim.BATTERY)==1)
	run.map={Vector2i.ZERO:float(run.hp),Vector2i.RIGHT:1.0,Vector2i(2,0):float(run.hp),Vector2i.LEFT:float(run.hp)*4}
	run.richness={}
	run.diamonds={}
	run.hit(Vector2i.ZERO,float(run.hp),Color.WHITE)
	assert(not run.map.has(Vector2i.ZERO) and not run.map.has(Vector2i.RIGHT))
	assert(is_equal_approx(run.map[Vector2i(2,0)],float(run.hp)*0.75) and is_equal_approx(run.map[Vector2i.LEFT],float(run.hp)*3.75))
	run.stage=12
	run.points=0
	assert(run.prestige() and run.stage==1 and run.galaxy_kind==3 and run.best_stage==12 and run.levels.size()==1)
	assert(run.richness.values().count(Sim.EXPLOSIVE)==20)
	var clean=Sim.new()
	clean.stage=2
	clean.generate()
	var old=bytes_to_var(var_to_bytes(clean.pack()))
	old.erase("galaxy_kind")
	old.erase("best_stage")
	old.erase("bonus_specials")
	var legacy=Sim.new()
	assert(legacy.restore(old) and legacy.galaxy_kind==0 and legacy.best_stage==2 and legacy.richness==clean.richness)
	for bad_stage in [4,0]:
		var bad=bytes_to_var(var_to_bytes(clean.pack()))
		if bad_stage==4: bad.galaxy_kind=4
		else: bad.best_stage=0
		assert(not Sim.new().restore(bad))
	var bad_extra=bytes_to_var(var_to_bytes(clean.pack()))
	bad_extra.bonus_specials=[]
	assert(not Sim.new().restore(bad_extra))
	# --- 五项新永久属性 ---
	var p=Sim.new()
	p.stage=1
	p.generate()
	assert(B.PERKS.size()==11 and B.perk_value(B.SURVEY,3)==3 and B.perk_value(B.GRANT,5)==25000)
	assert(is_equal_approx(B.perk_value(B.RECHARGE,4),0.4) and B.perk_value(B.CRIT,5)==15 and B.perk_value(B.REST,2)==20)
	p.points=1000000
	for i in 6: assert(p.buy_perk(i))
	assert(p.rank(B.PROSPECTOR)==1 and p.perk_unlocked(B.SURVEY) and not p.perk_unlocked(B.GRANT))
	assert(p.buy_perk(B.SURVEY) and p.rank(B.SURVEY)==1 and p.perk_unlocked(B.GRANT))
	p.generate()
	assert(p.richness.values().count(Sim.GOLD_ORE)==6 and p.richness.values().count(Sim.BATTERY)==3 and p.richness.values().count(Sim.EXPLOSIVE)==3)
	assert(p.bonus_specials.size()==2)
	var later=Sim.new()
	var edited=bytes_to_var(var_to_bytes(p.pack()))
	edited.bonus[B.SURVEY-1]=4
	assert(later.restore(edited))
	assert(later.richness.values().count(Sim.GOLD_ORE)==6 and later.bonus_specials.size()==2)
	later.generate()
	assert(later.richness.values().count(Sim.GOLD_ORE)==9 and later.richness.values().count(Sim.BATTERY)==6 and later.bonus_specials.size()==8)
	var base_recharge=p.recharge()
	p.bonus[B.RECHARGE-1]=4
	assert(p.recharge()>base_recharge and is_equal_approx(p.recharge()-base_recharge,0.4))
	p.bonus[B.RECHARGE-1]=0
	var off=Sim.new()
	off.levels={0:1}
	off.stage=1
	off.generate()
	off.saved_at=1000
	var off_hi=Sim.new()
	var data=bytes_to_var(var_to_bytes(off.pack()))
	data.bonus[B.REST-1]=5
	assert(off_hi.restore(data) and off_hi.saved_at==1000)
	off.settle_offline(1000+3600)
	off_hi.settle_offline(1000+3600)
	assert(off.offline_coins>0 and off_hi.offline_coins>off.offline_coins and absf(off_hi.offline_coins-off.offline_coins*1.5)<=2.0)
	var off_coins=off_hi.coins
	off_hi.settle_offline(1000+3600)
	assert(off_hi.offline_time==0 and off_hi.coins==off_coins)
	var g=Sim.new()
	g.stage=4
	g.generate()
	g.points=100
	g.bonus[B.GRANT-1]=5
	assert(g.prestige() and g.coins==25000 and g.earned==0 and g.levels.size()==1)
	var g2=Sim.new()
	assert(g2.restore(bytes_to_var(var_to_bytes(g.pack()))) and g2.coins==25000 and g2.best_stage==4)
	var c0=Sim.new()
	c0.levels={0:1}
	c0.generate()
	var crit=Sim.new()
	crit.stage=1
	crit.generate()
	var cdata=bytes_to_var(var_to_bytes(crit.pack()))
	cdata.bonus[B.CRIT-1]=5
	assert(crit.restore(cdata))
	assert(c0.crit_chance()==0.0 and is_equal_approx(crit.crit_chance(),0.15))
	assert(is_equal_approx(crit.dps(0),c0.dps(0)*1.15))
	crit.map={Vector2i.ZERO:1.0e9}
	crit.richness={}
	crit.diamonds={}
	var crit_hits=0
	var crit_total=0.0
	for j in 200:
		var hp_before=crit.map[Vector2i.ZERO]
		crit.resolve_hits(0,[Vector2i.ZERO],crit.pos(Vector2i.ZERO),0.0,100.0,100.0)
		var loss=hp_before-crit.map[Vector2i.ZERO]
		if loss>150.0: crit_hits+=1
		crit_total+=loss
	assert(crit_hits>5 and crit_hits<60 and absf(crit_total/200.0-115.0)<6.0)
	c0.map={Vector2i.ZERO:1.0e9}
	c0.richness={}
	c0.diamonds={}
	var plain_total=0.0
	for j in 50:
		var before_hp=c0.map[Vector2i.ZERO]
		c0.resolve_hits(0,[Vector2i.ZERO],c0.pos(Vector2i.ZERO),0.0,100.0,100.0)
		plain_total+=before_hp-c0.map[Vector2i.ZERO]
	assert(is_equal_approx(plain_total,5000.0))
	g2.stage=4
	assert(g2.prestige() and g2.bonus[B.GRANT-1]==5 and g2.bonus[B.SURVEY-1]==0)
	var g3=Sim.new()
	assert(g3.restore(bytes_to_var(var_to_bytes(g2.pack()))) and g3.bonus==g2.bonus)
	print("Galaxies, unlock/travel traits, migration and five new perks PASS")

func verify_depth_tracking():
	assert(B.stars_for_stage(4)==30 and B.stars_for_stage(5)==42 and B.stars_for_stage(10)==162 and B.stars_for_stage(20)==702)
	var d=Sim.new()
	d.stage=3
	d.levels={0:1}
	d.generate()
	d.points=80
	assert(d.best_stage==3)
	d.depart(0.0)
	d.depart(2.0)
	assert(d.stage==4 and d.best_stage==4 and d.points==80)
	# Keep the existing wallet across first visits, repeat visits and reloads.
	var saved=bytes_to_var(var_to_bytes(d.pack()))
	var copy=Sim.new()
	assert(copy.restore(saved) and copy.points==80 and copy.best_stage==4)
	copy.stage=3
	copy.best_stage=4
	copy.generate()
	copy.depart(0.0)
	copy.depart(2.0)
	assert(copy.stage==4 and copy.points==80 and copy.best_stage==4)
	copy.depart(0.0)
	copy.depart(2.0)
	assert(copy.stage==5 and copy.points==80 and copy.best_stage==5)
	assert(copy.prestige() and copy.points==122)
	print("Best stage tracking without automatic stars PASS")

func verify_shop_boost():
	var run=Sim.new()
	run.generate()
	run.levels={0:1}
	run.offers=[]
	run.gems=1000
	assert(run.game_speed()==1.0 and run.speed_boost==0.0)
	assert(run.buy_speed_boost() and run.gems==1000-B.SPEED_BOOST_COST and is_equal_approx(run.speed_boost,B.SPEED_BOOST_TIME))
	assert(run.game_speed()==B.SPEED_BOOST_MULT)
	assert(run.buy_speed_boost() and is_equal_approx(run.speed_boost,B.SPEED_BOOST_TIME*2))
	run.advance_boost(120.0)
	assert(is_equal_approx(run.speed_boost,480.0) and run.game_speed()==2.0)
	run.advance_boost(480.0)
	assert(run.speed_boost==0.0 and run.game_speed()==1.0)
	run.gems=B.SPEED_BOOST_COST-1
	assert(not run.buy_speed_boost() and run.gems==B.SPEED_BOOST_COST-1)
	run.gems=100
	assert(run.buy_speed_boost())
	var copy=Sim.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(run.pack()))) and is_equal_approx(copy.speed_boost,300.0) and copy.game_speed()==2.0)
	var legacy=run.pack()
	legacy.erase("speed_boost")
	var old=Sim.new()
	assert(old.restore(legacy) and old.speed_boost==0.0 and old.game_speed()==1.0)
	var bad=run.pack()
	bad.speed_boost=-1.0
	assert(not Sim.new().restore(bad))
	bad.speed_boost=NAN
	assert(not Sim.new().restore(bad))
	bad.speed_boost=30
	assert(not Sim.new().restore(bad))
	copy.saved_at=10000
	copy.settle_offline(10000+120)
	assert(is_equal_approx(copy.speed_boost,180.0))
	copy.settle_offline(10000+1000)
	assert(copy.speed_boost==0.0)
	print("Shop 2x speed boost purchase, stacking, save roundtrip and offline decay PASS")

func verify_paid_prestige():
	var free=Sim.new()
	free.stage=4
	free.daily.update_day(500000)
	free.gems=250
	var gain=free.prestige_value()
	assert(gain>0 and free.daily.ready(40))
	assert(free.prestige(true) and free.points==gain*2 and free.gems==250 and not free.daily.ready(40) and free.stage==1)
	assert(not free.prestige(true))
	free.stage=4
	assert(free.prestige(true,true) and free.points==gain*4 and free.gems==50 and not free.daily.ready(40) and free.stage==1)
	var paid=Sim.new()
	paid.stage=4
	paid.daily.update_day(500000)
	paid.gems=100
	assert(not paid.prestige(true,true) and paid.gems==100 and paid.stage==4 and paid.points==0 and paid.daily.ready(40))
	paid.gems=200
	assert(paid.prestige(true,true) and paid.points==gain*2 and paid.gems==0 and paid.stage==1 and paid.daily.ready(40))
	print("Daily free and 200-diamond paid prestige double rewards PASS")

func verify_stars():
	var rewards=[0,0,0,30,42,58,78,102,130,162,198]
	for j in rewards.size():
		s.stage=j+1
		assert(s.prestige_value()==rewards[j])
		if j<3:
			assert(not s.prestige() and not s.prestige(true))
			assert(s.points==0 and s.daily.ready(40) and s.stage==j+1)
	s.stage=4
	s.earned=0
	assert(s.prestige_value()==30)
	s.earned=1010000
	s.coins=500
	s.draw_offers()
	assert(s.equip(s.offers[1]))
	assert(s.coins==0 and s.prestige_value()==30)
	var items=s.bag.items.size()
	assert(s.prestige() and s.points==30 and s.bag.items.size()==items and s.daily.ready(40))
	assert(s.stage==1 and s.prestige_value()==0 and s.earned==0)
	s.stage=5
	assert(s.prestige(true) and s.points==114)
	s.stage=4
	assert(not s.prestige(true) and s.points==114 and s.stage==4)
	assert(s.train(8) and s.feature(8)==2 and s.points==44)
	s.points=100000000
	assert(s.slots==3 and B.PERK_LIMIT[0]==4)
	for cost in [100,570,1500,3500]:
		var before=s.points
		assert(s.buy_perk(0) and s.points==before-cost)
	var balance=s.points
	assert(not s.buy_perk(0) and s.slots==7 and s.points==balance)
	assert(s.levels.size()==1)
	for j in 6:
		s.draw_offers()
		s.coins=9999999
		assert(s.offers.size()==mini(3,B.WEAPONS.size()-1-j))
		assert(s.equip(s.offers[0]))
	s.draw_offers()
	assert(s.levels.size()==7 and not s.can_unlock() and s.offers.is_empty())
	for i in B.WEAPONS.size():
		while s.mastery[i]<B.spec_limit(i): assert(s.train(i))
		assert(not s.train(i))
	s.generate()
	for j in 500: s.tick(1.0/60)
	var clone=Sim.new()
	assert(clone.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(clone.pack()==s.pack())
	var invalid=s.pack()
	invalid.slots=8
	assert(not Sim.new().restore(invalid))
	print("Seven slots / stars / permanent upgrades PASS")
