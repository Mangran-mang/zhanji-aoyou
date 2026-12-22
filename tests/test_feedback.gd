extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B
const Feedback=preload("res://src/ui/feedback.gd")
const SettingsData=preload("res://src/game/settings.gd")
const ZERO=Vector2i.ZERO

func _initialize():
	run.call_deferred()

func run():
	seed(991)
	check_bank()
	check_cues()
	check_mix()
	check_shake_and_slowmo()
	check_settings()
	check_sim_unchanged()
	Feedback.clear_cache()
	print("Feedback PASS")
	quit()

func make_feedback():
	var host=Node.new()
	root.add_child(host)
	var fb=Feedback.new()
	fb.setup(host)
	return [fb,host]

func release(host:Node):
	for child in host.get_children():
		if child is AudioStreamPlayer: child.stop()
	host.free()

func has_cue(s,kind:String,pred:Callable=Callable())->bool:
	for entry in s.cues:
		if entry[0]==kind and (not pred.is_valid() or pred.call(entry[1])): return true
	return false

func check_bank():
	var fb=Feedback.new()
	var host=Node.new()
	root.add_child(host)
	fb.setup(host)
	for name in ["diamond","transform","breakthrough","clear","prestige","break","blast","upgrade","skill"]:
		assert(fb.sounds.has(name))
	for i in B.WEAPONS.size(): assert(fb.sounds.has("w%d"%i))
	var seen={}
	for i in B.WEAPONS.size():
		var data:AudioStreamWAV=fb.sounds["w%d"%i]
		assert(data is AudioStreamWAV and data.format==AudioStreamWAV.FORMAT_16_BITS and data.mix_rate==Feedback.RATE)
		assert(data.data.size()>200)
		var key=data.data.size()
		var spool=data.data
		var fingerprint=[spool.size(),spool.decode_s16(0),spool.decode_s16(40),spool.decode_s16(spool.size()/2),spool.decode_s16(spool.size()-2)]
		assert(not seen.has(str(fingerprint)))
		seen[str(fingerprint)]=i
		var loudest=0
		for k in range(0,data.data.size(),2):
			loudest=maxi(loudest,absi(data.data.decode_s16(k)))
		assert(loudest>1000 and loudest<=32767)
	assert(fb.players.size()==Feedback.MAX_VOICES and host.get_child_count()==Feedback.MAX_VOICES+1)
	assert(fb.music_player!=null and fb.music_player.stream is AudioStreamWAV)
	assert(Feedback.MUSIC_NAMES.size()>=4 and Feedback.MUSIC_ORDER.size()==Feedback.MUSIC_NAMES.size())
	assert(fb.music_tracks.size()==Feedback.MUSIC_NAMES.size())
	assert(fb.music_track==Feedback.MUSIC_ORDER[0] and fb.music_player.stream==fb.music_tracks[fb.music_track])
	var music_prints={}
	for music in fb.music_tracks:
		assert(music is AudioStreamWAV)
		assert(music.loop_mode==AudioStreamWAV.LOOP_FORWARD and music.loop_begin==0 and music.loop_end*2==music.data.size())
		assert(music.mix_rate==Feedback.MUSIC_RATE and music.data.size()>20000)
		var music_peak=0
		for k in range(0,music.data.size(),64):
			music_peak=maxi(music_peak,absi(music.data.decode_s16(k)))
		assert(music_peak>1000 and absf(music.data.decode_s16(0))<64 and absf(music.data.decode_s16(music.data.size()-2))<64)
		var fingerprint=[music.data.size(),music.data.decode_s16(music.data.size()/2),music.data.decode_s16(music.data.size()/3),music.data.decode_s16(music.data.size()/5)]
		assert(not music_prints.has(str(fingerprint)))
		music_prints[str(fingerprint)]=true
	# Each track fades out, hands over to the next entry of MUSIC_ORDER, then fades in.
	assert(Feedback.MUSIC_ORDER[0]!=Feedback.MUSIC_ORDER[1] and is_equal_approx(fb.music_fade,1.0))
	var seen_fade=false
	var elapsed=0.0
	while fb.music_track==Feedback.MUSIC_ORDER[0] and elapsed<20.0:
		fb.update(0.05)
		elapsed+=0.05
		if fb.music_fade<0.5: seen_fade=true
	assert(seen_fade and elapsed>fb.music_tracks[Feedback.MUSIC_ORDER[0]].get_length()-1.0)
	assert(fb.music_track==Feedback.MUSIC_ORDER[1] and fb.music_transitions==1)
	assert(fb.music_player.stream==fb.music_tracks[fb.music_track] and fb.music_player.playing)
	assert(fb.music_fade<0.2)
	for k in 30: fb.update(0.05)
	assert(is_equal_approx(fb.music_fade,1.0) and is_equal_approx(fb.music_player.volume_db,Feedback.MUSIC_BASE_DB+linear_to_db(fb.music_volume)))
	var order=[fb.music_track]
	for k in Feedback.MUSIC_ORDER.size():
		var from=fb.music_track
		var guard=0
		while fb.music_track==from and guard<4000:
			fb.update(0.05)
			guard+=1
		assert(guard<4000)
		order.append(fb.music_track)
	assert(order.size()==Feedback.MUSIC_ORDER.size()+1 and order[0]==order[-1])
	assert(fb.music_transitions==1+Feedback.MUSIC_ORDER.size())
	fb.set_music_enabled(false)
	var frozen=fb.music_track
	for k in 100: fb.update(0.1)
	assert(fb.music_track==frozen and not fb.music_player.playing)
	fb.set_music_enabled(true)
	assert(fb.music_player.playing and fb.music_time==0.0 and is_equal_approx(fb.music_fade,1.0))
	assert(fb.sounds["diamond"].data.size()>fb.sounds["w0"].data.size())
	release(host)
	print("Procedural bank, distinct weapon timbres, looping playlist and voice pool PASS")

