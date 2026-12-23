extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B
const CENTER=Vector2i.ZERO
const NEXT=Vector2i.RIGHT

func _initialize():
	seed(2111)
	check_tide()
	check_crescents()
	for i in [B.TIDE,B.CRESCENT]:
		check_growth(i)
		check_save(i)
	print("Tides and returning blades PASS")
	quit()

func field(i:int,rank:int):
	var s=Sim.new()
	s.levels={i:10}
	s.mastery[i]=3*rank
	s.generate()
	s.visuals=false
	s.richness={}
	s.map={CENTER:5000.0}
	s.target=CENTER
	s.pilot=Vector2(-100,0)
	return s

func check_tide():
	for rank in range(7):
		var s=field(B.TIDE,rank)
		var reach=s.tide_radius()
		assert(reach==168.0+56.0*s.feature_rank(B.TIDE))
		s.pilot=Vector2(Sim.STEP-reach,0)
		s.map[NEXT]=5000.0
		s.map[NEXT*2]=5000.0
		var main=s.per_hit(B.TIDE)
		var area=s.per_hit(B.TIDE,false)
		s.fire(B.TIDE)
		s.sweeps.advance(s,0.2)
		assert(s.map[CENTER]==5000.0 and s.map[NEXT]==5000.0)
		s.sweeps.advance(s,0.2)
		assert(is_equal_approx(5000.0-s.map[CENTER],main))
		var edge=area*(0.75 if rank>=3 else 0.45)
		assert(is_equal_approx(5000.0-s.map[NEXT],edge) and s.map[NEXT*2]==5000.0)
		if rank==0:
			assert(s.sweeps.waves.is_empty())
			continue
		# A wave that has left the ship stays fixed in world space.
		s.pilot=Vector2(900,400)
		s.target=NEXT
		s.sweeps.advance(s,0.35)
		var echo=0.75 if rank>=4 else 0.50
		assert(is_equal_approx(5000.0-s.map[CENTER],main))
		assert(is_equal_approx(5000.0-s.map[NEXT],edge+area*echo))
		assert(is_equal_approx(5000.0-s.map[NEXT*2],area*echo))
		s.sweeps.advance(s,0.05)
		assert(is_equal_approx(5000.0-s.map[CENTER],main*(1+echo)) and s.sweeps.waves.is_empty())
	for rank in [1,2,6]:
		var s=field(B.TIDE,rank)
		s.map[CENTER]=0.25
		s.pilot=Vector2(-160,0)
		for k in range(2,6): s.map[NEXT*k]=5000.0
		s.fire(B.TIDE)
		s.sweeps.advance(s,0.4)
		var before=s.map.duplicate()
		s.sweeps.advance(s,0.4)
		assert(not s.map.has(CENTER) and s.combat_log[B.TIDE].kills==1)
		for k in range(2,6):
			assert((s.map[NEXT*k]<before[NEXT*k])==(k<=(4 if rank==6 else (3 if rank==2 else 2))))
	print("Tide radius, edge falloff, lost lock and inward order PASS")

func check_crescents():
	for rank in range(7):
		var s=field(B.CRESCENT,rank)
		s.map[NEXT*4]=5000.0
		s.map[-NEXT*4]=5000.0
		s.fire(B.CRESCENT)
		var direct=s.per_hit(B.CRESCENT)
		s.sweeps.advance(s,0.1)
		# At 0.1 s the longer 265 px blade has traveled 101 px, the original only 86.
		assert((s.map[CENTER]<5000.0)==(rank>=2))
		s.sweeps.advance(s,0.30)
		assert(is_equal_approx(5000.0-s.map[CENTER],direct))
		assert((s.map[NEXT*4]<5000.0)==(rank>=2) and s.map[-NEXT*4]==5000.0)
		s.sweeps.advance(s,0.4)
		var ratio=0.0 if rank==0 else (1.0 if rank==6 else (0.75 if rank>=4 else 0.5))
		assert(is_equal_approx(5000.0-s.map[CENTER],direct*(1+ratio)))
	for side in [-1,1]:
		var s=field(B.CRESCENT,1)
		var flank=Vector2i(-side,side*2)
		s.map[flank]=5000.0
		s.map[flank+NEXT]=5000.0
		s.map[-flank]=5000.0
		s.fire(B.CRESCENT)
		assert(s.sweeps.waves[0].side==side and s.feature(B.CRESCENT)==2)
		s.sweeps.advance(s,1)
		assert(s.map[flank]<5000.0 and s.map[-flank]==5000.0)
	for rank in [2,3]:
		var s=field(B.CRESCENT,rank)
		s.pilot=Vector2(0,-160)
		s.map[NEXT]=5000.0
		# Extra blades pass wide of the right ore at this distance.
		s.map[-NEXT]=5000.0
		s.map[-2*NEXT]=5000.0
		s.fire(B.CRESCENT)
		s.sweeps.advance(s,1.0)
		assert((s.map[NEXT]<5000.0)==(rank==3))
	print("Crescent flight, return strength, width and side selection PASS")

