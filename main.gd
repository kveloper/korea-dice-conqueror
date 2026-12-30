extends Control

const Game = preload("res://campaign.gd")
const Board = preload("res://map.gd")
const Glyph = preload("res://glyph.gd")
const Dice = preload("res://dice.gd")
const FONT = preload("res://font.ttf")
const CLICK = preload("res://click.wav")
const ROLL = preload("res://roll.wav")
const CAPTURE = preload("res://capture.wav")
const INK = Color("061321")
const PANEL = Color("0d2133")
const EDGE = Color("254356")
const TEXT = Color("eff7ff")
const SUB = Color("97b5c9")
const CYAN = Color("50ead7")
const AMBER = Color("ffc15d")
const BOX = Color("142f44")
const PREF = "user://settings.cfg"
var m = Game.new()
var page
var board
var hud
var modal
var choices = [true,false,false,false,false]
var selected = -1
var from = -1
var quantity = 1
var ai_time = 0.0
var speed = 1
var volume = 0.65
var names_on = true
var ai_paused = false
var sound_players = []
var play_idx = 0
var mode = "title"
var epoch = 0
var search_box
var roll_widget
var in_test = false

func _ready():
	var theme_main = Theme.new()
	theme_main.default_font = FONT
	theme_main.default_font_size = 18
	theme = theme_main
	for i in 5:
		var s = AudioStreamPlayer.new()
		add_child(s)
		sound_players.append(s)
	var cfg = ConfigFile.new()
	if cfg.load(PREF)==OK:
		volume = cfg.get_value("game","volume",volume)
		speed = cfg.get_value("game","speed",1)
		names_on = cfg.get_value("game","names",true)
		if cfg.get_value("game","full",false):
			fullscreen(true)
	DisplayServer.window_set_min_size(Vector2i(960,600))
	title()
	if "--smoke" in OS.get_cmdline_user_args():
		smoke()

func sound(stream,pitch=1.0,db=-8.0):
	if volume<0.01: return
	var s = sound_players[play_idx]
	play_idx = (play_idx+1)%sound_players.size()
	s.stream = stream
	s.pitch_scale = pitch
	s.volume_db = linear_to_db(volume)+db
	s.play()

func place(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	return node

func layer(parent,x=0,y=0,w=1440,h=900):
	var node = place(parent,Control.new(),x,y,w,h)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	return node

func style(bg,border=Color.TRANSPARENT,r=6,width=1):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	return s

func panel(parent,x,y,w,h,bg=PANEL,stroke=EDGE,r=8):
	var p = place(parent,Panel.new(),x,y,w,h)
	p.add_theme_stylebox_override("panel",style(bg,stroke,r))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p

func rect(parent,x,y,w,h,c):
	var p = place(parent,ColorRect.new(),x,y,w,h)
	p.color = c
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p

func label(parent,s,x,y,w,h,fs=18,c=TEXT,align=0,wrap=false):
	var l = Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",c)
	l.add_theme_constant_override("line_spacing",4)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.clip_text = true
	return place(parent,l,x,y,w,h)

func btn(parent,s,x,y,w,h,cb,active=false,disabled=false,fs=18):
	var b = Button.new()
	b.text = s
	b.disabled = disabled
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND if not disabled else CURSOR_ARROW
	b.add_theme_font_size_override("font_size",fs)
	b.add_theme_stylebox_override("normal",style(CYAN if active else BOX,CYAN if active else EDGE))
	b.add_theme_stylebox_override("hover",style(Color("90fff0") if active else Color("1d4256"),CYAN))
	b.add_theme_stylebox_override("pressed",style(Color("31c7bb") if active else EDGE,CYAN))
	b.add_theme_stylebox_override("disabled",style(Color("0b1d2c"),Color("193347")))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,INK if active else TEXT)
	b.add_theme_color_override("font_disabled_color",Color("69869c"))
	b.pressed.connect(func(): sound(CLICK,1.03,-11); cb.call())
	return place(parent,b,x,y,w,h)

func glyph(parent,which,x,y,c):
	var g = Glyph.new()
	g.mouse_filter = MOUSE_FILTER_IGNORE
	g.symbol = which
	g.tint = c
	place(parent,g,x,y,24,24)

func clear_node(node):
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.queue_free()

func new_page():
	epoch += 1
	close_modal()
	clear_node(page)
	page = layer(self)
	board = null
	hud = null
	search_box = null

