extends RefCounted
## Procedural sound bank, voice limiter, screen shake and brief slow motion.
## Presentation only: it reads cues emitted by the simulation and never writes back.
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B
const RATE=22050
const MUSIC_RATE=16000
const MUSIC_SECONDS=8.0
# Playlist order of the four procedural tracks. Each track fades out, then the next fades in.
const MUSIC_ORDER=[0,1,3,2]
const MUSIC_NAMES=["星海漫游","跃迁","静默轨道","熔金脉冲"]
const MUSIC_FADE_OUT=0.8
const MUSIC_FADE_IN=1.0
const MAX_VOICES=12
const IMPORTANT=70
const WEAPON_LIMIT=0.32
const LOW_CATEGORIES=["weapon","ore"]
const MUSIC_BASE_DB=-7.0
static var _bank={}
static var _music_tracks=[]

static func clear_cache():
	_bank.clear()
	_music_tracks=[]

var sounds={}
var players=[]
var music_player:AudioStreamPlayer
var voices=[]
var host:Node
var ready=false
var enabled=true
var sfx_on=true
var sfx_volume=1.0
var music_on=true
var music_volume=0.5
var music_tracks=[]
var music_pos=0
var music_track=0
var music_time=0.0
var music_fade=1.0
var music_transitions=0
var time=0.0
var cooldowns={}
var recent_weapons={}
var rng=RandomNumberGenerator.new()
var trauma=0.0
var shake_offset=Vector2.ZERO
var slow_time=0.0
var slow_rate=1.0
var duck_time=0.0
var blast_shake_at=-1.0
var stats={"played":0,"dropped":0,"stolen":0,"throttled":0,"important":0}

func setup(owner:Node):
	host=owner
	rng.seed=90210
	_build_sounds()
	voices.resize(MAX_VOICES)
	for i in MAX_VOICES:
		var player=AudioStreamPlayer.new()
		player.name="Sfx%d"%i
		host.add_child(player)
		players.append(player)
		voices[i]={}
	music_player=AudioStreamPlayer.new()
	music_player.name="Music"
	host.add_child(music_player)
	music_tracks=_music_tracks
	music_pos=0
	music_track=MUSIC_ORDER[0]
	music_time=0.0
	music_fade=1.0
	music_transitions=0
	music_player.stream=music_tracks[music_track]
	_apply_music_volume()
	if music_on and music_player.is_inside_tree(): music_player.play()
	ready=true

func set_sfx_enabled(on:bool):
	sfx_on=on
	if not on:
		for player in players:
			player.stop()
		for i in voices.size(): voices[i]={}

func set_sfx_volume(value:float):
	sfx_volume=clampf(value,0.0,1.0)
	_refresh_voices()

func set_music_enabled(on:bool):
	music_on=on
	if music_player==null: return
	if on:
		if music_player.is_inside_tree() and not music_player.playing:
			music_time=0.0
			music_fade=1.0
			_apply_music_volume()
			music_player.play()
	else:
		music_fade=1.0
		music_player.stop()

func set_music_volume(value:float):
	music_volume=clampf(value,0.0,1.0)
	_apply_music_volume()

func _apply_music_volume():
	if music_player: music_player.volume_db=MUSIC_BASE_DB+linear_to_db(maxf(0.0001,music_volume*music_fade))

func next_music_track():
	if music_tracks.is_empty(): return
	music_pos=(music_pos+1)%MUSIC_ORDER.size()
	music_track=MUSIC_ORDER[music_pos]
	music_time=0.0
	music_fade=0.0
	music_transitions+=1
	if music_player==null: return
	music_player.stream=music_tracks[music_track]
	_apply_music_volume()
	if music_on and music_player.is_inside_tree():
		music_player.stop()
		music_player.play()

