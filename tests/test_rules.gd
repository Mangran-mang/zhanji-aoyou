extends SceneTree
const Sim = preload("res://src/game/flight.gd")

func _initialize():
	verify_ore_income()
	verify_specials()
	verify_diamonds()
	verify_transfer()
	var s=Sim.new()
	s.generate()
	assert(s.offers.size()==3)
	var pool=s.offers.duplicate()
	assert(s.equip(pool[1]) and not s.equip(pool[2]))
	s.draw_offers()
	assert(s.offers.size()==3 and not s.offers.has(pool[1]))
	assert(not s.equip(s.offers[0]))
	var copy=Sim.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(copy.offers==s.offers)
	copy.coins=500
	assert(copy.equip(copy.offers[1]) and copy.coins==0)
	for i in Sim.WEAPONS.size():
		s.levels={i:1}
		s.generate()
		s.acquire()
		s.fire(i)
		for lv in range(2,101):
			var d=s.force(i,lv)
			var prev=s.force(i,lv-1)
			assert(d>prev)
			if lv in [10,25,50,100]: assert(d>prev*1.9)
	s.energy=180.0
	var dmg=s.force(8)
	s.activate()
	assert(s.boost>0 and s.energy==80.0 and s.force(8)==dmg)
	assert(is_equal_approx(s.recharge(),0.6))
	s.gear[1]=4
	assert(is_equal_approx(s.recharge(),1.32))
	var a=Vector2i.ZERO
	var b=Vector2i.RIGHT
	var c=Vector2i.DOWN
	s.map={a:s.hp,b:s.hp,c:s.hp}
	s.richness={a:Sim.EXPLOSIVE,b:Sim.BATTERY,c:Sim.GOLD_ORE}
	var before=s.coins
	s.hit(a,s.hp,Color.WHITE)
	assert(s.map.is_empty() and s.energy==130.0 and s.coins==before+12*s.reward)
	s.generate()
	s.saved_at=10000
	var prior=s.coins
	s.settle_offline(10000+90000)
	assert(s.offline_time==8*3600 and s.coins>prior and s.energy==400.0)
	prior=s.coins
	s.settle_offline(10000+90000)
	assert(s.coins==prior)
	# A partially mined pre-change V3 planet keeps exactly the same ore locations.
	s.generate(false,1.0)
	s.levels={0:5,4:2}
	s.offers=[]
	s.map.erase(Vector2i.ZERO)
	var existing=s.pack()
	existing.erase("radius_scale")
	existing.erase("skills_folded")
	existing.erase("approach")
	assert(copy.restore(existing))
	assert(copy.total==421 and copy.map.size()==420 and copy.richness==s.richness)
	assert(copy.radius==s.radius and not copy.skills_folded)
	var restored=Sim.new()
	assert(restored.restore(copy.pack()) and restored.total==421)
	var prior_hp=existing.duplicate(true)
	prior_hp.erase("ore_hp")
	prior_hp.erase("grenades")
	prior_hp.erase("blades")
	prior_hp.map={Vector2i.RIGHT:2,Vector2i.LEFT:4}
	var migrated=Sim.new()
	assert(migrated.restore(prior_hp) and migrated.map.size()==2)
	assert(migrated.map==prior_hp.map)
	prior_hp.ore_hp=7
	prior_hp.map={Vector2i.RIGHT:3.5,Vector2i.LEFT:7}
	assert(migrated.restore(prior_hp) and migrated.hp==4)
	assert(migrated.map[Vector2i.RIGHT]==2 and migrated.map[Vector2i.LEFT]==4)
	assert(migrated.restore(migrated.pack()) and migrated.map[Vector2i.RIGHT]==2)
	restored.map.clear()
	for k in 112: restored.tick(1.0/60)
	assert(restored.stage==2 and restored.total==1615 and restored.radius_scale==1.8)
	s.generate(false,1.5)
	s.map.erase(Vector2i.ZERO)
	assert(copy.restore(s.pack()) and copy.total==955 and copy.map==s.map and copy.radius_scale==1.5)
	s.generate(true)
	s.levels={0:5,4:2}
	# Use a valid V2 offer pool even when the random draft earlier contained 0 or 4.
	s.offers=[1,2,3]
	var old=s.pack()
	old.mastery=old.mastery.slice(0,9)
	old.boost=s.boost
	for key in Sim.V3_KEYS+["inventory","daily"]: old.erase(key)
	old.version=2
	var invalid=old.duplicate(true)
	invalid.offers=[0,2,3]
	assert(not copy.restore(invalid))
	assert(copy.restore(old) and copy.mastery.size()==Sim.WEAPONS.size() and copy.levels=={0:5,4:2})
	old.version=1
	old.energy=55.0
	for key in ["offers","saved_at","legacy_planet"]: old.erase(key)
	assert(copy.restore(old))
	assert(copy.total==265 and copy.legacy_planet and copy.energy==220.0)
	if FileAccess.file_exists("user://pilot_1.dat"):
		var file=FileAccess.open("user://pilot_1.dat",FileAccess.READ)
		var data=file.get_var(false)
		assert(data is Dictionary and copy.restore(data))
		assert(copy.map==data.map and copy.coins==data.coins and copy.levels==data.levels)
		print("Local legacy save read-only migration PASS")
	if FileAccess.file_exists("user://pilot_3.dat"):
		var f=FileAccess.open("user://pilot_3.dat",FileAccess.READ)
		var live=f.get_var(false)
		var prior_state=Sim.new()
		assert(prior_state.restore(live))
		assert(prior_state.map.keys()==live.map.keys() and prior_state.coins==live.coins)
		if live.get("ore_hp",4 if live.stage==1 else 8)==prior_state.hp or live.stage>2 or live.legacy_planet:
			assert(prior_state.map==live.map)
		assert(prior_state.radius_scale==live.get("radius_scale",1.0))
		print("Existing V3 read-only check PASS")
	print("Rules PASS")
	quit()