func title():
	new_page()
	mode = "title"
	var bg = place(page,Board.new(),0,0,1440,900)
	bg.setup(m,true)
	var shade = TextureRect.new()
	var gradient = GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0,0.34,0.59,1])
	gradient.gradient.colors = PackedColorArray([Color("061120"),Color("071727f5"),Color("06152700"),Color("04132025")])
	gradient.width = 1440
	gradient.height = 1
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(page,shade,0,0,1440,900)
	rect(page,74,47,32,3,CYAN)
	label(page,"KOREA    /    DICE CONQUEROR",119,32,430,32,15,CYAN)
	var logo = TextureRect.new()
	logo.texture = preload("res://title.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(page,logo,61,72,620,310)
	var actions = [setup_dialog,resume_game,settings,credits,exit_game]
	for k in 5:
		var off = k==1 and not FileAccess.file_exists(Game.SAVE)
		var b = btn(page,"",82,408+k*76,414,60,actions[k],k==0,off,22)
		var c = INK if k==0 else (Color("72889a") if off else TEXT)
		glyph(b,["start","continue","options","credit","quit"][k],23,18,c)
		label(b,["게임 시작","이어하기","설정","제작자 정보","나가기"][k],68,0,280,60,22,c)
		label(b,">",368,0,28,60,20,c,1)
		if off: b.tooltip_text = "저장한 게임이 없습니다"
	rect(page,82,824,415,1,EDGE)
	label(page,"전략 지도     /     9개 지방     ·     328개 시군",83,837,520,28,16,SUB)
	glyph(page,"dice",1165,667,TEXT)

func close_modal():
	clear_node(modal)
	modal = null

func popup(heading,w,h,allow_close=true):
	close_modal()
	modal = rect(self,0,0,1440,900,Color("010a16ce"))
	modal.mouse_filter = MOUSE_FILTER_STOP
	var p = panel(modal,(1440-w)/2.0,(900-h)/2.0,w,h,PANEL,Color("376175"),12)
	rect(p,32,29,5,30,CYAN)
	label(p,heading,51,18,w-130,50,27)
	if allow_close:
		btn(p,"닫기",w-91,25,62,36,close_modal,false,false,15)
	rect(p,32,81,w-64,1,EDGE)
	return p

func setup_dialog():
	var p = popup("세력 설정",590,638)
	label(p,"각 세력의 참여 방식을 선택하세요.",34,94,520,40,18,SUB)
	for i in 5:
		var y = 148+i*68
		panel(p,32,y,526,56,INK,EDGE)
		panel(p,49,y+17,22,22,m.COLORS[i],Color.TRANSPARENT,5)
		label(p,m.NAMES[i],89,y,105,56,21)
		btn(p,"플레이어",198,y+7,111,42,set_choice.bind(i,true),choices[i]==true)
		btn(p,"컴퓨터",318,y+7,111,42,set_choice.bind(i,false),choices[i]==false)
		btn(p,"미참여",438,y+7,111,42,set_choice.bind(i,null),choices[i]==null)
	var ready = Game.can_start(choices)
	var note = "기존 자동 저장을 새 게임으로 교체합니다." if FileAccess.file_exists(Game.SAVE) else "164개 시군을 차지하거나 마지막까지 살아남으면 승리합니다."
	if not choices.has(true): note = "컴퓨터 세력의 전투를 관전합니다."
	if not ready: note = "두 세력 이상이 참여해야 시작할 수 있습니다."
	label(p,note,35,497,520,40,16,AMBER)
	btn(p,"핵심 거점 선택" if choices.has(true) else "관전 시작",32,553,526,54,start_game,true,not ready,21)

func set_choice(i,value):
	choices[i] = value
	setup_dialog()

func start_game():
	if m.start(choices): play()

func resume_game():
	if m.resume_game():
		play()
		if m.phase!=Game.WON and m.bases.count(-1)==5:
			var note = popup("이전 버전 저장 게임",548,260)
			label(note,"기존 판은 핵심 거점 없이 진행됩니다. 시작 지역을 직접 선택하려면 새 게임을 시작하세요.",32,108,484,90,18,TEXT,0,true)
			btn(note,"계속하기",32,193,484,45,close_modal,true)
	else:
		var p = popup("이어하기",500,190)
		label(p,"저장 파일을 읽을 수 없습니다.",32,102,440,48)

func fullscreen(on):
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)

func prefs():
	var cfg = ConfigFile.new()
	cfg.set_value("game","volume",volume)
	cfg.set_value("game","speed",speed)
	cfg.set_value("game","names",names_on)
	cfg.set_value("game","full",DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN)
	if not in_test: cfg.save(PREF)

