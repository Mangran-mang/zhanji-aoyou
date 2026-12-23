extends RefCounted
const B=preload("res://src/data/balance.gd")
const Bonds=preload("res://src/data/bonds.gd")
const Inventory=preload("res://src/game/inventory.gd")
const Rewards=preload("res://src/game/rewards.gd")
const WEAPONS=B.WEAPONS
const PERIOD=B.PERIOD
const TINT=B.TINT
const HINTS=B.HINTS
const CAPACITY=B.CAPACITY
var bag=Inventory.new()
var daily=Rewards.new()
var coins=0
var earned=0
var gems=0
var points=0
var unlocked_bonds=[Bonds.ROTORS]
var slots=B.START_SLOTS
var levels={}
var offers=[]
var rerolled=false
var mastery=[]
var bonus=[]
var saved_gems=0
var speed_boost=0.0
# Legacy V1/V2 permanent purchases only. New drops are separate, removable items.
var gear=[0,0,0]
var skill=1  # Pre-v3 save field only.
var stats=[0,0,0,0]
var claimed=[0,0,0,0] # Retired achievement field, retained for save compatibility.
var energy=CAPACITY
var counts=[]
var skill_upgrades=[] # Manual levels above the first copy, independent of totals.
var equipped=[0]
var durations=[]
var boost:float:
	get: return durations[0]
	set(value): durations[0]=value
var resonant=0
var vouchers=[0,0,0]
var supplies=[0,0,0] # Skill ticket, bag expansion ticket, stardust.
var galaxy_kind=0
var pending_galaxy=-1
var gold_investments=0
var crystal_investments=0
var gold_invested=false
var best_stage=1
var starter=-1 # Transient: weapon granted by begin_run, never saved.
var fresh_start=false # Transient: storage sets this for a brand-new save.
var fraction=0.0
var save_due=false
var skill_reward=-1
var visuals=true
# Presentation-only events drained by the UI sound/feedback layer. Never saved.
var cues=[]
const CUE_LIMIT=160

func cue(kind:String,data:Dictionary={}):
	if visuals and cues.size()<CUE_LIMIT:
		cues.append([kind,data])

func _init():
	mastery.resize(WEAPONS.size())
	mastery.fill(0)
	bonus.resize(B.PERKS.size()-1)
	bonus.fill(0)
	extend_skills()
	counts[0]=1

func extend_skills():
	while counts.size()<B.SKILLS.size(): counts.append(0)
	while skill_upgrades.size()<B.SKILLS.size(): skill_upgrades.append(0)
	while durations.size()<B.SKILLS.size(): durations.append(0.0)

func draw_offers():
	if not offers.is_empty() or levels.size()>=slots: return
	var pool=[]
	for i in WEAPONS.size():
		if not levels.has(i): pool.append(i)
	pool.shuffle()
	offers=pool.slice(0,3)
	# Keep the partner in the first paid draft, including its free reroll.
	if levels.size()==1 and galaxy_kind!=0:
		for id in B.GALAXY_WEAPONS[galaxy_kind]:
			if levels.has(id): continue
			offers.erase(id)
			offers.push_front(id)
			offers.resize(3)
			break
	save_due=true

func reroll()->bool:
	if rerolled or offers.is_empty() or levels.size()+offers.size()>=WEAPONS.size(): return false
	var previous=offers
	offers=[]
	draw_offers()
	if offers.all(func(i): return i in previous):
		for i in WEAPONS.size():
			if not levels.has(i) and i not in previous:
				offers[-1 if galaxy_kind!=0 and levels.size()==1 else 0]=i
				break
	rerolled=true
	return true

# A fresh run (new save or prestige) starts with one random weapon instead of a draft.
func begin_run():
	offers=[]
	rerolled=false
	starter=-1
	if not levels.is_empty(): return
	starter=randi_range(0,WEAPONS.size()-1) if galaxy_kind==0 else B.GALAXY_WEAPONS[galaxy_kind].pick_random()
	levels[starter]=1
	save_due=true

func galaxy_name()->String:
	return B.GALAXIES[clampi(galaxy_kind,0,B.GALAXIES.size()-1)]

