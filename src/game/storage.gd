extends RefCounted
const MAIN="user://pilot_3.dat"
const PREVIOUS=["user://pilot_2.dat","user://pilot_2.dat.bak","user://pilot_1.dat","user://pilot_1.dat.bak"]
const Model=preload("res://src/game/flight.gd")
var path=MAIN
var read_error=false

func load_state():
	var paths=[path,path+".tmp"]
	if path==MAIN: paths.append_array(PREVIOUS)
	for file in paths:
		if not FileAccess.file_exists(file): continue
		var stream=FileAccess.open(file,FileAccess.READ)
		if stream:
			var data=stream.get_var(false)
			var state=Model.new()
			if data is Dictionary and state.restore(data):
				if data.version==1: state.saved_at=FileAccess.get_modified_time(file)
				return state
		if file==path:
			read_error=true
			break
	var fresh=Model.new()
	fresh.generate()
	fresh.fresh_start=true
	return fresh

func store(state,now:int)->bool:
	if read_error: return false
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return false
	state.saved_at=maxi(state.saved_at,now)
	f.store_var(state.pack())
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	if not ok: return false
	var dir=DirAccess.open(path.get_base_dir())
	return dir!=null and dir.rename(path.get_file()+".tmp",path.get_file())==OK