func settings():
	var p = popup("설정",580,460)
	label(p,"효과음",35,109,150,46,20)
	var value = label(p,"%d%%" % roundi(volume*100),455,109,90,46,19,CYAN,2)
	var slider = HSlider.new()
	slider.value = roundi(volume*100)
	place(p,slider,188,117,263,32)
	slider.value_changed.connect(func(v): volume=v/100.0; value.text="%d%%" % int(v); prefs())
	slider.drag_ended.connect(func(_x): sound(CLICK))
	label(p,"컴퓨터 속도",35,181,140,44,20)
	for i in 3:
		btn(p,["보통","빠르게","즉시"][i],187+i*122,181,114,44,change_pref.bind(0,i),speed==i)
	label(p,"확대 시 지명",35,252,150,44,20)
	btn(p,"표시",187,252,175,44,change_pref.bind(1,true),names_on)
	btn(p,"숨김",370,252,175,44,change_pref.bind(1,false),not names_on)
	var full = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
	label(p,"화면 모드",35,323,150,44,20)
	btn(p,"창 모드",187,323,175,44,change_pref.bind(2,false),not full)
	btn(p,"전체 화면",370,323,175,44,change_pref.bind(2,true),full)
	label(p,"설정은 자동으로 저장됩니다.",35,388,480,44,16,SUB)

func change_pref(k,value):
	match k:
		0: speed = value
		1:
			names_on = value
			if board: board.show_names = value; board.queue_redraw()
		2: fullscreen(value)
	prefs()
	settings()

func credits():
	var p = popup("제작자 정보",520,316)
	label(p,"한반도 주사위 땅따먹기",24,110,472,57,28,CYAN,1)
	label(p,"2026년 정상혁 제작",24,181,472,52,24,TEXT,1)
	label(p,"한국지리 · 역사 학습 전략 게임",24,242,472,34,16,SUB,1)

func exit_game():
	get_tree().quit()

func rules():
	var p = popup("플레이 방법",740,700)
	var lines = [
		["핵심 거점","거점에 3명을 둡니다. 거점을 잃으면 탈락하고 남은 땅은 중립이 됩니다. 164칸을 차지하거나 혼자 남으면 승리합니다."],
		["01   증원","시군 수를 3으로 나눈 몫(최소 3명)에 완전히 통치한 지방의 보너스를 더합니다. 내 칸을 골라 병력을 모두 배치하세요."],
		["02   공격","내 칸과 인접한 적 또는 중립 칸을 선택하세요. 1명 이상 남겨야 합니다. 턴당 최대 3회이며 빈 중립지 점령도 1회입니다."],
		["주사위","공격은 최대 3개, 방어는 최대 2개를 굴려 큰 눈부터 짝지어 비교합니다. 동점은 방어 승리입니다. 진 쪽이 1명씩 잃고 한쪽이 전멸할 때까지 반복합니다. 공격 생존자는 점령지에 남습니다."],
		["03   이동","인접한 내 칸으로 병력을 한 번 이동하거나 턴을 마치세요. 이동하면 다음 세력으로 넘어갑니다."],
		["지도 조작","휠로 확대하고 드래그로 이동합니다. 해상 점선도 인접 관계입니다. 지방을 누르면 해당 지역이 강조됩니다. 행동마다 자동 저장됩니다."]]
	var y = 106
	for item in lines:
		label(p,item[0],34,y,140,32,20,CYAN)
		label(p,item[1],183,y,515,120,18,TEXT,0,true)
		y += 122 if item[0]=="주사위" else 89

func play():
	new_page()
	mode = "play"
	selected = -1
	from = -1
	ai_paused = false
	ai_time = 0.9
	rect(page,0,0,1440,900,INK)
	board = place(page,Board.new(),284,78,780,806)
	board.setup(m)
	board.show_names = names_on
	board.chosen.connect(select)
	board.mouse_exited.connect(func(): board.hover=-1; board.queue_redraw())
	panel(page,298,92,230,47,PANEL,EDGE)
	search_box = LineEdit.new()
	search_box.placeholder_text = "시군 이름 검색"
	search_box.add_theme_stylebox_override("normal",style(INK,EDGE,5))
	search_box.add_theme_stylebox_override("focus",style(INK,CYAN,5))
	search_box.add_theme_font_size_override("font_size",16)
	search_box.text_submitted.connect(func(_s): find_city())
	place(page,search_box,303,97,156,37)
	btn(page,"검색",462,97,61,37,find_city,false,false,16)
	btn(page,"+",999,708,48,46,board.scale_at.bind(board.size/2,1.4),false,false,27)
	btn(page,"-",999,759,48,46,board.scale_at.bind(board.size/2,1/1.4),false,false,27)
	btn(page,"전체",989,815,58,46,board.reset,false,false,16)
	label(page,"휠  확대   /   드래그  이동",301,843,233,30,15,SUB)
	refresh()
	if m.phase == Game.WON: winner()

