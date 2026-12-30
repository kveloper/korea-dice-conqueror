extends RefCounted

const NEUTRAL = 5
const NAMES = ["레드", "그린", "블루", "옐로우", "화이트", "중립"]
const COLORS = [Color("ff6669"), Color("4ee39b"), Color("54a9ff"), Color("ffce52"), Color("e2e9f5"), Color("54748b")]
const GROUPS = ["관북","관서","해서","관동","기호","호서","호남","영남","제주"]
const SAVE = "user://campaign_v1.save"
enum { DEPLOY, ATTACK, MOVE, WON, PICK }
var tiles = []
var sea = []
var dokdo = []
var ulleung = -1
var bases = []
var facts = {}
var regions = {}
var goal = 0
var owner = []
var army = []
var human = []
var player = 0
var round_no = 1
var phase = DEPLOY
var pool = 0
var attacks = 0
var logbook = []
var last = {}
var counts = []
var control = {}
var saving = true
var save_ok = true
var save_path = SAVE

func _init():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://board.json"))
	facts = JSON.parse_string(FileAccess.get_file_as_string("res://atlas.json"))
	tiles = data.tiles
	sea = data.sea
	for ring in data.dokdo:
		var points = PackedVector2Array()
		for pt in ring:
			points.append(Vector2(pt[0],pt[1]))
		dokdo.append(points)
	goal = ceili(tiles.size() / 2.0)
	for g in GROUPS:
		regions[g] = []
	for i in tiles.size():
		var t = tiles[i]
		if t.name=="울릉": ulleung=i
		t.pos = Vector2(t.pos[0],t.pos[1])
		t.near = PackedInt32Array(t.near)
		regions[t.group].append(i)
		assert(facts.has(t.name))
		for k in t.rings.size():
			var poly = PackedVector2Array()
			for v in t.rings[k]:
				poly.append(Vector2(v[0],v[1]))
			t.rings[k] = poly

# Preserve color indices in saves: true = player, false = CPU, null = out.
static func can_start(people):
	return people.size() - people.count(null) >= 2

func start(people):
	if not can_start(people): return false
	human = people.duplicate()
	player = 0
	round_no = 1
	last = {}
	logbook = []
	owner.resize(tiles.size())
	army.resize(tiles.size())
	army.fill(0)
	owner.fill(NEUTRAL)
	bases = [-1,-1,-1,-1,-1]
	phase = PICK
	pool = 0
	attacks = 0
	next_pick()
	return true

func choose_base(i):
	if phase!=PICK or i<0 or i>=tiles.size() or owner[i]!=NEUTRAL:
		return false
	place_base(player,i)
	next_pick()
	return true

func place_base(p,i):
	bases[p] = i
	owner[i] = p
	army[i] = 3

func next_pick():
	# Let every local player choose before drawing the computers' starting positions.
	for p in 5:
		if human[p] and bases[p]<0:
			player=p
			tally()
			return
	var free = []
	for i in tiles.size():
		if owner[i]==NEUTRAL: free.append(i)
	for p in 5:
		if human[p] == false:
			var k = randi_range(0,free.size()-1)
			place_base(p,free.pop_at(k))
	player=human.find_custom(func(h): return h != null)
	tally()
	begin()

func is_base(i):
	return i>=0 and owner[i]!=NEUTRAL and bases[owner[i]]==i

func last_standing():
	return counts[player] > 0 and counts.count(0) == counts.size() - 1

func has_won():
	return phase != PICK and (counts[player] >= goal or last_standing())

func tally():
	counts = [0,0,0,0,0]
	for p in owner:
		if p!=NEUTRAL: counts[p] += 1
	for g in GROUPS:
		var p = owner[regions[g][0]]
		for i in regions[g]:
			if owner[i] != p:
				p = -1
				break
		control[g] = -1 if p==NEUTRAL else p

func bonus(g):
	return maxi(2,ceili(regions[g].size()/5.0))

func income(p):
	var n = maxi(3,floori(counts[p]/3.0))
	for g in GROUPS:
		if control[g] == p:
			n += bonus(g)
	return n

func begin():
	phase = DEPLOY
	pool = income(player)
	attacks = 0
	save()

func record_event(s):
	logbook.push_front(s)
	if logbook.size() > 40:
		logbook.pop_back()

func deploy(i,n):
	if phase != DEPLOY or i < 0 or owner[i] != player or n < 1 or n > pool:
		return false
	army[i] += n
	pool -= n
	if pool == 0:
		phase = ATTACK
	save()
	return true

func roll(n):
	var dice = []
	for k in n:
		dice.append(randi_range(1,6))
	dice.sort()
	dice.reverse()
	return dice

func legal(a,b,stage):
	return phase == stage and a >= 0 and b >= 0 and owner[a] == player and army[a] > 1 and b in tiles[a].near and (owner[b] == player) == (stage == MOVE)