func check_growth(i:int):
	var s=field(i,0)
	assert(s.feature_rank(i)==0)
	s.mastery[i]=B.spec_limit(i)
	for lv in range(1,51):
		var expected=s.dps(i,lv)
		s.levels[i]=lv
		assert(is_equal_approx(expected,s.dps(i)))
		s.map[CENTER]=1.0e6
		s.pilot=Vector2(-60,0) # Several upgraded blades cross the same cell.
		s.fire(i)
		s.sweeps.advance(s,2.0)
		assert(is_equal_approx(1.0e6-s.map[CENTER],s.single_dps(i)*s.interval(i)))
	assert(s.tide_radius()==616 if i==B.TIDE else s.feature(i)==9)
	for levels in [[1,50],[50,1]]:
		s.levels={i:levels[0],B.HOLOGRAM:levels[1]}
		s.map[CENTER]=1.0e6
		s.combat_log.clear()
		s.fire_from(i,Vector2(0,90),CENTER,true)
		s.sweeps.advance(s,1)
		assert(s.combat_log.keys()==[B.HOLOGRAM])
		assert(is_equal_approx(s.combat_log[B.HOLOGRAM].damage,s.single_dps(B.HOLOGRAM)*s.interval(i,false,true)))
	print("All levels, mastery and projection ownership ",i," PASS")

func check_save(i:int):
	for frame in [0,8,24,32,46]:
		var s=field(i,1)
		for x in range(-2,5): s.map[NEXT*x]=5000.0
		s.fire(i)
		for j in frame: s.sweeps.advance(s,1.0/60)
		var saved=bytes_to_var(var_to_bytes(s.pack()))
		assert(not saved.sweeps[0].has("contacts"))
		var loaded=Sim.new()
		assert(loaded.restore(saved))
		loaded.levels[i]=50
		loaded.mastery[i]=B.spec_limit(i)
		s.sweeps.advance(s,1)
		for j in 60: loaded.sweeps.advance(loaded,1.0/60)
		assert(loaded.map==s.map and loaded.combat_log==s.combat_log and loaded.sweeps.waves.is_empty())
		saved.sweeps[0].age=NAN
		assert(not Sim.new().restore(saved))
	var s=field(i,1)
	s.fire(i)
	var legacy=bytes_to_var(var_to_bytes(s.pack()))
	legacy.sweeps[0].erase("rank")
	legacy.sweeps[0].level=5
	legacy.mastery[i]=0
	var restored=Sim.new()
	assert(restored.restore(legacy) and restored.feature_rank(i)==0)
	assert(restored.sweeps.waves[0].rank==1)
	restored.sweeps.advance(restored,1)
	restored.fire_from(i,s.pilot,CENTER,false)
	assert(restored.sweeps.waves[0].rank==0)
	var old=s.pack()
	old.erase("sweeps")
	assert(s.restore(old) and s.sweeps.waves.is_empty())
	s.fire(i)
	s.generate()
	assert(s.sweeps.waves.is_empty())
	print("Mid-sweep restore and planet reset ",i," PASS")