func find_city():
	var query = search_box.text.strip_edges()
	if query.is_empty(): return
	var ids = []
	for i in m.tiles.size():
		if query in m.tiles[i].name or (query=="독도" and i==m.ulleung):
			ids.append(i)
	search_box.release_focus()
	if ids.size()==1:
		jump(ids[0])
		return
	var p = popup("검색 결과  ·  %d곳" % ids.size(),574,600)
	if ids.is_empty():
		label(p,"일치하는 시군이 없습니다.",34,110,480,40)
	var scroll = place(p,ScrollContainer.new(),27,98,524,476)
	var rows = VBoxContainer.new()
	scroll.add_child(rows)
	for i in ids:
		var t = m.tiles[i]
		var b = btn(rows,"%s     /     %s     ·     %s %d명" % [t.name,t.group,m.NAMES[m.owner[i]],m.army[i]],0,0,492,47,jump.bind(i))
		b.custom_minimum_size = Vector2(492,47)

func jump(i):
	close_modal()
	board.aim(i)
	select(i)

func select(i):
	sound(CLICK,1.25,-15)
	selected = i
	if m.human[m.player] and m.phase not in [Game.WON,Game.PICK]:
		if m.phase == Game.DEPLOY:
			quantity = m.pool
		else:
			if from>=0 and m.legal(from,i,m.phase):
				quantity = m.army[from]-1
			elif m.owner[i]==m.player and m.army[i]>1:
				from = i
				quantity = m.army[i]-1
			else:
				from = -1
	refresh()

func refresh():
	clear_node(hud)
	hud = layer(page)
	board.focus = selected
	board.source = from
	board.queue_redraw()
	panel(hud,0,0,1440,69,PANEL,EDGE,0)
	panel(hud,24,20,9,29,m.COLORS[m.player],Color.TRANSPARENT,2)
	if m.phase==Game.PICK:
		label(hud,"핵심 거점 선택",47,11,228,46,23)
		label(hud,m.NAMES[m.player]+"의 시작 지역을 선택하세요",310,11,550,46,22,m.COLORS[m.player])
		label(hud,"플레이어  %d / %d" % [6-m.bases.count(-1),m.human.count(true)],819,11,210,46,17,SUB,2)
		btn(hud,"게임 방법",1055,13,125,42,rules,false,false,17)
		btn(hud,"설정",1190,13,85,42,settings,false,false,17)
		btn(hud,"취소",1286,13,132,42,title,false,false,17)
		sidebar()
		info()
		base_picker()
		return
	label(hud,"라운드  %02d" % m.round_no,47,11,162,46,22)
	label(hud,m.NAMES[m.player]+"  /  "+("플레이어" if m.human[m.player] else "컴퓨터"),207,11,238,46,20,m.COLORS[m.player])
	for k in 3:
		var current = m.phase==k
		label(hud,["01  증원","02  공격","03  이동"][k],459+k*141,9,125,46,20,CYAN if current else SUB,1)
		if current: rect(hud,467+k*141,63,110,4,CYAN)
	label(hud,"자동 저장됨" if m.save_ok else "저장 실패",886,14,148,40,15,SUB if m.save_ok else AMBER,2)
	btn(hud,"게임 방법",1055,13,125,42,rules,false,false,17)
	btn(hud,"설정",1190,13,85,42,settings,false,false,17)
	btn(hud,"메뉴",1286,13,132,42,pause_menu,false,false,17)
	sidebar()
	info()
	actions()
	history()

func base_picker():
	var p = panel(hud,1076,374,348,317)
	label(p,m.NAMES[m.player]+" 핵심 거점",20,13,304,43,23,m.COLORS[m.player])
	var ready = selected>=0 and m.owner[selected]==Game.NEUTRAL
	var name_text = m.tiles[selected].name if selected>=0 else "지도에서 한 곳을 선택하세요"
	label(p,name_text,18,73,312,44,21,TEXT,1)
	var hint = "시군을 클릭하거나 이름으로 검색하세요. 선택 후 확정하면 이곳에서 병력 3명으로 시작합니다."
	if selected>=0:
		hint = "인접 지역 %d곳   ·   초기 병력 3명" % m.tiles[selected].near.size() if ready else "다른 세력이 먼저 선택한 지역입니다."
	label(p,hint,23,135,302,96,17,SUB if ready or selected<0 else AMBER,1,true)
	btn(p,"핵심 거점 확정",18,240,312,56,confirm_base,true,not ready,19)
	p = panel(hud,1076,703,348,181)
	label(p,"거점을 지키세요",20,12,309,40,20,AMBER)
	label(p,"깃발이 있는 거점을 빼앗기면 영토 수와 관계없이 탈락합니다. 모든 플레이어가 선택한 뒤 컴퓨터는 남은 칸에서 무작위로 시작합니다.",20,60,308,114,16,TEXT,0,true)

