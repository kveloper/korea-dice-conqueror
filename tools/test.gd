extends SceneTree

const Game = preload("res://campaign.gd")

func _init():
	var m = Game.new()
	m.saving = false
	seed(902)
	var ai = [false,false,false,false,false]
	var edges = 0
	for i in m.tiles.size():
		var t = m.tiles[i]
		for j in t.near:
			assert(i in m.tiles[j].near)
			edges+=1
		for ring in t.rings:
			assert(not Geometry2D.triangulate_polygon(ring).is_empty())
	assert(edges==1674 and m.goal==164 and m.facts.size()==328)
	assert(m.dokdo.size()==2 and m.tiles[m.ulleung].near.size()==2)
	m.start([false,true,false,true,false])
	assert(m.phase==Game.PICK and m.player==1)
	assert(m.choose_base(m.ulleung))
	assert(m.phase==Game.PICK and not m.has_won())
	assert(m.player==3 and not m.choose_base(m.ulleung) and m.choose_base(0))
	assert(m.phase==Game.DEPLOY and m.player==0)
	assert(m.bases[1]==m.ulleung and m.bases[3]==0)
	assert(m.counts==[1,1,1,1,1] and m.owner.count(Game.NEUTRAL)==323)
	for p in 5: assert(m.owner[m.bases[p]]==p and m.army[m.bases[p]]==3)
	assert(m.control.values().count(-1)==9)
	# Attack a protected capital while its owner has more than a hundred other tiles.
	var target = m.bases[1]
	var src = m.tiles[target].near[0]
	m.owner[src]=0
	m.army[src]=100
	for i in range(120):
		if not m.is_base(i) and i!=src:
			m.owner[i]=1
			m.army[i]=5
	m.tally()
	assert(m.counts[1]>100 and m.deploy(src,m.pool))
	assert(m.fight(src,target,99))
	assert(m.last.eliminated and m.counts[1]==0 and m.bases[1]==-1)
	assert(m.owner[target]==0 and not m.is_base(target))
	m.advance()
	m.advance()
	assert(m.player==2)
	m.start(ai)
	for g in m.GROUPS:
		for i in m.regions[g]: m.owner[i]=0
		m.tally()
		assert(m.control[g]==0)
	m.start(ai)
	var a = m.plan()[0]
	m.save_path="res://.godot/test.save"
	m.saving = true
	m.save()
	var b = -1
	for i in m.tiles[a].near:
		if m.owner[i]!=0:
			b=i
			break
	assert(not m.deploy(b,1))
	assert(m.deploy(a,m.pool))
	assert(not m.fight(a,b,m.army[a]))
	assert(m.fight(a,b,m.army[a]-1))
	assert(m.army[a]==1)
	var loaded = Game.new()
	loaded.save_path=m.save_path
	assert(m.save_ok and loaded.resume_game())
	assert(m.owner==loaded.owner and m.army==loaded.army and m.last==loaded.last and m.bases==loaded.bases)
	assert(loaded.attacks==1 and loaded.phase==Game.ATTACK)
	assert(not m.start([null,null,null,null,null]))
	assert(not m.start([null,null,true,null,null]))
	var slots = [null,false,null,true,null]
	assert(m.start(slots) and m.player==3 and m.choose_base(0))
	assert(m.player==1 and m.counts==[0,1,0,1,0] and m.owner.count(Game.NEUTRAL)==326)
	assert(loaded.resume_game() and loaded.human==slots and loaded.bases==m.bases)
	for p in [1,3]:
		assert(loaded.player==p and loaded.deploy(loaded.bases[p],loaded.pool))
		loaded.advance()
		loaded.advance()
	assert(loaded.player==1 and loaded.round_no==2)
	# Last rival falls on the third attack, leaving just two occupied tiles.
	m.start([true,true,true,true,true])
	m.place_base(2,src)
	m.place_base(4,target)
	var extra = m.tiles[target].near[1]
	m.owner[extra]=4
	m.army[extra]=3
	m.player=2
	m.tally()
	m.begin()
	assert(m.deploy(src,m.pool))
	m.army[src]=100
	m.attacks=2
	assert(not m.has_won() and m.fight(src,target,99))
	assert(m.phase==Game.WON and m.counts==[0,0,2,0,0])
	assert(m.owner[extra]==Game.NEUTRAL and m.army[extra]==0)
	m.advance()
	assert(m.phase==Game.WON and m.player==2)
	assert(loaded.resume_game() and loaded.phase==Game.WON)
	m.phase=Game.MOVE
	m.save()
	assert(loaded.resume_game() and loaded.phase==Game.WON and loaded.player==2)
	m.saving=false
	# The territory goal still wins while an opponent is alive.
	m.start([true,true,true,true,true])
	m.place_base(0,src)
	m.place_base(1,extra)
	var remaining = m.goal-2
	for i in m.tiles.size():
		if i!=target and m.owner[i]==Game.NEUTRAL:
			m.owner[i]=0
			m.army[i]=1
			remaining-=1
			if remaining==0: break
	m.tally()
	m.begin()
	assert(not m.has_won() and m.deploy(src,m.pool))
	assert(m.fight(src,target,1))
	assert(m.phase==Game.WON and m.counts[0]==m.goal and not m.last_standing())
	for match_id in 4:
		m.start(ai if match_id<3 else [null,false,null,null,false])
		var steps = 0
		while m.phase!=Game.WON and m.round_no<=300:
			var pair = m.plan()
			a = pair[0]
			b = pair[1]
			match m.phase:
				Game.DEPLOY:
					assert(m.deploy(a,m.pool))
				Game.ATTACK:
					if a<0: m.advance()
					else:
						assert(m.fight(a,b,m.attack_size(a,b)))
						assert(m.attacks<=3)
						if m.attacks==3:
							assert(not m.fight(a,b,1))
				Game.MOVE:
					if a<0: m.advance()
					else: assert(m.move_army(a,b,m.army[a]-(3 if m.is_base(a) else 1)))
			steps+=1
			for i in m.tiles.size():
				assert((m.owner[i]==Game.NEUTRAL)==(m.army[i]==0))
			for p in 5:
				assert((m.counts[p]==0)==(m.bases[p]==-1))
			assert(steps<10000)
		print("Round ",m.round_no," ",m.counts," actions ",steps," max ",m.army.max())
		assert(m.phase==Game.WON and (m.counts[m.player]==m.goal or m.counts.count(0)==4))
	quit()