func _update_music(dt:float):
	if music_player==null or not music_on or not music_player.playing: return
	var stream=music_player.stream
	if stream==null: return
	var length=stream.get_length()
	if length<=0.0: return
	music_time+=dt
	if music_time>=length-MUSIC_FADE_OUT:
		music_fade=clampf((length-music_time)/MUSIC_FADE_OUT,0.0,1.0)
		_apply_music_volume()
		if music_time>=length: next_music_track()
	elif music_fade<1.0:
		music_fade=minf(1.0,music_fade+dt/MUSIC_FADE_IN)
		_apply_music_volume()

func apply_settings(data):
	set_sfx_volume(float(data.sfx_volume)/100.0)
	set_sfx_enabled(bool(data.sfx_on))
	set_music_volume(float(data.music_volume)/100.0)
	set_music_enabled(bool(data.music_on))

func _sfx_gain_db()->float:
	return linear_to_db(maxf(0.0001,sfx_volume))

func _refresh_voices():
	for i in voices.size():
		var item:Dictionary=voices[i]
		if item.is_empty(): continue
		var player:AudioStreamPlayer=players[i]
		player.volume_db=float(item.base_db)+_category_duck(String(item.category))+_sfx_gain_db()

func _build_sounds():
	if not _bank.is_empty():
		sounds=_bank
		return
	# Short, distinct synth voices keep simultaneous attacks clear.
	_make("w0",0.09,{"f0":1650.0,"f1":820.0,"wave":"sine","harm":0.25,"noise":0.04,"decay":30.0,"seed":100})
	_make("w1",0.14,{"f0":520.0,"f1":260.0,"wave":"saw","noise":0.22,"harm":0.15,"decay":20.0,"seed":101})
	_make("w2",0.13,{"f0":150.0,"f1":92.0,"wave":"square","noise":0.30,"decay":22.0,"seed":102})
	_make("w3",0.14,{"f0":250.0,"f1":75.0,"wave":"sine","noise":0.25,"decay":17.0,"seed":103})
	_make("w4",0.11,{"f0":900.0,"f1":520.0,"wave":"saw","noise":0.62,"harm":0.2,"decay":24.0,"seed":104})
	_make("w5",0.12,{"f0":140.0,"f1":62.0,"wave":"sine","noise":0.78,"decay":22.0,"seed":105})
	_make("w6",0.18,{"f0":240.0,"f1":540.0,"wave":"sine","harm":0.22,"noise":0.05,"decay":13.0,"seed":106})
	_make_notes("w7",[[880.0,0.0,0.09,1.0],[1320.0,0.035,0.11,0.8]],{"wave":"sine","harm":0.2,"decay":24.0})
	_make("w8",0.12,{"f0":520.0,"f1":820.0,"wave":"square","noise":0.45,"harm":0.12,"decay":22.0,"seed":107})
	_make("w9",0.10,{"f0":790.0,"f1":750.0,"wave":"saw","noise":0.16,"decay":26.0,"seed":108})
	_make("w10",0.24,{"f0":120.0,"f1":46.0,"wave":"sine","harm":0.4,"noise":0.08,"decay":10.0,"seed":109})
	_make("w11",0.12,{"f0":660.0,"f1":1020.0,"wave":"sine","harm":0.35,"noise":0.06,"decay":22.0,"seed":110})
	_make("w12",0.20,{"f0":900.0,"f1":280.0,"wave":"sine","noise":0.42,"harm":0.15,"decay":14.0,"seed":111})
	_make("w13",0.16,{"f0":420.0,"f1":780.0,"wave":"sine","noise":0.34,"harm":0.18,"decay":17.0,"seed":112})
	_make("break",0.12,{"f0":190.0,"f1":68.0,"wave":"sine","noise":0.74,"harm":0.1,"decay":28.0,"seed":200})
	_make("blast",0.22,{"f0":150.0,"f1":42.0,"wave":"sine","noise":0.45,"harm":0.3,"decay":12.0,"drive":1.25,"seed":201})
	_make("upgrade",0.09,{"f0":880.0,"f1":1320.0,"wave":"sine","harm":0.2,"noise":0.02,"decay":24.0,"seed":202})
	_make("skill",0.20,{"f0":260.0,"f1":920.0,"wave":"sine","noise":0.25,"harm":0.15,"decay":11.0,"seed":203})
	_make_notes("diamond",[[1318.5,0.0,0.15,1.0],[1568.0,0.055,0.16,0.9],[2093.0,0.11,0.25,0.95]],{"wave":"sine","harm":0.3,"decay":9.0})
	_make_notes("transform",[[587.33,0.0,0.14,1.0],[880.0,0.085,0.22,0.9]],{"wave":"sine","harm":0.25,"decay":11.0})
	_make_notes("breakthrough",[[523.25,0.0,0.11,1.0],[659.25,0.065,0.12,0.95],[783.99,0.13,0.13,0.95],[1046.5,0.195,0.25,1.0]],{"wave":"tri","harm":0.2,"decay":12.0})
	_make_notes("clear",[[523.25,0.0,0.13,1.0],[783.99,0.09,0.14,0.95],[1046.5,0.18,0.27,1.0]],{"wave":"sine","harm":0.25,"decay":10.0})
	_make_notes("prestige",[[392.0,0.0,0.17,0.9],[523.25,0.10,0.17,0.95],[659.25,0.20,0.17,0.95],[783.99,0.30,0.17,1.0],[1046.5,0.40,0.36,1.0]],{"wave":"tri","harm":0.2,"decay":8.0})
	_music_tracks=_synth_tracks()
	_bank=sounds