func confirm_base():
	if not m.choose_base(selected): return
	sound(CAPTURE)
	search_box.clear()
	board.selected_group = ""
	board.reset()
	if m.phase==Game.PICK:
		unselect()
	else:
		selected = m.bases[m.player] if m.human[m.player] else -1
		quantity = m.pool
		refresh()

func sidebar():
	var p = panel(hud,16,83,256,355)
	label(p,"세력 현황",17,11,135,37,22)
	label(p,"164칸 또는 단독 생존",108,12,131,37,14,CYAN,2)
	var y = 59
	for i in 5:
		if m.human[i]==null: continue
		if m.player==i:
			panel(p,9,y-3,238,53,BOX,EDGE,5)
		panel(p,19,y+7,14,14,m.COLORS[i],Color.TRANSPARENT,3)
		label(p,m.NAMES[i],43,y-2,75,31,17,m.COLORS[i])
		var status = "탈락"
		if m.bases[i]>=0:
			status = m.tiles[m.bases[i]].name
			var home = btn(p,status,114,y-3,86,32,jump.bind(m.bases[i]),false,false,13)
			home.tooltip_text = ("플레이어" if m.human[i] else "컴퓨터")+" 핵심 거점 보기"
		else:
			if m.phase==Game.PICK: status = "선택 대기" if m.human[i] else "무작위"
			elif m.counts[i]: status = "직접" if m.human[i] else "CPU"
			label(p,status,116,y,82,29,14,SUB,1)
		label(p,str(m.counts[i]),201,y-4,36,34,18,TEXT,2)
		rect(p,19,y+34,216,5,INK)
		rect(p,19,y+34,216.0*m.counts[i]/m.goal,5,m.COLORS[i])
		y += 56
	p = panel(hud,16,450,256,434)
	label(p,"지방 보너스",17,10,180,42,21)
	label(p,"내 점령 / 전체",116,50,119,25,14,SUB,2)
	label(p,"추가 병력",18,50,94,25,14,SUB)
	for k in m.GROUPS.size():
		var g = m.GROUPS[k]
		var count = 0
		for i in m.regions[g]:
			if m.owner[i]==m.player: count += 1
		var b = btn(p,"",11,81+k*38,234,34,highlight.bind(g),false,false,15)
		if board.selected_group==g: b.add_theme_stylebox_override("normal",style(BOX,CYAN))
		var c = m.COLORS[m.control[g]] if m.control[g]>=0 else TEXT
		label(b,g,10,0,60,33,17,c)
		label(b,"+%d" % m.bonus(g),75,0,64,33,16,AMBER)
		label(b,"%d / %d" % [count,m.regions[g].size()],140,0,82,33,16,c,2)

func highlight(g):
	board.selected_group = "" if board.selected_group==g else g
	board.reset()
	refresh()

func info():
	var p = panel(hud,1076,83,348,279)
	if selected<0:
		label(p,"지역 정보",21,17,299,43,24)
		label(p,"지도에서 시군을 선택하세요.",21,80,307,48,20,CYAN)
		label(p,"통치 세력과 병력, 지방 분류를 확인하고 지역의 역사와 지리를 알아보세요.",21,143,303,110,18,SUB,0,true)
		return
	var t = m.tiles[selected]
	var ruler = m.owner[selected]
	label(p,t.name+("  / 핵심 거점" if m.is_base(selected) else ""),18,13,212,44,18 if m.is_base(selected) else 25,AMBER if m.is_base(selected) else TEXT)
	label(p,t.group+" 지방",231,15,98,39,17,CYAN,2)
	label(p,"통치   "+m.NAMES[ruler],20,65,154,34,18,m.COLORS[ruler])
	label(p,"주둔   %d명" % m.army[selected],161,65,168,34,18,TEXT,2)
	rect(p,20,111,307,1,EDGE)
	label(p,"역사와 지리",20,122,170,32,16,AMBER)
	btn(p,"인접 %d곳" % t.near.size(),226,119,103,34,adjacent_dialog,false,false,15)
	label(p,m.facts[t.name],20,165,308,109,17,TEXT,0,true)

