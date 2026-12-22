extends SceneTree
const Sim=preload("res://src/game/flight.gd")
const B=Sim.B

func _initialize():
	seed(921)
	investments()
	routes()
	migration()
	print("Galaxy investments, tiers, routes and persistence PASS")
	quit()

func reload_game(s):
	var copy=Sim.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(s.pack()))))
	assert(copy.pack()==s.pack())
	return copy

func investments():
	var s=Sim.new()
	s.stage=45
	s.levels={0:1}
	s.generate()
	s.gems=31000
	s.coins=9999999
	assert(not s.invest_galaxy(1) and not s.invest_galaxy(2))
	assert(not s.travel_galaxy(3) and not s.invest_galaxy(3))
	assert(s.gems==31000 and s.coins==9999999)
	assert(is_equal_approx(s.force(0),1.2) and is_equal_approx(s.recharge(),0.6))
	for lv in range(1,6):
		var cost=10000000*int(pow(10,lv-1))
		for step in 5:
			s.coins=cost*2
			assert(s.investment_cost(1)==cost and s.invest_galaxy(1))
			assert(not s.invest_galaxy(1) and s.coins==cost)
			assert(is_equal_approx(s.gold_multiplier(),1.2*(1+0.05*s.gold_investments)))
			if step==0:
				s=reload_game(s)
				assert(not s.invest_galaxy(1))
				s.stage=1
				assert(not s.prestige() and s.gold_invested)
			s.stage=4
			assert(s.prestige() and not s.gold_invested)
		assert(s.galaxy_level(1)==lv)
		assert(s.investment_cost(2)==100*int(pow(2,lv-1)))
		for j in 10: assert(s.invest_galaxy(2))
		assert(s.galaxy_level(2)==lv)
		assert(B.galaxy_resource(2,lv)==20)
		s.generate()
		assert(s.diamonds.size() in range(1+lv,4+lv))
		s=reload_game(s)
	assert(s.gems==0 and s.investment_cost(1)==0 and s.investment_cost(2)==0)
	s.gems=99999
	s.coins=B.MAX_COST
	assert(not s.invest_galaxy(1) and not s.invest_galaxy(2))
	assert(not s.travel_galaxy(3))
	s.points=100000000
	s.levels={B.LASER:1}
	for lv in range(1,6):
		var need=8+2*lv
		for id in [B.GRENADE,B.MISSILE]:
			while s.mastery[id]+1<need: assert(s.train(id))
			var met=2*lv-int(id==B.GRENADE)
			assert(s.lava_progress()==met)
			assert(is_equal_approx(s.force(0),1.2*(1.0+met*0.05)))
		assert(s.galaxy_level(3)==lv)
	assert(s.travel_galaxy(3))
	s.generate()
	assert(s.prestige_stars(4)==57 and s.galaxy_weapon_bonus(B.GRENADE)==400)
	reload_game(s)

func routes():
	var s=Sim.new()
	s.stage=4
	s.levels={0:1}
	s.generate()
	s.gold_investments=5
	s.mastery[B.GRENADE]=9
	s.mastery[B.MISSILE]=9
	assert(s.lava_progress()==0)
	var before=s.map.duplicate()
	var ores=s.richness.duplicate()
	assert(s.travel_galaxy(1) and s.pending_galaxy==1)
	assert(not s.travel_galaxy(1) and not s.travel_galaxy(2))
	s=reload_game(s)
	assert(s.map==before and s.richness==ores and s.galaxy_kind==0)
	assert(s.travel_galaxy(0) and s.pending_galaxy==-1)
	assert(s.travel_galaxy(1))
	s.map.clear()
	s.depart(0.1)
	assert(s.gems==5 and s.galaxy_kind==0)
	s.depart(2.0)
	assert(s.stage==5 and s.galaxy_kind==1 and s.pending_galaxy==-1)
	assert(s.richness.values().count(Sim.GOLD_ORE)==30)
	assert(s.galaxy_weapon_bonus(B.DRILL)==150 and s.galaxy_weapon_bonus(B.LASER)==0)
	assert(is_equal_approx(s.gold_multiplier(true),3.75))
	s.hit(s.richness.find_key(Sim.GOLD_ORE),s.hp,Color.WHITE)
	assert(s.coins==s.reward*20*3.75 and s.gems==7)
	s.gems=999
	for j in 9: assert(s.invest_galaxy(2))
	assert(not s.invest_galaxy(2) and s.gems==99 and not s.galaxy_unlocked(3))
	s.gems+=1
	assert(s.invest_galaxy(2) and s.galaxy_unlocked(3) and s.lava_progress()==2)
	for kind in [1,2,3]:
		if kind!=s.galaxy_kind: assert(s.travel_galaxy(kind))
		s.stage=4
		assert(s.prestige() and s.galaxy_kind==kind)
		var pair=B.GALAXY_WEAPONS[kind]
		assert(s.starter in pair)
		var other=pair[1-pair.find(s.starter)]
		s.draw_offers()
		assert(other in s.offers and s.reroll() and other in s.offers)
		assert(s.offers.size()==3 and s.offers.count(other)==1)
		assert(s.richness.values().count(Sim.EXPLOSIVE)==B.GALAXY_SPECIALS[kind][1])
		if kind==2:
			assert(s.diamonds.size() in range(7,12))
			assert(s.galaxy_weapon_bonus(B.STORM)==150)
			var gems=s.gems
			s.map.clear()
			s.depart(0.1)
			s.depart(0.1)
			assert(s.gems==gems+20)
			s.bag.extras["harvest"]=3.0
			assert(s.clear_gems()==23)
			s.bag.extras["harvest"]=0.0
		s=reload_game(s)
	s.stage=4
	var points=s.points
	assert(s.prestige_value()==45 and s.travel_galaxy(0))
	assert(s.prestige(true) and s.points==points+90 and s.galaxy_kind==0)

func migration():
	for k in range(1,4):
		var s=Sim.new()
		s.levels={0:1}
		s.old_layout=k
		s.generate(false,B.PLANET_RADIUS_SCALE,true)
		s.place_diamonds()
		s.map.erase(s.diamonds.keys()[0])
		var old=s.pack().duplicate(true)
		old.erase("investments")
		old.galaxy_kind=k
		var copy=Sim.new()
		assert(copy.restore(old) and copy.galaxy_kind==0 and copy.old_layout==k)
		assert(copy.richness==s.richness and copy.map==s.map)
		copy=reload_game(copy)
		copy.generate()
		assert(copy.old_layout==0 and copy.richness.values().count(Sim.GOLD_ORE)==5)
		for invalid in [{"gold":26},{"gold":-1},{"pending":2},{"crystal":1},{"paid":true},{"layout":-1}]:
			var data=copy.pack()
			data.investments.merge(invalid,true)
			assert(not Sim.new().restore(data))
