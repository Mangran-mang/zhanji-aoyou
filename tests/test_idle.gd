extends SceneTree

const Sim = preload("res://src/game/flight.gd")

func _initialize():
	var s=Sim.new()
	s.generate()
	s.offers=[0,2,3]
	assert(s.equip(0))
	s.visuals=false
	var start=0.0
	var lowest=INF
	var longest=0.0
	var prev=0
	# At 2 hits/s, 1369*4 + 1615*10 HP require 10813 seconds before chain reactions.
	for k in range(60*12000):
		var p=s.pilot
		var was=s.stage
		s.tick(1.0/60)
		if was!=s.stage:
			print("IDLE completed stage ",was," at ",s.elapsed," longest no-break interval ",longest," sec. Minimum clearance ",lowest)
			assert(longest<15.0)
			if s.stage==3: break
			continue
		if s.stats[0]!=prev:
			longest=maxf(longest,s.elapsed-start)
			start=s.elapsed
			prev=s.stats[0]
		if p.distance_to(s.pilot)<Sim.CRUISE/60.0-0.001: push_error("Stationary"); quit(1); return
		var center=s.closest(s.pilot)
		for a in s.map if k%20==0 else [center]:
			if s.map.has(a): lowest=minf(lowest,s.pilot.distance_to(s.pos(a)))
	if s.stage<3 or lowest<Sim.CLEARANCE-0.01: push_error("Idle test failed"); quit(1); return
	s.energy=100.0
	s.activate()
	for i in 200: s.tick(1.0/60)
	var copy=Sim.new()
	if not copy.restore(bytes_to_var(var_to_bytes(s.pack()))) or copy.pack()!=s.pack():
		push_error("Save restore failed"); quit(1); return
	print("Idle and save PASS")
	quit()
