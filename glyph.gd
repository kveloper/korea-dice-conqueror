extends Control

var symbol = ""
var tint = Color.WHITE
func _draw():
	var c = Vector2(12,12)
	var ink = tint
	match symbol:
		"start":
			draw_colored_polygon(PackedVector2Array([Vector2(5,2),Vector2(22,12),Vector2(5,22)]),ink)
		"continue":
			draw_arc(c,9,-PI*0.24,PI*1.52,36,ink,2.3,true)
			draw_polyline(PackedVector2Array([Vector2(14,5),Vector2(20,5),Vector2(20,0)]),ink,2.3,true)
			draw_polyline(PackedVector2Array([Vector2(12,6),c,Vector2(16,15)]),ink,2.3,true)
		"options":
			for k in 8:
				var a = Vector2.RIGHT.rotated(k*PI/4)
				draw_line(c+a*7,c+a*11,ink,4,true)
			draw_circle(c,7.3,ink,false,2.8,true)
			draw_circle(c,2.6,ink,true,-1,true)
		"credit":
			draw_circle(c,10,ink,false,2,true)
			draw_line(Vector2(12,10),Vector2(12,18),ink,2.6)
			draw_circle(Vector2(12,6),1.6,ink)
		"quit":
			draw_arc(c,9,-PI*0.31,PI*1.31,36,ink,2.3,true)
			draw_line(Vector2(12,0),Vector2(12,12),ink,2.6)
		"dice":
			die(Vector2(65,72),58,false)
			die(Vector2(180,111),46,true)

func face(p,u,v,fill,dots):
	var poly = PackedVector2Array([p,p+u,p+u+v,p+v,p])
	draw_colored_polygon(poly.slice(0,4),fill)
	draw_polyline(poly,Color("061528"),3.4,true)
	draw_polyline(PackedVector2Array([p+u*0.06+v*0.94,p+u*0.06+v*0.06,p+u*0.94+v*0.06]),Color(1,1,1,0.48),1.6,true)
	var coords = [[.5,.5],[.24,.24],[.76,.76],[.24,.76],[.76,.24],[.24,.5],[.76,.5]]
	for j in dots:
		var center = p + u*coords[j][0]+v*coords[j][1]
		var points = PackedVector2Array()
		for k in 24:
			points.append(center+(u*cos(k*TAU/24)+v*sin(k*TAU/24))*0.105)
		draw_colored_polygon(points,Color("0c2036"))

func die(p,r,warm):
	var u = Vector2(r,-0.5*r)
	var v = Vector2(r,0.5*r)
	var h = Vector2(0,r*1.1)
	face(p-v,u,v,Color("ffdc83" if warm else "f6fffe"),[0,1,2] if warm else [0,1,2,3,4])
	face(p-v,v,h,Color("ec9927" if warm else "afcfe0"),[1,2,3,4] if warm else [1,2])
	face(p,u,h,Color("bc6215" if warm else "6286a6"),[0] if warm else [0,1,2])
