extends Control

signal chosen(index)
const TEAL = Color("41f4df")
const GOLD = Color("ffc05a")
const INK = Color("041221")
const FONT = preload("res://font.ttf")
var model
var intro = false
var focus = -1
var source = -1
var hover = -1
var zoom = 1.0
var offset = Vector2.ZERO
var down = false
var moved = false
var origin = Vector2.ZERO
var shapes = []
var show_names = true
var selected_group = ""
var clock = 0.0
var marker
var anchors = []
var anchor_zoom = -1.0
const ZONES = ["ab84ef","58b6da","eb8b62","83d28b","f3c654","75e5cf","de85bd","899ffa","fb987e"]

func setup(m,menu=false):
	model = m
	intro = menu
	clip_contents = true
	for i in m.tiles.size():
		for ring in m.tiles[i].rings:
			var box = Rect2(ring[0],Vector2.ZERO)
			for pt in ring:
				box = box.expand(pt)
			shapes.append([i,ring,box,box.get_area()])
	shapes.sort_custom(func(a,b):return a[3]>b[3])
	if intro:
		mouse_filter = MOUSE_FILTER_IGNORE
		marker = Control.new()
		marker.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(marker)
		marker.draw.connect(pulse)
	reset()

func reset():
	zoom = 0.755 if intro else (size.y-55)/1100.0
	offset = Vector2(1035,442) if intro else size/2
	offset -= Vector2(316,550)*zoom
	hover = -1
	queue_redraw()

func _process(dt):
	if intro:
		clock += dt
		marker.queue_redraw()

func pulse():
	for k in [0,167,168,103]:
		var center = screen(k)
		var r = fmod(clock*14+k,32.0)
		marker.draw_arc(center,5+r,0,TAU,64,Color(GOLD,(1-r/32.0)*0.8),1.8,true)

func screen(i):
	return model.tiles[i].pos*zoom + offset

func aim(i):
	zoom = maxf(zoom,3.5)
	offset = size/2-model.tiles[i].pos*zoom
	queue_redraw()

func scale_at(p,ratio):
	var old = zoom
	zoom = clampf(old*ratio,(size.y-55)/1100.0,17.0)
	offset = p+(offset-p)*zoom/old
	confine()
	queue_redraw()

func confine():
	offset = offset.clamp(size*0.25-Vector2(675,1103)*zoom,size*0.75)

func locate(pt):
	if zoom<1.9 and Geometry2D.is_point_in_polygon(pt,ulleung_shape()):
		return model.ulleung
	for ring in model.dokdo:
		if Geometry2D.is_point_in_polygon(pt,dokdo_shape(ring)):
			return model.ulleung
	var here = (pt-offset)/zoom
	for j in range(shapes.size()-1,-1,-1):
		var s = shapes[j]
		if s[2].has_point(here) and Geometry2D.is_point_in_polygon(here,s[1]):
			return s[0]
	return -1

func _gui_input(e):
	if intro:
		return
	if e is InputEventMouseButton:
		if e.pressed and e.button_index in [4,5]:
			scale_at(e.position,1.3 if e.button_index==4 else 1.0/1.3)
		elif e.button_index in [1,2,3]:
			down = e.pressed
			if down:
				moved = false
				origin = e.position
			elif not moved and e.button_index==1:
				var id = locate(e.position)
				if id != -1:
					chosen.emit(id)
	elif e is InputEventMouseMotion:
		if down and (moved or e.position.distance_to(origin)>4):
			moved = true
			offset += e.relative
			confine()
			queue_redraw()
		var idx = locate(e.position)
		if idx!=hover:
			hover = idx
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if idx>=0 else CURSOR_ARROW
			queue_redraw()

func grid():
	draw_rect(Rect2(Vector2.ZERO,size),Color("061322"))
	var pitch = 48 if intro else 56
	for x in range(0,int(size.x)+1,pitch):
		draw_line(Vector2(x,0),Vector2(x,size.y),Color("102737"))
		for y in range(0,int(size.y)+1,pitch):
			if x==0:
				draw_line(Vector2(0,y),Vector2(size.x,y),Color("102737"))
			draw_line(Vector2(x-2,y),Vector2(x+2,y),Color("224253"))
			draw_line(Vector2(x,y-2),Vector2(x,y+2),Color("224253"))
	if intro:
		var c = Vector2(1022,450)
		for r in [156,240,331,404,414,515]:
			draw_arc(c,r,0,TAU,200,Color("184059"),1.3,true)
		for k in 180:
			var axis = Vector2.RIGHT.rotated(k*TAU/180)
			draw_line(c+axis*404,c+axis*(390 if k%5==0 else 398),Color("34677b"),1.6,true)
		for k in 12:
			var axis = Vector2.RIGHT.rotated(k*PI/6)
			draw_line(c+axis*50,c+axis*550,Color("133145"),1,true)