func adjacent_dialog():
	var t = m.tiles[selected]
	var p = popup(t.name+" 인접 지역",550,610)
	var sc = place(p,ScrollContainer.new(),30,100,498,480)
	var rows = VBoxContainer.new()
	sc.add_child(rows)
	for i in t.near:
		var b = btn(rows,"%s    /    %s    %d명" % [m.tiles[i].name,m.NAMES[m.owner[i]],m.army[i]],0,0,464,46,jump.bind(i))
		b.custom_minimum_size = Vector2(464,46)

func actions():
	var p = panel(hud,1076,374,348,317)
	var human = m.human[m.player]
	var phase = m.phase
	var head = ["병력 증원","주사위 공격","병력 이동","게임 종료"][phase]
	label(p,head,20,10,195,43,23,CYAN)
	var badge = ["남은 %d명" % m.pool,"%d / 3회" % m.attacks,"선택 1회","승리"][phase]
	label(p,badge,203,10,124,43,18,AMBER,2)
	if phase==Game.WON:
		label(p,m.NAMES[m.player]+" 승리",20,87,308,55,26,TEXT,1)
		btn(p,"타이틀로",18,235,312,59,title,true)
		return
	if not human:
		label(p,"컴퓨터가 작전 중입니다." if not ai_paused else "진행을 멈췄습니다.",20,69,310,46,20)
		label(p,"이때도 시군 정보를 볼 수 있습니다.",20,124,310,68,17,SUB,0,true)
		btn(p,"계속 진행" if ai_paused else "일시 정지",18,231,312,59,toggle_ai,true)
		return
	var deploy = phase==Game.DEPLOY
	var valid = selected>=0 and m.owner[selected]==m.player if deploy else m.legal(from,selected,phase)
	var prompt = "내 시군을 선택하고 증원할 병력 수를 정하세요."
	if not deploy:
		var dest = "적 또는 중립" if phase==Game.ATTACK else "아군"
		if from<0: prompt = "병력이 2명 이상인 내 시군을 선택하세요."
		else: prompt = "%s에서 인접한 %s 지역을 선택하세요." % [m.tiles[from].name,dest]
	if valid:
		prompt = m.tiles[selected].name+"에 증원" if deploy else m.tiles[from].name+"  >  "+m.tiles[selected].name
	label(p,prompt,20,62,308,65,18,TEXT,0,true)
	var limit = m.pool if deploy else (m.army[from]-1 if from>=0 else 1)
	if valid:
		quantity = clampi(quantity,1,limit)
		btn(p,"-",18,112,45,42,adjust.bind(-1,limit),false,quantity<=1,24)
		label(p,"%d명" % quantity,68,112,93,42,20,TEXT,1)
		btn(p,"+",165,112,45,42,adjust.bind(1,limit),false,quantity>=limit,23)
		btn(p,"절반",219,112,53,42,set_amount.bind(maxi(1,limit/2)),false,false,15)
		btn(p,"최대",277,112,53,42,set_amount.bind(limit),false,false,15)
	elif from>=0:
		btn(p,"출발지 선택 해제",18,123,312,37,unselect,false,false,16)
	var action = ["증원 배치","공격 실행","이동 후 턴 종료"][phase]
	if valid and phase==Game.ATTACK and m.owner[selected]==Game.NEUTRAL:
		action="중립지 점령  ·  공격 1회"
	btn(p,action,18,171,312,55,commit,true,not valid,20)
	if deploy:
		btn(p,"전선에 자동 배치",18,242,312,50,auto_deploy)
	else:
		btn(p,"공격 종료  >  이동" if phase==Game.ATTACK else "이동 없이 턴 종료",18,242,312,50,next_phase)

func history():
	var p = panel(hud,1076,703,348,181)
	label(p,"전투 기록",18,10,190,38,20)
	btn(p,"상세 보기",229,12,101,34,battle_details,false,m.last.is_empty(),15)
	if m.last.is_empty():
		label(p,"아직 진행한 전투가 없습니다.",18,59,316,56,17,SUB)
		return
	var result = m.last
	var summary = "%s   %s %s" % [m.NAMES[result.p],m.tiles[result.b].name,"점령" if result.win else "공격 실패"]
	label(p,summary,18,51,316,33,18,m.COLORS[result.p])
	if result.rolls.is_empty():
		label(p,"중립지 무혈 점령",18,91,310,32,18,CYAN)
		label(p,"주사위 없이 공격 1회 사용",18,128,310,32,16,SUB)
		return
	var dice = result.rolls.back()
	for side in 2:
		var y = 89+side*41
		var c = m.COLORS[result.p if side==0 else result.def]
		label(p,"공격" if side==0 else "방어",18,y,61,33,16,SUB)
		for k in dice[side].size():
			panel(p,83+k*40,y,33,33,c,Color.TRANSPARENT,5)
			label(p,str(dice[side][k]),83+k*40,y,33,33,18,INK,1)
		label(p,"손실  %d명" % result.lost[side],216,y,111,33,16,TEXT,2)

