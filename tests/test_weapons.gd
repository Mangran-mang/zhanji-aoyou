extends SceneTree
const Sim=preload("res://src/game/flight.gd")
func _initialize():
	if "--compare-sweeps" in OS.get_cmdline_user_args():
		for stage in [1,3]:
			for ids in [[6],[7],[6,7],[7,6]]: benchmark(stage,ids)
		print("Sweep comparison PASS")
		quit()
		return
	check_laser()
	check_laser_growth()
	check_blade()
	check_blade_aim()
	check_saws()
	check_damage()
	check_grenade_aim()
	check_shotgun()
	check_storm()
	for i in Sim.WEAPONS.size(): benchmark(1,[i])
	print("Weapons PASS")
	quit()

func benchmark(stage:int,ids:Array):
	seed(2111)
	var model=Sim.new()
	model.visuals=false
	model.stage=stage
	var names=[]
	for i in ids:
		model.levels[i]=10
		names.append(Sim.WEAPONS[i])
	model.generate()
	var cleanup_start=0.0
	var cleared=0.0
	# A lone projection now fires a single base pulse per 0.5 s, plus time seeking ore.
	var timeout=800 if ids==[Sim.B.HOLOGRAM] else 700
	for k in range(60*(timeout if stage==1 else 2500)):
		var p=model.pilot
		if k%900==0 and model.energy>=100: model.activate()
		model.tick(1.0/60)
		if model.stage>stage: break
		if cleanup_start==0 and model.map.size()<=10: cleanup_start=model.elapsed
		if cleared==0 and model.map.is_empty(): cleared=model.elapsed
		assert(p.distance_to(model.pilot)>=Sim.CRUISE/60.0-0.001)
	assert(model.stage==stage+1 and cleared>0)
	var damage=0.0
	for i in ids: damage+=model.combat_log[i].damage
	print("Planet %d  %s  bulk %.2fs  last <=10 %.2fs  clear %.2fs  transfer end %.2fs  effective DPS %.2f"%[
		stage," + ".join(names),cleanup_start,cleared-cleanup_start,cleared,model.elapsed,damage/cleared])

func check_laser():
	var s=Sim.new()
	s.generate()
	s.target=Vector2i.ZERO
	s.richness={}
	var expected=[4,3,3,2,2,2,2,2,2,1]
	for lv in range(1,11):
		s.levels={0:lv}
		s.map={s.target:s.hp}
		var shots=0
		while not s.map.is_empty() and shots<20:
			s.fire(0)
			shots+=1
		print("Laser level ",lv," shots ",shots)
		assert(shots==expected[lv-1])

