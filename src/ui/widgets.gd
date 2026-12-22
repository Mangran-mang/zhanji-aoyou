extends "res://src/ui/art.gd"
## Shared drawing and hit targets in the 480 x 900 logical viewport.
const B=preload("res://src/data/balance.gd")
const DIM=Color("657b82")
const RED=Color("ff7872")
const GREEN=Color("a7ed84")
const PURPLE=Color("ed87e3")
const BOX_COLORS=[CYAN,GOLD,PURPLE]
const INK=Color("061214")
var buttons=[]
var message=""
var message_time=0.0
var page="game"
var anim=0.0
var manual_zoom=0.94
var save_error=false
var testing=false
var now=0

func toast(msg:String):
	message=msg
	message_time=1.85

func go(next:String):
	page=next
	buttons.clear()
	anim=0
	message_time=0

func region(x,y,w,h,action:String):
	buttons.append([Rect2(x,y,w,h),action])

func hit_at(p:Vector2)->String:
	for i in range(buttons.size()-1,-1,-1):
		if buttons[i][0].has_point(p): return buttons[i][1]
	return ""

func divider(y,x=20,w=440):
	line(Vector2(x,y),Vector2(x+w,y),LINE,1)

func btn(x,y,w,h,t:String,action:String,c:Color=CYAN,fill=false,size=16):
	var bg=c if fill else SKY.lerp(c,0.075)
	panel(x,y,w,h,bg,6,c if fill else Color(c,0.68))
	label(t,x+w*0.5,y+h*0.5+size*0.36,size,INK if fill else c,1,fill)
	if action!="": region(x,y,w,h,action)

func meter(x,y,w,h,ratio,c=CYAN):
	panel(x,y,w,h,LINE,2)
	if ratio>0: panel(x,y,clampf(w*ratio,2,w),h,c,2)

func close_mark(x=434,y=115,action="back"):
	glyph(6,Vector2(x,y),SOFT,1.1)
	region(x-22,y-22,44,44,action)

func gear_icon(p:Vector2,c:Color,s:float=1.0):
	for k in 8:
		var d=Vector2.from_angle(k*TAU/8.0)
		line(p+d*5.6*s,p+d*9.6*s,c,2.3*s)
	circle(p,6.2*s,c,1.7*s)
	circle(p,2.2*s,c)

func head(title:String,back=false,currency="gems"):
	draw_rect(Rect2(0,0,480,900),SKY)
	if back:
		label("‹",30,50,34,CYAN,1)
		region(2,4,53,64,"back")
	label(title,58 if back else 20,48,24,WHITE,0,true)
	var p=Vector2(380,39)
	if currency=="stars":
		spark(p,CYAN,1.1)
		label(number(sim.points),459,46,18,CYAN,2,true)
	else:
		jewel(p)
		label(number(sim.gems),459,46,18,CYAN,2,true)
	divider(70)

func dismiss_outside(x,y,w,h):
	# Hit testing runs in reverse. Keep the panel inert under its own buttons.
	region(0,0,480,900,"back")
	region(x,y,w,h,"")

func popup(title,y,h):
	dismiss_outside(16,y,448,h)
	panel(16,y,448,h,Color("091114"),12,Color("5b7177"))
	label(title,240,y+45,22,WHITE,1,true)
	close_mark(433,y+35)
	divider(y+66,34,412)

func duration(sec:float)->String:
	var n=ceili(maxf(0.0,sec))
	return ("%02d:"%floori(n/3600.0) if n>=3600 else "")+"%02d:%02d"%[floori(n/60.0)%60,n%60]

func decimal(n:float)->String:
	if n>=1000: return number(n)
	return str(roundi(n)) if is_equal_approx(n,round(n)) else String.num(n,2)

func quality(q:int)->Color:
	return Color(B.COLOR[q])

func chest(p:Vector2,k:int,s:float=1.0,opened=false):
	var c=BOX_COLORS[k]
	light(p,54*s,Color(c,0.32))
	path(p,[-23,-2,-23,11,-18,16,18,16,23,11,23,-2,6,-2,4,3,-4,3,-6,-2],c,-1,s)
	path(p,[-18,7,-14,10,-8,10],SKY,1.8*s,s)
	path(p,[18,7,14,10,8,10],SKY,1.8*s,s)
	var lid=p-Vector2(0,13*s if opened else 0.0)
	path(lid,[-23,-5,-23,-11,-16,-17,16,-17,23,-11,23,-5,6,-5,3,-9,-3,-9,-6,-5],c,-1,s)
	path(lid,[-12,-16,-15,-10],SKY,2*s,s)
	path(lid,[12,-16,15,-10],SKY,2*s,s)
	if opened:
		light(p-Vector2(0,10*s),33*s,Color(c,0.8))
		spark(p-Vector2(0,10*s),WHITE,0.68*s)
	else: circle(p-Vector2(0,3*s),3.4*s,WHITE)
	if k>0:
		for side in [-1,1]:
			var a=p+Vector2(21*s*side,0)
			path(a,[0,4,7*side,-1,9*side,-10,1*side,-5],c,-1,s)
	if k==2: spark(p+Vector2(0,9*s),SKY,0.55*s)

