extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B

class GuaranteedRoll extends Sim:
	func perk_roll(id:int)->bool:
		return rank(id)>0

func _initialize():
	seed(420)
	check_perks()
	check_payment()
	check_mining()
	check_collapse()
	check_hologram()
	check_hologram_upgrades()
	check_hologram_flight()
	check_patterns()
	check_impact_upgrades()
	check_shower()
	check_missiles()
	check_new_weapon_contract()
	print("Expansion PASS")
	quit()

func reload_state(s):
	var restored=Sim.new()
	assert(restored.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(restored.pack()==s.pack())
	return restored

func check_perks():
	var s=Sim.new()
	s.generate()
	s.points=100000
	for i in B.PERKS.size():
		var before=s.points
		for j in range(i+1,B.PERKS.size()):
			assert(not s.perk_unlocked(j) and not s.buy_perk(j))
		assert(s.points==before and s.buy_perk(i))
		assert(s.points==before-B.perk_cost(i,0))
	for i in [B.LUCKY,B.MINER,B.PROSPECTOR]:
		for rank in range(1,B.PERK_LIMIT[i]+1):
			assert(B.perk_value(i,rank)==[rank+1,rank*5,rank*4][i-3])
			if rank<B.PERK_LIMIT[i]: assert(s.buy_perk(i))
		var before=s.points
		assert(not s.buy_perk(i) and s.points==before)
	s.stage=4
	assert(s.prestige() and s.bonus==[1,1,9,10,5,1,1,1,1,1])
	reload_state(s)
	var old=s.pack()
	old.mastery=old.mastery.slice(0,10)
	old.bonus=[2,1]
	old.slots=3
	old.offers=[0,1,2,3].filter(func(i): return not old.levels.has(i)).slice(0,3)
	old.diamonds={}
	for key in ["shots","holo_pos","holo_angle","holo_cooldown","holo_scan","holo_lock"]: old.erase(key)
	assert(s.restore(old) and s.bonus==[2,1,0,0,0,0,0,0,0,0] and s.mastery.size()==14)
	assert(not s.buy_perk(1) and s.buy_perk(0) and s.perk_unlocked(B.LUCKY))
	print("Perk order, caps and legacy purchases PASS")

func check_payment():
	var s=GuaranteedRoll.new()
	s.bonus=[1,1,9,0,0,0,0,0,0,0]
	assert(not s.expand_bag() and s.draw_skill()==-1 and not s.buy_box(2,100))
	s.gems=250
	assert(s.expand_bag() and s.saved_gems==50 and s.gems==250)
	assert(s.draw_skill()>=0 and s.saved_gems==100 and s.gems==250)
	assert(s.buy_box(2,100) and s.saved_gems==250 and s.gems==250)
	s.saved_gems=0
	while not s.bag.reveal.is_empty(): s.bag.advance()
	s.vouchers[1]=1
	assert(s.buy_box(1,100) and s.vouchers[1]==0 and s.saved_gems==0)
	while not s.bag.reveal.is_empty(): s.bag.advance()
	assert(s.buy_box(0,100) and s.saved_gems==0)
	print("Diamond waiver and free or voucher transactions PASS")

func check_mining():
	var s=GuaranteedRoll.new()
	s.slots=4
	s.bonus=[1,1,1,10,5,0,0,0,0,0]
	s.levels={0:1}
	for j in 200:
		s.generate()
		assert(s.diamonds.size() in range(2,9))
		if s.diamonds.size()==8: break
	assert(s.diamonds.size()==8)
	var cell=s.diamonds.keys()[0]
	s.hit(cell,s.hp,Color.WHITE)
	assert(s.coins==floori(2*s.ore_value()) and s.gems==s.diamonds[cell])
	var loaded=reload_state(s)
	assert(not loaded.map.has(cell) and loaded.diamonds==s.diamonds)
	var invalid=s.pack()
	invalid.bonus=[1,1,1,10,4,0,0,0,0,0]
	assert(not Sim.new().restore(invalid))
	print("Double gold, unchanged gems, eight ore cap and no refill PASS")

func field(i:int):
	var s=Sim.new()
	s.levels={i:1}
	s.generate()
	s.map={}
	s.richness={}
	s.diamonds={}
	s.pilot=Vector2(-100,0)
	s.target=Vector2i.ZERO
	for x in 7: s.map[Vector2i(x,0)]=1000.0
	return s

func check_collapse():
	var s=field(B.COLLAPSE)
	s.fire(B.COLLAPSE)
	var shot=s.ordnance.shots[0]
	s.ordnance.advance(s,shot.delay*0.5)
	assert(s.map[shot.cell]==1000.0)
	s.ordnance.advance(s,shot.delay*0.5)
	assert(shot.pulses==1 and s.map[shot.cell]<1000.0 and s.map[Vector2i.ZERO]<1000.0)
	var mid=reload_state(s)
	mid.ordnance.advance(mid,2.0)
	assert(mid.ordnance.shots.is_empty() and mid.map[Vector2i(6,0)]==1000)
	assert(is_equal_approx(1000-mid.map[shot.cell],s.force(B.COLLAPSE)))
	s.mastery[B.COLLAPSE]=1
	assert(s.feature(B.COLLAPSE)>shot.radius)
	print("Delayed collapse, radius, six pulses and mid-effect restore PASS")

func check_hologram():
	var s=field(B.HOLOGRAM)
	assert(s.copied_weapons()==[0])
	s.levels={B.HOLOGRAM:10,3:1,0:1}
	assert(s.copied_weapons()==[3])
	s.mastery[B.HOLOGRAM]=1
	assert(s.copied_weapons()==[3,0] and s.holo_range()==64)
	s.fire(B.HOLOGRAM)
	assert(s.grenades.size()==1 and s.grenades[0].copy and s.combat_log.keys()==[B.HOLOGRAM])
	assert(s.pilot==Vector2(-100,0) and s.pilot.distance_to(s.holo_pos)<=s.holo_range()+0.01)
	var mid=reload_state(s)
	mid.advance_grenades(1.0)
	assert(mid.combat_log.keys()==[B.HOLOGRAM] and mid.combat_log[B.HOLOGRAM].damage>s.combat_log[B.HOLOGRAM].damage)
	s.mastery[B.HOLOGRAM]=B.spec_limit(B.HOLOGRAM)
	s.pilot=Vector2(-700,0)
	for j in 100: s.advance_hologram(0.016)
	assert(is_inf(s.holo_range()) and s.pilot.distance_to(s.holo_pos)>240)
	print("Projected patterns, range, own cooldowns and attribution PASS")

func check_hologram_upgrades():
	var id=B.HOLOGRAM
	var s=field(id)
	s.points=100000
	var total=0
	for step in 18: total+=roundi(B.STAR_PRICE[id]*pow(1.28,step))
	var changes=[]
	for step in B.spec_limit(id):
		var before=[s.feature(id),s.holo_range(),s.force(0,0,false,true,true),s.interval(0,false,true)]
		assert(not s.train(id,step+1))
		assert(s.train(id,step))
		var after=[s.feature(id),s.holo_range(),s.force(0,0,false,true,true),s.interval(0,false,true)]
		var changed=[]
		for k in 4:
			if before[k]!=after[k]: changed.append(k)
		assert(changed.size()==1)
		changes.append(changed[0])
	assert(changes==[0,1,2,3,0,1,2,3,1,2,3,1,2,3,1,2,3,1,2,3])
	assert(s.points==100000-total and not s.train(id))
	var old=field(id).pack()
	old.erase("holo_split")
	old.erase("holo_velocity")
	for count in 19:
		old.mastery[id]=count
		var loaded=Sim.new()
		assert(loaded.restore(old))
		var extra=mini(2,B.spec_steps(count))
		assert(loaded.mastery[id]==count+extra and loaded.feature(id)==1+extra)
		assert(loaded.holo_range()==B.HOLO_RANGE[B.spec_steps(count)])
		assert(B.spec_rank(id,loaded.mastery[id],B.Spec.DAMAGE)==floori((count+1)/3.0))
		assert(B.spec_rank(id,loaded.mastery[id],B.Spec.SPEED)==floori(count/3.0))
		reload_state(loaded)
	old.mastery[id]=19
	assert(not Sim.new().restore(old))
	print("Independent hologram steps, total cost and legacy bundles PASS")

func check_hologram_flight():
	var escort=field(B.HOLOGRAM)
	escort.map={Vector2i(90,90):1000.0}
	escort.heading=-PI/2
	for frame in 90:
		escort.pilot+=Vector2.UP*1.25
		escort.advance_hologram(1.0/60)
		assert(escort.holo_lock==Sim.NONE)
	assert(absf(angle_difference(escort.holo_angle,-PI/2))<0.01)
	var s=field(B.HOLOGRAM)
	s.map={Vector2i.ZERO:1000.0,Vector2i.RIGHT:1000.0}
	s.holo_pos=Vector2(-95,40)
	s.target=Vector2i.RIGHT
	s.advance_hologram(0.016)
	assert(s.holo_lock==Vector2i.ZERO)
	# Changing the pilot's aim must not pull the projection off a live rock.
	for frame in 180:
		s.target=Vector2i.ZERO if frame%30<15 else Vector2i.RIGHT
		var angle=s.holo_angle
		s.advance_hologram(1.0/60)
		assert(s.holo_lock==Vector2i.ZERO)
		assert(absf(angle_difference(angle,s.holo_angle))<=0.151)
	assert(s.holo_velocity.length()<0.01 and s.map[Vector2i.ZERO]<1000)
	s.map.erase(Vector2i.ZERO)
	s.advance_hologram(0.016)
	assert(s.holo_lock==Vector2i.RIGHT)
	s.pilot=Sim.pos(Vector2i.RIGHT)-Vector2(229,0)
	for frame in 180:
		s.advance_hologram(1.0/60)
		assert(s.holo_pos.distance_to(s.pilot)<=64.001)
	assert(s.map[Vector2i.RIGHT]<1000 and s.holo_velocity.length()<0.01)
	s.pilot.x-=5
	s.advance_hologram(0.016)
	assert(s.holo_lock==Sim.NONE)
	reload_state(s)
	# Track a moving pilot near the leash limit, then through a live ore field.
	var moving=field(B.HOLOGRAM)
	moving.map={Vector2i.ZERO:1000.0}
	moving.pilot=Vector2(215,0)
	moving.holo_pos=Vector2(151,0)
	var last_motion=Vector2.ZERO
	for frame in 600:
		var previous=moving.holo_pos
		moving.pilot=Vector2.from_angle(frame*0.006)*215.0
		moving.advance_hologram(1.0/60)
		var motion=moving.holo_pos-previous
		assert(moving.holo_lock==Vector2i.ZERO and moving.pilot.distance_to(moving.holo_pos)<64.001)
		assert(motion.length()<=3.51 and motion.dot(last_motion)>=0)
		if frame>60: assert(absf(angle_difference(moving.holo_angle,motion.angle()))<0.05)
		last_motion=motion
	assert(moving.map[Vector2i.ZERO]<990)
	moving.generate()
	for frame in 1800:
		var previous=moving.holo_pos
		moving.tick(1.0/60)
		assert(moving.pilot.distance_to(moving.holo_pos)<=64.001)
		if previous.is_finite(): assert(previous.distance_to(moving.holo_pos)<3.51)
	assert(moving.stats[0]>0)
	var saw=field(B.HOLOGRAM)
	saw.levels[9]=1
	saw.mastery[9]=18
	saw.mastery[B.HOLOGRAM]=20
	saw.map={Vector2i.ZERO:1000.0}
	for frame in 360:
		saw.saw_angle+=2.7/60
		saw.advance_hologram(1.0/60)
	assert(absf(saw.holo_pos.length()-saw.saw_orbit())<0.01 and saw.map[Vector2i.ZERO]<1000)
	print("Stable projection lock, smooth aim, edge firing and release PASS")

func check_patterns():
	for i in B.WEAPONS.size():
		if i==B.HOLOGRAM: continue
		var s=field(B.HOLOGRAM)
		s.levels[i]=10
		s.mastery[i]=B.spec_limit(i)
		s.mastery[B.HOLOGRAM]=B.spec_limit(B.HOLOGRAM)
		s.holo_pos=Vector2(-110,0)
		s.fire(B.HOLOGRAM)
		assert(s.holo_cooldown.has(i) and s.cooldown.is_empty())
		s.advance_grenades(1.0)
		s.advance_blades(1.0)
		s.sweeps.advance(s,1.0)
		s.ordnance.advance(s,2.0)
		assert(s.combat_log.keys()==[B.HOLOGRAM] and s.combat_log[B.HOLOGRAM].damage>0)
	var burst=field(B.HOLOGRAM)
	burst.levels={0:1,3:1,B.HOLOGRAM:1}
	burst.mastery[B.HOLOGRAM]=1
	burst.holo_pos=Vector2(-110,0)
	burst.target=Sim.NONE
	burst.map[Vector2i.ZERO]=1.0
	burst.fire(B.HOLOGRAM)
	assert(not burst.map.has(Vector2i.ZERO) and burst.grenades.size()==1)
	var fleet=field(B.HOLOGRAM)
	fleet.slots=B.MAX_SLOTS
	for cell in fleet.map: fleet.map[cell]=1.0e12
	fleet.levels={13:1,11:1,1:10,0:10,2:1,3:1,9:5}
	for rank in range(B.spec_limit(B.HOLOGRAM)+1):
		fleet.mastery[B.HOLOGRAM]=rank
		assert(fleet.copied_weapons()==[13,1,0].slice(0,3 if rank>=5 else (2 if rank>=1 else 1)))
	fleet.holo_pos=Vector2(-110,0)
	fleet.fire(B.HOLOGRAM)
	assert(fleet.holo_cooldown.keys()==[13,1,0] and fleet.ordnance.shots.size()==1)
	assert(fleet.grenades.is_empty() and fleet.blades.size()==1)
	var loaded=reload_state(fleet)
	assert(loaded.copied_weapons()==[13,1,0])
	loaded.generate()
	assert(loaded.ordnance.shots.is_empty() and loaded.holo_cooldown.is_empty() and not loaded.holo_pos.is_finite())
	print("All 13 attack patterns and first three equipped weapons only PASS")

func impact_stats(s,id:int)->Array:
	return [s.feature(id),s.impact_radius(id),s.missile_pierce(),s.force(id),s.interval(id)]

func check_impact_upgrades():
	for id in [B.SHOWER,B.MISSILE]:
		var s=field(id)
		s.points=100000
		var old=field(id).pack()
		old.erase("impact_split")
		old.mastery[B.HOLOGRAM]=20
		var changes=[]
		var total=0
		for count in 19:
			old.mastery[id]=count
			var loaded=Sim.new()
			assert(loaded.restore(old) and loaded.mastery[B.HOLOGRAM]==20)
			var stage=B.spec_steps(count)
			assert(loaded.feature(id)==B.FEATURES[id][stage])
			assert(loaded.impact_radius(id)==(B.METEOR_RADII if id==B.SHOWER else B.MISSILE_RADII)[stage])
			if id==B.MISSILE: assert(loaded.missile_pierce()==floori(stage/2.0))
			while s.mastery[id]<loaded.mastery[id]:
				var step=s.mastery[id]
				var before=impact_stats(s,id)
				assert(not s.train(id,step+1) and s.train(id,step))
				var after=impact_stats(s,id)
				var changed=[]
				for k in before.size():
					if before[k]!=after[k]: changed.append(k)
				assert(changed.size()==1)
				changes.append(changed[0])
				reload_state(s)
			assert(s.points==100000-total)
			total+=roundi(B.STAR_PRICE[id]*pow(1.28,count))
		var sequence=[0,1,3,4,0,1,3,4] if id==B.SHOWER else [0,1,3,4,0,1,2,3,4]
		assert(changes==sequence+sequence+sequence)
		# Two appended radius nodes extend the impact radius beyond 70 / 84.
		var extra=field(id)
		extra.points=1000000
		extra.mastery[id]=B.spec_limit(id)-2
		var before_radius=extra.impact_radius(id)
		for k in 2:
			assert(extra.train(id))
			assert(extra.impact_radius(id)>before_radius)
			before_radius=extra.impact_radius(id)
		assert(not extra.train(id))
		assert(is_equal_approx(extra.impact_radius(id),float((B.METEOR_RADII if id==B.SHOWER else B.MISSILE_RADII)[-1])))
		old.mastery[id]=19
		assert(not Sim.new().restore(old))
	print("Shower and missile upgrades, exact bundle prices and migration PASS")

func check_shower():
	var s=field(B.SHOWER)
	var initial=s.interval(B.SHOWER)
	s.mastery[B.SHOWER]=4
	s.fire(B.SHOWER)
	assert(s.interval(B.SHOWER)<initial and s.ordnance.shots.size()==3)
	var cells=[]
	for shot in s.ordnance.shots:
		assert(shot.cell in s.map and shot.cell not in cells and shot.radius>B.METEOR_RADII[0])
		cells.append(shot.cell)
	var mid=reload_state(s)
	mid.ordnance.advance(mid,1.0)
	for cell in cells: assert(mid.map[cell]<1000)
	assert(mid.ordnance.shots.is_empty() and mid.combat_log.has(B.SHOWER))
	print("Shower targets, size, frequency and impacts PASS")

func check_missiles():
	var s=field(B.MISSILE)
	s.fire(B.MISSILE)
	s.map.erase(s.target)
	s.ordnance.advance(s,0.1)
	assert(s.ordnance.shots[0].cell!=s.target)
	var mid=reload_state(s)
	mid.ordnance.advance(mid,0.5)
	assert(mid.map[Vector2i.RIGHT]<1000 and mid.map[Vector2i(2,0)]<1000 and mid.ordnance.shots.is_empty())
	s=field(B.MISSILE)
	s.mastery[B.MISSILE]=7
	s.fire(B.MISSILE)
	assert(s.ordnance.shots.size()==3 and s.missile_pierce()==1)
	s.ordnance.shots.resize(1)
	s.ordnance.advance(s,0.35)
	assert(s.ordnance.shots.size()==1 and s.ordnance.shots[0].visited==[s.target])
	assert(s.map[Vector2i(2,0)]==1000)
	s.ordnance.advance(s,0.2)
	assert(s.ordnance.shots.is_empty() and s.map[Vector2i(2,0)]<1000)
	s.generate()
	assert(s.ordnance.shots.is_empty())
	print("Homing, splash and piercing PASS")

func check_new_weapon_contract():
	# Appended save IDs stay stable and carry their own levels and permanent routes.
	assert(B.WEAPONS.slice(10,14)==["质引塌缩","全息影像","流星群","导弹轰炸"])
	assert(B.COLLAPSE==10 and B.HOLOGRAM==11 and B.SHOWER==12 and B.MISSILE==13)
	var run=Sim.new()
	run.slots=4
	run.levels={B.COLLAPSE:3,B.HOLOGRAM:2,B.SHOWER:4,B.MISSILE:5}
	run.mastery[B.COLLAPSE]=7
	run.mastery[B.HOLOGRAM]=8
	run.mastery[B.SHOWER]=9
	run.mastery[B.MISSILE]=10
	run.generate()
	run.map={Vector2i.ZERO:run.hp}
	run.target=Vector2i.ZERO
	var loaded=reload_state(run)
	assert(loaded.levels==run.levels and loaded.mastery==run.mastery)
	assert(loaded.feature_rank(B.COLLAPSE)==B.spec_rank(B.COLLAPSE,7,B.Spec.FEATURE))
	assert(loaded.feature_rank(B.HOLOGRAM)==B.spec_rank(B.HOLOGRAM,8,B.Spec.FEATURE))
	# SHOWER is a permanently upgraded, cooldown-driven weapon with weapon damage.
	# The METEORS skill spends energy once, ignores weapon cooldowns and uses skill radius.
	var s=field(B.SHOWER)
	s.counts[B.METEORS]=1
	s.equipped=[B.METEORS]
	s.durations.fill(0.0)
	s.energy=s.capacity()
	s.cooldown.clear()
	var before=s.map.size()
	s.fire(B.SHOWER)
	var shots=s.ordnance.shots.size()
	assert(shots>0 and s.energy==s.capacity() and not s.combat_log.has(B.SHOWER))
	assert(s.activate(B.METEORS))
	assert(s.energy==s.capacity()-B.SKILL_COST[B.METEORS] and s.durations[B.METEORS]==B.SKILL_TIME[B.METEORS])
	assert(s.map.values().min()<1000.0 and s.ordnance.shots.size()==shots and not s.combat_log.has(B.SHOWER))
	s.ordnance.advance(s,2.0)
	assert(s.ordnance.shots.is_empty() and s.combat_log.has(B.SHOWER) and s.combat_log[B.SHOWER].damage>0)
	assert(not s.combat_log.has(B.METEORS) and s.interval(B.SHOWER)!=B.SKILL_TIME[B.METEORS])
	# The skill does not refill via weapon cooldown slots and is saved by collection counts.
	var saved=reload_state(s)
	assert(saved.counts[B.METEORS]==1 and saved.durations[B.METEORS]==s.durations[B.METEORS])
	# Legacy bundle migration keeps all four new weapons usable and their IDs unmoved.
	var old=field(B.MISSILE).pack()
	old.erase("impact_split")
	old.mastery[B.HOLOGRAM]=18
	old.mastery[B.SHOWER]=0
	old.mastery[B.MISSILE]=7
	var migrated=Sim.new()
	assert(migrated.restore(old))
	var stage=B.spec_steps(7)
	assert(migrated.mastery[B.HOLOGRAM]==18)
	assert(migrated.mastery[B.SHOWER]==B.spec_routes[B.SHOWER].legacy[0])
	assert(migrated.mastery[B.MISSILE]==B.spec_routes[B.MISSILE].legacy[7])
	assert(migrated.feature(B.SHOWER)==B.FEATURES[B.SHOWER][0])
	assert(migrated.missile_pierce()==floori(stage/2.0))
	assert(migrated.feature(B.MISSILE)==B.FEATURES[B.MISSILE][stage])
	assert(migrated.impact_radius(B.MISSILE)==B.MISSILE_RADII[stage])
	print("New weapon IDs, save contract, SHOWER vs METEORS distinction and migration PASS")