func check_cues():
	var s=Sim.new()
	for i in B.WEAPONS.size():
		if i==B.HOLOGRAM: continue
		s.levels={i:1}
		s.generate()
		s.map={ZERO:1.0e6,Vector2i.RIGHT:1.0e6,Vector2i(0,1):1.0e6}
		s.richness={}
		s.diamonds={}
		s.pilot=Vector2(-100,0)
		s.target=ZERO
		s.cues.clear()
		s.fire(i)
		assert(has_cue(s,"weapon",func(d): return int(d.get("id",-1))==i and not d.get("copy",false)))
	assert(not has_cue(s,"weapon",func(d): return int(d.get("id",-1))==B.HOLOGRAM))
	# Orbiting saws only emit a weapon cue when a blade actually touches ore.
	var idle_saw=Sim.new()
	idle_saw.levels={B.SAW:1}
	idle_saw.generate()
	idle_saw.map={Vector2i(30,0):1000.0}
	idle_saw.richness={}
	idle_saw.diamonds={}
	idle_saw.pilot=Vector2(0,0)
	idle_saw.target=Vector2i(30,0)
	idle_saw.saw_angle=0.0
	idle_saw.cues.clear()
	idle_saw.fire(B.SAW)
	assert(idle_saw.cues.is_empty())
	idle_saw.map={Vector2i(3,0):1000.0}
	idle_saw.target=Vector2i(3,0)
	idle_saw.fire(B.SAW)
	assert(has_cue(idle_saw,"weapon",func(d): return int(d.get("id",-1))==B.SAW))
	var copy=Sim.new()
	copy.levels={B.HOLOGRAM:1}
	copy.generate()
	copy.map={ZERO:100.0}
	copy.richness={}
	copy.diamonds={}
	copy.pilot=Vector2(-100,0)
	copy.cues.clear()
	copy.fire_from(B.MISSILE,copy.pilot,ZERO,true)
	assert(has_cue(copy,"weapon",func(d): return int(d.get("id",-1))==B.MISSILE and d.get("copy",false)))
	# Ordinary break, diamond break and explosive chain.
	s.map={ZERO:1.0}
	s.richness={}
	s.diamonds={}
	s.cues.clear()
	s.hit(ZERO,2.0,Color.WHITE)
	assert(has_cue(s,"break",func(d): return int(d.get("kind",-1))==0) and not has_cue(s,"diamond"))
	s.map={ZERO:1.0}
	s.richness={ZERO:Sim.DIAMOND_ORE}
	s.diamonds={ZERO:17}
	s.cues.clear()
	s.hit(ZERO,2.0,Color.WHITE)
	assert(has_cue(s,"diamond",func(d): return int(d.get("amount",0))==17))
	assert(has_cue(s,"break",func(d): return int(d.get("kind",-1))==Sim.DIAMOND_ORE))
	s.map={ZERO:1.0}
	s.richness={ZERO:Sim.EXPLOSIVE}
	s.diamonds={}
	s.cues.clear()
	for a in s.DIRS: s.map[a]=1.0
	s.hit(ZERO,2.0,Color.WHITE)
	assert(has_cue(s,"break",func(d): return int(d.get("kind",-1))==Sim.EXPLOSIVE))
	# Permanent node, ordinary level, breakthrough level, skill, planet clear and prestige.
	s.levels={0:1}
	s.points=1000
	s.cues.clear()
	assert(s.train(0))
	assert(has_cue(s,"transform",func(d): return int(d.get("id",-1))==0))
	s.levels={0:4}
	s.coins=s.price(0)
	s.cues.clear()
	assert(s.upgrade(0) and has_cue(s,"upgrade"))
	assert(not has_cue(s,"breakthrough"))
	s.levels={0:9}
	s.coins=s.price(0)
	s.cues.clear()
	assert(s.upgrade(0) and has_cue(s,"breakthrough",func(d): return int(d.get("level",0))==10))
	s.generate()
	s.map={ZERO:1.0e6}
	s.counts[6]=1
	s.equipped=[6]
	s.durations.fill(0.0)
	s.energy=s.capacity()
	s.intro=0
	s.approach=0
	s.cues.clear()
	assert(s.activate(6) and has_cue(s,"skill",func(d): return int(d.get("id",-1))==6))
	s.generate()
	s.map={ZERO:1.0}
	s.target=ZERO
	s.cues.clear()
	s.hit(ZERO,2.0,Color.WHITE)
	s.tick(1.0/60)
	assert(has_cue(s,"clear"))
	var p=Sim.new()
	p.stage=4
	p.levels={0:1}
	p.generate()
	p.cues.clear()
	assert(p.prestige() and has_cue(p,"prestige"))
	# Cues are session-only and never enter saves.
	var data=s.pack()
	assert(not data.has("cues") and s.cues.size()>0)
	var loaded=Sim.new()
	assert(loaded.restore(data) and loaded.cues.is_empty())
	assert(loaded.pack()==data)
	var quiet=Sim.new()
	quiet.visuals=false
	quiet.levels={0:1}
	quiet.generate()
	quiet.map={ZERO:1.0}
	quiet.hit(ZERO,2.0,Color.WHITE)
	assert(quiet.cues.is_empty())
	print("Weapon, ore, diamond, transform, breakthrough, skill, clear and prestige cues PASS")