func battle_details():
	var r = m.last
	var p = popup("최근 전투",660,700)
	label(p,"%s  >  %s    /    %s" % [m.tiles[r.a].name,m.tiles[r.b].name,"점령 성공" if r.win else "방어 성공"],33,94,598,45,21,AMBER)
	label(p,"공격  %s   -%d명" % [m.NAMES[r.p],r.lost[0]],35,146,290,38,18,m.COLORS[r.p])
	label(p,"방어  %s   -%d명" % [m.NAMES[r.def],r.lost[1]],331,146,290,38,18,m.COLORS[r.def])
	var sc = place(p,ScrollContainer.new(),32,194,598,193)
	var rows = VBoxContainer.new()
	sc.add_child(rows)
	if r.rolls.is_empty():
		label(p,"주둔 병력이 없는 중립지를 전투 없이 점령했습니다.",35,213,590,45,18,CYAN)
	for j in r.rolls.size():
		var roll = r.rolls[j]
		var l = label(rows,"%02d       %s             /             %s" % [j+1,str(roll[0]),str(roll[1])],0,0,544,35,18)
		l.custom_minimum_size = Vector2(544,35)
	label(p,"최근 행동",32,394,590,38,20,CYAN)
	sc = place(p,ScrollContainer.new(),32,445,598,225)
	rows = VBoxContainer.new()
	sc.add_child(rows)
	for event in m.logbook:
		var l = label(rows,event,0,0,550,33,17,SUB)
		l.custom_minimum_size = Vector2(550,33)

func adjust(delta,limit):
	set_amount(clampi(quantity+delta,1,limit))

func set_amount(n):
	quantity = n
	refresh()

func unselect():
	from = -1
	selected = -1
	refresh()

func commit():
	var old = m.phase
	if old==Game.DEPLOY:
		if m.deploy(selected,quantity):
			sound(CLICK,0.7)
			quantity = m.pool
			if m.phase!=old: from = selected
	elif old==Game.ATTACK:
		attack(from,selected,quantity)
	elif old==Game.MOVE:
		if m.move_army(from,selected,quantity):
			turn_changed()
	refresh()

func attack(a,b,n):
	if not m.fight(a,b,n): return
	if m.human[m.player] and not m.last.rolls.is_empty():
		clear_node(roll_widget)
		roll_widget = place(page,Dice.new(),498,695,352,168)
		roll_widget.setup(m)
	if speed!=2 or m.human[m.player]:
		if not m.last.rolls.is_empty(): sound(ROLL,randf_range(0.95,1.12),-6)
		else: sound(CLICK,0.74)
	from = -1
	if m.last.win:
		chime(epoch)
		if m.human[m.player] and m.army[b]>1: from = b
	if m.phase==Game.WON:
		winner()
	elif m.last.eliminated and (m.human[m.last.def] or m.human[m.player]):
		var p = popup("핵심 거점 함락",560,334)
		label(p,m.NAMES[m.last.def]+" 탈락",28,102,504,54,30,m.COLORS[m.last.def],1)
		label(p,"%s 세력이 %s 거점을 점령했습니다. 탈락한 세력의 나머지 영토는 중립이 되었습니다." % [m.NAMES[m.player],m.tiles[b].name],37,171,486,75,18,TEXT,1,true)
		btn(p,"계속 진행",32,250,238,55,close_modal,true)
		btn(p,"타이틀로",289,250,238,55,title)

func chime(id):
	await get_tree().create_timer(0.46).timeout
	if epoch==id and (speed!=2 or m.human[m.player]):
		sound(CAPTURE,1.15,-14)

func auto_deploy():
	var ids = []
	for i in m.tiles.size():
		if m.owner[i]==m.player and m.border(i): ids.append(i)
	ids.shuffle()
	for i in mini(3,ids.size()):
		m.deploy(ids[i],ceili(float(m.pool)/(mini(3,ids.size())-i)))
	unselect()

func next_phase():
	var old = m.phase
	m.advance()
	if old==Game.MOVE: turn_changed()
	unselect()