func part_icon(it,p:Vector2,s=1.0):
	var c=quality(it.quality)
	var m=it.model
	var width=clampf(2.0*s,1.3,4.0)
	match it.part:
		0: hull(it,p,s)
		1:
			if m>=6: reactor_icon(m,p,c,width,s)
			else:
				for j in 2+m%3: path(p,[-7,-17,-15,-17,-18,-13,-18,-6],c,width,s,j*TAU/(2+m%3)+m*0.31)
				if m<3: path(p,[-10,0,0,-11,10,0,0,11,-10,0],c,width,s)
				else: circle(p,10*s,c,width)
				path(p,[0,-5,0,5],c,width,s)
		2:
			if m>=6: thruster_icon(m,p,c,width,s)
			else:
				for side in [-1,1]:
					var v=p+Vector2(side*(6+m%3*2),0)*s
					path(v,[-5,-10,0,-17,5,-10,5,6,-5,6,-5,-10],c,width,s)
					path(v,[-4,10,0,15+m,4,10],c,-1,s)
					if m>=3: path(v,[6*side,-7,10*side,-1,6*side,3],c,width,s)

func reactor_icon(m:int,p:Vector2,c:Color,width:float,s:float):
	match m:
		6:
			for j in 3: path(p,[-6,-15,0,-19,6,-15,4,-9,0,-12,-4,-9],c,width,s,j*TAU/3.0)
			circle(p,5.5*s,c,width)
			circle(p,2.2*s,c)
		7:
			path(p,[10,0,6,9,-6,9,-10,0,-6,-9,6,-9,10,0],c,width,s)
			circle(p,5*s,c,width)
			circle(p,2*s,c)
		8:
			for j in 4: path(p,[-5,-15,0,-19,5,-15,3,-11,0,-13,-3,-11],c,width,s,j*TAU/4.0)
			circle(p,6.5*s,c,width)
			circle(p,2.2*s,c)
		9:
			path(p,[0,-13,11,0,0,13,-13,0,-0,-13],c,width,s)
			for j in 4: circle(p+Vector2.from_angle(j*TAU/4.0+PI/4)*16*s,1.8*s,c)
			circle(p,3.2*s,c,width)

func thruster_icon(m:int,p:Vector2,c:Color,width:float,s:float):
	match m:
		6:
			path(p,[-6,-12,0,-19,6,-12,5,8,-5,8,-6,-12],c,width,s)
			path(p,[-4,10,0,18,4,10],c,-1,s)
			for side in [-1,1]: path(p+Vector2(side*11,0)*s,[0,-6,side*3,2,0,9],c,width,s)
		7:
			path(p,[-9,-10,0,-16,9,-10,7,6,-7,6,-9,-10],c,width,s)
			for x in [-5,0,5]: path(p+Vector2(x,6)*s,[-2,3,0,11,2,3],c,-1,s)
		8:
			circle(p-Vector2(0,3)*s,11*s,c,width)
			path(p,[-5,-10,0,-16,5,-10,3,4,-3,4,-5,-10],c,width,s)
			path(p,[-3,12,0,19,3,12],c,-1,s)
		9:
			for side in [-1,1]:
				var v=p+Vector2(side*8,0)*s
				path(v,[-3,-11,0,-17,3,-11,3,5,-3,5,-3,-11],c,width,s)
				path(v,[-2,8,side*4,16,-2,8],c,-1,s)

func affix_badge(p:Vector2,a:int,s:float=1.0):
	if a<=0: return
	light(p,12*s,Color(GOLD,0.4))
	path(p,[0,-6.5,5,0,0,6.5,-5,0,0,-6.5],GOLD,-1,s)
	var ink=Color("2a1f06")
	match a:
		1: path(p,[0,-3.4,3,2.6,-3,2.6,0,-3.4],ink,-1,s)
		2: circle(p,1.9*s,ink)
		3: path(p,[0,-3.4,2.2,1.6,-1.4,0.4,1.4,0.4,-0.2,3.2,0,-3.4],ink,-1,s)
		4: path(p,[0,-3,2.8,0,0,3,-2.8,0,0,-3],ink,-1,s)
		5: spark(p,ink,0.3*s)

func skill_icon(i:int,p:Vector2,c:Color,s=1.0):
	match i:
		0:
			for side in [-1,1]:
				path(p,[side*2,2,side*3,-6,side*8,-11,side*12,-4,side*12,4,side*7,1,side*2,2],c,2*s,s)
				path(p,[side*5,5,side*8,13,side*11,5],c,-1,s)
		1:
			for j in [0,PI]:
				for r in [9,14]: draw_arc(p,r*s,j-0.9,j+0.9,16,c,1.8*s,true)
			path(p,[-5,0,0,-6,5,0,0,6],c,-1,s)
		2:
			path(p,[-9,3,0,-4,9,3],c,2*s,s,0)
			for y in [-8,8]: path(p+Vector2(0,y*s),[-9,3,0,-4,9,3],c,2*s,s)
		3:
			circle(p,11*s,c,2*s)
			spark(p,c,0.73*s)
		4:
			for j in 3:
				var q=p+Vector2.from_angle(j*TAU/3-PI/2)*10*s
				line(p,q,c,2*s)
				circle(q,4*s,c)
		5:
			spark(p,c,1.5*s)
			path(p,[-10,0,10,0],c,2*s,s,PI/4)
			path(p,[-10,0,10,0],c,2*s,s,-PI/4)
		B.SIPHON:
			bolt(p,c,0.9*s)
			for a in [0.0,PI]:
				draw_arc(p,12*s,a-1.15,a+0.88,18,c,1.8*s,true)
				path(p,[11,6,8,10,6,5],c,-1,s,a)
		B.RADAR:
			circle(p,12*s,c,1.7*s)
			path(p,[0,0,8,-9],c,2*s,s)
			circle(p+Vector2(-5,3)*s,2*s,c)
			draw_arc(p,7*s,-0.78,1.9,16,c,1.5*s,true)
		B.METEORS:
			for j in 3:
				var q=p+Vector2(-7+7*j,2+4*j)*s
				circle(q,2.6*s,c)
				path(q,[-2,-2,9,-13,2,1],c,-1,s)
