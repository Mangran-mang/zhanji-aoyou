extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B
const Bonds=Sim.Bonds
const CENTER=Vector2i.ZERO

func _initialize():
	check_unlocks()
	check_catalog()
	check_lightning_and_layers()
	check_explosions()
	check_sweeps()
	check_gravity()
	check_wing()
	print("Weapon bonds PASS")
	quit()

func field(ids:Array,unlock_all:bool=true):
	var s=Sim.new()
	s.stage=4
	if unlock_all:
		s.points=3800
		for id in Bonds.NAMES.size():
			if id!=Bonds.ROTORS: assert(s.unlock_bond(id))
		assert(s.points==0)
	s.slots=B.MAX_SLOTS
	for i in ids: s.levels[i]=1
	s.generate()
	s.map={}
	s.richness={}
	s.diamonds={}
	s.pilot=Vector2(-100,0)
	s.heading=0.0
	s.target=CENTER
	for x in 10: s.map[Vector2i(x,0)]=100000.0
	return s

func reload_run(s):
	var loaded=Sim.new()
	assert(loaded.restore(bytes_to_var(var_to_bytes(s.pack()))))
	return loaded

func check_unlocks():
	assert(Bonds.COST==[300,800,500,300,300,300,800,0,100,100,100,100,100])
	var free=field([1,9],false)
	assert(free.unlocked_bonds==[Bonds.ROTORS] and free.bonded(Bonds.ROTORS))
	assert(not free.unlock_bond(Bonds.ROTORS) and not free.unlock_bond(-1) and not free.unlock_bond(13))
	assert(is_equal_approx(free.interval(9),B.PERIOD[9]/1.2))
	for id in Bonds.MEMBERS.size():
		if id==Bonds.ROTORS: continue
		var s=field(Bonds.MEMBERS[id],false)
		assert(not s.bonded(id))
		var cost=Bonds.COST[id]
		s.points=cost-1
		assert(not s.unlock_bond(id) and s.points==cost-1)
		s.points=cost*2
		s.save_due=false
		assert(s.unlock_bond(id) and s.points==cost and s.save_due and s.bonded(id))
		assert(not s.unlock_bond(id) and s.points==cost)
		var restored=reload_run(s)
		assert(restored.bonded(id) and restored.points==cost)
		assert(restored.prestige() and restored.bond_unlocked(id) and not restored.bonded(id))
		var stars=restored.points
		restored=reload_run(restored)
		restored.levels=s.levels.duplicate()
		assert(restored.bonded(id) and restored.points==stars)
		var legacy=s.pack()
		legacy.erase("unlocked_bonds")
		assert(restored.restore(legacy) and restored.points==cost and restored.unlocked_bonds==[Bonds.ROTORS])
		assert(not restored.bonded(id))
	for invalid in [true,[-1],[13],["0"],[1,1]]:
		var data=free.pack()
		data.unlocked_bonds=invalid
		assert(not Sim.new().restore(data))
	var locked=field([0,2,4,11,8,6],false)
	assert(locked.laser_layers()==0)
	assert(locked.interval(4)==B.PERIOD[4] and locked.interval(8)==B.PERIOD[8])
	locked.advance_hologram(0.01)
	assert(locked.wing.is_empty())
	locked=field([3,12,13,10,2],false)
	assert(is_equal_approx(locked.grenade_radius(),62.5))
	assert(Bonds.power(locked,12)==1.0 and Bonds.power(locked,13)==1.0)
	locked.count_explosion(Vector2.ZERO)
	assert(locked.explosion_count==0)
	locked=field([11,0,4,10,9,1,7])
	locked.advance_hologram(0.01)
	locked.ordnance.launch(locked,10,locked.pilot,CENTER,1.0,1.0,false)
	locked.sweeps.scatter_blades(locked,Vector2.ZERO)
	var old=locked.pack()
	old.erase("unlocked_bonds")
	var migrated=Sim.new()
	assert(migrated.restore(old) and migrated.wing.is_empty() and migrated.sweeps.waves.is_empty())
	assert(migrated.ordnance.shots.size()==1 and not migrated.ordnance.shots[0].has("saw_damage"))
	locked=field([3,12,13])
	for k in 21: locked.count_explosion(Vector2.ZERO)
	old=locked.pack()
	old.erase("unlocked_bonds")
	migrated=Sim.new()
	assert(migrated.restore(old) and migrated.ordnance.shots.is_empty())
	migrated.count_explosion(Vector2.ZERO)
	assert(migrated.explosion_count==1)
	print("Permanent bond costs, locked combat, migration and prestige PASS")

func check_catalog():
	assert(Bonds.NAMES.size()==13 and Bonds.EFFECTS.size()==Bonds.MEMBERS.size())
	for i in B.WEAPONS.size():
		assert(Bonds.for_weapon(i).size()==2)
	for id in Bonds.MEMBERS.size():
		var ids=Bonds.MEMBERS[id]
		assert(Bonds.EFFECTS[id].size()==ids.size()-1)
		var s=field([ids[0]])
		assert(not s.bonded(id))
		s.coins=10000
		for j in range(1,ids.size()):
			var i=ids[j]
			s.offers=[i]
			var before=s.levels.duplicate()
			var preview=s.dps(i)
			assert(s.levels==before and s.equip(i) and s.bonded(id,j+1))
			assert(is_equal_approx(preview,s.dps(i)))
		for i in ids:
			if id in [Bonds.ROTORS,Bonds.SALVO,Bonds.TEMPEST]:
				assert(is_equal_approx(s.interval(i),B.PERIOD[i]/1.2))
			if id in [Bonds.FALL,Bonds.SIEGE,Bonds.MIRROR]:
				assert(is_equal_approx(Bonds.power(s,i),1.2))
		var old=s.pack()
		old.erase("wing")
		old.erase("explosion_count")
		var legacy=Sim.new()
		assert(legacy.restore(old) and legacy.bonded(id,ids.size()))
		assert(legacy.prestige() and not legacy.bonded(id))