func check_mix():
	var pair=make_feedback()
	var fb=pair[0]
	var host=pair[1]
	# Fill every voice with low-priority weapon noise.
	for i in 30:
		fb.play("w0","weapon",10,-13.0,1.0,"",0.0,0.09)
	assert(fb.stats.played==Feedback.MAX_VOICES and fb.stats.dropped==18)
	var active=0
	for item in fb.voices:
		if not item.is_empty(): active+=1
	assert(active==Feedback.MAX_VOICES)
	# An important cue still gets a voice by replacing the weakest one.
	assert(fb.play("diamond","cue",100,-1.5,1.0,"",0.0,0.36))
	assert(fb.stats.stolen==1 and fb.stats.important==1)
	var found=false
	for item in fb.voices:
		if not item.is_empty() and item.name=="diamond" and item.priority==100: found=true
	assert(found and active==Feedback.MAX_VOICES)
	release(host)
	# Cooldowns limit repeated weapon sounds.
	pair=make_feedback()
	fb=pair[0]
	host=pair[1]
	fb._handle("weapon",{"id":2},true)
	fb._handle("weapon",{"id":2},true)
	assert(fb.stats.throttled==1 and fb.stats.played==1)
	# Adaptive mix lowers weapon volume as more slots join, without touching important cues.
	fb.update(0.2)
	fb._handle("weapon",{"id":0},true)
	var voices_before=fb.stats.played
	for id in range(1,8): fb._handle("weapon",{"id":id},true)
	assert(fb.stats.played==voices_before+7 and fb.weapon_duck_db()<=-5.0)
	var low_slot=-1
	for i in fb.voices.size():
		var item=fb.voices[i]
		if not item.is_empty() and item["name"]=="w7": low_slot=i
	assert(low_slot>=0 and fb.players[low_slot].volume_db<-15.0)
	# Important cue ducks active low-priority voices.
	var before_db=fb.players[low_slot].volume_db
	fb.drain(_cue_sim("diamond"),true)
	assert(fb.duck_time>0.0 and fb.stats.important>=1)
	fb.update(0.01)
	assert(fb.players[low_slot].volume_db<=before_db-7.0)
	release(host)
	print("Voice cap, important cue priority, throttling, adaptive mix and ducking PASS")