func _make_music_stream(samples:PackedFloat32Array)->AudioStreamWAV:
	var peak=0.0
	for value in samples: peak=maxf(peak,absf(value))
	var gain=0.78/maxf(peak,0.0001)
	var bytes=PackedByteArray()
	bytes.resize(samples.size()*2)
	for i in samples.size():
		bytes.encode_s16(i*2,clampi(roundi(samples[i]*gain*32767.0),-32768,32767))
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=MUSIC_RATE
	stream.stereo=false
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	stream.loop_end=samples.size()
	stream.data=bytes
	return stream

# Four tracks: calm opening pad, bright major arpeggio, dark ambient bells and a
# rhythmic minor pulse. MUSIC_ORDER alternates their moods across the loop.
func _synth_tracks()->Array:
	return [
		_make_music_stream(_track_serene()),
		_make_music_stream(_build_track({
			"seconds":12.0,
			"chords":[[146.83,185.0,220.0,293.66],[123.47,146.83,185.0,246.94],[98.0,123.47,146.83,196.0],[110.0,138.59,164.81,220.0]],
			"pad_level":0.16,"pad_harm":0.12,"pad_detune":0.005,"pad_shape":0.55,
			"scale":[293.66,329.63,369.99,440.0,493.88,587.33,739.99,880.0],
			"pattern":[0,2,4,5,4,2,3,1,0,2,4,7,5,4,2,1,0,2,4,5,7,5,4,2,1,3,5,6,4,2],
			"notes":30,"step":0.375,"note_len":0.6,"note_level":0.12,"note_decay":6.5,"note_harm":0.34,
			"bass_level":0.12,"beats":4,"bass_len":0.42,"bass_decay":6.0})),
		_make_music_stream(_build_track({
			"seconds":14.0,
			"chords":[[82.41,123.47,164.81,196.0],[65.41,98.0,130.81,164.81,196.0],[55.0,110.0,130.81,164.81],[61.74,92.5,123.47,146.83]],
			"pad_level":0.22,"pad_harm":0.05,"pad_detune":0.003,"pad_shape":0.95,
			"scale":[329.63,392.0,440.0,493.88,587.33,659.25,783.99],
			"notes":8,"step":1.5,"note_len":1.7,"note_level":0.10,"note_decay":2.8,"note_harm":0.18,"seed":7333,"offset":0.55})),
		_make_music_stream(_build_track({
			"seconds":12.0,
			"chords":[[110.0,164.81,220.0,261.63],[87.31,130.81,174.61,220.0],[130.81,164.81,196.0,261.63],[98.0,146.83,196.0,246.94]],
			"pad_level":0.13,"pad_harm":0.14,"pad_detune":0.006,"pad_shape":0.5,
			"scale":[220.0,261.63,293.66,329.63,392.0,440.0,523.25,587.33],
			"pattern":[0,2,1,3,2,4,3,5,4,2,3,1,0,2,1,3,5,4,2,3,1,2,0],
			"notes":23,"step":0.5,"note_len":0.45,"note_level":0.13,"note_decay":7.5,"note_harm":0.42,
			"bass_level":0.16,"beats":4,"bass_len":0.5,"bass_decay":4.5}))]