func check_lightning_and_layers():
	var s=field([8])
	s.map.erase(Vector2i.RIGHT)
	s.fire(8)
	assert(s.map[Vector2i(2,0)]==100000)
	s.levels[4]=1
	s.fire(8)
	assert(s.map[Vector2i(2,0)]<100000)
	s.map[Vector2i.RIGHT]=100000.0
	s.fire(4)
	assert(s.map[Vector2i(7,0)]<100000 and s.map[Vector2i(8,0)]==100000)
	s=field([0,2])
	s.fire(0)
	for layer in [1,2]:
		assert(is_equal_approx(100000-s.map[Vector2i(layer,0)],s.per_hit(0)*0.5*(1+0.15*layer)))
	assert(s.map[Vector2i(3,0)]==100000)
	s.fire(2)
	assert(is_equal_approx(100000-s.map[Vector2i(5,0)],s.per_hit(2)*1.75))
	assert(s.map[Vector2i(6,0)]==100000 and Bonds.pierce_scale(9)==1.75)

func check_explosions():
	var s=field([3,13])
	assert(is_equal_approx(s.grenade_radius(),81.25) and is_equal_approx(s.impact_radius(13),52.0))
	s.count_explosion(Vector2.ZERO)
	assert(s.explosion_count==0)
	s.levels[12]=1
	s.launch_grenade(s.pilot,Vector2.ZERO)
	s.advance_grenades(0.7)
	s.fire(12)
	s.fire(13)
	s.ordnance.advance(s,1.0)
	assert(s.explosion_count==4)
	for i in 15: s.count_explosion(Vector2.ZERO)
	s=reload_run(s)
	assert(s.explosion_count==19)
	s.fire_from(13,s.pilot,CENTER,true)
	s.ordnance.advance(s,1.0)
	assert(s.explosion_count==19)
	s.fire(13)
	s.ordnance.advance(s,1.0)
	assert(s.explosion_count==0 and s.ordnance.shots.size()==1 and s.ordnance.shots[0].giant)
	s=reload_run(s)
	var before=s.map[CENTER]
	s.ordnance.advance(s,0.8)
	assert(s.map[CENTER]<before and s.explosion_count==0 and s.ordnance.shots.is_empty())
	s.count_explosion(Vector2.ZERO)
	s.generate()
	assert(s.explosion_count==1)
	assert(s.prestige() and s.explosion_count==0)

func check_sweeps():
	var s=field([1,7])
	s.mastery[7]=1
	s.fire(7)
	assert(s.sweeps.waves[0].back_scale==0.75)
	s.sweeps.advance(s,1.0)
	s.deploy_blade(Vector2.ZERO,false)
	s.advance_blades(0.92)
	assert(s.sweeps.waves.size()==1 and s.sweeps.waves[0].mini and s.sweeps.waves[0].count==6)
	s=reload_run(s)
	var before=s.map[Vector2i(3,0)]
	s.sweeps.advance(s,1.0)
	assert(s.map[Vector2i(3,0)]<before and s.sweeps.waves.is_empty())
	s=field([6,5])
	s.fire(6)
	s.sweeps.advance(s,0.39)
	assert(not s.combat_log.has(5))
	s=reload_run(s)
	s.sweeps.advance(s,0.02)
	assert(s.combat_log[5].damage>0 and s.fx.filter(func(e): return e[0]=="pellet").size()==12)
	var damage=s.combat_log[5].damage
	s.sweeps.advance(s,2.0)
	assert(s.combat_log[5].damage==damage)

func check_gravity():
	var s=field([10,9])
	s.ordnance.launch(s,10,s.pilot,CENTER,1.0,1.0,false)
	s=reload_run(s)
	var shot=s.ordnance.shots[0]
	assert(shot.has("saw_damage"))
	s.ordnance.advance(s,shot.delay)
	assert(s.combat_log[9].damage>0 and s.map[Vector2i(2,0)]<100000.0)
	var first=s.ordnance.saw_center(shot,0)
	s.ordnance.advance(s,0.12)
	assert(first.distance_to(s.ordnance.saw_center(shot,0))>10.0)
	s.ordnance.advance(s,3.0)
	assert(s.ordnance.shots.is_empty())

func check_wing():
	var s=field([11,0,4])
	s.map={CENTER:100000.0}
	s.advance_hologram(0.0)
	assert(s.holo_pos.y>0 and s.wing.holo_pos.y<0)
	assert(is_equal_approx(s.combat_log[11].damage,s.per_hit(0,true,true)*1.5))
	var loaded=reload_run(s)
	assert(loaded.wing==s.wing and loaded.holo_cooldown==s.holo_cooldown)
	loaded.advance_hologram(0.01)
	assert(loaded.map==s.map)
	var bad=s.pack().duplicate(true)
	bad.wing.holo_angle=NAN
	assert(not Sim.new().restore(bad))
	assert(loaded.prestige() and loaded.wing.is_empty())
