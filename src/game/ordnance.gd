extends RefCounted
## In-flight weapon effects use world coordinates. Damage is fixed at launch.
const B=preload("res://src/data/balance.gd")
const Bonds=preload("res://src/data/bonds.gd")
const MISSILE_SPEED=340.0
const NONE=Vector2i(10000,10000)
var shots=[]

func launch(s,i:int,origin:Vector2,lock:Vector2i,direct:float,area:float,copy:bool):
	var count=s.feature(i)
	var pool=[]
	var nearby=[]
	if i==B.SHOWER:
		pool=s.map.keys()
		nearby=s.rocks_in_radius(origin,B.TARGET_RANGE)
	elif i==B.MISSILE:
		pool=s.rocks_in_radius(origin,B.TARGET_RANGE)
		pool.erase(lock)
	for j in (1 if i==B.COLLAPSE else count):
		var cell=lock
		var start=origin
		var radius:float
		var delay:float
		if i==B.COLLAPSE:
			radius=count
			delay=clampf(origin.distance_to(s.pos(cell))/420.0,0.12,0.42)
		else:
			radius=s.impact_radius(i)
			# Keep the first impact in view when ore is nearby. Others can land anywhere.
			if i==B.SHOWER and j==0 and not nearby.is_empty():
				cell=nearby.pick_random()
				pool.erase(cell)
			elif (i==B.SHOWER or j>0) and not pool.is_empty():
				cell=pool.pop_at(randi_range(0,pool.size()-1))
			if i==B.SHOWER:
				start=s.pos(cell)+Vector2(randf_range(80,180),-300)
				delay=0.42+0.065*j
			else:
				start+=origin.direction_to(s.pos(cell)).orthogonal()*(j-(count-1)*0.5)*12
				delay=0.0
		var shot={"kind":i,"copy":copy,"start":start,"cell":cell,"age":0.0,"delay":delay,
			"radius":radius,"direct":direct,"area":area}
		if i==B.MISSILE:
			shot.p=start
			shot.dir=start.direction_to(s.pos(cell))
			shot.pierce=s.missile_pierce()
			shot.visited=[]
		elif i==B.COLLAPSE:
			if not copy and s.bonded(Bonds.GRAVITY):
				shot.saw_damage=s.per_hit(B.SAW)*0.5
				shot.saw_radius=s.saw_radius()
			shot.pulses=0
			shot.pos=s.pos(cell)
			shot.speed=s.gravity_move_speed()
			shot.ticks=s.gravity_ticks()
			shot.target=NONE
		shots.append(shot)

static func saw_center(shot:Dictionary,k:int)->Vector2:
	return shot.pos+Vector2.from_angle((shot.age-shot.delay)*8.0+PI*k)*(shot.radius+shot.saw_radius*0.5)

func impact(s,shot:Dictionary):
	var center=s.pos(shot.cell)
	if shot.kind==B.COLLAPSE:
		if not shot.has("pos"): shot["pos"]=center
		center=shot.pos
	var cells=s.rocks_in_radius(center,shot.radius)
	if shot.kind==B.COLLAPSE:
		for cell in cells:
			if cell!=shot.cell: s.effect("pull",s.pos(cell),center,Color(B.TINT[shot.kind]),0.28)
	else:
		s.effect("blast",center,Vector2(shot.radius,0),Color(B.TINT[shot.kind]),0.42)
	s.resolve_hits(shot.kind,cells,center,shot.radius,shot.direct,shot.area,shot.copy)
	if shot.kind==B.COLLAPSE:
		if shot.has("saw_damage"):
			for k in 2:
				var hub=saw_center(shot,k)
				var reach=shot.saw_radius+s.R
				s.resolve_hits(B.SAW,s.rocks_in_radius(hub,reach),hub,reach,shot.saw_damage,shot.saw_damage)
	elif not shot.copy and not shot.get("giant",false):
		s.count_explosion(center)

func retarget(s,shot:Dictionary,forward_only:bool)->bool:
	var best=INF
	var next=s.NONE
	for cell in s.rocks_in_radius(shot.p,B.TARGET_RANGE):
		if cell in shot.visited: continue
		var delta=s.pos(cell)-shot.p
		var along=delta.dot(shot.dir)
		if forward_only and along<1.0: continue
		var score=delta.length()-along*0.55
		if score<best:
			best=score
			next=cell
	if next==s.NONE: return false
	shot.cell=next
	return true

func advance_missile(s,shot:Dictionary,dt:float)->bool:
	if not s.map.has(shot.cell) and not retarget(s,shot,false): return true
	var end=s.pos(shot.cell)
	if shot.p!=end: shot.dir=shot.p.direction_to(end)
	shot.p=shot.p.move_toward(end,MISSILE_SPEED*dt)
	if shot.p!=end: return false
	impact(s,shot)
	if shot.pierce<=0: return true
	shot.visited.append(shot.cell)
	shot.pierce-=1
	return not retarget(s,shot,true)