func verify_ore_income():
	var s=Sim.new()
	s.visuals=false
	s.levels={0:1}
	var previous=0
	var previous_total=0
	for stage in range(1,43):
		s.stage=stage
		s.generate()
		var price=Sim.B.ore_price(stage)
		assert(price>previous and s.reward==price)
		if stage<=5: assert(price==[4,6,9,13,19][stage-1])
		var total=(s.total+7*s.richness.values().count(Sim.GOLD_ORE))*price
		assert(total>previous_total)
		var before=s.coins
		var remainder=s.fraction
		s.richness.erase(Vector2i.ZERO)
		s.hit(Vector2i.ZERO,s.hp,Color.WHITE)
		assert(s.coins-before==floori(price*1.2+remainder+0.0000001) and s.earned==s.coins)
		previous=price
		previous_total=total
	print("Increasing ore income across galaxies and late growth PASS")

func verify_specials():
	for stage in [1,2,5,10,11,30]:
		var s=Sim.new()
		s.stage=stage
		s.generate()
		assert(s.diamonds.size() in [1,2,3])
		assert(s.richness.size()==10+s.diamonds.size())
		for a in s.diamonds:
			assert(s.map.has(a) and s.richness[a]==Sim.DIAMOND_ORE)
			assert(s.diamonds[a]>=5 and s.diamonds[a]<=20)
		for k in 3: assert(s.richness.values().count(k+1)==Sim.B.SPECIAL_COUNTS[k])
		for a in s.richness.keys().slice(0,4): s.map.erase(a)
		var copy=Sim.new()
		assert(copy.restore(bytes_to_var(var_to_bytes(s.pack()))))
		assert(copy.richness==s.richness and copy.map==s.map)
		assert(copy.diamonds==s.diamonds)
		assert(copy.richness.keys().filter(func(a): return copy.map.has(a)).size()==6+s.diamonds.size())
	print("Planet special counts and persistence PASS")

