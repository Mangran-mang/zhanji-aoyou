extends SceneTree
const Sim = preload("res://src/game/flight.gd")

func _initialize():
	verify_priority()
	verify_steering()
	var s=Sim.new()
	s.visuals=false
	s.generate()
	assert(s.total==1369 and s.hp==4)
	assert(is_equal_approx(s.radius,Sim.STEP*10.75*1.8))
	assert(s.offers.size()==3 and s.levels.is_empty())
	s.offers=[0,3,1]
	assert(s.equip(0))
	var lowest=INF
	var left=0
	var wallet=0
	var arms={}
	var last=1
	# Ten specials per planet give fewer bonus credits and chain explosions.
	for k in range(60*4500):
		var prev=s.pilot
		left=s.map.size()
		if left==0:
			wallet=s.coins
			arms=s.levels.duplicate()
		s.tick(1.0/60)
		if s.stage!=last:
			assert(left==0 and s.coins==wallet and s.levels==arms)
			assert(s.prestige_value()==[0,0,30,42,58,78,102,130,162,198][last-1])
			print("Cleared ",last," t=",snapped(s.elapsed,0.1)," speed min=",lowest," credits=",s.coins," arms=",s.levels)
			last=s.stage
			if s.stage==3: assert(s.total==1891)
			if s.stage==11: break
			continue
		var vel=prev.distance_to(s.pilot)*60
		lowest=minf(lowest,vel)
		assert(vel>=Sim.CRUISE-0.02)
		if k%60==0 and not s.map.is_empty():
			if s.levels.size()<3 and s.coins>=s.unlock_cost():
				s.offers=[3,2,4] if s.levels.size()==1 else [1,6,7]
				assert(s.equip(s.offers[0]))
			elif s.levels.size()==3 or s.levels[0]<7 or s.coins>700:
				for i in s.levels: s.upgrade(i)
	if s.stage!=11: push_error("Did not reach second galaxy"); quit(1); return
	assert(s.system_id()==2 and s.planet_id()==1 and s.stats[2]==10)
	assert(s.prestige())
	assert(s.levels.size()==1 and s.starter in s.levels and s.offers.is_empty() and s.stage==1 and s.coins==0 and s.points==198)
	print("Cross-galaxy and prestige PASS")
	quit()

func verify_priority():
	var s=Sim.new()
	s.levels={0:1}
	s.pilot=Vector2(0,95)
	s.heading=0
	s.hp=100
	var near=Vector2i.ZERO
	var far=Vector2i(2,0)
	s.map={near:100,far:100}
	s.acquire()
	assert(s.target==near)
	s.map[far]=90
	s.acquire()
	assert(s.target==far)
	s.map[near]=90
	s.acquire()
	assert(s.target==near)
	for frame in 360:
		s.fly(1.0/60)
		assert(s.pilot.distance_to(s.pos(near))<=s.TARGET_RANGE)
	print("Lowest HP, nearest tie and holding orbit PASS")

func verify_steering():
	var nearest=INF
	for layout in 3:
		var s=Sim.new()
		s.levels={0:1}
		s.hp=100
		s.pilot=Vector2(0,160)
		s.heading=-PI/2
		s.bag.attributes[3]=120
		s.counts[0]=46
		s.skill_upgrades[0]=9
		s.boost=120
		for x in range(-10,11):
			if layout==1 and abs(x)<2: continue
			if layout==2 and x==0: continue
			s.map[Vector2i(x,0)]=100
		s.target=Vector2i(3,0)
		s.map[s.target]=1
		for frame in 1800:
			var before=s.pilot
			s.fly(1.0/60.0)
			var boosted_step=Sim.CRUISE*2.2*1.95/60.0
			assert(absf(before.distance_to(s.pilot)-boosted_step)<0.001)
			for a in s.map:
				var rock=Sim.pos(a)
				var point=Geometry2D.get_closest_point_to_segment(rock,before,s.pilot)
				nearest=minf(nearest,point.distance_to(rock))
				assert(nearest>=Sim.CLEARANCE-0.01)
	print("High-speed walls and gaps PASS, closest center ",nearest)