func check_laser_growth():
	var s=Sim.new()
	var front=Vector2i.ZERO
	s.target=front
	# A line of three rocks never turns into a third hit via a second lock.
	for axis in Sim.DIRS:
		s.pilot=-Sim.pos(axis)*3
		for rank in [0,1,2]:
			s.levels={0:10}
			s.mastery[0]=3*rank
			s.map={front:100.0,axis:100.0,axis*2:100.0}
			s.fx.clear()
			s.fire(0)
			var damage=s.per_hit(0)
			assert(is_equal_approx(100-s.map[front],damage))
			assert(is_equal_approx(100-s.map[axis],damage*0.5 if rank>0 else 0.0))
			assert(s.map[axis*2]==100)
			var rays=s.fx.filter(func(e): return e[0]=="laser")
			assert(rays.size()==1 and rays[0][2].is_equal_approx(Sim.pos(axis) if rank>0 else Vector2.ZERO))
	# Two separated rows at 60 degrees. Both beams can pierce independently.
	s.pilot=Sim.pos(Vector2i(-3,0))
	var side=Vector2i(0,-3)
	var back=Vector2i(1,-4)
	for rank in [0,1]:
		s.mastery[0]=rank
		s.map={front:100.0,side:100.0}
		s.fire(0)
		assert(is_equal_approx(100-s.map[front],s.per_hit(0)))
		assert(is_equal_approx(100-s.map[side],s.per_hit(0) if rank>0 else 0.0))
	# Even a stale lock three rows deep cannot bypass the surface.
	s.target=Vector2i(2,0)
	s.map={front:100.0,Vector2i.RIGHT:100.0,s.target:100.0}
	s.fire(0)
	assert(s.map[front]<100 and s.map[Vector2i.RIGHT]<100 and s.map[s.target]==100)
	s.target=front
	for rank in [0,1,3]:
		s.mastery[0]=3*rank
		s.map={front:100.0,Vector2i.RIGHT:100.0,side:100.0,back:100.0}
		s.fx.clear()
		s.combat_log.clear()
		s.fire(0)
		var damage=s.per_hit(0)
		var split=rank>0
		assert(s.fx.filter(func(e): return e[0]=="laser").size()==(2 if split else 1))
		assert(is_equal_approx(100-s.map[side],damage if split else 0.0))
		assert(is_equal_approx(100-s.map[back],damage*0.5 if split else 0.0))
		assert(is_equal_approx(s.combat_log[0].damage,damage*(3 if split else 1)))
		if rank<3: assert(is_equal_approx(s.combat_log[0].damage,s.dps(0)*s.interval(0)))
	s.mastery[0]=Sim.B.spec_limit(0)
	s.map={front:1000.0}
	s.fx.clear()
	s.fire(0)
	assert(s.feature(0)==Sim.B.FEATURES[0][-1] and is_equal_approx(1000-s.map[front],s.per_hit(0)))
	assert(s.fx.filter(func(e): return e[0]=="laser").size()==1)
	s.mastery[0]=1
	s.map={front:0.5,Vector2i.RIGHT:1.0,side:0.25,back:100.0}
	s.combat_log.clear()
	s.fire(0)
	assert(s.combat_log[0].kills==3 and is_equal_approx(s.combat_log[0].damage,1.75+4*1.0))
	s.levels={0:5,Sim.B.HOLOGRAM:1}
	s.map={front:100.0,Vector2i.RIGHT:100.0,side:100.0,back:100.0}
	s.combat_log.clear()
	s.fire_from(0,s.pilot,front,true)
	assert(s.combat_log.keys()==[Sim.B.HOLOGRAM])
	assert(is_equal_approx(s.combat_log[Sim.B.HOLOGRAM].damage,s.dps(Sim.B.HOLOGRAM)*s.interval(0,false,true)))
	print("Laser penetration, split, isolated ore, overkill and hologram PASS")

