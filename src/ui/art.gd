extends Node2D

const Sim = preload("res://src/game/flight.gd")
const WHITE = Color("ecf3f4")
const SOFT = Color("90a5ab")
const CYAN = Color("68e4eb")
const GOLD = Color("ffcc68")
const BLUE = Color("75baff")
const LINE = Color("25373c")
const CARD = Color("0c171b")
const SKY = Color("04090b")
const PALETTE = ["27dac6","af85ff","ff9545","51b3ff","f05e9a"]
var sim = Sim.new()
var font = SystemFont.new()
var bold = SystemFont.new()
var glow:Texture2D
var stars = []
var star_scroll = Vector2.ZERO
const FIELD_TOP=124.0
const WEAPONS_TOP=640.0
const FOLDED_TOP=789.0
const SKILL_HEIGHT=60.0
var weapons_y=WEAPONS_TOP
var field_bottom=WEAPONS_TOP-SKILL_HEIGHT
var zoom = 1.0
var cam = Vector2.ZERO
var shake_offset = Vector2.ZERO
var overview = false
var styles = {}
var trail = []
var hex = []
var decor = []
var corners = PackedVector2Array()

func setup_art():
	for f in [font,bold]:
		f.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC"])
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	bold.font_weight=700
	var img = Image.create(128,128,false,Image.FORMAT_RGBA8)
	for x in 128:
		for y in 128:
			var a = clampf(1.0-Vector2(x-63.5,y-63.5).length()/64.0,0,1)
			img.set_pixel(x,y,Color(1,1,1,a*a*a))
	glow=ImageTexture.create_from_image(img)
	var random = RandomNumberGenerator.new()
	random.seed=871
	for i in 120:
		stars.append([Vector2(random.randf()*480,random.randf()*FOLDED_TOP),random.randf_range(0.25,1.15),random.randf()*TAU])
	for i in 6:
		corners.append(Vector2.from_angle((i+0.5)*PI/3))
	for k in 7:
		var pts = PackedVector2Array()
		for i in 6: pts.append(corners[i]*[20.0,19.1,16.6,14.0,10.0,5.0,2.0][k])
		hex.append(pts)
	for i in 6:
		decor.append(PackedVector2Array([hex[1][i],hex[1][(i+1)%6],hex[2][(i+1)%6],hex[2][i]]))

func light(p:Vector2,r:float,c:Color):
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,c)

func panel(x:float,y:float,w:float,h:float,c:Color,r:int=12,edge:Color=Color.TRANSPARENT):
	var key = str(c.to_rgba32(),"/",r,"/",edge.to_rgba32())
	if not styles.has(key):
		var b = StyleBoxFlat.new()
		b.bg_color=c
		b.set_corner_radius_all(r)
		b.corner_detail=8
		if edge.a>0:
			b.border_color=edge
			b.set_border_width_all(1)
		styles[key]=b
	draw_style_box(styles[key],Rect2(x,y,w,h))

