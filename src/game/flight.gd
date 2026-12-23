extends "res://src/game/progression.gd"
## Continuous autonomous flight in world coordinates. Aiming is independent of thrust.
const R = 20.0
const STEP = 34.641016
const DIRS = [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
const NONE = Vector2i(10000,10000)
const WORLDS = B.WORLDS
const TARGET_RANGE = B.TARGET_RANGE
const CRUISE = B.CRUISE
const CLEARANCE = 54.0
const BUFFER = 70.0
const LOOKAHEAD = 64.0
var nearby:Array[Vector2]=[]
var scan_origin=Vector2.INF
var course=0.0
var steer_time=0.0
var last_safe=Vector2.INF
const HOLD_RADIUS=28.0
const ARM_UNITS=100000 # Fixed-point units per arm spacing, including the wrap to angle zero.
var hold_center=Vector2.INF
var hold_target=NONE
var hold_side=1.0
const SYSTEM_SIZE = B.SYSTEM_SIZE
const OFFLINE_LIMIT = B.OFFLINE_LIMIT
const GOLD_ORE = 1
const EXPLOSIVE = 2
const BATTERY = 3
const DIAMOND_ORE = 4
const SPECIAL_COLORS = ["ffffff","ffc458","ff735d","52e3ff","c4acff"]
const SCAN_INTERVAL = B.SCAN_INTERVAL
var stage=1
var saw_angle=0.0
var legacy_planet = false
var old_layout=0 # Pre-investment planets keep their seeded minerals until departure.
var radius_scale = B.PLANET_RADIUS_SCALE
var skills_folded = false
var weapons_folded = false
var saved_at = 0
var offline_coins = 0
var offline_time = 0
var offline_energy = 0.0
var map = {}
var map_revision = 0 # Presentation cache key; never saved.
var richness = {}
var diamonds = {} # Cell -> reward, including mined cells until the next planet.
var bonus_specials = {} # Extra specials from 地脉探测 placed on this planet; saved so reloads keep them.
var total = 0
var hp = 1
var reward = 4
var radius = 0.0
var pilot = Vector2.ZERO
var heading = 0.0
var aim = 0.0
var target = NONE
var scan = 0.0
var cooldown = {}
var fx = []
var grenades=[]
var afterwaves=[]
var blades=[]
var ordnance=preload("res://src/game/ordnance.gd").new()
var sweeps=preload("res://src/game/sweeps.gd").new()
var explosion_count=0
var wing={}
var holo_pos=Vector2.INF
var holo_velocity=Vector2.ZERO
var holo_lock=NONE
var holo_scan=0.0
var holo_cooldown={}
var holo_angle=0.0
var intro = 0.0
var warp = 0.0
var approach = 0.0
# Coordinate change only, excluded from camera motion on the frame the map changes.
var origin_shift = Vector2.ZERO
var elapsed = 0.0
const DPS_WINDOW=8.0
# Indexed by weapon ID. Lifetime totals survive prestige, recent hits are session-only.
var combat_log={}
var recent_hits=[]
var recent_damage={}
var turn = 1.0
var rng = RandomNumberGenerator.new()


static func pos(a:Vector2i)->Vector2:
	return Vector2(STEP*(a.x+0.5*a.y),30.0*a.y)

static func closest(p:Vector2)->Vector2i:
	var j = roundi(p.y / 30.0)
	return Vector2i(roundi(p.x/STEP-0.5*j),j)

func system_id()->int:
	return 1+floori((stage-1)/float(SYSTEM_SIZE))

func planet_id()->int:
	return (stage-1)%SYSTEM_SIZE+1

func generate(legacy:bool=false,scale:float=B.PLANET_RADIUS_SCALE,restoring:bool=false):
	map_revision+=1
	if not restoring:
		best_stage=maxi(best_stage,stage)
		old_layout=0
		if pending_galaxy>=0:
			galaxy_kind=pending_galaxy
			pending_galaxy=-1
	legacy_planet=legacy
	radius_scale=1.0 if legacy else scale
	map = {}
	richness = {}
	diamonds = {}
	bonus_specials = {}
	rng.seed = 8701 + stage*367
	var rings=B.rings(stage,radius_scale)
	hp=B.ore_health(stage)
	if legacy:
		rings = 8.6 + min(7,stage-1)*0.75
		hp = ceili(2.0*pow(1.46,mini(30,stage-1)))
	radius = STEP*rings
	reward=B.ore_price(stage)
	var extent = ceili(rings*1.16)+1
	var candidates=[[],[],[]]
	for y in range(-extent,extent+1):
		for x in range(-extent,extent+1):
			var a = Vector2i(x,y)
			if pos(a).length() <= radius:
				map[a] = hp
				var roll = rng.randf()
				if legacy:
					if roll<0.057: candidates[0].append(a)
				elif roll<B.SPECIAL_CUTOFF[0]: candidates[0].append(a)
				elif roll<B.SPECIAL_CUTOFF[1]: candidates[1].append(a)
				elif roll<B.SPECIAL_CUTOFF[2]: candidates[2].append(a)
	# Sample the full planet before restoring mined cells, so loading never refills specials.
	var counts=B.OLD_SPECIALS[old_layout] if old_layout else B.GALAXY_SPECIALS[galaxy_kind]
	for k in candidates.size():
		var pool=candidates[k]
		var count=10 if legacy else int(counts[k])
		for j in mini(count,pool.size()):
			richness[pool.pop_at(rng.randi_range(0,pool.size()-1))]=k+1
	# Small planets may have fewer seeded candidates than the new quotas.
	if galaxy_kind!=0 and not legacy:
		for k in counts.size():
			var missing=counts[k]-richness.values().count(k+1)
			if missing<=0: continue
			var pool=map.keys().filter(func(a): return not richness.has(a))
			for j in mini(missing,pool.size()):
				richness[pool.pop_at(rng.randi_range(0,pool.size()-1))]=k+1
	if not restoring: place_diamonds()
	if not restoring and not legacy: add_survey_specials()
	if levels.is_empty(): draw_offers()
	total = map.size()
	pilot = Vector2(-52,-radius-65)
	heading = 0.24
	aim = 1.3
	target = NONE
	scan = 0.0
	scan_origin=Vector2.INF
	steer_time=0.0
	last_safe=Vector2.INF
	hold_center=Vector2.INF
	hold_target=NONE
	warp = 0.0
	approach = 0.0
	origin_shift = Vector2.ZERO
	intro = 2.15
	turn = 1.0 if stage%2 else -1.0
	fx.clear()
	grenades.clear()
	afterwaves.clear()
	blades.clear()
	ordnance.shots.clear()
	sweeps.waves.clear()
	wing={}
	holo_pos=Vector2.INF
	holo_velocity=Vector2.ZERO
	holo_lock=NONE
	holo_scan=0.0
	holo_angle=0.0
	holo_cooldown={}
	cooldown = {}

func place_diamonds():	# Roll independently of the stage seed, once per visit. For a pre-update
	# save only ordinary rocks still present on the loaded map are eligible.
	var pool=map.keys().filter(func(a): return not richness.has(a))
	var span=B.GALAXY_DIAMONDS[clampi(galaxy_kind,0,B.GALAXY_DIAMONDS.size()-1)]
	var count=randi_range(span.x,span.y)
	count+=galaxy_level(2)
	if crystal_investments%10>0 and randi_range(1,10)<=crystal_investments%10: count+=1
	if perk_roll(B.PROSPECTOR): count+=randi_range(1,rank(B.PROSPECTOR))
	for j in mini(count,pool.size()):
		var cell=pool.pop_at(randi_range(0,pool.size()-1))
		diamonds[cell]=randi_range(B.DIAMOND_REWARD.x,B.DIAMOND_REWARD.y)
		richness[cell]=DIAMOND_ORE

func ore_value()->float:
	return reward+B.perk_value(2,bonus[1])

# 地脉探测: each rank adds one gold ore and one battery ore to every new planet.
func add_survey_specials():
	var r=rank(B.SURVEY)
	if r<=0: return
	var pool=map.keys().filter(func(a): return not richness.has(a))
	for j in r:
		for kind in [GOLD_ORE,BATTERY]:
			if pool.is_empty(): return
			var cell=pool.pop_at(rng.randi_range(0,pool.size()-1))
			richness[cell]=kind
			bonus_specials[cell]=kind

func settle_offline(now:int):
	offline_time=0
	offline_coins=0
	offline_energy=0.0
	if saved_at>0 and not levels.is_empty() and now>saved_at:
		var seconds=mini(OFFLINE_LIMIT,now-saved_at)
		offline_energy=minf(capacity()-energy,recharge()*seconds)
		advance_buffs(seconds)
		for i in 2: daily.timers[i]=maxf(0,daily.timers[i]-seconds)
		advance_boost(seconds)
		if seconds>=60 and not map.is_empty():
			var total_dps=0.0
			for i in levels:
				total_dps+=single_dps(i,0,true)
			offline_time=seconds
			offline_coins=credit(B.OFFLINE_RATE*seconds*minf(B.OFFLINE_MAX_BLOCKS,total_dps/hp)*ore_value()*gold_multiplier(true)*(1.0+0.01*B.perk_value(B.MINER,rank(B.MINER)))*(1.0+0.01*bag.extras["offline"])*(1.0+0.01*B.perk_value(B.REST,rank(B.REST))))
	saved_at=maxi(saved_at,now)
	save_due=true

func clear_gems()->int:
	var base=B.CRYSTAL_CLEAR_GEMS if galaxy_kind==2 else 5
	return base+int(bag.extras["harvest"])

func prestige_stars(depth:int)->int:
	var base=B.stars_for_stage(depth)
	if galaxy_kind==3: return roundi(base*(1.0+0.01*B.galaxy_resource(3,galaxy_level(3))))
	return base

func prestige_value()->int:
	return prestige_stars(stage)

func prestige(double_reward:bool=false,paid:bool=false)->bool:
	var gain=prestige_value()
	if gain<=0: return false
	if double_reward:
		if paid:
			if gems<B.PRESTIGE_DOUBLE_COST: return false
			spend_gems(B.PRESTIGE_DOUBLE_COST)
		else:
			if not daily.ready(40): return false
			daily.taken[40]=true
	points+=gain*(2 if double_reward else 1)
	explosion_count=0
	stage=1
	coins=0
	earned=0
	fraction=0.0
	levels={}
	recent_hits.clear()
	recent_damage.clear()
	elapsed=0.0
	offers=[]
	rerolled=false
	energy=capacity()
	durations.fill(0.0)
	resonant=0
	stats[3]+=1
	gold_invested=false
	generate()
	coins=int(B.perk_value(B.GRANT,rank(B.GRANT)))
	begin_run()
	cue("prestige",{})
	save_due=true
	return true

func activate(i:int=0)->bool:
	var cost=skill_cost(i)
	if i not in equipped or energy<cost or durations[i]>0 or map.is_empty() or approach>0: return false
	energy-=cost
	durations[i]=float(B.SKILL_TIME[i])
	if i==1: resonant=0
	if i==5:
		var reach=skill_strength(i)
		effect("ring",pilot,Vector2(reach,0),Color("ffd660"),0.65)
		for a in map.keys():
			if pilot.distance_to(pos(a))<=reach: hit(a,hp,Color("ffed95"))
	if i==B.RADAR: scan_specials()
	if i==B.METEORS: meteor_strike()
	cue("skill",{"id":i})
	daily.tasks[3]+=1
	save_due=true
	return true

func scan_specials():
	var reach=skill_strength(B.RADAR)
	for a in richness:
		if not map.has(a) or pilot.distance_squared_to(pos(a))>reach*reach: continue
		var tint=Color(SPECIAL_COLORS[richness[a]])
		effect("ray",pilot,pos(a),tint,0.28)
		hit(a,hp,tint)

func meteor_strike():
	if map.is_empty(): return
	if not map.has(target): acquire()
	var reach=skill_strength(B.METEORS)
	var center=dense_aim(pilot,pos(target),reach)
	var tint=Color("ff9950")
	effect("ray",center+Vector2(95,-320),center,tint,0.23)
	effect("blast",center,Vector2(reach,0),tint,0.63)
	cue("blast",{"id":B.METEORS})
	for a in rocks_in_radius(center,reach): hit(a,hp,tint)

# The closest intact rock is always exposed. A more distant damaged one must
# also have a clear line of fire before it can take priority.
func visible_ore(a:Vector2i,distance:float)->bool:
	var end=pos(a)
	for k in range(12,int(distance),10):
		var cell=closest(pilot.move_toward(end,k))
		if cell!=a and map.has(cell): return false
	return true

func acquire():
	var best_hp=INF
	var best_dist=INF
	target=NONE
	var center=closest(pilot)
	for j in range(-6,7):
		for i in range(-7,8):
			var a=center+Vector2i(i,j)
			if not map.has(a) or map[a]>best_hp: continue
			var d=pilot.distance_squared_to(pos(a))
			if d>TARGET_RANGE*TARGET_RANGE or (map[a]==best_hp and d>=best_dist): continue
			if map[a]<hp and not visible_ore(a,sqrt(d)): continue
			best_hp=map[a]
			best_dist=d
			target=a
	if target==NONE:
		for a in map:
			var d=pilot.distance_squared_to(pos(a))
			if d<best_dist:
				best_dist=d
				target=a

# Find room to circle on the free side of a wounded rock, outside the ore wall.
func begin_hold():
	hold_target=target
	hold_center=Vector2.INF
	var rock=pos(target)
	var away=(pilot-rock).normalized()
	var forward=Vector2.from_angle(heading)
	for k in 17:
		var offset=turn*(1 if k%2 else -1)*ceil(k*0.5)*PI/16
		var center=rock+away.rotated(offset)*105.0
		if center.distance_squared_to(pilot)>105.0*105.0: continue
		var cell=closest(center)
		var open=true
		for y in range(-4,5):
			for x in range(-4,5):
				var a=cell+Vector2i(x,y)
				if map.has(a) and center.distance_squared_to(pos(a))<pow(HOLD_RADIUS+BUFFER,2):
					open=false
					break
			if not open: break
		if open:
			hold_center=center
			hold_side=1.0 if (pilot-center).cross(forward)>=0 else -1.0
			return

# Cache the obstacle field, including enough margin for movement between scans.
func scan_rocks():
	scan_origin=pilot
	nearby.clear()
	var center=closest(pilot)
	for j in range(-6,7):
		for i in range(-6,7):
			var a=center+Vector2i(i,j)
			if map.has(a):
				var rock=pos(a)
				if pilot.distance_squared_to(rock)<156.0*156.0: nearby.append(rock)

# Swept disc against the entire segment, including the nose and wing tips.
func clear_path(direction:Vector2,length:float,margin:float)->bool:
	for rock in nearby:
		var delta=rock-pilot
		var along=delta.dot(direction)
		if along<=0: continue
		var nearest=delta-direction*minf(along,length)
		if nearest.length_squared()<margin*margin: return false
	return true

func plan_course(v:Vector2)->float:
	var wounded=map[target]<hp and v.length_squared()<=TARGET_RANGE*TARGET_RANGE
	if not wounded:
		hold_target=NONE
		hold_center=Vector2.INF
	elif hold_target!=target:
		begin_hold()
	if hold_center.is_finite():
		var radial=pilot-hold_center
		var correction=atan((radial.length()-HOLD_RADIUS)/18.0)
		var orbit=radial.angle()+hold_side*(PI/2+correction)
		if clear_path(Vector2.from_angle(orbit),20.0,CLEARANCE+4.0): return orbit
	# With only saws equipped, circling too close leaves isolated ore inside
	# the cutting ring. Steer the ring across the target instead.
	var orbit_distance=83.0
	if levels.size()==1 and levels.has(9):
		orbit_distance=maxf(orbit_distance,saw_orbit()-saw_radius())
	var tangent=clampf(1.0+(orbit_distance-v.length())/65.0,0,1.30)*PI/2
	var desired=rotate_toward(heading,v.angle()+turn*tangent,1.05)
	for k in 25:
		var angle=desired+turn*(1 if k%2==1 else -1)*ceil(k*0.5)*PI/12
		if clear_path(Vector2.from_angle(angle),LOOKAHEAD,BUFFER): return angle
	# Begin turning out of a pocket too small for a full lookahead.
	return heading+turn*PI/2

func safe_heading(desired:float,step:float,margin:float=CLEARANCE)->float:
	for k in 49:
		var angle=desired+turn*(1 if k%2==1 else -1)*ceil(k*0.5)*PI/24
		if clear_path(Vector2.from_angle(angle),step,margin): return angle
	if clear_path(Vector2.from_angle(heading+PI),step,margin): return heading+PI
	return NAN

func fly(dt:float):
	scan-=dt
	steer_time-=dt
	if scan<=0 or not map.has(target):
		acquire()
		scan=SCAN_INTERVAL
		steer_time=0.0
	if target==NONE: return
	var v=pos(target)-pilot
	var speed=CRUISE*(1.0+0.04*gear[2]+0.01*bag.attributes[3])*(1.0+skill_strength(0)*0.01 if boost>0 else 1.0)
	var step=speed*dt
	if pilot.distance_squared_to(scan_origin)>16.0*16.0: scan_rocks()
	if steer_time<=0:
		course=plan_course(v)
		steer_time=minf(0.05,6.0/speed) if hold_center.is_finite() else minf(0.10,12.0/speed)
	var desired=rotate_toward(heading,course,dt*maxf(4.6,speed/22.0))
	var safe=safe_heading(desired,step)
	if is_nan(safe):
		# A legacy save may start in a passage narrower than the new buffer.
		for rock in nearby:
			if pilot.distance_squared_to(rock)<CLEARANCE*CLEARANCE:
				safe=safe_heading(desired,step,36.0)
				break
	var before=pilot
	if is_nan(safe):
		# A speed boost can make this stride longer than the clear path behind
		# us. The previous segment remains clear because rocks only disappear.
		if last_safe.is_finite():
			heading=pilot.angle_to_point(last_safe)
			pilot=last_safe
	else:
		heading=safe
		pilot+=Vector2.from_angle(heading)*step
	last_safe=before
	aim=rotate_toward(aim,v.angle(),dt*12)


func effect(kind:String,p:Vector2,q:Vector2,col:Color,life:float,label:String=""):
	if visuals and fx.size()<240:
		fx.append([kind,p,q,col,life,life,label])

func hit(a:Vector2i,damage:float,col:Color,slice:bool=false):
	if not map.has(a): return
	map[a] -= damage
	var p = pos(a)
	if map[a]>0.000001:
		scan=0.0
		if slice: effect("slice",p,p,col,0.065)
		else: effect("hit",p,p,col,0.16)
		return
	map.erase(a)
	map_revision+=1
	scan_origin=Vector2.INF
	var kind:int = richness.get(a,0)
	var doubled=perk_roll(B.MINER)
	var gold=credit(ore_value()*(B.GOLD_ORE_MULT[galaxy_kind] if kind==GOLD_ORE else 1)*gold_multiplier()*(2 if doubled else 1))
	stats[0]+=1
	daily.tasks[1]+=1
	if durations[1]>0: resonant+=1
	if durations[B.SIPHON]>0: energy=minf(capacity(),energy+skill_strength(B.SIPHON))
	if bag.extras["siphon"]>0: energy=minf(capacity(),energy+bag.extras["siphon"])
	var tint = Color(SPECIAL_COLORS[kind]) if kind else col
	var caption = ("双倍 +" if doubled else "+")+str(gold)
	if kind==GOLD_ORE:
		gems+=int(B.GALAXY_GOLD_GEMS[clampi(galaxy_kind,0,B.GALAXY_GOLD_GEMS.size()-1)])
		caption+=" ◆"
	elif kind==DIAMOND_ORE:
		var amount=diamonds[a]
		gems+=amount
		caption="钻石 +%d"%amount
		save_due=true
		cue("diamond",{"amount":amount})
	elif kind==BATTERY:
		var charge=minf(capacity()-energy,50)
		energy+=charge
		caption="能量 +%d"%charge if charge>0 else "能量已满"
	if bag.extras["lucky"]>0 and randf()*100<bag.extras["lucky"]:
		gems+=1
		caption+=" ◆"
	cue("break",{"kind":kind})
	effect("burst",p,p,tint,0.45)
	effect("cash",p,p,tint if kind else Color("fff2b8"),0.85,caption)
	var blasts=kind==EXPLOSIVE or (durations[4]>0 and randf()*100<skill_strength(4)) or (bag.extras["blast"]>0 and randf()*100<bag.extras["blast"])
	if blasts:
		effect("ring",p,Vector2(56,0),tint,0.45)
		for u in DIRS: hit(a+u,hp,tint)
	if galaxy_kind==2 and kind==DIAMOND_ORE:
		# 水晶星系：击碎钻石矿引发晶爆，伤害相邻矿格。
		var burst=Color("b07cff")
		effect("ring",p,Vector2(56,0),burst,0.45)
		for u in DIRS: hit(a+u,float(hp)*B.CRYSTAL_BURST,burst)
	elif galaxy_kind==3:
		# 熔岩星系：击碎任意矿石灼烧相邻矿格。
		var ember=Color("ff5a3c")
		effect("ring",p,Vector2(42,0),ember,0.32)
		for u in DIRS: hit(a+u,float(hp)*B.LAVA_BURN,ember)

func saw_position(index:int,copy:bool=false)->Vector2:
	return (holo_pos if copy else pilot)+Vector2.from_angle(saw_angle+TAU*index/feature(9))*saw_orbit()

func record_volley(i:int,damage:float,kills:int):
	if damage<=0: return
	if not combat_log.has(i): combat_log[i]={"damage":0.0,"best":0.0,"kills":0}
	var record=combat_log[i]
	record.damage+=damage
	record.best=maxf(record.best,damage)
	record.kills+=kills
	recent_hits.append([elapsed,i,damage])
	recent_damage[i]=recent_damage.get(i,0.0)+damage

func measured_dps(i:int)->float:
	return recent_damage.get(i,0.0)/clampf(elapsed,1.0,DPS_WINDOW)

func damage_share(i:int)->float:
	var total=0.0
	for amount in recent_damage.values(): total+=amount
	return 100.0*recent_damage.get(i,0.0)/total if total>0.00001 else 0.0

func rocks_in_radius(center:Vector2,reach:float)->Array:
	var origin=closest(center)
	# Rounding the row and column separately can shift the axial origin.
	var extent=ceili(reach/30.0)+1
	var targets=[]
	for y in range(-extent,extent+1):
		for x in range(-extent,extent+1):
			var a=origin+Vector2i(x,y)
			if map.has(a) and center.distance_squared_to(pos(a))<=reach*reach: targets.append(a)
	return targets

func deploy_blade(center:Vector2,copy:bool,power:float=1.0):
	var blade={"center":center,"radius":blade_radius(),"arms":feature(1),"age":0.0,
		"copy":copy,"direct":per_hit(1,true,copy)*power,"area":per_hit(1,false,copy)*power}
	blade.contacts=blade_contacts(blade)
	blades.append(blade)
	# The hub and rocks under an arm at deployment take their first hit immediately.
	if blade.contacts.has(0):
		resolve_hits(1,blade.contacts[0],center,blade.radius,blade.direct,blade.area,copy)

func blade_contacts(blade:Dictionary)->Dictionary:
	# One arm spacing repeats N times per turn. Group simultaneous contacts
	# and snap small angle errors on the hex grid before wrapping to [0,1).
	var contacts={}
	for a in rocks_in_radius(blade.center,blade.radius):
		var offset=pos(a)-blade.center
		var phase=posmod(roundi(offset.angle()*blade.arms*ARM_UNITS/TAU),ARM_UNITS)
		if not contacts.has(phase): contacts[phase]=[]
		contacts[phase].append(a)
	contacts.sort()
	return contacts

func advance_blades(dt:float):
	for j in range(blades.size()-1,-1,-1):
		var blade=blades[j]
		var speed=blade.arms*ARM_UNITS/B.BLADE_PERIOD
		var start=roundi(blade.age*speed)
		blade.age+=dt
		var limit=B.BLADE_TURNS*blade.arms*ARM_UNITS
		var stop=mini(limit,roundi(blade.age*speed))
		# Older saves paid a full turn in advance and stored damage per turn.
		var divisor=1
		if blade.has("cuts"):
			start=maxi(start,blade.cuts*blade.arms*ARM_UNITS)
			divisor=blade.arms
		# Sweep [start,stop) in order, including every arm crossed on long frames.
		for step in range(start-start%ARM_UNITS,stop,ARM_UNITS):
			for phase in blade.contacts:
				var at=step+phase
				if at==0 or at<start or at>=stop: continue
				resolve_hits(1,blade.contacts[phase],blade.center,blade.radius,blade.direct/divisor,blade.area/divisor,blade.get("copy",false))
		if stop>=limit:
			blades.remove_at(j)
			if not blade.get("copy",false) and bonded(Bonds.DUAL):
				sweeps.scatter_blades(self,blade.center)

static func grenade_weight(distance:float,reach:float)->float:
	return 1.0-0.80*smoothstep(0.40,1.0,distance/reach)

func dense_aim(origin:Vector2,anchor:Vector2,reach:float,falloff:bool=false)->Vector2:
	# Aim inside the wall if the footprint still includes the surface rock.
	# Only grenades lose damage with distance from the center.
	var best=anchor
	var best_count=0
	var best_weight=0.0
	for a in rocks_in_radius(origin,TARGET_RANGE+reach):
		var center=pos(a)
		if center.distance_to(origin)>TARGET_RANGE and center.distance_to(anchor)>reach: continue
		var group=rocks_in_radius(center,reach)
		if group.size()<best_count: continue
		var weight=0.0
		if falloff:
			for cell in group: weight+=grenade_weight(center.distance_to(pos(cell)),reach)
		if group.size()==best_count:
			if is_equal_approx(weight,best_weight):
				if center.distance_squared_to(anchor)>=best.distance_squared_to(anchor): continue
			elif weight<best_weight: continue
		best=center
		best_count=group.size()
		best_weight=weight
	return best

func launch_grenade(start:Vector2,end:Vector2,copy:bool=false,power:float=1.0):
	var duration=clampf(0.32+start.distance_to(end)/700.0,0.40,0.56)
	grenades.append({"start":start,"end":end,"age":0.0,"duration":duration,
		"radius":grenade_radius(),"copy":copy,"direct":force(3,0,false,true,copy)*power,"area":force(3,0,false,false,copy)*power})
	effect("muzzle",start,end,Color("ffb448"),0.16)

func count_explosion(center:Vector2):
	# Only original weapon impacts feed the counter, never secondary effects.
	if not bonded(Bonds.DISASTER,3): return
	explosion_count+=1
	if explosion_count<Bonds.METEOR_EVERY: return
	explosion_count=0
	if map.is_empty(): return
	var cell=closest(center)
	if not map.has(cell):
		var best=INF
		for a in map:
			var dist=pos(a).distance_squared_to(center)
			if dist<best:
				best=dist
				cell=a
	ordnance.shots.append({"kind":B.SHOWER,"cell":cell,"start":pos(cell)+Vector2(140,-390),
		"age":0.0,"delay":0.65,"radius":Bonds.GIANT_RADIUS,"copy":false,"giant":true,
		"direct":per_hit(B.SHOWER)*4.0,"area":per_hit(B.SHOWER,false)*4.0})

func advance_grenades(dt:float):
	var existing_waves=afterwaves.size()
	for j in range(grenades.size()-1,-1,-1):
		var shell=grenades[j]
		shell.age+=dt
		if shell.age<shell.duration: continue
		grenades.remove_at(j)
		var center:Vector2=shell.end
		var reach:float=shell.radius
		effect("blast",center,Vector2(reach,0),Color("ff942f"),0.62)
		cue("blast",{"id":3})
		var targets=rocks_in_radius(center,reach)
		resolve_hits(3,targets,center,reach,shell.direct,shell.area,shell.get("copy",false))
		if not shell.get("copy",false): count_explosion(center)
		if grenade_afterwave():
			afterwaves.append({"center":center,"radius":reach,"age":0.0,"delay":B.AFTERWAVE_DELAY,
				"direct":shell.direct*B.GRENADE_AFTERWAVE,"area":shell.area*B.GRENADE_AFTERWAVE,
				"copy":shell.get("copy",false)})
	for j in range(existing_waves-1,-1,-1):
		var wave=afterwaves[j]
		wave.age+=dt
		if wave.age<wave.delay: continue
		afterwaves.remove_at(j)
		var center:Vector2=wave.center
		var reach:float=wave.radius
		effect("ring",center,Vector2(reach,0),Color("ff942f"),0.45)
		cue("blast",{"id":3})
		resolve_hits(3,rocks_in_radius(center,reach),center,reach,wave.direct,wave.area,wave.get("copy",false))

func shotgun_targets(origin:Vector2,lock:Vector2i,forward:Vector2,count:int,col:Color)->Array:
	# Reserve a different ore for each pellet before assigning penetration.
	var hits=[lock]
	var fan={}
	for a in rocks_in_radius(origin,B.SHOTGUN_REACH):
		if a==lock: continue
		var delta=pos(a)-origin
		var angle=forward.angle_to(delta)
		if absf(angle)<=B.SHOTGUN_HALF_ANGLE:
			fan[a]=Vector2(angle,delta.length())
	for k in range(1,count):
		if fan.is_empty(): break
		var offset=ceilf(k*0.5)*(1 if k%2 else -1)*minf(0.24,1.6/count)
		var best=NONE
		var score=INF
		for a in fan:
			var cost=absf(fan[a].x-offset)+fan[a].y*0.003
			if cost<score:
				score=cost
				best=a
		hits.append(best)
		fan.erase(best)
	var extra=shotgun_layers()-1
	for a in hits.duplicate():
		var point=pos(a)
		var dir=origin.direction_to(point)
		effect("pellet",origin+dir*12,point,col,0.18)
		var behind=[]
		for b in fan:
			var delta=pos(b)-point
			if delta.dot(dir)>0 and absf(delta.cross(dir))<STEP*0.5:
				behind.append(b)
		behind.sort_custom(func(x,y): return fan[x].y<fan[y].y)
		for b in behind.slice(0,extra):
			effect("pierce",point,pos(b),col,0.16)
			hits.append(b)
			fan.erase(b)
			point=pos(b)
	return hits

# Keep the first and second contact on a single straight ray. Extra beams
# cannot use a deeper lock to bypass a surface rock already hit this volley.
func fire_laser(origin:Vector2,lock:Vector2i,count:int,col:Color,copy:bool,power:float=1.0):
	var pierce_layers=laser_layers()
	var reach=STEP*2.0
	var candidates=[lock]
	var nearby_ores=rocks_in_radius(origin,TARGET_RANGE+reach+maxi(0,pierce_layers-1)*STEP)
	if count>1:
		var others=[]
		for a in nearby_ores:
			if a!=lock and origin.distance_squared_to(pos(a))<=TARGET_RANGE*TARGET_RANGE:
				others.append(a)
		others.sort_custom(func(a,b):
			if map[a]!=map[b]: return map[a]<map[b]
			return origin.distance_squared_to(pos(a))<origin.distance_squared_to(pos(b)))
		candidates.append_array(others)
	var hits={}
	var beams=0
	for a in candidates:
		if a in hits: continue
		var dir=origin.direction_to(pos(a))
		var front=ray_entry(origin,a,dir,nearby_ores)
		if front in hits or (front!=a and a!=lock): continue
		hits[front]=1.0
		var distance=(pos(front)-origin).dot(dir)
		var end=origin+dir*distance
		if pierce_layers>0 and dir!=Vector2.ZERO:
			var width=R*cos(wrapf(dir.angle(),-PI/6,PI/6))
			var behind=[]
			for b in nearby_ores:
				var delta=pos(b)-origin
				var along=delta.dot(dir)
				if along>distance+0.001 and absf(delta.cross(dir))<width:
					behind.append([along,b])
			behind.sort_custom(func(x,y): return x[0]<y[0])
			var limit=distance+reach+0.001+(pierce_layers-1)*STEP
			var added=0
			for item in behind:
				if item[0]>=limit: break
				var b=item[1]
				if b in hits: continue
				hits[b]=B.LASER_THROUGH*(Bonds.pierce_scale(added+1) if bonded(Bonds.PIERCE) else 1.0)
				effect("through",end,end,col,0.20)
				end=origin+dir*item[0]
				added+=1
				if added>=pierce_layers: break
		effect("holo_laser" if copy else "laser",origin,end,col,0.20)
		beams+=1
		if beams>=count: break
	var damage=per_hit(0,true,copy)*power
	resolve_hits(0,hits.keys(),pos(lock),0.0,damage,damage,copy,hits)

func ray_entry(origin:Vector2,lock:Vector2i,forward:Vector2,ores:Array)->Vector2i:
	# The ship can move between lock scans. Project the pointy hex onto
	# the ray normal to find the first cell crossed, including grazing hits.
	var half_width=R*cos(wrapf(forward.angle(),-PI/6,PI/6))
	var nearest=origin.distance_to(pos(lock))
	var entry=lock
	for a in ores:
		var delta=pos(a)-origin
		var along=delta.dot(forward)
		if along>0 and along<nearest and absf(delta.cross(forward))<half_width:
			nearest=along
			entry=a
	return entry

func storm_targets(origin:Vector2,entry:Vector2i,depth:int,col:Color,branch_limit:int=2)->Array:
	# Normally conduction ends at a gap. Lightning can bridge one empty hex.
	var bridge=bonded(Bonds.LIGHTNING)
	var inward=Vector2.ZERO
	var forward=origin.direction_to(pos(entry))
	for u in DIRS:
		if map.has(entry+u): inward+=pos(u)
	var axis=(forward+inward/STEP).normalized()
	var order=DIRS.duplicate()
	order.sort_custom(func(a,b): return pos(a).dot(axis)>pos(b).dot(axis))
	var visited={entry:true}
	var frontier=[entry]
	effect("storm",origin+forward*12,pos(entry),col,0.36)
	# The entry hop penetrates the surface before the upgraded fork layers.
	for layer in depth+1:
		var children=[]
		for parent in frontier:
			var branches=0
			for u in order:
				var a=parent+u
				if bridge and not map.has(a): a+=u
				if visited.has(a) or not map.has(a): continue
				if (pos(a)-pos(entry)).dot(axis)<-0.01: continue
				visited[a]=true
				children.append(a)
				effect("fork",pos(parent),pos(a),col,0.36,str(layer+1))
				branches+=1
				if branches==branch_limit: break
		if children.is_empty(): break
		frontier=children
	return visited.keys()

func fire(i:int):
	if i==B.HOLOGRAM:
		advance_hologram(0.0)
	else:
		fire_from(i,pilot,target,false)

func fire_from(i:int,origin:Vector2,lock:Vector2i,copy:bool,power:float=1.0):
	# Orbiting saws are always spinning; only announce a volley when a blade touches ore.
	if i!=B.SAW: cue("weapon",{"id":i,"copy":copy})
	var p=pos(lock)
	var v=(p-origin).normalized()
	var col=Color(TINT[i])
	var count=feature(i)
	var start=origin+v*12
	var targets=[lock]
	var weights={}
	if i in [4,B.STORM] and bonded(Bonds.LIGHTNING):
		col=Color("ffcf62") if i==4 else Color("cf87ff")
	match i:
		B.COLLAPSE,B.SHOWER,B.MISSILE:
			var aim_cell=closest(dense_aim(origin,p,count)) if i==B.COLLAPSE else lock
			ordnance.launch(self,i,origin,aim_cell,per_hit(i,true,copy)*power,per_hit(i,false,copy)*power,copy)
			return
		0:
			fire_laser(origin,lock,count,col,copy,power)
			return
		1:
			deploy_blade(dense_aim(origin,p,blade_radius()),copy,power)
			return
		B.DRILL:
			var piercing=bonded(Bonds.PIERCE)
			if piercing: count+=2
			var width=drill_width()
			var drill_end=p+v*STEP*count
			effect("ray",start,drill_end,col,0.26)
			if width>B.DRILL_WIDTHS[0]:
				var side=v.orthogonal()*width*0.5
				effect("ray",start+side,drill_end+side,Color(col,0.45),0.22)
				effect("ray",start-side,drill_end-side,Color(col,0.45),0.22)
			for a in map:
				var d=pos(a)-p
				var along=d.dot(v)
				if absf(d.cross(v))<width and along>0.01 and along<=STEP*count+0.001:
					targets.append(a)
					if piercing: weights[a]=Bonds.pierce_scale(maxi(1,roundi(along/STEP)))
		3:
			var impact=dense_aim(origin,p,grenade_radius(),true)
			launch_grenade(origin+origin.direction_to(impact)*12,impact,copy,power)
			return
		B.TIDE,B.CRESCENT:
			sweeps.launch(self,i,origin,lock,copy,power)
			return
		B.STORM:
			var entry=ray_entry(origin,lock,v,rocks_in_radius(origin,origin.distance_to(p)))
			p=pos(entry)
			targets=storm_targets(origin,entry,count,col,storm_branches())
		4:
			effect("arc",start,p,col,0.26)
			if bonded(Bonds.LIGHTNING): count+=3
			for jump in count:
				var parent=targets.back()
				var next=NONE
				for u in DIRS:
					if map.has(parent+u) and parent+u not in targets:
						next=parent+u
						break
				if next==NONE:
					for a in map:
						if pos(a).distance_to(pos(parent))<95 and a not in targets:
							next=a
							break
				if next==NONE: break
				targets.append(next)
				effect("arc",pos(parent),pos(next),col,0.22)
		5:
			targets=shotgun_targets(origin,lock,v,count,col)
		B.SAW:
			targets.clear()
			var contact=saw_radius()+R
			for k in count:
				for a in rocks_in_radius(origin+Vector2.from_angle(saw_angle+TAU*k/count)*saw_orbit(),contact):
					if not targets.has(a): targets.append(a)
			if not targets.is_empty(): cue("weapon",{"id":i,"copy":copy})
	resolve_hits(i,targets,p,0.0,per_hit(i,true,copy)*power,per_hit(i,false,copy)*power,copy,weights)

func resolve_hits(i:int,targets:Array,center:Vector2,reach:float,direct:float,area:float,copy:bool=false,weights:Dictionary={}):
	var col=Color(TINT[i])
	var effective=0.0
	var kills=0
	var crit=crit_chance()
	for a in targets:
		if not map.has(a): continue
		var point=pos(a)
		var volley=direct if point==center else area
		if not weights.is_empty():
			volley*=weights.get(a,1.0)
		elif i==3:
			volley*=grenade_weight(point.distance_to(center),reach)
		if crit>0.0 and randf()<crit: volley*=crit_multiplier()
		effective+=minf(map[a],volley)
		hit(a,volley,col,i==1)
		if not map.has(a): kills+=1
	record_volley(B.HOLOGRAM if copy else i,effective,kills)

func acquire_hologram(unit,leash:float):
	unit.holo_scan=0.20
	var best=INF
	unit.holo_lock=NONE
	# The projection can cross ore. At maximum range it searches the whole planet.
	var pool=map.keys() if is_inf(leash) else rocks_in_radius(pilot,leash+TARGET_RANGE)
	for cell in pool:
		var dist=unit.holo_pos.distance_squared_to(pos(cell))
		if cell==target and pool.size()>1: dist+=9000
		if unit is Dictionary and cell==holo_lock and pool.size()>1: dist+=9000
		if dist<best:
			best=dist
			unit.holo_lock=cell

func hologram_goal(unit,leash:float,has_saw:bool,flank:float)->Vector2:
	if unit.holo_lock==NONE:
		return pilot+Vector2.from_angle(heading+flank*PI/2)*minf(leash,60.0)
	var center=pos(unit.holo_lock)
	# Leave the locked rock on the cutting ring when copying an orbiting saw.
	var spacing=saw_orbit() if has_saw else 90.0
	if is_inf(leash) and not bonded(Bonds.LEGION,3):
		var away=center.direction_to(unit.holo_pos)
		return center+(Vector2.UP if away==Vector2.ZERO else away)*spacing
	# Approach from the pilot's flank. At the edge, fly straight out so even
	# ore at leash + TARGET_RANGE stays within firing distance.
	var delta=center-pilot
	var distance=delta.length()
	var forward=delta.normalized()
	var side=flank*42.0
	if not is_inf(leash): side*=1.0-smoothstep(leash+70.0,leash+130.0,distance)
	var offset=forward*(distance-sqrt(spacing*spacing-side*side))+forward.rotated(PI/2)*side
	return pilot+offset.limit_length(leash)

func advance_hologram(dt:float):
	if map.is_empty(): return
	advance_projection(self,dt,1.0)
	if bonded(Bonds.LEGION,3) and not map.is_empty():
		if wing.is_empty():
			wing={"holo_pos":Vector2.INF,"holo_velocity":Vector2.ZERO,"holo_lock":NONE,
				"holo_scan":0.0,"holo_angle":heading,"holo_cooldown":{}}
		advance_projection(wing,dt,-1.0)

# Both ships use the same flight and firing rules, with separate targets and clocks.
func advance_projection(unit,dt:float,flank:float):
	var leash=holo_range()
	if not unit.holo_pos.is_finite():
		unit.holo_pos=pilot+Vector2.from_angle(heading+flank*PI/2)*minf(leash,80.0)
		unit.holo_angle=heading
	unit.holo_scan=maxf(0.0,unit.holo_scan-dt)
	for i in unit.holo_cooldown: unit.holo_cooldown[i]=maxf(0,unit.holo_cooldown[i]-dt)
	# Only scan while idle or when the current rock is gone or unreachable.
	if unit.holo_lock==NONE:
		if unit.holo_scan<=0: acquire_hologram(unit,leash)
	elif not map.has(unit.holo_lock) or pilot.distance_to(pos(unit.holo_lock))>leash+TARGET_RANGE:
		acquire_hologram(unit,leash)
	var copies=copied_weapons()
	var delta=hologram_goal(unit,leash,9 in copies,flank)-unit.holo_pos
	var desired=(delta*6.0).limit_length(210.0)
	var previous=unit.holo_pos
	unit.holo_velocity=unit.holo_velocity.lerp(desired,1.0-exp(-22.0*dt))
	unit.holo_pos+=unit.holo_velocity*dt
	if not is_inf(leash): unit.holo_pos=pilot+(unit.holo_pos-pilot).limit_length(leash)
	# Face actual travel, including movement imposed by the leash. Tiny hover
	# corrections should not turn the hull. Weapons still aim at their lock.
	var motion=unit.holo_pos-previous
	if motion.length()>dt*6.0:
		unit.holo_angle=rotate_toward(unit.holo_angle,motion.angle(),dt*9.0)
	if unit.holo_lock==NONE: return
	var center=pos(unit.holo_lock)
	for i in copies:
		if unit.holo_cooldown.get(i,0.0)>0: continue
		if not map.has(unit.holo_lock):
			acquire_hologram(unit,leash)
			if unit.holo_lock==NONE: break
			center=pos(unit.holo_lock)
		if i not in [9,B.SHOWER] and unit.holo_pos.distance_to(center)>TARGET_RANGE+0.001: continue
		fire_from(i,unit.holo_pos,unit.holo_lock,true,0.5 if flank<0 else 1.0)
		unit.holo_cooldown[i]=interval(i,false,true)/(hits_per_volley(i) if i==0 else 1)

func transfer_thrust()->float:
	if warp>0: return smoothstep(0.45,1.45,B.DEPARTURE_TIME-warp)
	return smoothstep(0.0,B.APPROACH_TIME,approach)

func depart(dt:float):
	if warp<=0:
		warp=B.DEPARTURE_TIME
		stats[2]+=1
		daily.tasks[6]+=1
		gems+=clear_gems()
		cue("clear",{})
		save_due=true
	heading=rotate_toward(heading,-PI/2,dt*4.0)
	aim=heading
	pilot+=Vector2.from_angle(heading)*dt*lerpf(CRUISE,B.TRANSFER_SPEED,transfer_thrust())
	warp-=dt
	if warp>0.000001: return
	# The new map's origin is above us. Keep flying north from its southern edge.
	var previous=pilot
	stage+=1
	generate()
	intro=0.0
	approach=B.APPROACH_TIME
	heading=-PI/2
	aim=heading
	pilot=Vector2(0,radius+B.APPROACH_GAP+approach*(CRUISE+B.TRANSFER_SPEED)*0.5)
	origin_shift=pilot-previous
	save_due=true

func approach_planet(dt:float):
	# Average the speed at both ends of the step for a smooth return to cruise.
	var thrust=transfer_thrust()
	approach=maxf(0.0,approach-dt)
	if approach<0.000001: approach=0.0
	pilot.y-=dt*lerpf(CRUISE,B.TRANSFER_SPEED,(thrust+transfer_thrust())*0.5)
	if approach==0.0:
		intro=2.15
		save_due=true

func tick(dt:float):
	origin_shift=Vector2.ZERO
	if levels.is_empty(): return
	var meteor_time=ceili(durations[B.METEORS])
	advance_buffs(dt)
	elapsed += dt
	while not recent_hits.is_empty() and recent_hits[0][0]<=elapsed-DPS_WINDOW:
		var event=recent_hits.pop_front()
		recent_damage[event[1]]=maxf(0.0,recent_damage[event[1]]-event[2])
	if levels.has(9): saw_angle=fposmod(saw_angle+dt*2.7*PERIOD[9]/interval(9),TAU)
	for j in range(fx.size()-1,-1,-1):
		fx[j][4] -= dt
		if fx[j][4]<=0: fx.remove_at(j)
	if (not grenades.is_empty()) or (not afterwaves.is_empty()): advance_grenades(dt)
	if not blades.is_empty(): advance_blades(dt)
	if not ordnance.shots.is_empty(): ordnance.advance(self,dt)
	if not sweeps.waves.is_empty(): sweeps.advance(self,dt)
	if map.is_empty():
		depart(dt)
		return
	if approach>0:
		approach_planet(dt)
		return
	intro = maxf(0,intro-dt)
	fly(dt)
	if durations[B.RADAR]>0: scan_specials()
	# First meteor lands on activation. Subsequent strikes follow the saved timer.
	for j in range(maxi(1,ceili(durations[B.METEORS])),meteor_time): meteor_strike()
	if levels.has(B.HOLOGRAM): advance_hologram(dt)
	for i in levels:
		if i==B.HOLOGRAM: continue
		cooldown[i] = cooldown[i]-dt if cooldown.get(i,0.0)>0 else 0.0
		if cooldown[i]>0: continue
		if not map.has(target): acquire()
		if target==NONE or (i not in [9,B.SHOWER] and pilot.distance_to(pos(target))>TARGET_RANGE): continue
		fire(i)
		var period=interval(i)
		if i==0: period/=hits_per_volley(i)
		cooldown[i]+=period

const STATE_KEYS=["offers","saved_at","legacy_planet","stage","coins","earned","gems","points","slots","levels","mastery","bonus","gear","skill","stats","claimed","energy","map","pilot","heading","warp","cooldown"]
const V3_KEYS=["counts","equipped","durations","resonant","vouchers","fraction","rerolled","saw_angle","skill_reward"]

func pack()->Dictionary:
	var saved_blades=[]
	for blade in blades:
		var saved=blade.duplicate()
		saved.erase("contacts")
		saved_blades.append(saved)
	var state={"version":3,"holo_split":true,"impact_split":true,"tide_split":true,"gravity_split":true,"inventory":bag.pack(),"daily":daily.pack(),
		"investments":{"gold":gold_investments,"crystal":crystal_investments,"paid":gold_invested,"pending":pending_galaxy,"layout":old_layout},
		"supplies":supplies,"galaxy_kind":galaxy_kind,"best_stage":best_stage,"bonus_specials":bonus_specials,"diamonds":diamonds,"shots":ordnance.shots,"sweeps":sweeps.pack(),"holo_pos":holo_pos,"holo_cooldown":holo_cooldown,
		"unlocked_bonds":unlocked_bonds.duplicate(),"wing":wing,"explosion_count":explosion_count,"holo_lock":holo_lock,"holo_angle":holo_angle,"holo_scan":holo_scan,"holo_velocity":holo_velocity,
		"radius_scale":radius_scale,"skills_folded":skills_folded,"weapons_folded":weapons_folded,"approach":approach,
		"skill_upgrades":skill_upgrades,
		"combat_log":combat_log,"ore_hp":hp,"grenades":grenades,"afterwaves":afterwaves,"blades":saved_blades,
		"speed_boost":speed_boost}
	for key in STATE_KEYS+V3_KEYS: state[key]=get(key)
	return state

func restore_galaxies(data:Dictionary)->bool:
	var kind=data.get("galaxy_kind",0)
	if not kind is int or kind not in range(B.GALAXIES.size()): return false
	# Old depth unlocks do not count as paid investments. Rebuild the old map
	# before applying the saved mined cells to avoid moving or refilling ores.
	var info=data.get("investments",{"gold":0,"crystal":0,"paid":false,"pending":-1,"layout":kind})
	if not info is Dictionary: return false
	if not info.get("gold") is int or info.gold<0 or info.gold>B.GALAXY_CAP*B.GALAXY_STEPS[1]: return false
	if not info.get("crystal") is int or info.crystal<0 or info.crystal>B.GALAXY_CAP*B.GALAXY_STEPS[2]: return false
	if info.crystal>0 and info.gold<B.GALAXY_STEPS[1]: return false
	if not info.get("paid") is bool or (info.paid and info.gold==0): return false
	if not info.get("layout") is int or info.layout not in range(B.GALAXIES.size()): return false
	if not info.get("pending") is int: return false
	gold_investments=info.gold
	crystal_investments=info.crystal
	gold_invested=info.paid
	pending_galaxy=info.pending
	old_layout=info.layout
	galaxy_kind=kind if data.has("investments") else 0
	if not galaxy_unlocked(galaxy_kind) or (old_layout!=0 and galaxy_kind!=0): return false
	return pending_galaxy==-1 or (galaxy_unlocked(pending_galaxy) and pending_galaxy!=galaxy_kind)

func restore_bonds(data:Dictionary)->bool:
	var blasts=data.get("explosion_count",0)
	if not blasts is int or blasts<0 or blasts>=Bonds.METEOR_EVERY: return false
	# Preserve any old run's partial counter. Only an unlocked trio can advance it.
	explosion_count=blasts if Bonds.count(levels,Bonds.DISASTER)==3 else 0
	var escort=data.get("wing",{})
	if not escort is Dictionary: return false
	if escort.is_empty(): return true
	for key in ["holo_pos","holo_velocity"]:
		if not escort.get(key) is Vector2 or not escort[key].is_finite(): return false
	if not escort.get("holo_lock") is Vector2i or not escort.get("holo_cooldown") is Dictionary: return false
	for key in ["holo_scan","holo_angle"]:
		if not escort.get(key) is float or not is_finite(escort[key]): return false
	if escort.holo_scan<0 or escort.holo_scan>0.2: return false
	for time in escort.holo_cooldown.values():
		if not time is float or not is_finite(time): return false
	if bonded(Bonds.LEGION,3): wing=escort.duplicate(true)
	return true

func restore(data:Dictionary)->bool:
	var version=data.get("version",0)
	if version not in [1,2,3]: return false
	var keys=STATE_KEYS.duplicate()
	if version==3: keys.append_array(V3_KEYS)
	if version==1: keys=keys.slice(3)
	for key in keys:
		if not data.has(key) or typeof(data[key])!=typeof(get(key)): return false
	if data.stage<1 or data.slots<B.START_SLOTS or data.slots>B.MAX_SLOTS or data.levels.size()>data.slots: return false
	if data.mastery.size() not in ([10,WEAPONS.size()] if version==3 else [9]): return false
	if data.stats.size()!=4 or data.gear.size()!=3 or data.bonus.size() not in [2,5,B.PERKS.size()-1] or data.claimed.size()!=4: return false
	var holo_split=data.get("holo_split",false)
	var impact_split=data.get("impact_split",false)
	var tide_split=data.get("tide_split",false)
	var gravity_split=data.get("gravity_split",false)
	if not holo_split is bool or not impact_split is bool or not tide_split is bool or not gravity_split is bool: return false
	var purchases=data.mastery.duplicate()
	for i in data.mastery.size():
		var step=data.mastery[i]
		if i==B.TIDE and not tide_split:
			# Old tide node 1 bundled the echo unlock. Keep feature/damage/speed ranks
			# but require the new dedicated echo node at old first-node saves.
			if not step is int or step<0 or step>B.SPEC_COUNT: return false
			purchases[i]=0 if step==0 else (1 if step==1 else step+1)
			continue
		if i==B.COLLAPSE and not gravity_split:
			# Old collapse routes kept move unlock after the 18 base nodes.
			# Old 3..18 purchases map one rank later and include the relocated move node.
			if not step is int or step<0 or step>B.SPEC_COUNT+B.COLLAPSE_EXTRA_NODES: return false
			purchases[i]=step+1 if (step>=3 and step<=18) else step
			continue
		var bundled=(i==B.HOLOGRAM and not holo_split) or (i in [B.SHOWER,B.MISSILE] and not impact_split)
		var limit=B.SPEC_COUNT if bundled else B.spec_limit(i)
		if not step is int or step<0 or step>limit: return false
		if bundled: purchases[i]=B.spec_routes[i].legacy[step]
	for j in data.bonus.size():
		var value=data.bonus[j]
		if not value is int or value<0 or (B.PERK_LIMIT[j+1]>0 and value>B.PERK_LIMIT[j+1]): return false
	for i in data.levels:
		if i not in range(WEAPONS.size()) or not data.levels[i] is int or data.levels[i]<1 or data.levels[i]>B.MAX_LEVEL: return false
	var choices=data.get("offers",[])
	if choices.size()>3: return false
	for i in choices:
		if i not in range(WEAPONS.size()) or data.levels.has(i) or choices.count(i)!=1: return false
	if version==3:
		if data.has("blades"):
			if not data.blades is Array: return false
			for blade in data.blades:
				if not blade is Dictionary or not blade.get("copy",false) is bool or not blade.get("center") is Vector2 or not blade.center.is_finite(): return false
				if blade.has("cuts") and blade.cuts not in range(1,B.BLADE_TURNS+1): return false
				if blade.get("arms") not in B.FEATURES[1]: return false
				for field in ["age","radius","direct","area"]:
					if not blade.get(field) is float or not is_finite(blade[field]) or blade[field]<0: return false
				if blade.radius<=0 or blade.radius>B.blade_radius_max() or blade.age>=B.BLADE_TURNS*B.BLADE_PERIOD: return false
		if data.has("grenades"):
			if not data.grenades is Array: return false
			for shell in data.grenades:
				if not shell is Dictionary or not shell.get("copy",false) is bool or not shell.get("start") is Vector2 or not shell.get("end") is Vector2: return false
				for field in ["age","duration","radius","direct","area"]:
					if not shell.get(field) is float or not is_finite(shell[field]) or shell[field]<0: return false
				if shell.radius<=0 or shell.duration<=shell.age: return false
		if data.has("afterwaves"):
			if not data.afterwaves is Array: return false
			for wave in data.afterwaves:
				if not wave is Dictionary or not wave.get("copy",false) is bool: return false
				if not wave.get("center") is Vector2 or not wave.center.is_finite(): return false
				for field in ["age","delay","radius","direct","area"]:
					if not wave.get(field) is float or not is_finite(wave[field]) or wave[field]<0: return false
				if wave.delay<=0 or wave.age>=wave.delay: return false
				if wave.radius<=0 or wave.radius>B.GRENADE_RADIUS_STEP*B.FEATURES[B.GRENADE][-1]*Bonds.BLAST_SCALE: return false
		if data.has("combat_log"):
			if not data.combat_log is Dictionary: return false
			for i in data.combat_log:
				var record=data.combat_log[i]
				if i not in range(WEAPONS.size()) or not record is Dictionary: return false
				if not record.get("damage") is float or not record.get("best") is float or not record.get("kills") is int: return false
		var n=data.counts.size()
		if n not in [6,B.SKILLS.size()] or data.durations.size()!=n or data.vouchers.size()!=3: return false
		for count in data.counts:
			if not count is int or count<0 or count>B.THRESHOLDS[-1]: return false
		if data.equipped.size()>B.SKILL_SLOTS: return false
		if data.skill_reward!=-1 and (data.skill_reward not in range(n) or data.counts[data.skill_reward]<1): return false
		for i in data.equipped:
			if i not in range(n) or data.counts[i]<1 or data.equipped.count(i)>1: return false
		if not bag.restore(data.get("inventory",{})) or not daily.restore(data.get("daily",{})): return false
		if data.has("supplies"):
			var saved_supplies=data.supplies
			if not saved_supplies is Array or saved_supplies.size()!=B.SUPPLY_NAMES.size(): return false
			for value in saved_supplies:
				if not value is int or value<0: return false
			supplies=saved_supplies.duplicate()
	if data.has("speed_boost"):
		if not data.speed_boost is float or not is_finite(data.speed_boost) or data.speed_boost<0.0: return false
		speed_boost=data.speed_boost
	else:
		speed_boost=0.0
	stage=data.stage
	mastery=purchases
	while mastery.size()<WEAPONS.size(): mastery.append(0)
	if not restore_galaxies(data): return false
	if not restore_bond_unlocks(data if version==3 else {}): return false
	if data.has("best_stage"):
		if not data.best_stage is int or data.best_stage<1: return false
		best_stage=data.best_stage
	best_stage=maxi(best_stage,stage)
	# Old saves need the original iteration order to reproduce total and special ores.
	var scale=data.get("radius_scale",1.0)
	if scale not in [1.0,1.5,B.PLANET_RADIUS_SCALE]: return false
	generate(version==1 or data.legacy_planet,scale,true)
	if data.has("diamonds"):
		var extra=data.bonus[B.PROSPECTOR-1] if data.bonus.size()>=B.PROSPECTOR else 0
		var maximum=6 if old_layout==2 else B.GALAXY_DIAMONDS[galaxy_kind].y
		maximum+=extra+ceili(crystal_investments/10.0)
		if not data.diamonds is Dictionary or data.diamonds.size()>maximum: return false
		for a in data.diamonds:
			if not a is Vector2i or not map.has(a) or richness.has(a): return false
			var amount=data.diamonds[a]
			# Preserve old ore positions and claimed gems without rerolling on load.
			if not amount is int or amount<B.LEGACY_DIAMOND_REWARD.x or amount>B.LEGACY_DIAMOND_REWARD.y: return false
			diamonds[a]=clampi(amount,B.DIAMOND_REWARD.x,B.DIAMOND_REWARD.y)
			richness[a]=DIAMOND_ORE
	combat_log=data.get("combat_log",{}).duplicate(true)
	recent_hits.clear()
	recent_damage.clear()
	elapsed=0.0
	skills_folded=data.get("skills_folded",false)==true
	weapons_folded=data.get("weapons_folded",false)==true
	approach=clampf(data.get("approach",0.0),0.0,B.APPROACH_TIME)
	for key in keys:
		if key!="mastery": set(key,data[key])
	# Older saves queued a popup for duplicates that were already credited.
	if skill_reward>=0 and counts[skill_reward]>1: skill_reward=-1
	bonus=bonus.duplicate()
	while bonus.size()<B.PERKS.size()-1: bonus.append(0)
	if not data.has("diamonds"):
		place_diamonds()
		save_due=true
	if data.has("bonus_specials"):
		var extras=data.bonus_specials
		if not extras is Dictionary or extras.size()>2*B.PERK_LIMIT[B.SURVEY]: return false
		for a in extras:
			if not a is Vector2i or richness.has(a): return false
			var kind=extras[a]
			if kind not in [GOLD_ORE,BATTERY]: return false
			if map.has(a): richness[a]=kind
			bonus_specials[a]=kind
	if version==3:
		counts=counts.duplicate()
		durations=durations.duplicate()
		extend_skills()
		if not ordnance.restore(data.get("shots",[])): return false
		if not restore_bonds(data): return false
		# Drop old bond-only projectiles while keeping the original weapons in flight.
		for j in range(ordnance.shots.size()-1,-1,-1):
			var shot=ordnance.shots[j]
			if shot.get("giant",false) and not bonded(Bonds.DISASTER,3):
				ordnance.shots.remove_at(j)
			elif shot.has("saw_damage") and not bonded(Bonds.GRAVITY):
				shot.erase("saw_damage")
				shot.erase("saw_radius")
			elif shot.kind in [B.SHOWER,B.MISSILE] and not bonded(Bonds.DISASTER):
				shot.radius=minf(shot.radius,impact_radius(shot.kind))
		if not data.get("holo_pos",Vector2.INF) is Vector2 or not data.get("holo_lock",NONE) is Vector2i: return false
		if not data.get("holo_cooldown",{}) is Dictionary or not data.get("holo_angle",0.0) is float: return false
		holo_pos=data.get("holo_pos",Vector2.INF)
		holo_velocity=data.get("holo_velocity",Vector2.ZERO)
		if not holo_velocity is Vector2 or not holo_velocity.is_finite(): return false
		holo_lock=data.get("holo_lock",NONE)
		holo_scan=data.get("holo_scan",0.0)
		if not holo_scan is float or not is_finite(holo_scan) or holo_scan<0 or holo_scan>0.2: return false
		holo_angle=data.get("holo_angle",0.0)
		if not is_finite(holo_angle) or (holo_pos!=Vector2.INF and not holo_pos.is_finite()): return false
		holo_cooldown=data.get("holo_cooldown",{}).duplicate()
		for time in holo_cooldown.values():
			if not time is float or not is_finite(time): return false
		grenades=data.get("grenades",[]).duplicate(true)
		afterwaves=data.get("afterwaves",[]).duplicate(true)
		if not bonded(Bonds.DISASTER):
			for shell in grenades+afterwaves: shell.radius=minf(shell.radius,grenade_radius())
		blades=data.get("blades",[]).duplicate(true)
		for blade in blades: blade.contacts=blade_contacts(blade)
	if not legacy_planet and stage<=2:
		var old_hp=data.get("ore_hp",4 if stage==1 else 8)
		if not old_hp is int or old_hp<=0: return false
		if old_hp!=hp:
			# Keep the fraction mined on existing planets without reviving broken rocks.
			map=map.duplicate()
			for a in map: map[a]=float(map[a])*hp/old_hp
	if not sweeps.restore(self,data.get("sweeps",[])): return false
	if version==1:
		offers=[]
		energy=clampf(energy*4.0,0,CAPACITY)
	if version<3:
		counts[0]=B.THRESHOLDS[clampi(skill-1,0,9)]
		boost=data.get("boost",0.0)
	if not restore_skill_upgrades(data if version==3 else {}): return false
	if levels.is_empty(): draw_offers()
	energy=clampf(energy,0.0,capacity())
	intro=0
	aim=heading
	return true