func _draw():
	grid()
	var visible_box = Rect2(-offset/zoom,size/zoom).grow(3)
	draw_set_transform(offset,0,Vector2.ONE*zoom)
	if intro:
		for width in [10,4]:
			for s in shapes:
				if s[3]>35:
					draw_polyline(s[1],Color(0.06,0.86,0.93,0.08 if width>4 else 0.22),width,true)
	for s in shapes:
		if not visible_box.intersects(s[2]):
			continue
		var i = s[0]
		var poly = s[1]
		var fill
		var stroke = INK
		if intro:
			fill = Color("0b5369").lerp(Color("0ad2c0"),0.12+0.58*absf(sin(i*17.27)))
			stroke = Color("78eae3")
		else:
			fill = model.COLORS[model.owner[i]]
			if model.owner[i]==model.NEUTRAL:
				fill = fill.lerp(Color(ZONES[model.GROUPS.find(model.tiles[i].group)]),0.14)
			if selected_group!="" and model.tiles[i].group!=selected_group:
				fill = fill.darkened(0.62)
			if i==hover or i==focus:
				fill = fill.lightened(0.37)
			elif source>=0 and model.legal(source,i,model.phase) and model.phase in [model.ATTACK,model.MOVE]:
				fill = fill.lightened(0.18)
			else:
				fill = fill.darkened(0.12)
		if s[3]*zoom*zoom < 1.5:
			continue
		draw_colored_polygon(poly,fill)
		draw_polyline(poly+PackedVector2Array([poly[0]]),stroke,(0.85 if intro else clampf(zoom*0.54,0.85,2.3))/zoom,true)
	draw_set_transform(Vector2.ZERO)
	draw_dokdo()
	for link in model.sea:
		var a = screen(int(link[0]))
		var b = screen(int(link[1]))
		draw_dashed_line(a,b,Color("82cfdf"),1.6,6,true,true)
	if zoom<1.9:
		var u = model.ulleung
		var island = ulleung_shape()
		var color = TEAL if intro else model.COLORS[model.owner[u]]
		draw_colored_polygon(island,color)
		island.append(island[0])
		draw_polyline(island,Color("c9f5fb"),1.3,true)
		if intro or not model.is_base(u):
			var at = screen(u)+Vector2(-32,27)
			draw_string_outline(FONT,at,"울릉",1,64,14,4,INK)
			draw_string(FONT,at,"울릉",1,64,14,Color("cfebf7"))
	if intro:
		menu_route()
		return
	if source>=0:
		for i in model.tiles[source].near:
			if model.phase in [model.MOVE,model.ATTACK] and model.legal(source,i,model.phase):
				outline(i,GOLD,2)
		outline(source,TEAL,3)
	if focus>=0:
		outline(focus,Color.WHITE,3)
	if hover>=0:
		outline(hover,Color.WHITE,1.6)
	labels()
	if hover>=0 and not down:
		var t = model.tiles[hover]
		var s = "%s   ·   %s  %d" % [t.name,model.NAMES[model.owner[hover]],model.army[hover]]
		if model.is_base(hover): s += "   핵심 거점"
		var w = FONT.get_string_size(s,0,-1,16).x+26
		var at = (get_local_mouse_position()+Vector2(16,17)).clamp(Vector2.ZERO,size-Vector2(w,37))
		draw_rect(Rect2(at,Vector2(w,37)),INK)
		draw_rect(Rect2(at,Vector2(w,37)),Color("528798"),false,1)
		draw_string(FONT,at+Vector2(13,24),s,0,-1,16,Color.WHITE)

func ulleung_shape():
	var tile = model.tiles[model.ulleung]
	return Transform2D(0,Vector2.ONE*1.9,0,screen(model.ulleung)-tile.pos*1.9)*tile.rings[0]

func dokdo_center():
	return offset+Vector2(673.27,633.18)*zoom

func dokdo_shape(ring):
	# Enlarge both islands as one group around their actual geographic center.
	var factor = maxf(zoom,21.0)
	return Transform2D(0,Vector2.ONE*factor,0,dokdo_center()-Vector2(673.27,633.18)*factor)*ring