# Baseline positioning for all custom HUD text.
func label(t:String,x:float,y:float,size:int=16,c:Color=WHITE,align:int=0,strong:bool=false):
	var f = bold if strong else font
	if align!=0:
		var w = f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		x-=w*align*0.5
	draw_string(f,Vector2(round(x),round(y)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func number(n:float,precise:bool=false)->String:
	if n<1000: return str(int(n))
	for unit in ["K","M","B","T","P","E"]:
		n/=1000
		if n<1000: return ("%.2f"%n if precise or n<10 else "%.1f"%n)+unit
	return "%.1fE"%n

func line(a:Vector2,b:Vector2,c:Color,w:float=1.5):
	draw_line(a,b,c,w,true)

func circle(p:Vector2,r:float,c:Color,w:float=-1):
	draw_circle(p,r,c,w<0,w,true)

func path(p:Vector2,points:Array,c:Color,w:float=1.7,s:float=1.0,angle:float=0.0):
	var a = PackedVector2Array()
	for i in range(0,points.size(),2):
		a.append(p+Vector2(points[i],points[i+1]).rotated(angle)*s)
	if w<0: draw_colored_polygon(a,c)
	else: draw_polyline(a,c,w,true)

func jewel(p:Vector2,s:float=1):
	path(p,[-10,-2,-6,-7,6,-7,10,-2,0,9],Color("55cfff"),-1,s)
	path(p,[-5,-2,0,9,5,-2],Color("168dd9"),-1,s)
	path(p,[-5,-2,0,-7,5,-2],WHITE,-1,s)
	path(p,[-10,-2,10,-2],Color("c4fdff"),1,s)

func coin(p:Vector2,s:float=1,enabled:bool=true):
	if not enabled:
		circle(p,8.5*s,Color("657b82"),1.6*s)
		path(p,[-3,0,0,-4,3,0,0,4],Color("657b82"),-1,s)
		return
	circle(p,9*s,Color("e18b2c"))
	circle(p-Vector2(0,1)*s,8.4*s,GOLD)
	circle(p-Vector2(0,1)*s,6*s,Color("ffac3a"))
	path(p,[-3,-1,0,-5,3,-1,0,3],Color("fff0af"),-1,s)

func spark(p:Vector2,c:Color,s:float=1):
	path(p,[0,-11,2.3,-2.5,9,0,2.3,2.5,0,11,-2.3,2.5,-9,0,-2.3,-2.5],c,-1,s)

func bolt(p:Vector2,c:Color,s:float=1):
	path(p,[1,-10,-7,1,-1,1,-3,10,8,-2,2,-2,5,-10],c,-1,s)

func glyph(id:int,p:Vector2,c:Color,s:float=1):
	match id:
		0:
			path(p,[-10,-4,0,-10,10,-4,10,7,0,12,-10,7,-10,-4,0,1,10,-4],c,1.8,s)
			path(p,[0,1,0,12],c,1.8,s)
		1:
			path(p,[-11,-5,0,-11,11,-5,11,7,0,12,-11,7,-11,-5],c,1.8,s)
			circle(p,5*s,c,1.7)
			circle(p,1.5*s,c)
		2:
			path(p,[0,-13,12,10,0,5,-12,10],c,-1,s)
			path(p,[0,-5,3,4,0,2,-3,4],SKY,-1,s)
			path(p,[-2,8,0,13,2,8],c,-1,s)
		3:
			path(p,[-5,-8,-10,-8,-10,11,10,11,10,-8,5,-8],c,1.8,s)
			path(p,[-4,-11,4,-11,4,-6,-4,-6,-4,-11],c,1.8,s)
			path(p,[-5,2,-1,6,6,-1],c,2,s)
		4:
			draw_arc(p,11*s,-2.3,2.45,40,c,1.9,true)
			path(p,[-3,10,-9,8,-8,2],c,1.8,s)
			spark(p,c,0.75*s)
		5:
			for a in 4:
				path(p,[-10,-4,-10,-10,-4,-10],c,1.8,s,a*PI/2)
			circle(p,3*s,c,1.4)
		6: path(p,[-7,-7,7,7],c,2,s); path(p,[-7,7,7,-7],c,2,s)
		7: path(p,[-8,0,8,0],c,2,s); path(p,[0,-8,0,8],c,2,s)
		8:
			path(p,[-7,-1,-7,-5,-5,-9,0,-11,5,-9,7,-5,7,-1],c,1.8,s)
			path(p,[-9,-1,9,-1,9,10,-9,10,-9,-1],c,1.8,s)
			circle(p+Vector2(0,4)*s,2*s,c)
		9:
			path(p,[-11,0,-7,-4,-2,-5,3,-4,10,-1,6,3,1,5,-4,4,-11,0],c,1.8,s)
			circle(p-Vector2(1,0)*s,3.4*s,c,1.6)
			circle(p-Vector2(1,0)*s,1.2*s,c)

func weapon_icon(i:int,p:Vector2,s:float=1.0):
	var c = Color(Sim.TINT[i])
	light(p,26*s,Color(c,0.28))
	match i:
		0:
			path(p,[-12,6,-3,-3,3,3,-6,12],c,-1,s)
			path(p,[-3,-6,6,3,8,1,-1,-8],WHITE,-1,s)
			path(p,[5,-5,13,-13],c,2.5*s,s)
			path(p,[-9,7,-4,2],SKY,1.8,s)
		1:
			for a in 3: path(p,[0,0,1,-12,6,-8,4,-6,2,0],c,-1,s,a*TAU/3)
			circle(p,4*s,WHITE,2)
		2: path(p,[-12,3,12,-12,-3,12,-12,3],c,2,s); path(p,[-6,-1,1,6],c,2,s)
		3: circle(p,9*s,c,2.6); spark(p,WHITE,0.55*s); path(p,[7,-7,11,-11],c,2,s)
		4,8:
			bolt(p,c,1.2*s)
			if i==8: circle(p,13*s,c,1.4)
		5:
			for a in 3: path(p,[0,-3,0,-13],c,3,s,(a-1)*0.65+0.68)
		6:
			for a in 3: circle(p,(3+5*a)*s,c,1.5)
		7: path(p,[-12,8,-3,-8,12,-10,1,-2],c,-1,s)

		9:
			draw_arc(p,12*s,0.35,PI-0.35,24,c,1.6,true)
			draw_arc(p,12*s,PI+0.35,TAU-0.35,24,c,1.6,true)
			for side in [-1,1]:
				var center=p+Vector2(11*side,0)*s
				for j in 3: path(center,[-5,0,5,0],c,1.6,s,j*PI/3)

		Sim.B.COLLAPSE:
			circle(p,7*s,SKY)
			circle(p,7*s,WHITE,1.4*s)
			for j in 3:
				var angle=TAU*j/3
				draw_arc(p+Vector2.from_angle(angle)*3*s,10*s,angle-1.9,angle+0.45,22,c,2*s,true)
		Sim.B.HOLOGRAM:
			for j in 2:
				var q=p+Vector2(9*j-5,4-8*j)*s
				path(q,[-8,9,0,-10,8,9,0,5,-8,9],SKY,-1,s)
				path(q,[-8,9,0,-10,8,9,0,5,-8,9],c if j else Color(c,0.55),1.6*s,s)
				for y in [0,3]: path(q,[-4,y,4,y],Color(WHITE,0.75),1*s,s)
		Sim.B.SHOWER:
			for j in 3:
				var q=p+Vector2(-10+8*j,3+4*j)*s
				path(q,[-3,-2,10,-15,3,2],c,-1,s)
				circle(q,3.5*s,c)
				circle(q,1.8*s,WHITE)
		Sim.B.MISSILE:
			for j in 2:
				var q=p+Vector2(-5+9*j,-3+6*j)*s
				missile_body(q,s,-PI/4,c)

func missile_body(p:Vector2,s:float,angle:float,c:Color):
	path(p,[-6,-2,-10,-6,-1,-3,9,0,-1,3,-10,6,-6,2],c,-1,s,angle)
	path(p,[-6,-2,5,-2,10,0,5,2,-6,2],WHITE,-1,s,angle)
	path(p,[4,-2,10,0,4,2],c,-1,s,angle)
	path(p,[-7,-1.5,-14,0,-7,1.5],GOLD,-1,s,angle)

func world(p:Vector2)->Vector2:
	return Vector2(240,(FIELD_TOP+field_bottom)*0.5)+(p-cam)*zoom+shake_offset

func sky():
	draw_rect(Rect2(0,0,480,900),SKY)
	light(Vector2(365,215),390,Color("12333c52"))
	light(Vector2(36,490),290,Color("0a3a484f"))
	var thrust=sim.transfer_thrust()
	for st in stars:
		var p:Vector2=st[0]-star_scroll
		p.x=fposmod(p.x,480)
		p.y=fposmod(p.y,FOLDED_TOP)
		var a = 0.28+cos(st[2]+sim.elapsed*1.5)*0.13
		if thrust>0.05:
			line(p,p+Vector2.UP*st[1]*thrust*22.0,Color(0.50,0.84,1,a*thrust),st[1])
		circle(p,st[1],Color(0.72,0.86,1,a))
		if st[1]>1.13:
			light(p,14,Color(0.36,0.7,1,a))
			spark(p,Color(0.81,0.92,1,a),0.44)

func planet_offset()->Vector2:
	# At overview zoom the entire next planet must still enter from offscreen.
	if sim.approach<=0: return Vector2.ZERO
	return Vector2.UP*360.0*maxf(0.0,1.0-zoom)*sim.transfer_thrust()

const PLANET_LOD_ZOOM=0.78
var planet_cache={}
var planet_cache_ref=null
var planet_cache_revision=-1
var planet_cache_stage=-1
var planet_cache_system=-1
var planet_cache_radius=-1.0
var planet_cache_size=-1
var planet_cache_builds=0

func planet():
	var base = Color(PALETTE[(sim.stage-1)%5])
	if sim.galaxy_kind!=0:
		base=Color(Sim.B.GALAXY_PALETTE[clampi(sim.galaxy_kind,0,Sim.B.GALAXY_PALETTE.size()-1)])
	else:
		base.h=fposmod(base.h+0.085*(sim.system_id()-1),1.0)
	var offset=planet_offset()
	var center = world(Vector2.ZERO)+offset
	var rr:float = (sim.radius+16)*zoom
	if sim.map.size()>sim.total*0.8:
		light(center,rr*1.55,Color(base,0.26))
		for n in 2:
			draw_arc(center,rr+24+n*5,0,TAU,140,Color(base,0.12),1,true)
	if zoom<PLANET_LOD_ZOOM:
		_planet_lod(base,offset)
		return
	var deep=Color("060f20")
	for a in sim.map:
		var pos = Sim.pos(a)
		var p = world(pos)+offset
		if p.x < -40 or p.x >520 or p.y<70 or p.y>field_bottom+40: continue
		var variance = (hash(a)%101)*0.0007
		var depth = pos.length()/sim.radius
		var edge_mask = 0
		for i in 6:
			if not sim.map.has(a+Sim.DIRS[i]): edge_mask|=1<<i
		var damage=1.0-sim.map[a]/float(sim.hp)
		var shade=0.10+depth*0.11+variance+0.38*damage
		if edge_mask: shade+=0.17
		var color = deep.lerp(base,shade)
		draw_set_transform(p,0,Vector2.ONE*zoom)
		draw_colored_polygon(hex[0],color.darkened(0.12))
		if zoom>0.37:
			draw_colored_polygon(hex[1],color)
			if edge_mask or damage>0.0:
				draw_colored_polygon(decor[4],Color(WHITE,0.09))
				draw_colored_polygon(decor[5],Color(base,0.18))
				draw_colored_polygon(decor[1],Color(SKY,0.16))
			if damage>=0.45:
				path(Vector2.ZERO,[-10,-12,0,-5,-3,1,7,9,4,15],Color(SKY,0.7),1.5)
		if sim.richness.has(a):
			_draw_special_ore(sim.richness[a],edge_mask,damage,color)
		if edge_mask:
			for i in 6:
				if edge_mask & (1<<i):
					var b = hex[0][(i+5)%6]
					var c = hex[0][i]
					line(b,c,Color(base,0.19),4.0)
					line(b,c,base.lerp(WHITE,0.72),1.35)
	draw_set_transform(Vector2.ZERO)

func _draw_special_ore(kind:int,edge_mask:int,damage:float,color:Color):
	var tint=Color(Sim.SPECIAL_COLORS[kind])
	draw_colored_polygon(hex[2],color.lerp(tint,0.44 if edge_mask else 0.15))
	if zoom>0.28:
		if edge_mask or damage>0 or sim.durations[Sim.B.RADAR]>0:
			light(Vector2.ZERO,30,Color(tint,0.6))
			if kind==Sim.GOLD_ORE: coin(Vector2.ZERO,0.95)
			elif kind==Sim.DIAMOND_ORE: jewel(Vector2.ZERO,1.12)
			elif kind==Sim.BATTERY: bolt(Vector2.ZERO,tint,1.1)
			else:
				circle(Vector2.ZERO,9,tint,1.7)
				spark(Vector2.ZERO,WHITE,0.65)
		else:
			path(Vector2.ZERO,[-4,-3,-3,-6,2,-6,4,-4,4,-2,0,1,0,3],Color(tint,0.69),1.7)
			circle(Vector2(0,6),1.25,tint)
	elif sim.durations[Sim.B.RADAR]>0:
		circle(Vector2.ZERO,3.0/zoom,tint)

func _planet_cache_stale()->bool:
	return planet_cache.is_empty() or planet_cache_revision!=sim.map_revision \
		or planet_cache_stage!=sim.stage or planet_cache_system!=sim.system_id() \
		or planet_cache_radius!=sim.radius_scale or planet_cache_size!=sim.map.size() \
		or not is_same(sim.map,planet_cache_ref)

func _build_planet_cache(base:Color):
	planet_cache_builds+=1
	var n=sim.map.size()
	var points=PackedVector2Array()
	points.resize(n*6)
	var colors=PackedColorArray()
	colors.resize(n*6)
	var indices=PackedInt32Array()
	indices.resize(n*12)
	var glow_points=PackedVector2Array()
	var glow_colors=PackedColorArray()
	var core_points=PackedVector2Array()
	var core_colors=PackedColorArray()
	var glow_color=Color(base,0.19)
	var core_color=base.lerp(WHITE,0.72)
	var deep=Color("060f20")
	var h0=hex[0]
	var dirs=Sim.DIRS
	var vi=0
	var ii=0
	for a in sim.map:
		var lp=Sim.pos(a)
		var mask=0
		for i in 6:
			if not sim.map.has(a+dirs[i]): mask|=1<<i
		var depth=lp.length()/sim.radius
		var variance=(hash(a)%101)*0.0007
		var shade=0.10+depth*0.11+variance+(0.17 if mask else 0.0)
		var c=deep.lerp(base,shade).darkened(0.12)
		for k in 6:
			points[vi+k]=lp+h0[k]
			colors[vi+k]=c
		indices[ii]=vi; indices[ii+1]=vi+1; indices[ii+2]=vi+2
		indices[ii+3]=vi; indices[ii+4]=vi+2; indices[ii+5]=vi+3
		indices[ii+6]=vi; indices[ii+7]=vi+3; indices[ii+8]=vi+4
		indices[ii+9]=vi; indices[ii+10]=vi+4; indices[ii+11]=vi+5
		ii+=12
		if mask:
			for i in 6:
				if mask & (1<<i):
					var bp=lp+h0[(i+5)%6]
					var cp=lp+h0[i]
					glow_points.append(bp); glow_points.append(cp)
					glow_colors.append(glow_color)
					core_points.append(bp); core_points.append(cp)
					core_colors.append(core_color)
		vi+=6
	planet_cache={"tri_points":points,"tri_colors":colors,"tri_indices":indices,
		"glow_points":glow_points,"glow_colors":glow_colors,
		"core_points":core_points,"core_colors":core_colors}
	planet_cache_ref=sim.map
	planet_cache_revision=sim.map_revision
	planet_cache_stage=sim.stage
	planet_cache_system=sim.system_id()
	planet_cache_radius=sim.radius_scale
	planet_cache_size=n

func _planet_lod(base:Color,offset:Vector2):
	if _planet_cache_stale(): _build_planet_cache(base)
	var ci=get_canvas_item()
	var origin=world(Vector2.ZERO)+offset
	RenderingServer.canvas_item_add_set_transform(ci,Transform2D(0.0,Vector2(zoom,zoom),0.0,origin))
	if not planet_cache.tri_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci,planet_cache.tri_indices,planet_cache.tri_points,planet_cache.tri_colors)
	if not planet_cache.glow_points.is_empty():
		draw_multiline_colors(planet_cache.glow_points,planet_cache.glow_colors,4.0)
		draw_multiline_colors(planet_cache.core_points,planet_cache.core_colors,1.35)
	draw_set_transform(Vector2.ZERO)
	# Special ores stay individually drawn; there are at most a few dozen per planet.
	for a in sim.richness:
		if not sim.map.has(a): continue
		var lp=Sim.pos(a)
		var p=world(lp)+offset
		if p.x < -40 or p.x >520 or p.y<70 or p.y>field_bottom+40: continue
		var edge_mask=0
		for i in 6:
			if not sim.map.has(a+Sim.DIRS[i]): edge_mask|=1<<i
		var damage=1.0-sim.map[a]/float(sim.hp)
		var depth=lp.length()/sim.radius
		var variance=(hash(a)%101)*0.0007
		var shade=0.10+depth*0.11+variance+0.38*damage+(0.17 if edge_mask else 0.0)
		var color=Color("060f20").lerp(base,shade)
		draw_set_transform(p,0,Vector2.ONE*zoom)
		_draw_special_ore(sim.richness[a],edge_mask,damage,color)
	draw_set_transform(Vector2.ZERO)

func beam(a:Vector2,b:Vector2,c:Color,alpha:float):
	line(a,b,Color(c,0.14*alpha),12*zoom)
	line(a,b,Color(c,0.45*alpha),5*zoom)
	line(a,b,Color(WHITE,alpha),1.9*zoom)
	light(b,35*zoom,Color(c,alpha))

func shell_position(start:Vector2,end:Vector2,t:float)->Vector2:
	var travel=end-start
	var bend=Vector2(-travel.y,travel.x).normalized()
	if bend.y>0: bend=-bend
	return start.lerp(end,t)+bend*clampf(travel.length()*0.44,32,68)*4.0*t*(1.0-t)

func draw_grenade(shell:Dictionary):
	var t:float=shell.age/shell.duration
	var p=world(shell_position(shell.start,shell.end,t))
	var impact=world(shell.end)
	var scale_fx=clampf(zoom,0.47,1.4)
	var radius:float=shell.radius*zoom
	var amber=Color("ffad42")
	# A dashed footprint marks the locked impact point, even if its rock breaks.
	for k in 16:
		var a=k*TAU/16.0
		draw_arc(impact,radius,a,a+0.19,5,Color(amber,0.35+0.45*t),1.6,true)
	circle(impact,(12-6*t)*scale_fx,Color(amber,0.85),1.5)
	var previous=p
	for j in range(1,15):
		var u=maxf(0.0,t-j*0.025)
		var trail_point=world(shell_position(shell.start,shell.end,u))
		var fade=1.0-j/15.0
		line(previous,trail_point,Color(1.0,0.28,0.03,0.55*fade),12*scale_fx*fade)
		line(previous,trail_point,Color(1.0,0.83,0.35,fade),5*scale_fx*fade)
		previous=trail_point
		if u<=0: break
	var angle=(shell_position(shell.start,shell.end,t+0.01)-shell_position(shell.start,shell.end,t-0.01)).angle()
	light(p,36*scale_fx,Color("ff8d19"))
	path(p,[-10,-6,4,-5,11,0,4,5,-10,6,-6,0],Color("9e3b0a"),-1,scale_fx,angle)
	path(p,[-7,-4,4,-4,10,0,4,4,-7,4],amber,-1,scale_fx,angle)
	path(p,[-4,-2,4,-2,8,0,4,2,-4,2],Color("fffad5"),-1,scale_fx,angle)

func grenade_blast(p:Vector2,radius:float,t:float):
	var fade=1.0-smoothstep(0.3,1.0,t)
	var wave=radius*(1.0-pow(1.0-minf(t*1.8,1.0),3))
	var orange=Color("ff782b")
	var hot=Color("ffe08a")
	light(p,radius*1.45,Color(orange,0.9*fade))
	circle(p,radius,Color(orange,0.18*fade))
	circle(p,radius,Color(hot,0.92*fade),maxf(1.4,2.2*zoom))
	circle(p,wave,Color(orange,0.75*fade),maxf(1.5,7.0*zoom*(1.0-t)))
	circle(p,wave*0.87,Color(hot,0.87*fade),maxf(1.0,2.4*zoom))
	for k in 18:
		var dir=Vector2.from_angle(k*2.4)
		var reach=wave*(0.60+0.38*sin(k*9.1))
		line(p+dir*reach*0.59,p+dir*reach,Color(hot if k%2 else WHITE,fade),maxf(1.0,zoom*2.3))
	light(p,radius*0.75,Color(hot,pow(1.0-t,3)))
	circle(p,radius*0.21*(1.0-t),Color(WHITE,pow(1.0-t,5)))

func draw_blade(blade:Dictionary):
	var p=world(blade.center)
	var r=blade.radius*zoom
	var turns=blade.age/Sim.B.BLADE_PERIOD
	var phase=fposmod(turns,1.0)
	var alpha=clampf((Sim.B.BLADE_TURNS-turns)*2.0,0.0,1.0)
	var c=Color(Sim.B.TINT[1])
	circle(p,r,Color(c,0.09*alpha))
	circle(p,r,Color(c,0.60*alpha),1.35)
	circle(p,r*(0.30+0.70*phase),Color(WHITE,0.5*(1-phase)*alpha),1.6)
	for j in blade.arms:
		var a=TAU*(turns+float(j)/blade.arms)
		draw_arc(p,r*0.91,a-PI/blade.arms,a,16,Color(c,0.45*alpha),maxf(1.0,r*0.1),true)
		path(p,[0,-2,38,-7,54,0,41,1,29,-2,0,2],Color(c,alpha),-1,r/54.0,a)
		path(p,[9,-3,38,-7,54,0],Color(WHITE,alpha),1.6,r/54.0,a)
	light(p,32*zoom,Color(c,alpha))
	circle(p,8*zoom,Color(SKY,alpha))
	circle(p,7*zoom,Color(WHITE,alpha),1.7)
	circle(p,3*zoom,Color(c,alpha))

func draw_lightning(p:Vector2,q:Vector2,c:Color,t:float,layer:int):
	var trunk=layer==0
	var scale_fx=clampf(zoom,0.38,1.6)
	var width=(3.3 if trunk else 2.3-0.13*layer)*scale_fx
	var fade=1.0-smoothstep(0.53,1.0,t)
	var pulse=1.0-smoothstep(0.0,0.24,absf(t-0.08*layer))
	var alpha=(0.62+0.38*pulse)*fade
	var normal=p.direction_to(q).orthogonal()
	var path_points=PackedVector2Array([p])
	var segments=11 if trunk else 5
	var phase=floorf(t*8.0)*19.4+q.dot(Vector2(0.31,0.79))
	for j in range(1,segments):
		var jitter=sin(phase+2.66*j)*(7.0 if trunk else 3.7)*scale_fx
		path_points.append(p.lerp(q,float(j)/segments)+normal*jitter)
	path_points.append(q)
	draw_polyline(path_points,Color(c,0.21*alpha),width*4,true)
	draw_polyline(path_points,Color(c,0.94*alpha),width*1.9,true)
	draw_polyline(path_points,Color(WHITE,alpha),width,true)
	light(q,25*scale_fx,Color(c,alpha))
	circle(q,(2.0+2.5*pulse)*scale_fx,Color(WHITE,alpha))

func draw_shot(shot:Dictionary):
	var c=Color(Sim.TINT[shot.kind])
	var center=shot.pos if shot.kind==Sim.B.COLLAPSE and shot.has("pos") else Sim.pos(shot.cell)
	var end=world(center)
	var r=shot.radius*zoom
	var size=clampf(zoom,0.40,1.5)
	if shot.kind==Sim.B.MISSILE:
		var p=world(shot.p)
		light(p,26*size,Color(c,0.65))
		line(p,p-shot.dir*36*size,Color(c,0.46),3*size)
		missile_body(p,size,shot.dir.angle(),c)
		circle(end,10*size,Color(c,0.85),1.35)
		return
	var t=clampf(shot.age/shot.delay,0.0,1.0)
	var start=world(shot.start)
	var point=start.lerp(end,t)
	if shot.kind==Sim.B.SHOWER:
		var tail=point.direction_to(start)
		var radius=r*0.24
		if shot.get("giant",false):
			c=GOLD
			circle(end,r*(1.0-t*0.82),Color(GOLD,0.6),2.0*size)
			light(point,r*1.25,Color(GOLD,0.7))
		circle(end,r,Color(c,0.18+t*0.48),1.3)
		for k in 3:
			var length=radius*(9-k*2)
			var hot=[Color("ff663d",0.65),c,WHITE][k]
			path(point,[0,-1,length/radius,0,0,1],hot,-1,radius*(1-k*0.28),tail.angle())
		light(point,5*radius,Color("ff7d30",0.95))
		circle(point,radius,c)
		circle(point,radius*0.68,WHITE)
		return
	if t<1.0:
		light(point,23*size,c)
		circle(point,6*size,SKY)
		circle(point,6*size,c,1.5)
		return
	if shot.has("saw_damage"):
		for k in 2: saw_disc(world(sim.ordnance.saw_center(shot,k)),shot.saw_radius*zoom)
	var age=shot.age-shot.delay
	var phase=age/(Sim.B.GRAVITY_INTERVAL*int(shot.get("ticks",Sim.B.GRAVITY_TICKS)))
	var fade=1.0-smoothstep(0.84,1.0,phase)
	circle(end,r,Color("160826",0.48*fade))
	circle(end,r,Color(c,0.8*fade),1.5)
	for j in 5:
		var angle=TAU*j/5-age*5
		var points=PackedVector2Array()
		for k in 24:
			var f=k/23.0
			points.append(end+Vector2.from_angle(angle+2.2*f)*r*(0.93-f*0.72))
		draw_polyline(points,Color(c,0.48*fade),size*2,true)
	light(end,r*0.84,Color(c,fade))
	var core=r*(0.32+0.02*sin(age*19))*fade
	circle(end,core,Color("030109"))
	circle(end,core,Color(WHITE,fade),2.2*size)

func draw_hologram():
	if not sim.levels.has(Sim.B.HOLOGRAM) or not sim.holo_pos.is_finite() or sim.map.is_empty(): return
	draw_projection(sim,Color(Sim.TINT[Sim.B.HOLOGRAM]))
	if not sim.wing.is_empty(): draw_projection(sim.wing,Color("c497ff"))

func draw_projection(unit,c:Color):
	var p=world(unit.holo_pos)
	var scale_fx=clampf(zoom*0.78,0.3,1.35)
	light(p,56*scale_fx,c)
	draw_set_transform(p,unit.holo_angle+PI/2,Vector2.ONE*scale_fx)
	path(Vector2.ZERO,[-6,11,0,33,6,11],Color(c,0.64),-1)
	hull(sim.bag.active_hull(),Vector2.ZERO,1.0,c)
	for j in 7:
		var y=fposmod(j*5+sim.elapsed*23,35.0)-19
		var w=5+(y+19)*0.46
		line(Vector2(-w,y),Vector2(w,y),Color(c,0.45),1.1)
	draw_set_transform(Vector2.ZERO)
	if 9 in sim.copied_weapons(): saws(true,unit.holo_pos)

func draw_tide(wave:Dictionary):
	var phase=wave.age/Sim.B.SWEEP_TIME
	var back=phase>=1.0
	var lock=world(Sim.pos(wave.lock))
	var echo=(Sim.B.echo_radius(wave.rank) if wave.get("echo",true) else 0.0)*zoom
	var p=lock if back else world(wave.start)
	var r=echo*(2.0-phase) if back else wave.radius*phase*zoom
	var c=Color("b19bff") if back else Color(Sim.TINT[wave.kind])
	var scale_fx=clampf(zoom,0.4,1.7)
	if echo>0:
		for k in 12:
			var angle=k*TAU/12+phase*0.3
			draw_arc(lock,echo,angle,angle+0.26,6,Color("b19bff",0.6 if back else 0.35),1.3*scale_fx,true)
		light(lock,32*scale_fx,Color("b19bff",0.65))
		spark(lock,WHITE,0.76*scale_fx)
	if r<1: return
	circle(p,r,Color(c,0.055))
	circle(p,r,Color(c,0.16),11*scale_fx)
	circle(p,r,c,2.8*scale_fx)
	for k in 8:
		var angle=k*TAU/8+phase*(0.6 if back else -0.6)
		draw_arc(p,r,angle,angle+0.33,12,WHITE,1.5*scale_fx,true)
		var tail=r+(9 if back else -9)*scale_fx
		if tail>0: draw_arc(p,tail,angle-0.1,angle+0.43,14,Color(c,0.52),1.5*scale_fx,true)

func draw_crescents(wave:Dictionary):
	var phase=wave.age/Sim.B.SWEEP_TIME
	var back=phase>=1.0
	var origin=world(wave.start)
	var scale_fx=Sim.B.crescent_width(wave.rank)*zoom/32*(0.65 if wave.get("mini",false) else 1.0)
	var c=Color("ffdb81") if back else Color(Sim.TINT[wave.kind])
	var alpha=0.26 if back and wave.get("back_scale",Sim.B.return_scale(wave.rank))==0 else 1.0
	for dir in sim.sweeps.directions(sim,wave):
		var axis=dir*wave.radius*zoom
		var p=origin+axis*sin(phase*PI/2)
		var angle=dir.angle()+(PI if back else 0.0)
		for j in range(1,5):
			var tail=origin+axis*sin(maxf(0,phase-0.055*j)*PI/2)
			path(tail,[-16,-32,-5,-19,0,0,-5,19,-16,32],Color(c,alpha*(5-j)*0.10),3*scale_fx,scale_fx,angle)
		light(p,41*scale_fx,Color(c,0.63*alpha))
		path(p,[-16,-32,-4,-20,3,-7,3,7,-4,20,-16,32,-9,14,-8,0,-9,-14],Color(c,alpha),-1,scale_fx,angle)
		path(p,[-16,-32,-4,-20,3,-7,3,7,-4,20,-16,32],Color(WHITE,alpha),2*scale_fx,scale_fx,angle)

func effects():
	for wave in sim.sweeps.waves:
		if wave.kind==Sim.B.TIDE: draw_tide(wave)
		else: draw_crescents(wave)
	if sim.durations[Sim.B.RADAR]>0:
		var center=world(sim.pilot)
		var range_px=sim.skill_strength(Sim.B.RADAR)*zoom
		circle(center,range_px,Color(CYAN,0.32),1.5)
		var sweep=sim.elapsed*2.4
		line(center,center+Vector2.from_angle(sweep)*range_px,Color(CYAN,0.42),1.7)
		draw_arc(center,range_px,sweep-0.65,sweep,24,CYAN,2.0,true)
	if sim.durations[Sim.B.SIPHON]>0:
		for j in 5:
			var t=fposmod(sim.elapsed*1.5+j*0.2,1.0)
			var p=world(sim.pilot)+Vector2.from_angle(j*2.4+sim.elapsed)*(54-36*t)*zoom
			light(p,13*zoom,Color("a7ed84",0.7))
			circle(p,2.3*zoom,Color("a7ed84"))
	for e in sim.fx:
		var p=world(e[1])
		var q=world(e[2])
		var c:Color=e[3]
		var a:float=e[4]/e[5]
		var t=1.0-a
		match e[0]:
			"muzzle":
				light(p,41*zoom,Color(c,a))
				spark(p,Color(WHITE,a),a*zoom)
			"slice":
				light(p,22*zoom,Color(c,a))
				spark(p,Color(WHITE,a),0.65*a*zoom)
			"burst","hit":
				light(p,56*zoom,Color(c,a))
				for k in (12 if e[0]=="burst" else 5):
					var f = Vector2.from_angle(2.4*k+p.x*0.002)
					var v = p+f*(1-a*a)*(18+k*5)*zoom
					line(v,v+f*7*a,Color(WHITE if k%2 else c,a),maxf(0.5,3*a*zoom))
			"ray": beam(p,q,c,sqrt(a))
			"pellet","pierce":
				var width=(2.3 if e[0]=="pellet" else 1.3)*zoom
				var tail=p.lerp(q,t*t)
				line(tail,q,Color(c,0.32*a),width*3.5)
				line(tail,q,Color(c.lerp(WHITE,0.55),sqrt(a)),width)
				light(q,18*zoom,Color(c,a))
				circle(q,3.0*zoom,Color(WHITE,a))
			"storm","fork": draw_lightning(p,q,c,t,0 if e[0]=="storm" else int(e[6]))
			"through":
				circle(p,(5+10*t)*zoom,Color(c,a),1.7*zoom)
				light(p,24*zoom,Color(WHITE,a))
			"laser": beam(p,q,c,sqrt(a))
			"holo_laser": beam(p,q,BLUE,sqrt(a))
			"pull":
				var offset=(p-q).rotated(-t*1.9)*a
				line(q+offset,q+offset.rotated(0.24)*1.16,Color(c,a),2.6*zoom)
				circle(q+offset,3.4*zoom*a,Color(WHITE,a))
			"ring": circle(p,e[2].x*zoom*t,Color(c,a),4*zoom)
			"arc":
				var prev = p
				for j in range(1,8):
					var next = p.lerp(q,j/7.0)
					if j<7: next+=Vector2.from_angle(j*2.9+t*40)*9*zoom
					beam(prev,next,c,a)
					prev=next
	for e in sim.fx:
		if e[0]=="blast": grenade_blast(world(e[1]),e[2].x*zoom,1.0-e[4]/e[5])
	for blade in sim.blades: draw_blade(blade)
	for shell in sim.grenades: draw_grenade(shell)
	for shot in sim.ordnance.shots: draw_shot(shot)
	draw_hologram()
	for e in sim.fx:
		if e[0]!="cash": continue
		var p = world(e[1])
		var a:float = minf(1,e[4]*3.2)
		var y=p.y-20-60*(1-e[4])
		if y<FIELD_TOP+9 or y>field_bottom: continue
		label(e[6],p.x+1,y+2,17,Color(SKY,a),1,true)
		label(e[6],p.x,y,17,Color(e[3],a),1,true)

func saws(copy:bool=false,origin:Vector2=Vector2.INF):
	if not sim.levels.has(9): return
	if not origin.is_finite(): origin=sim.holo_pos if copy else sim.pilot
	circle(world(origin),sim.saw_orbit()*zoom,Color(CYAN,0.16),1.0)
	for k in sim.feature(9):
		saw_disc(world(origin+Vector2.from_angle(sim.saw_angle+TAU*k/sim.feature(9))*sim.saw_orbit()),sim.saw_radius()*zoom)

func saw_disc(p:Vector2,r:float):
	light(p,2.4*r,Color(CYAN,0.55))
	for j in 10: path(p,[5,7,5,17,12,6],CYAN,-1,r/18,sim.elapsed*11+j*TAU/10)
	circle(p,0.65*r,SKY)
	circle(p,0.65*r,WHITE,1.6)
	circle(p,0.28*r,CYAN)

# Hangar, navigation and flight share the exact same hull silhouette.
func hull(it:Dictionary,p:Vector2,s:float,tint:Color=Color.TRANSPARENT):
	var m:int=it.model
	var c=Color(Sim.B.COLOR[it.quality]) if tint.a==0 else tint
	var span=[21,16,23,19,16,21,12,24,17,26][m]
	var nose=[-23,-17,-15,-23,-18,-21,-27,-12,-21,-16][m]
	var wing=[12,14,6,17,9,3,12,19,16,6][m]
	var width=clampf(2.0*s,1.3,4.0)
	for side in [-1,1]:
		var shape=[0,nose,side*(4+m%3),-10,side*6,-5,side*(span-4),wing-8,side*span,wing,side*7,wing-4,side*4,14,0,11]
		path(p,shape,SKY.lerp(c,0.17),-1,s)
		path(p,[side*6,-5,side*(span-4),wing-8,side*span,wing,side*7,wing-4],c.darkened(0.35),-1,s)
		path(p,shape,c,width,s)
		if m>2: path(p,[side*4,-3,side*9,6],c,width,s)
		match m:
			6: path(p,[side*2,4,side*3,11],c,width,s)
			7: path(p,[side*10,4,side*17,12],c,width,s)
			8: path(p,[side*5,4,side*6,11],c,width,s)
			9: path(p,[side*13,3,side*20,5],c,width,s)
	path(p,[0,-7,0,5],c,width,s)

func ship():
	var p = world(sim.pilot)
	# The hull must stay inside the navigation clearance even in overview.
	var s = clampf(zoom*0.78,minf(zoom,0.34),1.35)
	if zoom<0.34: light(p,14,Color(CYAN,0.75))
	var facing = sim.heading+PI/2
	for j in range(1,trail.size()):
		var a=j/float(trail.size())
		line(world(trail[j-1]),world(trail[j]),Color(0.2,0.8,1,a*0.34),maxf(0.6,6*s*a))
	draw_set_transform(p,facing,Vector2.ONE*s)
	light(Vector2.ZERO,65,Color("259ffff0"))
	light(Vector2(0,22),40,CYAN)
	var tail = 35+sin(sim.elapsed*41)*4+(12 if sim.boost>0 else 0)+32*sim.transfer_thrust()
	path(Vector2.ZERO,[-6,12,0,tail,6,12],Color("53deffb0"),-1)
	path(Vector2.ZERO,[-3,13,0,tail-8,3,13],WHITE,-1)
	hull(sim.bag.active_hull(),Vector2.ZERO,1.0)
	draw_set_transform(Vector2.ZERO)