func _track_serene()->PackedFloat32Array:
	var count=int(MUSIC_SECONDS*MUSIC_RATE)
	var samples=PackedFloat32Array()
	samples.resize(count)
	var chords=[[110.0,164.81,220.0,261.63],[87.31,130.81,174.61,220.0],[130.81,196.0,261.63,329.63],[98.0,146.83,196.0,246.94]]
	var bars=chords.size()
	var bar_len=count/bars
	var bar_seconds=MUSIC_SECONDS/bars
	for c in bars:
		var start=c*bar_len
		var end=count if c==bars-1 else start+bar_len
		var chord=chords[c]
		for j in range(start,end):
			var t=float(j-start)/MUSIC_RATE
			var env=pow(sin(PI*clampf(t/bar_seconds,0.0,1.0)),0.65)
			var value=0.0
			for f in chord:
				value+=0.50*sin(TAU*f*t)+0.22*sin(TAU*f*1.004*t)+0.10*sin(TAU*f*2.0*t)
			samples[j]+=value*env*0.20
	var scale=[440.0,523.25,587.33,659.25,783.99,880.0]
	var prng=RandomNumberGenerator.new()
	prng.seed=4177
	for k in 15:
		var freq=scale[int(prng.randf()*scale.size())]
		var start=int(k*0.5*MUSIC_RATE)
		var length=int(0.85*MUSIC_RATE)
		var fade=maxf(64.0,length*0.15)
		var phase=0.0
		for j in length:
			if start+j>=count: break
			var t=float(j)/MUSIC_RATE
			phase+=TAU*freq/MUSIC_RATE
			var value=sin(phase)+0.28*sin(phase*2.0)+0.10*sin(phase*3.0)
			var env=minf(1.0,t/0.015)*exp(-4.4*t)*clampf((length-j)/fade,0.0,1.0)*0.16
			samples[start+j]+=value*env
	return samples

