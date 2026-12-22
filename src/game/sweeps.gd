extends RefCounted
## Wavefronts and returning blades. Only launch parameters and the clock are saved.
const B=preload("res://src/data/balance.gd")
const STEPS=24 # Contact buckets per half-cycle, independent of the renderer.
var waves=[]

func launch(s,i:int,origin:Vector2,lock:Vector2i,copy:bool,power:float=1.0):
	var rank=s.feature_rank(i)
	var wave={"kind":i,"start":origin,"lock":lock,"age":0.0,
		"rank":rank,"copy":copy,"direct":s.per_hit(i,true,copy)*power,"area":s.per_hit(i,false,copy)*power}
	if i==B.TIDE: wave["echo"]=s.tide_echo_unlocked()
	if i==B.TIDE:
		wave.radius=s.tide_radius()
	else:
		wave.back_scale=s.return_damage(rank)
		wave.radius=B.crescent_reach(rank)
		wave.count=s.feature(i)
		wave.side=1
		if rank>0 and wave.count%2==0:
			var axis=origin.direction_to(s.pos(lock))
			var balance=0
			for cell in s.rocks_in_radius(origin,wave.radius):
				var delta=s.pos(cell)-origin
				if delta.dot(axis)>0: balance+=int(signf(axis.cross(delta)))
			if balance<0: wave.side=-1
	schedule(s,wave)
	waves.append(wave)

func scatter_blades(s,center:Vector2):
	# One six-lane sweep shares contacts: overlapping lanes cannot multiply hits.
	var wave={"kind":B.CRESCENT,"start":center,"lock":s.closest(center),"age":0.0,
		"rank":0,"copy":false,"mini":true,"radius":B.crescent_reach(0),"count":6,"side":1,
		"back_scale":0.75,"direct":s.per_hit(B.CRESCENT)*0.35,"area":s.per_hit(B.CRESCENT,false)*0.35}
	schedule(s,wave)
	waves.append(wave)

func star_ring(s,wave:Dictionary):
	var origin=wave.start
	var reach=wave.radius+80.0
	var cells=s.rocks_in_radius(origin,reach)
	var hits=[]
	for k in 12:
		var dir=Vector2.from_angle(TAU*k/12)
		var nearest=reach
		var hit=s.NONE
		for cell in cells:
			var delta=s.pos(cell)-origin
			var along=delta.dot(dir)
			if along>0 and along<nearest and absf(delta.cross(dir))<s.R and cell not in hits:
				nearest=along
				hit=cell
		if hit!=s.NONE: hits.append(hit)
		s.effect("pellet",origin,origin+dir*nearest,Color(B.TINT[5]),0.23)
	var damage=s.per_hit(5)*0.6
	s.resolve_hits(5,hits,origin,reach,damage,damage)

static func directions(s,wave:Dictionary)->Array:
	var axis=wave.start.direction_to(s.pos(wave.lock))
	if axis==Vector2.ZERO: axis=Vector2.RIGHT
	var result=[]
	for k in wave.count:
		if wave.get("mini",false):
			result.append(Vector2.from_angle(TAU*k/6))
			continue
		var offset=ceilf(k/2.0)*(1 if k%2 else -1)*B.CRESCENT_ANGLE
		result.append(axis.rotated(offset*wave.side))
	return result

func contact(wave:Dictionary,cell:Vector2i,phase:int,fraction:float,weight:float):
	var step=phase*STEPS+clampi(ceili(fraction*STEPS-0.000001),1,STEPS)
	if not wave.contacts.has(step): wave.contacts[step]={}
	wave.contacts[step][cell]=weight