func draw_dokdo():
	var pos = dokdo_center()
	var color = TEAL if intro else model.COLORS[model.owner[model.ulleung]]
	if focus==model.ulleung or hover==model.ulleung: color=color.lightened(0.4)
	for ring in model.dokdo:
		var poly = dokdo_shape(ring)
		draw_colored_polygon(poly,color)
		poly.append(poly[0])
		draw_polyline(poly,Color("c9f5fb"),1.0,true)
	var at = pos+Vector2(-32,26)
	draw_string_outline(FONT,at,"독도",1,64,14,4,INK)
	draw_string(FONT,at,"독도",1,64,14,Color("cfebf7"))

func outline(i,c,w):
	for ring in model.tiles[i].rings:
		if ring.size()>4:
			draw_polyline(transform_ring(ring),c,w,true)

func transform_ring(ring):
	var points = Transform2D(0,Vector2.ONE*zoom,0,offset)*ring
	points.append(points[0])
	return points

func labels():
	var fs = clampi(int(10+zoom*2.1),11,21)
	var bounds = Rect2(Vector2.ZERO,size).grow(50)
	if zoom!=anchor_zoom:
		anchor_zoom = zoom
		anchors.clear()
		for t in model.tiles:
			anchors.append(t.pos*zoom)
		# Separate labels in dense metropolitan areas at overview scales.
		if zoom<3.0:
			for step in 9:
				for i in anchors.size():
					for j in model.tiles[i].near:
						if j<=i: continue
						var diff = anchors[i]-anchors[j]
						var distance = diff.length()
						if distance<fs+2:
							var push = diff.normalized()*(fs+2-distance)*0.52
							anchors[i]+=push
							anchors[j]-=push
	for i in model.tiles.size():
		var p = anchors[i]+offset
		if not bounds.has_point(p): continue
		var t = model.tiles[i]
		var display = show_names and zoom>=3.2 and (zoom>=6 or t.name.length()<4)
		if model.owner[i]==model.NEUTRAL and not display: continue
		var count = str(model.army[i])
		var w = FONT.get_string_size(count,0,-1,fs).x
		var pos = (p+Vector2(-w/2,fs*0.36)).round()
		if display:
			var name_size = clampi(int(zoom*2.4),12,17)
			var text_pos = p+Vector2(-65,-fs*0.65)
			draw_string_outline(FONT,text_pos,t.name,HORIZONTAL_ALIGNMENT_CENTER,130,name_size,4,INK)
			draw_string(FONT,text_pos,t.name,HORIZONTAL_ALIGNMENT_CENTER,130,name_size,Color.WHITE)
		draw_string_outline(FONT,pos,count,0,-1,fs,3,INK)
		draw_string(FONT,pos,count,0,-1,fs,Color.WHITE)
	for i in model.bases:
		if i<0: continue
		var p = screen(i)
		var color = model.COLORS[model.owner[i]]
		var r = maxf(10,fs*0.79)
		draw_arc(p,r,0,TAU,32,INK,4,true)
		draw_arc(p,r,0,TAU,32,GOLD,2,true)
		var at = p + Vector2(r*0.7,-r*0.7)
		draw_line(at,at-Vector2(0,20),INK,4,true)
		draw_line(at,at-Vector2(0,20),GOLD,2,true)
		var flag = PackedVector2Array([at+Vector2(0,-20),at+Vector2(18,-14),at+Vector2(0,-8)])
		draw_colored_polygon(flag,color)
		draw_polyline(flag,GOLD,1.5,true)
		if zoom<3.2:
			var name_pos = p+Vector2(-56,29)
			draw_string_outline(FONT,name_pos,model.tiles[i].name,1,112,14,4,INK)
			draw_string(FONT,name_pos,model.tiles[i].name,1,112,14,Color.WHITE)

func menu_route():
	var path = []
	for n in ["부산","대구","대전","서울","평양","원산","함흥","청진"]:
		for i in model.tiles.size():
			if model.tiles[i].name==n:
				path.append(i)
	for j in path.size():
		var p = screen(path[j])
		if j>0:
			draw_line(screen(path[j-1]),p,Color("113e53"),6,true)
			draw_dashed_line(screen(path[j-1]),p,GOLD,3,8,true,true)
	for i in path:
		var p = screen(i)
		draw_circle(p,10,INK)
		draw_circle(p,9,GOLD,false,2,true)
		draw_circle(p,5,Color("fff2cf"),true,-1,true)
		var tag = model.tiles[i].name
		var at = p+Vector2(15,5)
		draw_string_outline(FONT,at,tag,0,-1,15,5,INK)
		draw_string(FONT,at,tag,0,-1,15,Color.WHITE)