func galaxy_summary()->String:
	if pending_galaxy>=0: return "下一站 · "+B.GALAXIES[pending_galaxy]
	var amount=B.galaxy_resource(galaxy_kind,galaxy_level(galaxy_kind))
	match galaxy_kind:
		1: return "金币 +%d%%"%amount
		2: return "清星 +%d 钻石"%amount
		3: return "转生 +%d%%"%amount
	return "无额外加成"

# Count only the current pair of milestones until both weapons qualify.
# The permanent level shown in the armory starts at 1.
func lava_progress()->int:
	if crystal_investments<B.GALAXY_STEPS[2]: return 0
	var steps=0
	for target in B.LAVA_LEVELS:
		var met=0
		for id in B.GALAXY_WEAPONS[3]:
			if mastery[id]+1>=target: met+=1
		steps+=met
		if met<2: break
	return steps

func galaxy_steps(kind:int)->int:
	match kind:
		1: return gold_investments
		2: return crystal_investments
		3: return lava_progress()
	return 0

func galaxy_level(kind:int)->int:
	if kind==0: return 1
	return floori(float(galaxy_steps(kind))/B.GALAXY_STEPS[kind])

func galaxy_unlocked(kind:int)->bool:
	return kind in range(B.GALAXIES.size()) and galaxy_level(kind)>0

func investment_cost(kind:int)->int:
	if kind not in [1,2] or not galaxy_unlocked(kind-1): return 0
	var lv=galaxy_level(kind)
	if lv>=B.GALAXY_CAP: return 0
	return B.GOLD_COSTS[lv] if kind==1 else B.CRYSTAL_COSTS[lv]

func invest_galaxy(kind:int)->bool:
	var cost=investment_cost(kind)
	if cost<=0: return false
	if kind==1:
		if gold_invested or coins<cost: return false
		coins-=cost
		gold_invested=true
		gold_investments+=1
	else:
		if gems<cost: return false
		# Investments record actual contributions and cannot trigger a free purchase.
		gems-=cost
		crystal_investments+=1
	save_due=true
	return true

func travel_galaxy(kind:int)->bool:
	if not galaxy_unlocked(kind) or kind==pending_galaxy: return false
	if kind==galaxy_kind and pending_galaxy<0: return false
	pending_galaxy=-1 if kind==galaxy_kind else kind
	save_due=true
	return true

func galaxy_weapon_bonus(i:int)->int:
	if galaxy_kind==0: return 0
	if i not in B.GALAXY_WEAPONS[galaxy_kind]: return 0
	return B.galaxy_damage(galaxy_kind,galaxy_level(galaxy_kind))

func unlock_cost()->int:
	return B.unlock(levels.size())

func can_unlock()->bool:
	return levels.size()<slots and coins>=unlock_cost()

func equip(i:int)->bool:
	if not offers.has(i) or levels.has(i) or not can_unlock(): return false
	coins-=unlock_cost()
	if not levels.is_empty():
		stats[1]+=1
		daily.tasks[2]+=1
	levels[i]=1
	offers=[]
	rerolled=false
	save_due=true
	return true

# The saved dictionary keeps equip order. Draft candidates share the next slot.
func weapon_slot(i:int)->int:
	return levels.keys().find(i) if levels.has(i) else levels.size()

func price(i:int)->int:
	if not levels.has(i): return unlock_cost()
	return B.upgrade_cost(weapon_slot(i),levels[i])

func upgrade(i:int)->bool:
	if not levels.has(i): return false
	var cost=price(i)
	if coins<cost: return false
	var before=B.breakthrough_tier(levels[i])
	coins-=cost
	levels[i]+=1
	if B.breakthrough_tier(levels[i])>before:
		cue("breakthrough",{"id":i,"level":levels[i]})
	else:
		cue("upgrade",{"id":i})
	stats[1]+=1
	daily.tasks[2]+=1
	save_due=true
	return true

func rank(id:int)->int:
	return slots-B.START_SLOTS if id==0 else bonus[id-1]

