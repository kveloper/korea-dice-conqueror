extends Control

const FONT = preload("res://font.ttf")
const DARK = Color("051323")
const PIPS = [[0],[1,2],[0,1,2],[1,2,3,4],[0,1,2,3,4],[1,2,3,4,5,6]]
const OFFSETS = [Vector2.ZERO,Vector2(-1,-1),Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,0),Vector2(1,0)]
var result
var colors
var caption
var elapsed = 0.0

func setup(game):
	mouse_filter = MOUSE_FILTER_IGNORE
	result = game.last
	colors = [game.COLORS[result.p],game.COLORS[result.def]]
	caption = "%s   %s    ·    %d회 굴림" % [game.tiles[result.b].name,"점령" if result.win else "공격 실패", result.rolls.size()]

func _process(dt):
	elapsed += dt
	if elapsed>1.95:
		queue_free()
		return
	modulate.a = clampf(minf(elapsed*10,(1.95-elapsed)*4),0,1)
	queue_redraw()

func _draw():
	var roll = result.rolls.back()
	var amt = pow(maxf(0,1-elapsed/0.58),2)
	var frame = int(elapsed*22)
	var panel = StyleBoxFlat.new()
	panel.bg_color = Color("081b2ef5")
	panel.border_color = Color("518698")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	draw_style_box(panel,Rect2(Vector2.ZERO,size))
	draw_string(FONT,Vector2(0,32),"전투 중" if amt>0 else caption,1,size.x,20,Color.WHITE)
	for side in 2:
		var y = 73+side*54
		draw_string(FONT,Vector2(22,y+6),"공격" if side==0 else "방어",0,-1,17,colors[side])
		for k in roll[side].size():
			var phase = (side*3+k)*1.7
			var at = Vector2(100+k*54,y)+Vector2(cos(phase+elapsed*23),sin(phase+elapsed*26))*amt*17
			draw_set_transform(at,amt*(phase+2.0))
			panel.bg_color = colors[side]
			panel.border_color = Color(1,1,1,0.45)
			panel.set_corner_radius_all(7)
			draw_style_box(panel,Rect2(-20,-20,40,40))
			var value = roll[side][k] if amt<=0 else (frame+k*2+side)%6+1
			for dot in PIPS[value-1]:
				draw_circle(OFFSETS[dot]*10,3.25,DARK,true,-1,true)
			draw_set_transform(Vector2.ZERO)
		if amt<=0:
			draw_string(FONT,Vector2(245,y+6),"- %d명" % result.lost[side],2,88,17,Color.WHITE)