func _build_track(cfg:Dictionary)->PackedFloat32Array:
	var seconds=float(cfg["seconds"])
	var count=int(seconds*MUSIC_RATE)
	var samples=PackedFloat32Array()
	samples.resize(count)
	var chords:Array=cfg["chords"]
	var bars=chords.size()
	var bar_len=count/bars
	var bar_seconds=seconds/bars
	var pad_level=float(cfg.get("pad_level",0.18))
	var pad_harm=float(cfg.get("pad_harm",0.10))
	var pad_detune=float(cfg.get("pad_detune",0.004))
	var pad_shape=float(cfg.get("pad_shape",0.65))
	for c in bars:
		var start=c*bar_len
		var end=count if c==bars-1 else start+bar_len
		var chord:Array=chords[c]
		for j in range(start,end):
			var t=float(j-start)/MUSIC_RATE
			var env=pow(sin(PI*clampf(t/bar_seconds,0.0,1.0)),pad_shape)
			var value=0.0
			for f in chord:
				value+=0.50*sin(TAU*f*t)+0.22*sin(TAU*f*(1.0+pad_detune)*t)+pad_harm*sin(TAU*f*2.0*t)
			samples[j]+=value*env*pad_level
	var notes=int(cfg.get("notes",0))
	if notes>0:
		var scale:Array=cfg.get("scale",[440.0])
		var pattern:Array=cfg.get("pattern",[])
		var step=float(cfg.get("step",0.5))
		var note_len=float(cfg.get("note_len",0.7))
		var note_level=float(cfg.get("note_level",0.14))
		var note_decay=float(cfg.get("note_decay",4.4))
		var note_harm=float(cfg.get("note_harm",0.28))
		var offset=float(cfg.get("offset",0.0))
		var prng=RandomNumberGenerator.new()
		prng.seed=int(cfg.get("seed",4177))
		var length=int(note_len*MUSIC_RATE)
		var fade=maxf(64.0,length*0.15)
		for k in notes:
			var freq:float
			if not pattern.is_empty(): freq=float(scale[int(pattern[k%pattern.size()])%scale.size()])
			else: freq=float(scale[int(prng.randf()*scale.size())])
			var start=int(offset*MUSIC_RATE)+int(k*step*MUSIC_RATE)
			if start+length>count: break
			var phase=0.0
			for j in length:
				var t=float(j)/MUSIC_RATE
				phase+=TAU*freq/MUSIC_RATE
				var value=sin(phase)+note_harm*sin(phase*2.0)+0.10*sin(phase*3.0)
				var env=minf(1.0,t/0.015)*exp(-note_decay*t)*clampf((length-j)/fade,0.0,1.0)*note_level
				samples[start+j]+=value*env
	var bass_level=float(cfg.get("bass_level",0.0))
	if bass_level>0.0:
		var beats=int(cfg.get("beats",4))
		var bass_len=float(cfg.get("bass_len",0.4))
		var bass_decay=float(cfg.get("bass_decay",6.0))
		var length=int(bass_len*MUSIC_RATE)
		var fade=maxf(64.0,length*0.25)
		for c in bars:
			var bar_start=int(c*bar_len)
			var root=float(chords[c][0])
			for beat in beats:
				var start=bar_start+int(float(beat)*bar_len/beats)
				if start+length>count: continue
				var phase=0.0
				for j in length:
					var t=float(j)/MUSIC_RATE
					phase+=TAU*root/MUSIC_RATE
					var value=sin(phase)+0.25*sin(phase*2.0)
					var env=minf(1.0,t/0.012)*exp(-bass_decay*t)*clampf((length-j)/fade,0.0,1.0)*bass_level
					samples[start+j]+=value*env
	return samples

func _osc(wave:String,phase:float,noise_value:float)->float:
	match wave:
		"sine": return sin(phase)
		"tri": return asin(sin(phase))*2.0/PI
		"saw": return 2.0*fposmod(phase/TAU,1.0)-1.0
		"square": return 1.0 if fposmod(phase/TAU,1.0)<0.5 else -1.0
		"noise": return noise_value
	return 0.0

func _store(name:String,duration:float,samples:PackedFloat32Array)->void:
	var peak=0.0
	for value in samples: peak=maxf(peak,absf(value))
	var gain=0.82/maxf(peak,0.0001)
	var bytes=PackedByteArray()
	bytes.resize(samples.size()*2)
	for i in samples.size():
		bytes.encode_s16(i*2,clampi(roundi(samples[i]*gain*32767.0),-32768,32767))
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.stereo=false
	stream.data=bytes
	sounds[name]=stream

func _make(name:String,duration:float,cfg:Dictionary)->void:
	var count=int(duration*RATE)
	var samples=PackedFloat32Array()
	samples.resize(count)
	var tone_rng=RandomNumberGenerator.new()
	tone_rng.seed=int(cfg.get("seed",hash(name)&0x7fffffff))
	var phase=0.0
	var f0=float(cfg.get("f0",440.0))
	var f1=float(cfg.get("f1",f0))
	var attack=maxf(0.001,float(cfg.get("attack",0.004)))
	var decay=float(cfg.get("decay",16.0))
	var harm=float(cfg.get("harm",0.0))
	var noise=float(cfg.get("noise",0.0))
	var drive=float(cfg.get("drive",1.0))
	var wave=String(cfg.get("wave","sine"))
	var fade=maxf(0.004,duration*0.18)
	for i in count:
		var t=float(i)/RATE
		var k=float(i)/maxf(1.0,count-1.0)
		var f=f0*pow(f1/f0,k) if f0>0.0 and f1>0.0 else f0
		phase+=TAU*f/RATE
		var nz=tone_rng.randf_range(-1.0,1.0)
		var value=_osc(wave,phase,nz)
		if harm>0.0: value+=harm*sin(phase*2.0)
		value=(1.0-noise)*value+noise*nz
		var env=minf(1.0,t/attack)*exp(-decay*t)*clampf((duration-t)/fade,0.0,1.0)
		samples[i]=tanh(value*drive)*env
	_store(name,duration,samples)