func perk_unlocked(id:int)->bool:
	if id not in range(B.PERKS.size()): return false
	# Legacy purchases stay active, but further purchases follow the same chain.
	for previous in id:
		if rank(previous)==0: return false
	return true

func perk_roll(id:int)->bool:
	return rank(id)>0 and randi_range(1,100)<=B.perk_value(id,rank(id))

# Called after checking affordability and completing the transaction.
func spend_gems(cost:int):
	if perk_roll(B.LUCKY): saved_gems=cost
	else: gems-=cost

func buy_perk(id:int)->bool:
	if not perk_unlocked(id): return false
	var cost=B.perk_cost(id,rank(id))
	if cost<=0 or points<cost: return false
	points-=cost
	if id==0: slots+=1
	else: bonus[id-1]+=1
	save_due=true
	return true

func train(i:int,expected_step:int=-1)->bool:
	var step=mastery[i]
	if step>=B.spec_limit(i) or (expected_step!=-1 and expected_step!=step): return false
	var cost=B.spec_cost(i,step)
	if points<cost: return false
	points-=cost
	mastery[i]+=1
	cue("transform",{"id":i,"step":step})
	save_due=true
	return true

func feature_rank(i:int)->int:
	return B.spec_rank(i,mastery[i],B.Spec.FEATURE)

func feature(i:int)->int:
	return B.FEATURES[i][feature_rank(i)]

func bond_unlocked(id:int)->bool:
	return id in unlocked_bonds

func unlock_bond(id:int)->bool:
	if id<0 or id>=Bonds.COST.size() or bond_unlocked(id): return false
	var cost=Bonds.COST[id]
	if points<cost: return false
	points-=cost
	unlocked_bonds.append(id)
	save_due=true
	return true

func restore_bond_unlocks(data:Dictionary)->bool:
	var ids=data.get("unlocked_bonds",[])
	if not ids is Array or ids.size()>Bonds.COST.size(): return false
	var unlocked=[]
	for id in ids:
		if not id is int or id<0 or id>=Bonds.COST.size() or id in unlocked: return false
		unlocked.append(id)
	if Bonds.ROTORS not in unlocked: unlocked.append(Bonds.ROTORS)
	unlocked_bonds=unlocked
	return true

func bonded(id:int,needed:int=2)->bool:
	return bond_unlocked(id) and Bonds.count(levels,id)>=needed

func blast_scale()->float:
	return Bonds.BLAST_SCALE if bonded(Bonds.DISASTER) else 1.0

func laser_layers()->int:
	return int(feature_rank(B.LASER)>0)+laser_pierce()+(2 if bonded(Bonds.PIERCE) else 0)

func return_damage(rank_id:int)->float:
	return B.return_scale(rank_id)*(1.5 if bonded(Bonds.DUAL) else 1.0)

func laser_pierce()->int:
	return B.spec_rank(B.LASER,mastery[B.LASER],B.Spec.LASER_PIERCE)

func collapse_move_unlocked()->bool:
	return B.spec_rank(B.COLLAPSE,mastery[B.COLLAPSE],B.Spec.MOVE)>0

func gravity_move_speed()->float:
	if not collapse_move_unlocked(): return 0.0
	var rank=B.spec_rank(B.COLLAPSE,mastery[B.COLLAPSE],B.Spec.MOVE_SPEED)
	return B.GRAVITY_SPEEDS[clampi(rank,0,B.GRAVITY_SPEEDS.size()-1)]

func gravity_ticks()->int:
	return B.gravity_ticks(B.spec_rank(B.COLLAPSE,mastery[B.COLLAPSE],B.Spec.LIFETIME))

func gravity_duration()->float:
	return gravity_ticks()*B.GRAVITY_INTERVAL

func storm_branches()->int:
	return B.STORM_BRANCHES[clampi(B.spec_rank(B.STORM,mastery[B.STORM],B.Spec.STORM_BRANCH),0,B.STORM_BRANCHES.size()-1)]

func saw_size_bonus()->float:
	return B.SAW_SIZE_BONUS[clampi(B.spec_rank(B.SAW,mastery[B.SAW],B.Spec.SAW_SIZE),0,B.SAW_SIZE_BONUS.size()-1)]

