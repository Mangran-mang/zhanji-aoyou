extends RefCounted
const B=preload("res://src/data/balance.gd")
const DEFAULT_HULL={"part":0,"model":0,"quality":0}
var items={}
var worn=[-1,-1,-1]
var serial=0
var attributes=[0.0,0.0,0.0,0.0,0.0]
var gold_percent=0
var extras={"blast":0.0,"lucky":0.0,"siphon":0.0,"offline":0.0,"harvest":0.0}
var set_counts={}
var reveal=[]
var reward_type=-1
var opened=false
var next_free=0
var capacity=B.INVENTORY_BASE
var supply_drop=-1

func expansion_cost()->int:
	if capacity>=B.INVENTORY_LIMIT: return 0
	var upgrades=floori(float(capacity-B.INVENTORY_BASE)/B.INVENTORY_STEP)
	return B.EXPAND_COST+upgrades*B.EXPAND_COST_STEP

func pack():
	return {"items":items,"worn":worn,"serial":serial,"reveal":reveal,"reward_type":reward_type,"opened":opened,"next_free":next_free,"capacity":capacity,"supply_drop":supply_drop}

func restore(data:Dictionary)->bool:
	if not data.has("capacity") or not data.has("supply_drop"):
		data=data.duplicate()
		if not data.has("capacity"): data.capacity=B.INVENTORY_BASE
		if not data.has("supply_drop"): data.supply_drop=-1
	for k in pack():
		if not data.has(k) or typeof(data[k])!=typeof(pack()[k]): return false
	if data.capacity<B.INVENTORY_BASE or data.capacity>B.INVENTORY_LIMIT: return false
	if (data.capacity-B.INVENTORY_BASE)%B.INVENTORY_STEP!=0: return false
	if not data.supply_drop is int or data.supply_drop<-1 or data.supply_drop>=B.SUPPLY_DROP_NAMES.size(): return false
	if data.worn.size()!=3: return false
	for id in data.items:
		var it=data.items[id]
		if not it is Dictionary or not it.has_all(["id","part","model","quality","level","xp","fresh"]): return false
		if it.id!=id or it.part not in range(3) or it.model not in range(B.PAIRS.size()) or it.quality not in range(B.QUALITY.size()) or it.level not in range(1,B.MAX_GEAR+1): return false
		if it.has("affix") and (not it.affix is int or it.affix not in range(B.AFFIX_NAMES.size())): return false
		if it.has("rolls"):
			if not it.rolls is Array or it.rolls.size()!=roll_count(it.level): return false
			for key in it.rolls:
				if not key is int or key<0 or key>=B.AFFIX.size(): return false
	for part in 3:
		var id=data.worn[part]
		if id!=-1 and (not data.items.has(id) or data.items[id].part!=part): return false
	for id in data.reveal:
		if not data.items.has(id): return false
	for k in pack(): set(k,data[k])
	items=items.duplicate(true)
	for it in items.values():
		if not it.has("affix"): it.affix=0
		if it.has("rolls"): continue
		# Old saves receive stable results even if reloaded before the next autosave.
		it.rolls=[]
		if it.level<B.AFFIX_INTERVAL: continue
		var rng=RandomNumberGenerator.new()
		rng.seed=hash([it.id,it.part,it.model,it.quality])
		for j in roll_count(it.level): it.rolls.append(rng.randi_range(0,B.AFFIX.size()-1))
	recalculate()
	return true

func add(part:int,model:int,q:int,affix:int=0)->int:
	if items.size()>=capacity: return -1
	serial+=1
	items[serial]={"id":serial,"part":part,"model":model,"quality":q,"level":1,"xp":0,"fresh":true,"rolls":[],"affix":affix}
	return serial

func space_needed(type:int)->int:
	return maxi(0,items.size()+B.ITEMS[type]-capacity)

func unbox(type:int)->bool:
	if type not in range(B.ITEMS.size()) or not reveal.is_empty() or space_needed(type)>0: return false
	reward_type=type
	opened=false
	supply_drop=-1
	for j in B.ITEMS[type]:
		var q=B.roll(B.PROBS[type])
		var affix=0
		if randi_range(1,100)<=B.AFFIX_CHANCE[q]: affix=randi_range(1,B.AFFIX_NAMES.size()-1)
		reveal.append(add(randi_range(0,2),randi_range(0,B.PAIRS.size()-1),q,affix))
	return true

func advance():
	if reveal.is_empty(): return
	if opened: reveal.pop_front()
	opened=true
	if reveal.is_empty():
		reward_type=-1
		opened=false