func verify_diamonds():
	assert(Sim.B.DIAMOND_REWARD==Vector2i(5,20))
	var s=Sim.new()
	s.levels={0:1}
	s.generate()
	var total=0
	for a in s.diamonds:
		s.hit(a,s.hp-1,Color.WHITE)
		assert(s.gems==total)
		total+=s.diamonds[a]
		s.hit(a,1,Color.WHITE)
		s.hit(a,1,Color.WHITE)
		assert(s.gems==total and not s.map.has(a))
	var copy=Sim.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(copy.diamonds==s.diamonds and copy.gems==total)
	for a in copy.diamonds:
		assert(not copy.map.has(a))
		copy.hit(a,s.hp,Color.WHITE)
	assert(copy.gems==total)
	# Old saves get diamonds only from ordinary cells that still exist.
	var old=s.pack()
	old.erase("diamonds")
	var ordinary=s.map.keys().filter(func(a): return not s.richness.has(a))[0]
	var special=s.richness.find_key(Sim.GOLD_ORE)
	old.map={ordinary:1,special:s.hp}
	assert(copy.restore(old))
	assert(copy.diamonds.keys()==[ordinary] and copy.map==old.map)
	assert(copy.richness[special]==Sim.GOLD_ORE)
	var saved=copy.pack()
	var loaded=Sim.new()
	assert(loaded.restore(saved) and loaded.diamonds==copy.diamonds)
	for pair in [[1,5],[12,12],[150,20]]:
		saved.diamonds[ordinary]=pair[0]
		assert(loaded.restore(saved.duplicate(true)) and loaded.gems==total)
		assert(loaded.diamonds[ordinary]==pair[1])
		loaded.hit(ordinary,1,Color.WHITE)
		assert(loaded.gems==total+pair[1])
	saved.diamonds[ordinary]=151
	assert(not loaded.restore(saved))
	# Blast and direct hits share one payout, even with gold boosts active.
	s.map={Vector2i.ZERO:4,Vector2i.LEFT:4,Vector2i.RIGHT:4}
	s.richness={Vector2i.ZERO:Sim.EXPLOSIVE,Vector2i.LEFT:Sim.DIAMOND_ORE,Vector2i.RIGHT:Sim.DIAMOND_ORE}
	s.diamonds={Vector2i.LEFT:5,Vector2i.RIGHT:20}
	s.daily.timers=[300.0,300.0]
	s.hit(Vector2i.ZERO,4,Color.WHITE)
	assert(s.map.is_empty() and s.gems==total+25)
	# A full crystal planet can exceed the standard three-ore limit.
	s.gold_investments=5
	s.crystal_investments=10
	s.galaxy_kind=2
	s.generate()
	assert(s.diamonds.size() in range(7,12))
	assert(loaded.restore(s.pack()) and loaded.diamonds==s.diamonds)
	print("Diamond payouts, chain reactions, migration and no respawn PASS")

func verify_transfer():
	var s=Sim.new()
	s.stage=10
	s.levels={0:10}
	s.generate()
	s.map.clear()
	s.heading=PI/2
	var dt=1.0/60
	for frame in 234:
		var old=s.pilot
		var direction=s.heading
		s.tick(dt)
		var move=s.pilot-old-s.origin_shift
		assert(move.length()>=Sim.CRUISE*dt-0.001 and move.length()<=Sim.B.TRANSFER_SPEED*dt+0.001)
		assert(absf(angle_difference(direction,s.heading))<0.07)
		if frame>50: assert(move.y<0 and absf(move.x)<0.001)
		if frame==45 or frame==158:
			var copy=Sim.new()
			assert(copy.restore(bytes_to_var(var_to_bytes(s.pack()))))
			assert(copy.pilot==s.pilot and copy.approach==s.approach and copy.warp==s.warp)
			s=copy
		if s.stage==11:
			assert(s.map.size()==s.total and s.pilot.y>s.radius)
			if s.approach>0: assert(not s.activate())
		assert(s.gems==5 and s.stats[2]==1 and s.daily.tasks[6]==1)
	assert(s.stage==11 and s.approach==0 and s.warp==0)
	assert(absf(s.pilot.y-s.radius-Sim.B.APPROACH_GAP)<0.01)
	s.tick(dt)
	assert(s.target!=Sim.NONE and not s.cooldown.is_empty())
	print("Continuous transfer and mid-flight reload PASS")