func check_blade():
	var s=Sim.new()
	s.visuals=false
	s.levels={1:10}
	s.generate()
	s.richness={}
	var center=Vector2i.ZERO
	var outside=Vector2i(2,0)
	var base=s.force(1)
	var direct=s.per_hit(1)
	var splash=s.per_hit(1,false)
	assert(is_equal_approx(base,2*9.79) and is_equal_approx(direct*9,base))
	s.points=40
	assert(s.train(1) and s.feature(1)==4 and s.hits_per_volley(1)==12)
	assert(is_equal_approx(s.force(1),base*4/3) and is_equal_approx(s.per_hit(1),direct))
	assert(is_equal_approx(s.single_dps(1),direct*12/s.interval(1)))
	s.target=center
	s.map={center:100.0,outside:100.0}
	for u in Sim.DIRS: s.map[u]=100.0
	s.fire(1)
	# Four arms begin on the axes. Other hexes at 120 and 60 degrees follow in order.
	assert(is_equal_approx(s.map[center],100-direct))
	assert(is_equal_approx(s.map[Vector2i.RIGHT],100-splash))
	var first=Vector2i(-1,1)
	var second=Vector2i.DOWN
	assert(s.map[first]==100 and s.map[second]==100)
	s.advance_blades(0.03)
	assert(is_equal_approx(s.map[first],100-splash) and s.map[second]==100)
	var mid=Sim.new()
	assert(mid.restore(bytes_to_var(var_to_bytes(s.pack()))))
	mid.advance_blades(0.03)
	assert(is_equal_approx(mid.map[first],100-splash) and is_equal_approx(mid.map[second],100-splash))
	mid.advance_blades(0.24)
	for turn in range(1,4):
		if turn>1: mid.advance_blades(0.30)
		assert(is_equal_approx(mid.map[center],100-direct*4*turn))
		for u in Sim.DIRS: assert(is_equal_approx(mid.map[u],100-splash*4*turn))
	assert(mid.blades.is_empty() and mid.map[outside]==100.0)
	assert(is_equal_approx(mid.combat_log[1].damage,12*(direct+6*splash)))
	# A pre-change save has already paid for the entire first turn.
	var old=s.pack()
	old.blades[0].cuts=1
	old.blades[0].direct=base/3
	old.blades[0].area=splash*3
	old.map={center:100.0}
	assert(mid.restore(old))
	mid.advance_blades(0.26)
	assert(mid.map[center]==100)
	mid.advance_blades(1.0)
	assert(is_equal_approx(mid.map[center],100-base*2/3))
	s.generate()
	assert(s.blades.is_empty())
	s.target=center
	s.richness={}
	s.map={center:0.5,Vector2i.RIGHT:100.0}
	s.fire(1)
	assert(not s.map.has(center))
	s.target=Vector2i.RIGHT
	s.advance_blades(1.0)
	assert(is_equal_approx(s.map[s.target],100-splash*12) and s.combat_log[1].kills==1)
	for arms in range(3,10):
		s.mastery[1]=[0,1,4,8,12,16,20][arms-3]
		s.target=center
		s.map={center:10000.0}
		for u in Sim.DIRS: s.map[u]=10000.0
		s.fire(1)
		var count=1
		for frame in 54:
			var before=s.map[center]
			s.advance_blades(1.0/60)
			if before>s.map[center]: count+=1
			if (frame+1)%18==0: assert(count==arms*(frame+1)/18.0)
		assert(s.blades.is_empty() and is_equal_approx(10000-s.map[center],s.force(1)))
		for u in Sim.DIRS: assert(is_equal_approx(10000-s.map[u],s.force(1,0,false,false)))
	print("Blade sweeps, 3-9 arms, save migration and destroyed center PASS")

func check_blade_aim():
	var s=Sim.new()
	s.levels={1:1}
	s.pilot=Vector2(0,-110)
	s.target=Vector2i.ZERO
	var cluster=Vector2i(3,0)
	s.map={s.target:100.0,cluster:100.0}
	for u in Sim.DIRS: s.map[cluster+u]=100.0
	s.fire(1)
	assert(s.blades[0].center==s.pos(cluster))
	s.advance_blades(1.0)
	assert(s.map[s.target]==100 and s.map[cluster]<100)
	for u in Sim.DIRS: assert(s.map[cluster+u]<100)
	s.generate()
	s.acquire()
	var edge=s.rocks_in_radius(s.pos(s.target),s.blade_radius()).size()
	s.fire(1)
	var group=s.rocks_in_radius(s.blades[0].center,s.blade_radius()).size()
	assert(group>edge)
	print("Blade inward placement ",edge," -> ",group," ores PASS")

func check_saws():
	var s=Sim.new()
	s.target=Vector2i.ZERO
	var old=0
	s.levels={9:10}
	for pair in [[0,0,18.0],[3,1,24.0],[4,2,24.0],[9,3,36.0],[18,5,48.0],[23,8,66.0]]:
		s.mastery[9]=pair[0]
		assert(s.feature_rank(9)==pair[1] and is_equal_approx(s.saw_radius(),pair[2]) and is_equal_approx(s.saw_orbit(),120.0+4.0*pair[1]))
		s.map={s.target:1000.0}
		s.pilot=Vector2.LEFT*(s.saw_orbit()+s.saw_radius()+Sim.R+1)
		s.fire(9)
		assert(s.map[s.target]==1000)
		s.pilot.x+=2
		s.fire(9)
		assert(s.map[s.target]<1000)
	for rank in [0,18]:
		s.levels={9:1}
		s.mastery[9]=rank
		s.generate()
		s.map={Vector2i.ZERO:s.hp}
		s.pilot=Vector2(0,-70)
		for k in 3600:
			s.tick(1.0/60)
			if s.map.is_empty(): break
		assert(s.map.is_empty())
	print("Saw reach, growth and isolated ores PASS")