func collapse_target(s,shot:Dictionary)->Vector2i:
	var best=NONE
	var best_dist=INF
	var inner=float(shot.radius)*0.8
	for a in s.map:
		var d:float=shot.pos.distance_to(s.pos(a))
		if d<=inner: continue
		if d<best_dist-0.0001 or (absf(d-best_dist)<=0.0001 and (best==NONE or a.y<best.y or (a.y==best.y and a.x<best.x))):
			best=a
			best_dist=d
	return best

func move_collapse(s,shot:Dictionary,delta:float):
	var target:Vector2i=shot.get("target",NONE)
	if target==NONE or not s.map.has(target):
		target=collapse_target(s,shot)
		shot["target"]=target
	if target==NONE: return
	var goal=s.pos(target)
	shot.pos=shot.pos.move_toward(goal,float(shot.speed)*delta)
	if shot.pos==goal: shot["target"]=NONE

func advance_collapse(s,shot:Dictionary,dt:float)->bool:
	if not shot.has("pos"): shot["pos"]=s.pos(shot.cell)
	var ticks=int(shot.get("ticks",B.GRAVITY_TICKS))
	var speed=float(shot.get("speed",0.0))
	var old=float(shot.age)
	var now=old+dt
	var end=float(shot.delay)+ticks*B.GRAVITY_INTERVAL
	var cursor=old
	var eps=0.000001
	var guard=0
	while guard<128:
		guard+=1
		var pulses=int(shot.pulses)
		var tp=float(shot.delay)+pulses*B.GRAVITY_INTERVAL if pulses<ticks else INF
		if pulses<ticks and tp<=minf(cursor,now)+eps:
			impact(s,shot)
			shot.pulses=pulses+1
			continue
		if cursor>=now-eps or cursor>=end-eps: break
		var stop=minf(now,end)
		if pulses<ticks and tp<stop: stop=tp
		if stop<=cursor: stop=minf(now,cursor+0.001)
		var delta=stop-cursor
		cursor=stop
		shot.age=cursor
		if speed>0.0 and cursor>float(shot.delay) and delta>0.0:
			move_collapse(s,shot,delta)
	shot.age=now
	return now>=end-eps

func advance(s,dt:float):
	for j in range(shots.size()-1,-1,-1):
		var shot=shots[j]
		if shot.kind==B.COLLAPSE:
			if advance_collapse(s,shot,dt): shots.remove_at(j)
			continue
		shot.age+=dt
		if shot.kind==B.MISSILE:
			if advance_missile(s,shot,dt) or shot.age>=3.0: shots.remove_at(j)
		elif shot.age>=shot.delay:
			impact(s,shot)
			shots.remove_at(j)

func restore(data)->bool:
	if not data is Array: return false
	for shot in data:
		if not shot is Dictionary or shot.get("kind") not in [B.COLLAPSE,B.SHOWER,B.MISSILE]: return false
		if not shot.get("cell") is Vector2i or not shot.get("copy") is bool: return false
		for key in ["age","delay","radius","direct","area"]:
			if not shot.get(key) is float or not is_finite(shot[key]) or shot[key]<0: return false
		if shot.kind!=B.MISSILE and shot.delay<=0: return false
		if not shot.get("giant",false) is bool: return false
		if shot.get("giant",false):
			if shot.kind!=B.SHOWER or shot.radius!=Bonds.GIANT_RADIUS or shot.copy: return false
		elif shot.radius<=0 or shot.radius>B.FEATURES[B.COLLAPSE][-1]: return false
		if shot.has("saw_damage"):
			if shot.kind!=B.COLLAPSE or shot.copy: return false
			if not shot.saw_damage is float or not is_finite(shot.saw_damage) or shot.saw_damage<0: return false
			if not shot.get("saw_radius") is float or not is_finite(shot.saw_radius) or shot.saw_radius<=0 or shot.saw_radius>B.SAW_RADII[-1]+B.SAW_SIZE_BONUS[-1]: return false
		for key in (["start","p","dir"] if shot.kind==B.MISSILE else ["start"]):
			if not shot.get(key) is Vector2 or not shot[key].is_finite(): return false
		if shot.kind==B.MISSILE:
			if shot.get("pierce") not in B.MISSILE_PIERCE or not shot.get("visited") is Array: return false
		if shot.kind==B.COLLAPSE:
			var max_ticks=B.gravity_ticks(B.GRAVITY_DURATIONS.size()-1)
			if not shot.get("pulses") is int or shot.pulses not in range(max_ticks+1): return false
			if shot.has("ticks") and (not shot.ticks is int or shot.ticks not in range(B.GRAVITY_TICKS,max_ticks+1)): return false
			if shot.has("speed") and (not shot.speed is float or not is_finite(shot.speed) or shot.speed<0.0 or shot.speed>B.GRAVITY_SPEEDS[-1]): return false
			if shot.has("pos") and (not shot.pos is Vector2 or not shot.pos.is_finite()): return false
			if shot.has("target") and not shot.target is Vector2i: return false
	shots=data.duplicate(true)
	return true