func list(part:int,exclude:int=-1)->Array:
	var result=[]
	for id in items:
		if items[id].part==part and (exclude<0 or (id!=exclude and id not in worn)):
			result.append(id)
	result.sort_custom(func(a,b):
		if a==b: return false
		if a==worn[part]: return true
		if b==worn[part]: return false
		if items[a].quality!=items[b].quality: return items[a].quality>items[b].quality
		if items[a].level!=items[b].level: return items[a].level>items[b].level
		return a>b)
	return result

func unread(part:int=-1)->bool:
	for it in items.values():
		if it.fresh and (part<0 or part==it.part): return true
	return false

static func gold(item:Dictionary)->int:
	return B.GOLD[item.quality]+item.level-1

static func roll_count(level:int)->int:
	return floori(float(level)/B.AFFIX_INTERVAL)

static func rolled_attributes(item:Dictionary,first:int=0)->Array:
	var data=[]
	data.resize(B.AFFIX.size())
	data.fill(0.0)
	for j in range(first,item.rolls.size()):
		var key=item.rolls[j]
		data[key]+=B.AFFIX_GAIN[key][item.quality]
	return data

static func attributes_for(item:Dictionary)->Array:
	var data=rolled_attributes(item)
	for key in B.PAIRS[item.model]: data[key]+=B.ATTR[key][item.quality]
	return data

static func apply_effect(pair:Array,gold:Array,attrs:Array,extra:Dictionary):
	var kind:String=pair[0]
	var value=pair[1]
	match kind:
		"gold": gold[0]+=int(value)
		"dmg": attrs[0]+=value
		"cap": attrs[1]+=value
		"regen": attrs[2]+=value
		"speed": attrs[3]+=value
		"skill": attrs[4]+=value
		"blast","lucky","siphon","offline","harvest": extra[kind]+=value

func recalculate():
	gold_percent=0
	attributes.fill(0.0)
	extras={"blast":0.0,"lucky":0.0,"siphon":0.0,"offline":0.0,"harvest":0.0}
	set_counts={}
	var gold_acc=[0]
	for id in worn:
		if not items.has(id): continue
		var it=items[id]
		gold_acc[0]+=gold(it)
		var values=attributes_for(it)
		for key in values.size(): attributes[key]+=values[key]
		if it.affix>0:
			apply_effect([B.AFFIX_KEYS[it.affix],B.AFFIX_VALUE[it.affix][it.quality]],gold_acc,attributes,extras)
		set_counts[it.model]=set_counts.get(it.model,0)+1
	for model in set_counts:
		var tiers=B.SET_BONUS[model]
		if set_counts[model]>=2: apply_effect(tiers[0],gold_acc,attributes,extras)
		if set_counts[model]>=3: apply_effect(tiers[1],gold_acc,attributes,extras)
	gold_percent=gold_acc[0]

func active_hull()->Dictionary:
	return items.get(worn[0],DEFAULT_HULL)

func wear(id:int):
	if not items.has(id): return
	var it=items[id]
	worn[it.part]=-1 if worn[it.part]==id else id
	it.fresh=false
	recalculate()

static func material_xp(it:Dictionary)->int:
	# Sum of 8 + 2 * level for completed levels.
	var invested=(it.level-1)*(8+it.level)+it.xp
	return B.FEED[it.quality]+floori(invested*0.5)

func preview(id:int,selected:Array,dust:int=0)->Dictionary:
	if not items.has(id): return {}
	var it=items[id].duplicate(true)
	var seen={}
	for key in selected:
		if key==id or key in worn or seen.has(key) or not items.has(key) or items[key].part!=it.part: return {}
		it.xp+=material_xp(items[key])
		seen[key]=true
	if dust>0: it.xp+=dust*B.STARDUST_XP
	while it.level<B.MAX_GEAR and it.xp>=B.xp_need(it.level):
		it.xp-=B.xp_need(it.level)
		it.level+=1
	return it

func merge(id:int,selected:Array,dust:int=0)->bool:
	var after=preview(id,selected,dust)
	if after.is_empty() or (selected.is_empty() and dust<=0) or items[id].level>=B.MAX_GEAR: return false
	if after.level==B.MAX_GEAR: after.xp=0
	# Previewing or cancelling a merge must never roll an affix.
	while after.rolls.size()<roll_count(after.level):
		after.rolls.append(randi_range(0,B.AFFIX.size()-1))
	for key in selected: items.erase(key)
	items[id]=after
	recalculate()
	return true