func _make_notes(name:String,notes:Array,cfg:Dictionary)->void:
	var total=0.0
	for note in notes: total=maxf(total,float(note[1])+float(note[2]))
	var count=int(total*RATE)
	var samples=PackedFloat32Array()
	samples.resize(count)
	var tone_rng=RandomNumberGenerator.new()
	tone_rng.seed=hash(name)&0x7fffffff
	var wave=String(cfg.get("wave","sine"))
	var attack=maxf(0.001,float(cfg.get("attack",0.006)))
	var decay=float(cfg.get("decay",10.0))
	var harm=float(cfg.get("harm",0.0))
	var noise=float(cfg.get("noise",0.0))
	for note in notes:
		var freq=float(note[0])
		var start=int(float(note[1])*RATE)
		var length=int(float(note[2])*RATE)
		var level=float(note[3]) if note.size()>3 else 1.0
		var phase=0.0
		var fade=maxf(32.0,length*0.22)
		for j in length:
			var local=j/float(RATE)
			phase+=TAU*freq/RATE
			var nz=tone_rng.randf_range(-1.0,1.0)
			var value=_osc(wave,phase,nz)
			if harm>0.0: value+=harm*sin(phase*2.0)+harm*0.4*sin(phase*3.0)
			if noise>0.0: value=(1.0-noise)*value+noise*nz
			var env=minf(1.0,local/attack)*exp(-decay*local)*clampf((length-j)/fade,0.0,1.0)
			var at=start+j
			if at<count: samples[at]+=value*env*level
	_store(name,total,samples)

func play(name:String,category:String,priority:int,base_db:float,pitch:float=1.0,cooldown_key:String="",cooldown_time:float=0.0,ttl:float=0.1)->bool:
	if not ready or not enabled or not sfx_on or sfx_volume<=0.0 or not sounds.has(name): return false
	if cooldown_key!="" and cooldowns.get(cooldown_key,-1.0)>time:
		stats.throttled=int(stats.throttled)+1
		return false
	var slot=-1
	for i in voices.size():
		if voices[i].is_empty() or time>=float(voices[i].until):
			slot=i
			break
	if slot<0:
		var weakest=-1
		var weakest_priority=9999
		for i in voices.size():
			var item=voices[i]
			if item.is_empty(): continue
			if int(item.priority)<weakest_priority:
				weakest_priority=int(item.priority)
				weakest=i
		if weakest>=0 and priority>weakest_priority:
			slot=weakest
			stats.stolen=int(stats.stolen)+1
		else:
			stats.dropped=int(stats.dropped)+1
			return false
	if cooldown_key!="": cooldowns[cooldown_key]=time+cooldown_time
	var player:AudioStreamPlayer=players[slot]
	var volume=base_db+_category_duck(category)+_sfx_gain_db()
	player.stream=sounds[name]
	player.pitch_scale=clampf(pitch,0.5,2.0)
	player.volume_db=volume
	player.play()
	if priority>=IMPORTANT: stats.important=int(stats.important)+1
	stats.played=int(stats.played)+1
	voices[slot]={"category":category,"priority":priority,"until":time+maxf(ttl,0.05),"base_db":base_db,"name":name}
	return true

func active_weapon_kinds()->int:
	var count=0
	for key in recent_weapons:
		if float(recent_weapons[key])>time: count+=1
	return count

func weapon_duck_db()->float:
	var extra=maxf(0.0,active_weapon_kinds()-2.0)
	return -minf(9.0,extra)

func _category_duck(category:String)->float:
	var duck=0.0
	if category=="weapon": duck=weapon_duck_db()
	elif category=="ore": duck=-minf(7.0,0.7*maxf(0.0,active_weapon_kinds()-2.0))
	if category in LOW_CATEGORIES and duck_time>0.0: duck-=8.0
	return duck

