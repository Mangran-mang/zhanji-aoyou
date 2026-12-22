extends RefCounted
## Rewards use Beijing calendar days. Wall clock is injected for deterministic tests.
const B=preload("res://src/data/balance.gd")
var day=-1
var activity=0.0
var tasks=[1,0,0,0,0,0,0]
var taken={}
var timers=[0.0,0.0]

func pack():
	return {"day":day,"activity":activity,"tasks":tasks,"taken":taken,"timers":timers}

func restore(data:Dictionary)->bool:
	for k in pack():
		if not data.has(k) or typeof(data[k])!=typeof(pack()[k]): return false
	if data.timers.size()!=2 or data.tasks.size()!=7: return false
	for k in pack(): set(k,data[k])
	return true

func update_day(now:int):
	var today=floori((now+28800)/86400.0)
	if day>=today: return
	day=today
	activity=0.0
	tasks=[1,0,0,0,0,0,0]
	taken={}

func step(dt:float):
	activity+=dt
	for i in 2: timers[i]=maxf(0,timers[i]-dt)

func complete()->int:
	var total=0
	for i in tasks.size():
		if taken.has(i): total+=1
	return total

func ready(key:int)->bool:
	if taken.has(key): return false
	if key in range(7): return tasks[key]>=B.GOALS[key]
	if key==7: return complete()==7
	if key in range(10,14): return activity>=60*B.DAILY_MINUTES[key-10]
	if key in [20,21]: return activity>=60*B.PACK_MINUTES[key-20]
	return key in [30,31,40]

func has_task()->bool:
	for i in 8:
		if ready(i): return true
	return false

func multiplier()->int:
	return (B.SHOP_MULTIPLIERS[0] if timers[0]>0 else 1)*(B.SHOP_MULTIPLIERS[1] if timers[1]>0 else 1)