func turn_changed():
	ai_time = 0.5
	selected = -1
	from = -1
	board.selected_group = ""
	if m.human[m.player]:
		sound(CAPTURE,0.86,-11)

func toggle_ai():
	ai_paused = not ai_paused
	refresh()

func _process(dt):
	if mode!="play" or modal!=null or ai_paused or m.phase==Game.WON or m.human[m.player]:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return
	ai_time -= dt
	if ai_time>0: return
	ai_time = [1.15,0.42,0.06][speed]
	var pair = m.plan()
	var a = pair[0]
	var b = pair[1]
	match m.phase:
		Game.DEPLOY:
			m.deploy(a,m.pool)
		Game.ATTACK:
			if a<0: m.advance()
			else:
				attack(a,b,m.attack_size(a,b))
		Game.MOVE:
			if a>=0: m.move_army(a,b,m.army[a]-(3 if m.is_base(a) else 1))
			else: m.advance()
			board.hover = -1
			turn_changed()
	refresh()

func winner():
	var p = popup("게임 종료",570,360,false)
	label(p,m.NAMES[m.player]+" 승리",30,106,510,72,40,m.COLORS[m.player],1)
	var reason = "다른 모든 세력이 탈락했습니다." if m.last_standing() else "영토 목표를 달성했습니다."
	label(p,reason,30,178,510,36,20,CYAN,1)
	label(p,"%d라운드  ·  %d개 시군 통치" % [m.round_no,m.counts[m.player]],30,216,510,34,18,TEXT,1)
	btn(p,"지도 보기",32,270,242,53,close_modal)
	btn(p,"타이틀로",293,270,244,53,title,true)

func pause_menu():
	var p = popup("게임 메뉴",492,384)
	btn(p,"계속하기",32,111,428,54,close_modal,true)
	btn(p,"설정",32,179,428,54,settings)
	btn(p,"타이틀로 돌아가기",32,247,428,54,title)
	label(p,"마지막 행동까지 자동 저장되었습니다." if m.save_ok else "저장에 실패했습니다.",32,313,428,44,16,SUB,1)

func _unhandled_key_input(e):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		if modal: close_modal()
		elif mode=="play":
			if m.phase==Game.PICK: title()
			else: pause_menu()

func snap(file):
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if OS.has_feature("editor"):
		get_viewport().get_texture().get_image().save_png("res://.godot/"+file+".png")

func click_test(p):
	for pressed in [true,false]:
		var e = InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		get_viewport().push_input(e,true)
		await get_tree().process_frame

func smoke():
	in_test = true
	m.saving = false
	seed(42)
	await snap("home")
	await click_test(Vector2(205,440))
	await snap("setup")
	await click_test(Vector2(735,707))
	await snap("pick")
	var home = m.ulleung
	board.aim(home)
	await click_test(board.position+board.dokdo_center()+Vector2(-5,0))
	if selected!=home: print("Miss Dokdo")
	await snap("dokdo")
	await click_test(Vector2(1220,641))
	await snap("board")
	for i in m.tiles.size():
		if board.locate(board.screen(i))!=i: print("Miss: ",m.tiles[i].name)
	var idx = home
	board.aim(idx)
	await click_test(board.position+board.screen(idx))
	await click_test(Vector2(1200,574))
	for j in m.tiles[idx].near:
		if m.owner[j]!=0:
			board.aim(j)
			await click_test(board.position+board.screen(j))
			break
	await snap("zoom")
	await click_test(Vector2(1200,574))
	await get_tree().create_timer(0.7).timeout
	await snap("battle")
	await click_test(Vector2(1100,35))
	await snap("help")
	close_modal()
	await click_test(Vector2(1200,641))
	await click_test(Vector2(1200,641))
	print("Smoke: player ",m.player," phase ",m.phase," last battle ",not m.last.is_empty())
	ai_paused = true
	settings()
	await snap("settings")
	close_modal()
	search_box.text = "고성"
	find_city()
	await snap("search")
	close_modal()
	battle_details()
	await snap("history")
	close_modal()
	# Verify the elimination dialog with a controlled battle, without writing a save.
	ai_paused = true
	m.player=0
	m.phase=Game.ATTACK
	m.attacks=0
	var target=m.bases[1]
	var src=m.tiles[target].near[0]
	m.owner[src]=0
	m.army[src]=100
	m.tally()
	attack(src,target,99)
	selected=target
	refresh()
	await snap("elimination")
	print("Elimination: ",m.counts[1]==0 and modal!=null," base ",m.tiles[m.bases[0]].name)
	await get_tree().create_timer(0.58).timeout
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()
