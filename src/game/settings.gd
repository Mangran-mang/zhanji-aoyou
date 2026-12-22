extends RefCounted
## Local player preferences. Kept separate from the pilot save file.
const PATH="user://settings.cfg"
const MUSIC_DEFAULT=50
const SFX_DEFAULT=100
# Index 0 fits the screen; the rest are requested window sizes; every entry keeps the 480x900 canvas.
const RESOLUTIONS=[Vector2i(0,0),Vector2i(480,900),Vector2i(720,1350),Vector2i(960,1800),Vector2i(1080,1920)]
const RESOLUTION_LABELS=["自适应","480×900","720×1350","960×1800","1080×1920"]
const RESOLUTION_DEFAULT=0
var path=PATH
var music_on=true
var music_volume=MUSIC_DEFAULT
var sfx_on=true
var sfx_volume=SFX_DEFAULT
var resolution=RESOLUTION_DEFAULT

func load_file()->bool:
	if not FileAccess.file_exists(path): return false
	var cfg=ConfigFile.new()
	if cfg.load(path)!=OK: return false
	music_on=cfg.get_value("audio","music_on",true)==true
	music_volume=clampi(int(cfg.get_value("audio","music_volume",MUSIC_DEFAULT)),0,100)
	sfx_on=cfg.get_value("audio","sfx_on",true)==true
	sfx_volume=clampi(int(cfg.get_value("audio","sfx_volume",SFX_DEFAULT)),0,100)
	resolution=clampi(int(cfg.get_value("video","resolution",RESOLUTION_DEFAULT)),0,RESOLUTIONS.size()-1)
	return true

func save_file()->bool:
	var cfg=ConfigFile.new()
	cfg.set_value("audio","music_on",music_on)
	cfg.set_value("audio","music_volume",clampi(music_volume,0,100))
	cfg.set_value("audio","sfx_on",sfx_on)
	cfg.set_value("audio","sfx_volume",clampi(sfx_volume,0,100))
	cfg.set_value("video","resolution",clampi(resolution,0,RESOLUTIONS.size()-1))
	return cfg.save(path)==OK