func drill_width()->float:
	return B.DRILL_WIDTHS[clampi(B.spec_rank(B.DRILL,mastery[B.DRILL],B.Spec.DRILL_WIDTH),0,B.DRILL_WIDTHS.size()-1)]

func blade_length_bonus()->float:
	return B.BLADE_LENGTH_BONUS[clampi(B.spec_rank(B.BLADE,mastery[B.BLADE],B.Spec.BLADE_LENGTH),0,B.BLADE_LENGTH_BONUS.size()-1)]

func grenade_afterwave()->bool:
	return B.spec_rank(B.GRENADE,mastery[B.GRENADE],B.Spec.AFTERWAVE)>0

func tide_echo_unlocked()->bool:
	return B.spec_rank(B.TIDE,mastery[B.TIDE],B.Spec.TIDE_ECHO)>0

func copied_weapons()->Array:
	var ids=levels.keys()
	ids.erase(B.HOLOGRAM)
	return ids.slice(0,feature(B.HOLOGRAM)) if not ids.is_empty() else [0]

func holo_range()->float:
	return B.HOLO_RANGE[B.spec_rank(B.HOLOGRAM,mastery[B.HOLOGRAM],B.Spec.RANGE)]

func impact_radius(i:int)->float:
	var radii=B.METEOR_RADII if i==B.SHOWER else B.MISSILE_RADII
	return radii[B.spec_rank(i,mastery[i],B.Spec.RADIUS)]*(blast_scale() if levels.has(i) else 1.0)

func missile_pierce()->int:
	return B.MISSILE_PIERCE[B.spec_rank(B.MISSILE,mastery[B.MISSILE],B.Spec.PIERCE)]

func restore_skill_upgrades(data:Dictionary)->bool:
	var manual=data.has("skill_upgrades")
	var saved=data.get("skill_upgrades",[])
	if manual and (not saved is Array or saved.size()!=B.SKILLS.size()): return false
	for i in counts.size():
		# Saves from before manual upgrades already earned every eligible level.
		var earned=0
		while earned+1<B.THRESHOLDS.size() and counts[i]>=B.THRESHOLDS[earned+1]: earned+=1
		if manual and (not saved[i] is int or saved[i]<0 or saved[i]>earned): return false
		skill_upgrades[i]=saved[i] if manual else earned
	return true

func skill_level(i:int)->int:
	return 1+skill_upgrades[i] if counts[i]>0 else 0

func can_upgrade_skill(i:int)->bool:
	if i not in range(B.SKILLS.size()): return false
	var lv=skill_level(i)
	return lv>0 and lv<B.THRESHOLDS.size() and counts[i]>=B.THRESHOLDS[lv]

func upgrade_skill(i:int)->bool:
	if not can_upgrade_skill(i): return false
	skill_upgrades[i]+=1
	save_due=true
	return true

func skill_strength(i:int)->float:
	var n=maxi(0,skill_level(i)-1)
	return B.SKILL_START[i]+B.SKILL_STEP[i]*n

func toggle_skill(i:int)->bool:
	if i not in range(B.SKILLS.size()) or counts[i]<=0: return false
	if i in equipped:
		equipped.erase(i)
		durations[i]=0.0
		if i==1: resonant=0
	elif equipped.size()<B.SKILL_SLOTS:
		equipped.append(i)
	else: return false
	save_due=true
	return true

func collection_full()->bool:
	return counts.min()>=B.THRESHOLDS[-1]

func skill_cost_multiplier()->float:
	return 1.0-minf(B.SKILL_DISCOUNT_CAP,0.01*bag.attributes[4])

func skill_cost(i:int)->float:
	return B.SKILL_COST[i]*skill_cost_multiplier()

func sync_collection_goal():
	# A completed collection cannot generate another paid draw.
	if collection_full(): daily.tasks[5]=B.GOALS[5]

func can_draw_skill()->bool:
	return not collection_full() and (supplies[0]>0 or gems>=B.SKILL_PRICE)

func game_speed()->float:
	return B.SPEED_BOOST_MULT if speed_boost>0.0 else 1.0