func _cue_sim(kind:String,data:Dictionary={}):
	var s=Sim.new()
	s.cue(kind,data)
	return s

func check_shake_and_slowmo():
	var pair=make_feedback()
	var fb=pair[0]
	var host=pair[1]
	fb.drain(_cue_sim("diamond",{"amount":50}),true)
	assert(fb.trauma>0.0 and fb.shake_offset.length()>0.0 and fb.shake_offset.length()<=4.5)
	assert(fb.time_scale()<1.0 and fb.duck_time>0.0)
	var diamond_voice=false
	for item in fb.voices:
		if not item.is_empty() and item.name=="diamond": diamond_voice=true
	assert(diamond_voice)
	var peak=0.0
	for k in 60:
		fb.update(1.0/60)
		peak=maxf(peak,fb.shake_offset.length())
		assert(fb.shake_offset.length()<=4.5)
	assert(peak>0.2 and fb.trauma==0.0 and fb.shake_offset==Vector2.ZERO)
	assert(fb.time_scale()==1.0 and fb.duck_time==0.0)
	release(host)
	# Menu transforms and off-combat rewards make sound but never shake or slow combat.
	pair=make_feedback()
	fb=pair[0]
	host=pair[1]
	fb.drain(_cue_sim("diamond",{"amount":50}),false)
	assert(fb.trauma==0.0 and fb.time_scale()==1.0)
	var voice=false
	for item in fb.voices:
		if not item.is_empty() and item.name=="diamond": voice=true
	assert(voice)
	release(host)
	# Breakthrough uses a shorter slow motion than diamonds.
	pair=make_feedback()
	fb=pair[0]
	host=pair[1]
	fb.drain(_cue_sim("breakthrough",{"id":0,"level":10}),true)
	assert(fb.time_scale()<1.0 and fb.time_scale()>0.45 and fb.trauma>0.0)
	release(host)
	print("Subtle shake, brief slow motion, combat-only impact and bounded offsets PASS")

func run_battle(with_feedback:bool)->Dictionary:
	seed(777)
	var s=Sim.new()
	s.levels={0:10,3:10}
	s.generate()
	s.map[ZERO]=1.0
	var fb=null
	var host=null
	if with_feedback:
		var pair=make_feedback()
		fb=pair[0]
		host=pair[1]
	for k in 300:
		if k%45==0: s.cue("diamond",{"amount":9})
		s.tick(1.0/60)
		if fb:
			fb.drain(s,true)
			fb.update(1.0/60)
	var result={"pack":s.pack(),"combat":s.combat_log.duplicate(true),"kills":s.stats[0],"coins":s.coins,"map":s.map.duplicate()}
	if fb:
		assert(fb.time_scale()<=1.0 and fb.trauma>=0.0)
		release(host)
	return result