func fight(a,b,n):
	if not legal(a,b,ATTACK) or attacks >= 3 or n < 1 or n >= army[a]:
		return false
	var defender = owner[b]
	var capital = is_base(b)
	var initial = army[b]
	army[a] -= n
	var left = n
	var rolls = []
	while left > 0 and army[b] > 0:
		var red = roll(mini(left,3))
		var blue = roll(mini(army[b],2))
		for k in mini(red.size(),blue.size()):
			if red[k] > blue[k]:
				army[b] -= 1
			else:
				left -= 1
		rolls.append([red,blue])
	if left > 0:
		army[b] = left
		owner[b] = player
		if capital:
			bases[defender]=-1
			for i in tiles.size():
				if owner[i]==defender:
					owner[i]=NEUTRAL
					army[i]=0
		tally()
	attacks += 1
	last = dict_result(a,b,defender,rolls,n-left,initial if left else initial-army[b],left>0)
	last.eliminated = capital and left>0
	record_event("%s   %s %s" % [NAMES[player],tiles[b].name,"점령" if left else "공격 실패"])
	if last.eliminated:
		record_event("%s 핵심 거점 함락  ·  탈락" % NAMES[defender])
	if has_won():
		phase = WON
	elif attacks == 3:
		phase = MOVE
	save()
	return true

func dict_result(a,b,defender,rolls,loss_a,loss_b,captured):
	return {"a":a,"b":b,"p":player,"def":defender,"rolls":rolls,"lost":[loss_a,loss_b],"win":captured}

func advance():
	if phase == ATTACK:
		phase = MOVE
		save()
	elif phase == MOVE:
		while true:
			player = (player+1)%5
			if player == 0:
				round_no += 1
			if counts[player] > 0:
				break
		begin()

func move_army(a,b,n):
	if not legal(a,b,MOVE) or n < 1 or n >= army[a]:
		return false
	army[a] -= n
	army[b] += n
	record_event("%s   %s에 %d명 이동" % [NAMES[player],tiles[b].name,n])
	advance()
	return true

func border(i):
	for b in tiles[i].near:
		if owner[b] != player:
			return true
	return false

func attack_size(a,b):
	var reserve = 3 if is_base(a) and not is_base(b) else 1
	return maxi(0,army[a]-reserve)

# Use reinforcements on a frontier where several neighbouring weak targets are reachable.
func plan():
	var best = -INF
	var pick = [-1,-1]
	for a in tiles.size():
		if owner[a] != player or (phase != DEPLOY and army[a] < 2):
			continue
		if phase == MOVE and (border(a) or (is_base(a) and army[a]<=3)):
			continue
		for b in tiles[a].near:
			var score = randf()
			if phase == MOVE:
				if owner[b] != player or not border(b):
					continue
				score += army[a]
			else:
				if owner[b] == player:
					continue
				var force = attack_size(a,b) + (pool if phase==DEPLOY else 0)
				if force<=0: continue
				var margin = force - army[b]
				# Break a weaker rival's front, prioritizing defensible pockets.
				if owner[b]==NEUTRAL:
					score += 2
				else:
					score += clampf((counts[player]-counts[owner[b]])*0.42,-8,8)
				if is_base(b): score += 32
				if is_base(a) and phase==DEPLOY: score += 4
				score += minf(margin,10)*0.45
				for j in tiles[b].near:
					score += 0.6 if owner[j]==player else -0.2
				if force < army[b]*1.4:
					score -= 60
				if phase==ATTACK and force<army[b] and army[b]>3:
					continue
				if control[tiles[b].group] != -1:
					score += 2
			if score > best:
				best = score
				pick = [a,b]
	return pick

func save():
	if not saving or phase==PICK:
		return
	var file = FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	save_ok = file != null
	if save_ok:
		file.store_var([owner,army,human,player,round_no,phase,pool,attacks,logbook,last,bases])
		file.flush()
		save_ok = file.get_error()==OK
		file.close()
		if save_ok:
			save_ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))==OK

func resume_game():
	if not FileAccess.file_exists(save_path):
		return false
	var file = FileAccess.open(save_path,FileAccess.READ)
	if not file:
		return false
	var data = file.get_var(false)
	if not data is Array or data.size() not in [10,11]:
		return false
	if data[0].size()!=tiles.size() or data[1].size()!=tiles.size() or data[2].size()!=5:
		return false
	owner = data[0]
	army = data[1]
	human = data[2]
	player = data[3]
	round_no = data[4]
	phase = data[5]
	pool = data[6]
	attacks = data[7]
	logbook = data[8]
	last = data[9]
	# Older saves have no bases, so survival is determined by territory counts.
	bases = data[10] if data.size()==11 else [-1,-1,-1,-1,-1]
	tally()
	if has_won():
		phase = WON
	return true
