extends RefCounted
## Settings page: separate music and sound-effect switches with 10% volume steps.
var u
const STEPS=10
const SEG_OFF=Color("132126")

func _init(view):
	u=view

func draw():
	u.draw_rect(Rect2(0,0,480,900),u.SKY)
	u.label("‹",30,50,34,u.CYAN,1)
	u.region(2,4,53,64,"back")
	u.gear_icon(Vector2(64,41),u.CYAN,1.0)
	u.label("设置",86,48,24,u.WHITE,0,true)
	u.label("自动保存",458,48,13,u.SOFT,2)
	u.divider(70)
	u.label("背景音乐与游戏音效可分别开关，音量按 10% 调整",240,103,14,u.SOFT,1)
	_card(140,"背景音乐","music","music_toggle","循环播放的轻音乐",u.settings.music_on,u.settings.music_volume)
	_card(318,"游戏音效","sfx","sfx_toggle","武器、破矿、钻石与质变提示音",u.settings.sfx_on,u.settings.sfx_volume)
	u.panel(20,492,440,150,u.CARD,10,u.LINE)
	u.label("窗口分辨率",40,527,19,u.WHITE,0,true)
	u.label("自适应按屏幕选最大的竖屏窗口；逻辑画布始终 480×900",40,551,13,u.SOFT)
	for j in 5:
		var active=u.settings.resolution==j
		u.btn(31+j*84,566,80,42,["自适应","480×900","720×1350","960×1800","1080×1920"][j],"resolution/"+str(j),u.CYAN if active else u.SOFT,active,11)
	var embedded=u.is_embedded_window()
	if embedded:
		u.label("内嵌运行：在 Game 栏右侧切到「保持宽高比」或「拉伸以适应」放大",40,631,12,u.GOLD)
	else:
		u.label("屏幕放不下所选尺寸时，窗口会按 480:900 等比缩小并居中",40,631,12,u.DIM)
	u.panel(20,654,440,142,u.CARD,10,u.LINE)
	u.label("音量条：点击任意一格即可调到对应百分比",40,692,15,u.SOFT)
	u.label("关闭后对应声音不再播放，采矿与伤害结算不受影响",40,723,15,u.SOFT)
	u.label("震屏与慢动作属于视觉反馈，关闭声音后仍会保留",40,754,15,u.SOFT)
	u.label("设置自动保存在本地，与游戏存档分开",40,785,13,u.DIM)

func _card(y:float,title:String,key:String,toggle_action:String,hint:String,on:bool,volume:int):
	var c=u.CYAN
	u.panel(20,y,440,158,u.CARD,10,u.LINE)
	u.label(title,40,y+42,20,u.WHITE,0,true)
	u.label(hint,40,y+67,13,u.SOFT)
	u.btn(322,y+17,116,42,"已开启" if on else "已关闭",toggle_action,c if on else u.DIM)
	u.label("音量",40,y+108,15,u.SOFT)
	u.label("%d%%"%volume,436,y+108,16,c if on else u.DIM,2,true)
	var filled=roundi(volume/10.0)
	for j in STEPS:
		var x=40+j*40.4
		var active=j<filled
		var color=c if on else u.DIM
		u.panel(x,y+120,36.4,22,color if active else SEG_OFF,3,color if active else u.LINE)
		if active and on: u.light(Vector2(x+18.2,y+131),18,Color(c,0.18))
		u.region(x,y+114,36.4,34,key+"_vol/"+str((j+1)*10))
