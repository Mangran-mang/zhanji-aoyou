extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=preload("res://src/data/balance.gd")

func _initialize():
	var f=FileAccess.open("user://pilot_3.dat",FileAccess.READ)
	var data=f.get_var(false)
	print("keys count ",data.keys().size()," version ",data.get("version")," stage ",data.get("stage")," levels ",data.get("levels"))
	for k in ["galaxy_kind","best_stage","supplies","biome_split"]:
		print(k,"=",data.get(k,"<missing>"))
	var s=Sim.new()
	print("restore=",s.restore(data))
	if data.has("inventory"):
		var bag=s.bag
		print("bag restore=",bag.restore(data.inventory))
	print("bonus ",data.get("bonus"))
	print("mastery size ",data.mastery.size()," vouchers ",data.vouchers)
	quit()