func buy_speed_boost()->bool:
	if gems<B.SPEED_BOOST_COST: return false
	spend_gems(B.SPEED_BOOST_COST)
	speed_boost+=B.SPEED_BOOST_TIME
	save_due=true
	return true

func advance_boost(seconds:float):
	speed_boost=maxf(0.0,speed_boost-seconds)

func draw_skill()->int:
	if collection_full(): return -1
	if supplies[0]<=0 and gems<B.SKILL_PRICE: return -1
	var weights=B.SKILL_WEIGHTS.duplicate()
	var weight_total=0
	for i in weights.size():
		if counts[i]>=B.THRESHOLDS[-1]: weights[i]=0
		weight_total+=weights[i]
	if weight_total==0: return -1
	var roll=randi_range(1,weight_total)
	for i in weights.size():
		roll-=weights[i]
		if roll<=0:
			if supplies[0]>0: supplies[0]-=1
			else: spend_gems(B.SKILL_PRICE)
			counts[i]+=1
			daily.tasks[5]+=1
			skill_reward=i if counts[i]==1 else -1
			save_due=true
			return i
	return -1

func expand_bag()->bool:
	var cost=bag.expansion_cost()
	if cost<=0: return false
	if supplies[1]>0: supplies[1]-=1
	elif gems>=cost: spend_gems(cost)
	else: return false
	bag.capacity+=B.INVENTORY_STEP
	save_due=true
	return true

func roll_supply(type:int):
	bag.supply_drop=-1
	if randi_range(1,100)>B.SUPPLY_CHANCE[type]: return
	var roll=randi_range(1,100)
	for k in B.SUPPLY_WEIGHTS.size():
		roll-=B.SUPPLY_WEIGHTS[k]
		if roll>0: continue
		if k==B.SUPPLY_NAMES.size(): vouchers[1]+=1
		else: supplies[k]+=B.SUPPLY_AMOUNT[k]
		bag.supply_drop=k
		return

func buy_box(i:int,now:int)->bool:
	if i not in range(B.ITEMS.size()): return false
	var free=i==0 and now>=bag.next_free
	if not free and vouchers[i]<=0 and gems<B.PRICES[i]: return false
	if not bag.unbox(i): return false
	if free: bag.next_free=now+B.FREE_WAIT
	elif vouchers[i]>0: vouchers[i]-=1
	else: spend_gems(B.PRICES[i])
	daily.tasks[4]+=1
	roll_supply(i)
	save_due=true
	return true

func collect(key:int)->String:
	if not daily.ready(key) or key==40: return ""
	daily.taken[key]=true
	save_due=true
	var amount=5
	if key==7: amount=25
	elif key in range(10,14): amount=B.DAILY_GEMS[key-10]
	elif key in [20,21]:
		var pack_data=B.PACK_LOOT[key-20]
		vouchers[0]+=pack_data[0]
		vouchers[1]+=pack_data[1]
		return "已领取宝箱，可在商店开启"
	elif key in [30,31]:
		daily.timers[key-30]=float(B.BONUS_SECONDS)
		return "金币加成已生效"
	gems+=amount
	return "已领取 %d 钻石"%amount

func capacity()->float:
	return CAPACITY+bag.attributes[1]

func recharge()->float:
	var rate=B.CHARGE_RATE+0.15*gear[1]+bag.attributes[2]+B.perk_value(B.RECHARGE,rank(B.RECHARGE))
	return rate

func crit_chance()->float:
	return minf(1.0,0.01*B.perk_value(B.CRIT,rank(B.CRIT)))

func crit_multiplier()->float:
	return B.CRIT_MULTIPLIER

func gold_multiplier(permanent_only:bool=false)->float:
	var ratio=(1.0+bag.gold_percent*0.01)*(1.0+0.05*gold_investments)
	if galaxy_kind==1: ratio*=1.0+0.01*B.galaxy_resource(galaxy_kind,galaxy_level(galaxy_kind))
	if permanent_only: return ratio
	return ratio*daily.multiplier()*(skill_strength(3) if durations[3]>0 else 1.0)