func check_settings():
	var settings=SettingsData.new()
	var path="user://settings_test_"+str(Time.get_ticks_usec())+".cfg"
	settings.path=path
	assert(settings.music_on and settings.music_volume==SettingsData.MUSIC_DEFAULT)
	assert(settings.sfx_on and settings.sfx_volume==SettingsData.SFX_DEFAULT)
	assert(settings.resolution==SettingsData.RESOLUTION_DEFAULT)
	settings.music_on=false
	settings.music_volume=30
	settings.sfx_on=false
	settings.sfx_volume=70
	settings.resolution=2
	assert(settings.save_file())
	var loaded=SettingsData.new()
	loaded.path=path
	assert(loaded.load_file())
	assert(not loaded.music_on and loaded.music_volume==30 and not loaded.sfx_on and loaded.sfx_volume==70 and loaded.resolution==2)
	# Out-of-range or missing keys clamp to safe defaults.
	var cfg=ConfigFile.new()
	cfg.set_value("audio","music_on",true)
	cfg.set_value("audio","music_volume",999)
	cfg.set_value("audio","sfx_on",false)
	cfg.set_value("audio","sfx_volume",-20)
	assert(cfg.save(path)==OK)
	assert(loaded.load_file() and loaded.music_volume==100 and loaded.sfx_volume==0 and loaded.sfx_on==false and loaded.resolution==0)
	var video=ConfigFile.new()
	video.set_value("video","resolution",99)
	assert(video.save(path)==OK)
	assert(loaded.load_file() and loaded.resolution==SettingsData.RESOLUTIONS.size()-1)
	video.set_value("video","resolution",-4)
	assert(video.save(path)==OK)
	assert(loaded.load_file() and loaded.resolution==0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var pair=make_feedback()
	var fb=pair[0]
	var host=pair[1]
	assert(fb.music_on and fb.sfx_on and fb.music_volume==0.5 and fb.sfx_volume==1.0)
	assert(fb.music_player.playing)
	fb.set_music_volume(0.3)
	assert(is_equal_approx(fb.music_player.volume_db,Feedback.MUSIC_BASE_DB+linear_to_db(0.3)))
	fb.set_music_enabled(false)
	assert(not fb.music_on and not fb.music_player.playing)
	fb.set_music_enabled(true)
	assert(fb.music_on and fb.music_player.playing)
	fb.set_sfx_enabled(false)
	assert(not fb.play("w0","weapon",10,-13.0))
	var voices_before=int(fb.stats.played)
	fb.drain(_cue_sim("diamond",{"amount":12}),true)
	assert(fb.stats.played==voices_before and fb.voices.all(func(v): return v.is_empty()))
	assert(fb.trauma>0.0 and fb.time_scale()<1.0)
	fb.set_sfx_enabled(true)
	fb.set_sfx_volume(0.4)
	assert(fb.play("w0","weapon",10,-13.0,1.0,"",0.0,0.09))
	var slot=-1
	for i in fb.voices.size():
		var item=fb.voices[i]
		if not item.is_empty() and item["name"]=="w0": slot=i
	assert(slot>=0 and is_equal_approx(fb.players[slot].volume_db,-13.0+linear_to_db(0.4)))
	fb.set_sfx_volume(0.0)
	assert(not fb.play("w0","weapon",10,-13.0))
	var live=SettingsData.new()
	live.music_on=false
	live.music_volume=10
	live.sfx_on=true
	live.sfx_volume=20
	fb.apply_settings(live)
	assert(not fb.music_on and is_equal_approx(fb.music_volume,0.1) and is_equal_approx(fb.sfx_volume,0.2))
	assert(is_equal_approx(fb.music_player.volume_db,Feedback.MUSIC_BASE_DB+linear_to_db(0.1)))
	release(host)
	print("Settings file roundtrip, clamping and live music/sfx switches and volumes PASS")

func check_sim_unchanged():
	var plain=run_battle(false)
	var loud=run_battle(true)
	assert(plain.pack==loud.pack and plain.combat==loud.combat and plain.kills==loud.kills)
	assert(plain.coins==loud.coins and plain.map==loud.map)
	assert(plain.kills>0)
	print("Feedback cues, shake and slow motion leave mining, damage and saves unchanged PASS")