func schedule(s,wave:Dictionary):
	wave.contacts={}
	if wave.kind==B.CRESCENT:
		var lanes=directions(s,wave)
		var strength=wave.get("back_scale",B.return_scale(wave.rank))
		for cell in s.rocks_in_radius(wave.start,wave.radius):
			var delta=s.pos(cell)-wave.start
			var along=0.0
			var width=INF
			# Only the closest lane can cut this cell, once in each direction.
			for dir in lanes:
				var side=absf(delta.cross(dir))
				if side<width and delta.dot(dir)>=0:
					width=side
					along=delta.dot(dir)
			if width>=B.crescent_width(wave.rank)*(0.65 if wave.get("mini",false) else 1.0): continue
			var fraction=asin(clampf(along/wave.radius,0,1))*2/PI
			contact(wave,cell,0,fraction,1.0)
			if strength>0: contact(wave,cell,1,1.0-fraction,strength)
		return
	var echo=B.echo_radius(wave.rank) if wave.get("echo",true) else 0.0
	for phase in (2 if echo>0 else 1):
		var center=s.pos(wave.lock) if phase else wave.start
		var reach=echo if phase else wave.radius
		for cell in s.rocks_in_radius(center,reach):
			var ratio=center.distance_to(s.pos(cell))/reach
			var fraction=1.0-ratio if phase else ratio
			var weight=1.0
			if phase: weight=B.echo_scale(wave.rank)
			elif cell!=wave.lock:
				weight=1.0-(1.0-B.tide_edge(wave.rank))*smoothstep(B.TIDE_FULL,1.0,ratio)
			contact(wave,cell,phase,fraction,weight)

static func phases(wave:Dictionary)->int:
	if wave.kind==B.TIDE and (not wave.get("echo",true) or B.echo_radius(wave.rank)==0): return 1
	return 2

func advance(s,dt:float):
	for j in range(waves.size()-1,-1,-1):
		var wave=waves[j]
		var limit=STEPS*phases(wave)
		var previous=floori(wave.age*STEPS/B.SWEEP_TIME+0.000001)
		wave.age+=dt
		var current=mini(limit,floori(wave.age*STEPS/B.SWEEP_TIME+0.000001))
		for step in range(previous+1,current+1):
			if step==STEPS and wave.kind==B.TIDE and not wave.copy and s.bonded(s.Bonds.TIDAL):
				star_ring(s,wave)
			if not wave.contacts.has(step): continue
			var weights=wave.contacts[step]
			s.resolve_hits(wave.kind,weights.keys(),s.pos(wave.lock),wave.radius,
				wave.direct,wave.area,wave.copy,weights)
		if current>=limit: waves.remove_at(j)

func pack()->Array:
	var saved=[]
	for wave in waves:
		var item=wave.duplicate()
		item.erase("contacts")
		saved.append(item)
	return saved

func restore(s,data)->bool:
	if not data is Array: return false
	var restored=[]
	for item in data:
		if not item is Dictionary or not item.get("lock") is Vector2i: return false
		if not item.get("start") is Vector2 or not item.start.is_finite(): return false
		if not item.get("copy") is bool: return false
		var wave=item.duplicate()
		# Preserve only the shape of a projectile already in flight in an old save.
		if not wave.has("rank"):
			if not item.get("level") is int or item.level not in range(1,B.LEGACY_LEVEL_CAP+1): return false
			var thresholds=[2 if item.get("kind")==B.CRESCENT else 5,15,20,35,50]
			wave.rank=0
			for step in thresholds:
				if item.level>=step: wave.rank+=1
			if item.level==50: wave.rank=6
			wave.erase("level")
		if not wave.rank is int or wave.rank not in range(7): return false
		if wave.has("echo") and not wave.echo is bool: return false
		for key in ["age","radius","direct","area"]:
			if not item.get(key) is float or not is_finite(item[key]) or item[key]<0: return false
		if item.get("kind")==B.TIDE:
			if item.radius<=0 or item.radius>B.TIDE_STEP*(B.FEATURES[B.TIDE][-1]+1): return false
		elif item.get("kind")==B.CRESCENT:
			if not wave.get("mini",false) is bool: return false
			if wave.get("mini",false) and (wave.get("count")!=6 or wave.rank!=0 or wave.copy): return false
			if wave.has("back_scale") and (not wave.back_scale is float or not is_finite(wave.back_scale) or wave.back_scale<0.0 or wave.back_scale>1.5): return false
			if item.radius!=B.crescent_reach(wave.rank) or item.get("side") not in [-1,1]: return false
			if not item.get("count") is int or item.count not in range(1,9): return false
		else: return false
		if item.age>=B.SWEEP_TIME*phases(wave): return false
		if wave.kind==B.CRESCENT and not s.bonded(s.Bonds.DUAL):
			if wave.get("mini",false): continue
			if wave.has("back_scale"): wave.back_scale=minf(wave.back_scale,B.return_scale(wave.rank))
		schedule(s,wave)
		restored.append(wave)
	waves=restored
	return true