func add_shake(amount:float):
	if amount<=0.0: return
	trauma=minf(1.0,maxf(trauma,amount))
	shake_offset=_shake_vector()

func _shake_vector()->Vector2:
	if trauma<=0.0: return Vector2.ZERO
	var amp=4.5*pow(trauma,1.5)
	var x=sin(time*71.0+0.7)+0.45*sin(time*113.0)
	var y=cos(time*59.0+1.1)+0.45*sin(time*97.0)
	return Vector2(x,y)*(amp/1.45)

func slow_motion(duration:float,rate:float):
	if duration<=0.0: return
	if slow_time<=0.0: slow_rate=rate
	else: slow_rate=minf(slow_rate,rate)
	slow_time=maxf(slow_time,duration)

func time_scale()->float:
	return slow_rate if slow_time>0.0 else 1.0

func update(dt:float):
	time+=dt
	_update_music(dt)
	duck_time=maxf(0.0,duck_time-dt)
	for key in recent_weapons.keys():
		if float(recent_weapons[key])<=time: recent_weapons.erase(key)
	if slow_time>0.0:
		slow_time=maxf(0.0,slow_time-dt)
		if slow_time<=0.0: slow_rate=1.0
	for i in voices.size():
		var item:Dictionary=voices[i]
		if item.is_empty(): continue
		if time>=float(item.until): voices[i]={}
	_refresh_voices()
	if trauma>0.0:
		trauma=maxf(0.0,trauma-dt*2.4)
		shake_offset=_shake_vector()

func drain(sim,combat:bool=true)->int:
	var count=0
	for entry in sim.cues:
		_handle(String(entry[0]),entry[1],combat)
		count+=1
	sim.cues.clear()
	return count

func _handle(kind:String,data:Dictionary,combat:bool)->void:
	match kind:
		"weapon":
			var id=int(data.get("id",0))
			recent_weapons[id]=time+WEAPON_LIMIT
			var copy=bool(data.get("copy",false))
			play("w%d"%id,"weapon",10,-13.0,1.14 if copy else 1.0,"w%d"%id,0.052,0.09)
		"break":
			var ore_kind=int(data.get("kind",0))
			var pitch=rng.randf_range(0.88,1.14)
			if ore_kind in [Sim.GOLD_ORE,Sim.DIAMOND_ORE]: pitch*=1.14
			play("break","ore",20,-9.0,pitch,"break",0.026,0.12)
		"blast":
			if combat and time>=blast_shake_at:
				add_shake(0.10)
				blast_shake_at=time+0.22
			play("blast","ore",30,-8.0,rng.randf_range(0.9,1.08),"blast",0.10,0.22)
		"diamond":
			if play("diamond","cue",100,-1.5,1.0,"diamond",0.045,0.36):
				duck_time=maxf(duck_time,0.34)
			if combat:
				add_shake(0.34)
				slow_motion(0.18,0.45)
		"transform":
			if play("transform","cue",92,-3.0,1.0,"transform",0.03,0.34):
				duck_time=maxf(duck_time,0.20)
			if combat: add_shake(0.18)
		"breakthrough":
			if play("breakthrough","cue",95,-1.5,1.0,"breakthrough",0.03,0.46):
				duck_time=maxf(duck_time,0.22)
			if combat:
				add_shake(0.24)
				slow_motion(0.12,0.60)
		"upgrade":
			play("upgrade","ui",40,-8.0,1.0,"upgrade",0.03,0.09)
		"clear":
			if play("clear","cue",88,-2.0,1.0,"clear",0.05,0.45):
				duck_time=maxf(duck_time,0.20)
			if combat: add_shake(0.18)
		"prestige":
			if play("prestige","cue",96,0.0,1.0,"prestige",0.05,0.7):
				duck_time=maxf(duck_time,0.25)
			if combat: add_shake(0.30)
		"skill":
			play("skill","skill",50,-6.0,1.0,"skill",0.05,0.20)