func check_damage():
	var s=Sim.new()
	s.levels={0:10,3:10}
	s.generate()
	s.pilot=Vector2(0,100)
	s.target=Vector2i.ZERO
	s.map={s.target:1000.0}
	s.richness={}
	s.elapsed=8.0
	var blast=2*34.05*5/6.9
	for k in 4: s.fire(0)
	s.fire(3)
	assert(is_equal_approx(s.map[s.target],968.0) and s.grenades.size()==1)
	s.advance_grenades(0.2)
	assert(is_equal_approx(s.map[s.target],968.0))
	var mid=Sim.new()
	assert(mid.restore(bytes_to_var(var_to_bytes(s.pack()))))
	mid.advance_grenades(0.5)
	assert(mid.grenades.is_empty() and is_equal_approx(mid.map[s.target],968.0-blast))
	# Destroying the target in flight must not teleport the explosion to a new target.
	mid.target=Vector2i.ZERO
	mid.fire(3)
	mid.map={Vector2i.RIGHT:100.0,Vector2i(4,0):100.0}
	mid.target=Vector2i(4,0)
	mid.advance_grenades(0.6)
	assert(mid.map[Vector2i.RIGHT]<100 and mid.map[mid.target]==100)
	s.advance_grenades(0.5)
	assert(is_equal_approx(s.map[s.target],968.0-blast))
	assert(is_equal_approx(s.damage_share(0),100.0*32.0/(32.0+blast)))
	for u in Sim.DIRS: s.map[u]=100.0
	s.map[Vector2i(1,1)]=100.0
	s.map[Vector2i(3,0)]=100.0
	# Isolate falloff from automatic selection of a denser blast center.
	s.launch_grenade(s.pilot,s.pos(s.target))
	s.advance_grenades(0.6)
	assert(s.map[Vector2i.RIGHT]>100-blast and s.map[Vector2i.RIGHT]<s.map[Vector2i(1,1)])
	assert(s.map[Vector2i(1,1)]<100 and s.map[Vector2i(3,0)]==100)
	var best=s.combat_log[3].best
	assert(best>6*blast and best<8*blast)
	assert(is_equal_approx(s.measured_dps(3),(blast+best)/8))
	s.map={s.target:1.0}
	s.fire(3)
	s.advance_grenades(0.6)
	assert(is_equal_approx(s.combat_log[3].damage,1+blast+best) and s.combat_log[3].kills==1)
	var clone=Sim.new()
	assert(clone.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(clone.combat_log==s.combat_log and clone.measured_dps(3)==0.0)
	clone.stage=4
	assert(clone.prestige() and clone.combat_log==s.combat_log)
	print("Laser vs grenade, overkill and lifetime totals PASS")

func check_grenade_aim():
	var s=Sim.new()
	s.levels={3:1}
	s.pilot=Vector2(0,-110)
	s.target=Vector2i.ZERO
	s.map={s.target:100.0}
	var cluster=Vector2i(3,0)
	s.map[cluster]=100.0
	for u in Sim.DIRS: s.map[cluster+u]=100.0
	s.fire(3)
	assert(s.grenades[0].end==s.pos(cluster))
	s.advance_grenades(0.6)
	assert(s.map[s.target]==100 and s.map[cluster]<100)
	for u in Sim.DIRS: assert(s.map[cluster+u]<100)
	for level in [1,10,25]:
		s.levels[3]=level
		s.generate()
		s.acquire()
		var radius=s.grenade_radius()
		var edge=s.rocks_in_radius(s.pos(s.target),radius).size()
		s.fire(3)
		var center=s.grenades[0].end
		var covered=s.rocks_in_radius(center,radius).size()
		print("Grenade level ",level,": ",edge," -> ",covered," ores")
		assert(covered>edge and center.length()<s.pos(s.target).length())
	print("Grenade density and inward aim PASS")

func check_shotgun():
	var s=Sim.new()
	s.levels={5:1}
	s.pilot=Vector2(0,-75)
	s.target=Vector2i.ZERO
	for x in range(-2,3): s.map[Vector2i(x,0)]=100.0
	s.fire(5)
	assert(s.fx.filter(func(e): return e[0]=="pellet").size()==5)
	for a in s.map: assert(s.map[a]<100)
	for rank in range(0,19,3):
		s.mastery[5]=rank
		s.fx.clear()
		s.map.clear()
		for y in range(5):
			for x in range(-5,6): s.map[Vector2i(x,y)]=1000.0
		s.fire(5)
		var endpoints=[]
		var pellets=0
		for e in s.fx:
			if e[0] not in ["pellet","pierce"]: continue
			if e[0]=="pellet": pellets+=1
			assert(e[2] not in endpoints and e[2].distance_to(s.pilot)<=Sim.B.SHOTGUN_REACH)
			endpoints.append(e[2])
		assert(pellets==s.feature(5) and endpoints.size()>pellets)
		for a in s.map:
			assert((s.map[a]<1000)==(s.pos(a) in endpoints))
			if s.map[a]<1000: assert(is_equal_approx(1000-s.map[a],s.per_hit(5,a==s.target)))
	s.map={s.target:1000.0,Vector2i(0,-4):1000.0}
	s.fx.clear()
	s.fire(5)
	assert(s.fx.filter(func(e): return e[0]=="pellet").size()==1)
	assert(s.map[Vector2i(0,-4)]==1000)
	print("Shotgun distinct targets, penetration and tracer endpoints PASS")

func check_storm():
	var s=Sim.new()
	s.levels={8:1}
	s.pilot=Vector2(0,-100)
	s.target=Vector2i.ZERO
	for rank in [0,3,7]:
		s.mastery[8]=rank
		s.fx.clear()
		s.map.clear()
		for y in range(11):
			for x in range(-10,11): s.map[Vector2i(x,y)]=1000.0
		s.fire(8)
		var depth={Vector2.ZERO:0}
		assert(s.fx[0][0]=="storm" and s.fx[0][2]==Vector2.ZERO)
		for e in s.fx:
			if e[0]!="fork": continue
			assert(depth.has(e[1]) and not depth.has(e[2]))
			assert(is_equal_approx(e[1].distance_to(e[2]),Sim.STEP))
			depth[e[2]]=depth[e[1]]+1
			assert(depth[e[2]]==int(e[6]) and depth[e[2]]<=s.feature(8)+1)
		assert(depth.values().count(1)==2 and depth.values().max()==s.feature(8)+1)
		assert(depth.values().count(2)>=3)
		for a in s.map:
			assert((s.map[a]<1000)==depth.has(s.pos(a)))
			if s.map[a]<1000: assert(is_equal_approx(1000-s.map[a],s.per_hit(8,a==s.target)))
	s.map={s.target:100.0,Vector2i(0,2):100.0}
	s.fire(8)
	assert(s.map[Vector2i(0,2)]==100)
	s.fire(4)
	assert(s.map[Vector2i(0,2)]<100)
	# An old lock behind the wall must not bypass the first ore on the ray.
	s.mastery[8]=0
	for u in Sim.DIRS:
		s.fx.clear()
		s.pilot=-s.pos(u)*2+Vector2(5,2)
		s.target=3*u
		s.map={Vector2i.ZERO:100.0,u:100.0,2*u:100.0,3*u:100.0}
		s.fire(8)
		assert(s.fx[0][2]==Vector2.ZERO and s.map[s.target]==100)
		assert(is_equal_approx(100-s.map[Vector2i.ZERO],s.per_hit(8)))
		assert(s.map[u]<100 and s.map[2*u]<100)
	print("Storm connected branches, depth and arc gun isolation PASS")