func credit(raw:float)->int:
	var exact=raw+fraction
	var gain=floori(exact+0.0000001)
	fraction=maxf(0.0,exact-gain)
	coins+=gain
	earned+=gain
	return gain

func interval(i:int,permanent_only:bool=false,copy:bool=false)->float:
	var owner=B.HOLOGRAM if copy else i
	var speed=(1.0+0.05*gear[1])*Bonds.speed(self,owner)
	if not permanent_only and durations[2]>0: speed*=1+skill_strength(2)*0.01
	return PERIOD[i]/(speed*B.RATE[B.spec_rank(owner,mastery[owner],B.Spec.SPEED)])

func resonance_bonus()->float:
	return minf(100.0,floori(resonant/float(B.STACK_EVERY))*skill_strength(1)) if durations[1]>0 else 0.0

func force(i:int,level:int=0,permanent_only:bool=false,primary:bool=true,copy:bool=false)->float:
	var owner=B.HOLOGRAM if copy else i
	var lv:int=level if level>0 else levels.get(owner,1)
	var slot=weapon_slot(owner)
	var base=B.weapon_hit(i,slot,lv)
	var extra=B.perk_value(1,bonus[0])/B.DAMAGE_SPLIT[i]
	var amount=base+extra
	if primary: amount+=B.focus_hit(i,slot)
	else: amount*=B.SPLASH[i]
	# A three-arm disc keeps the original volley damage. Each new arm adds equal hits.
	if i==1: amount*=feature(1)/float(B.FEATURES[1][0])
	var damage_rank=B.spec_rank(owner,mastery[owner],B.Spec.DAMAGE)
	var scalar=Bonds.power(self,owner)*B.DMG[damage_rank]*(1.0+0.12*gear[0]+0.01*bag.attributes[0])
	scalar*=(1.0+0.05*lava_progress())*(1.0+0.01*galaxy_weapon_bonus(owner))
	var breakthrough=B.damage_multiplier(lv)
	return amount*scalar*breakthrough*(1.0 if permanent_only else 1.0+0.01*resonance_bonus())

func hits_per_volley(i:int)->int:
	return B.pulses(i,feature_rank(i),feature(i))

func per_hit(i:int,primary:bool=true,copy:bool=false)->float:
	return force(i,0,false,primary,copy)/hits_per_volley(i)

func estimate(i:int,level:int,permanent_only:bool,include_area:bool,copy:bool=false)->float:
	if i==B.HOLOGRAM:
		var total=0.0
		for pattern in copied_weapons():
			total+=estimate(pattern,level,permanent_only,include_area,true)
		return total*(1.5 if bonded(Bonds.LEGION,3) else 1.0)
	var damage=force(i,level,permanent_only,true,copy)
	if i==B.TIDE and tide_echo_unlocked():
		damage*=1.0+B.echo_scale(feature_rank(i))
	if i==B.CRESCENT:
		damage*=1.0+return_damage(feature_rank(i))
	if include_area:
		# A projection inherits the original weapon's pattern, not the projection's level.
		var coverage=coverage_estimate(i)
		damage+=force(i,level,permanent_only,false,copy)*maxf(0.0,coverage-1.0)
	# Longer collapse existence keeps per-pulse damage fixed and adds pulses.
	if i==B.COLLAPSE: damage*=float(gravity_ticks())/B.GRAVITY_TICKS
	if i==B.GRENADE and grenade_afterwave(): damage*=1.0+B.GRENADE_AFTERWAVE
	return damage*(1.0+crit_chance())/interval(i,permanent_only,copy)

func single_dps(i:int,level:int=0,permanent_only:bool=false)->float:
	return estimate(i,level,permanent_only,false)

func blade_radius()->float:
	return B.BLADE_RADIUS+9.0*feature_rank(1)+blade_length_bonus()

func grenade_radius()->float:
	return B.GRENADE_RADIUS_STEP*feature(3)*blast_scale()

func shotgun_layers()->int:
	return 2+floori(feature_rank(5)/2.0)

func saw_orbit()->float:
	return B.SAW_ORBIT+4*feature_rank(9)

func saw_radius()->float:
	return B.SAW_RADII[feature_rank(9)]+saw_size_bonus()

func tide_radius()->float:
	return B.TIDE_STEP*feature(B.TIDE)

func tide_coverage()->float:
	var rank=feature_rank(B.TIDE)
	var base=B.TIDE_STEP*B.FEATURES[B.TIDE][0]
	# Average smoothstep over a disk, weighting each annulus by its area.
	var rim=1.0-B.TIDE_FULL
	var falloff=rim*(B.TIDE_FULL+0.7*rim)
	var mean=1.0-(1.0-B.tide_edge(rank))*falloff
	var original=1.0-(1.0-B.tide_edge(0))*falloff
	var main=(B.COVERAGE[B.TIDE]-1.0)*pow(tide_radius()/base,2)*mean/original
	# At the ore face roughly half the echo disk is occupied (one hex per 1039 px²).
	var echo=0.0
	if tide_echo_unlocked():
		echo=PI*pow(B.echo_radius(rank),2)*0.5/1039.23
	return 1.0+main+maxf(0.0,echo-1.0)*(B.echo_scale(rank) if tide_echo_unlocked() else 0.0)

func coverage_estimate(i:int)->float:
	if i==B.TIDE: return tide_coverage()
	if i==B.CRESCENT:
		var rank=feature_rank(i)
		var reach=B.crescent_reach(rank)/B.crescent_reach(0)
		var width=B.crescent_width(rank)/B.crescent_width(0)
		return 1.0+(B.COVERAGE[i]*feature(i)*reach*width-1.0)*(1+return_damage(rank))
	if i==0:
		var beams=1.0
		for layer in laser_layers():
			beams+=B.LASER_THROUGH*(Bonds.pierce_scale(layer+1) if bonded(Bonds.PIERCE) else 1.0)
		return feature(0)*beams
	var coverage:float=B.COVERAGE[i]
	var ratio=feature(i)/float(B.FEATURES[i][0])
	match i:
		B.BLADE:
			var base_radius=B.BLADE_RADIUS+9.0*feature_rank(B.BLADE)
			return coverage*ratio*pow(blade_radius()/base_radius,2.0)
		B.DRILL:
			var depth=feature(i)
			var layers=float(depth)
			if bonded(Bonds.PIERCE):
				layers=0.0
				for layer in depth+2: layers+=Bonds.pierce_scale(layer)
			return coverage*layers/B.FEATURES[i][0]*(drill_width()/B.DRILL_WIDTHS[0])
		B.GRENADE: return coverage*ratio*ratio*blast_scale()*blast_scale()
		B.COLLAPSE: return coverage*ratio*ratio
		B.SHOWER,B.MISSILE:
			var base=B.METEOR_RADII[0] if i==B.SHOWER else B.MISSILE_RADII[0]
			return coverage*ratio*pow(impact_radius(i)/base,2)*(1+missile_pierce() if i==B.MISSILE else 1)
		B.STORM:
			return minf(40.0,coverage*(feature(i)+1.0)/(B.FEATURES[i][0]+1.0)*pow(storm_branches()/2.0,2.0))
		4: return coverage*(feature(i)+1.0+(3 if bonded(Bonds.LIGHTNING) else 0))/(B.FEATURES[i][0]+1.0)
		B.SAW:
			var base_saw=B.SAW_RADII[feature_rank(B.SAW)]
			return coverage*ratio*pow(saw_radius()/base_saw,2.0)
		_: return coverage*ratio

func dps(i:int,level:int=0)->float:
	if levels.has(i): return estimate(i,level,false,true)
	# Evaluate a candidate in the next slot with both of its potential bonds.
	# The estimate runs synchronously and never touches the actual inventory.
	var equipped_levels=levels
	levels=levels.duplicate()
	levels[i]=1
	var projected=estimate(i,level,false,true)
	levels=equipped_levels
	return projected

func advance_buffs(dt:float):
	for i in durations.size(): durations[i]=maxf(0.0,durations[i]-dt)
	if durations[1]<=0: resonant=0
	energy=minf(capacity(),energy+recharge()*dt)
