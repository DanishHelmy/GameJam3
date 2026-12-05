extends Control
## Tiny vector icons drawn in code: arrows, swipe/hold/tap gestures and the speaker.
## Set `kind` before adding to the tree. Colours follow `tint`.

var kind: String = "up"
var tint: Color = Color.WHITE
var level: int = 2          # speaker only: 2 = loud, 1 = quiet, 0 = muted


func _init(k: String = "up", c: Color = Color.WHITE) -> void:
	kind = k
	tint = c
	custom_minimum_size = Vector2(56, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_level(l: int) -> void:
	level = l
	queue_redraw()


func _arrow(center: Vector2, dir: Vector2, size: float, col: Color) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var tip := center + d * size * 0.55
	var base := center - d * size * 0.15
	draw_colored_polygon(PackedVector2Array([tip, base + n * size * 0.5, base - n * size * 0.5]), col)
	var tail := PackedVector2Array([base + n * size * 0.17, center - d * size * 0.55 + n * size * 0.17,
		center - d * size * 0.55 - n * size * 0.17, base - n * size * 0.17])
	draw_colored_polygon(tail, col)


func _finger(p: Vector2, r: float, col: Color, filled: bool = true) -> void:
	if filled:
		draw_circle(p, r, Color(col, 0.9))
	draw_arc(p, r, 0.0, TAU, 28, col, 3.0)


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var u := minf(s.x, s.y)
	match kind:
		"up":
			_arrow(c, Vector2.UP, u * 0.8, tint)
		"down":
			_arrow(c, Vector2.DOWN, u * 0.8, tint)
		"left":
			_arrow(c, Vector2.LEFT, u * 0.8, tint)
		"right":
			_arrow(c, Vector2.RIGHT, u * 0.8, tint)
		"swipe_h":
			_arrow(c + Vector2(-u * 0.22, 0), Vector2.LEFT, u * 0.45, tint)
			_arrow(c + Vector2(u * 0.22, 0), Vector2.RIGHT, u * 0.45, tint)
			_finger(c, u * 0.12, tint)
		"swipe_up":
			_finger(c + Vector2(0, u * 0.22), u * 0.12, tint)
			_arrow(c + Vector2(0, -u * 0.12), Vector2.UP, u * 0.5, tint)
		"swipe_down":
			_finger(c + Vector2(0, -u * 0.22), u * 0.12, tint)
			_arrow(c + Vector2(0, u * 0.12), Vector2.DOWN, u * 0.5, tint)
		"hold":
			_finger(c, u * 0.17, tint)
			draw_arc(c, u * 0.3, 0.0, TAU, 32, Color(tint, 0.65), 3.0)
			draw_arc(c, u * 0.43, 0.0, TAU, 32, Color(tint, 0.35), 3.0)
		"tap2":
			_finger(c + Vector2(-u * 0.2, 0), u * 0.14, tint, false)
			_finger(c + Vector2(u * 0.2, 0), u * 0.14, tint)
		"speaker":
			var col := tint
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-u * 0.38, -u * 0.14), c + Vector2(-u * 0.2, -u * 0.14), c + Vector2(u * 0.02, -u * 0.34),
				c + Vector2(u * 0.02, u * 0.34), c + Vector2(-u * 0.2, u * 0.14), c + Vector2(-u * 0.38, u * 0.14)]), col)
			if level >= 1:
				draw_arc(c + Vector2(u * 0.02, 0), u * 0.2, -0.9, 0.9, 12, col, 4.0)
			if level >= 2:
				draw_arc(c + Vector2(u * 0.02, 0), u * 0.36, -0.9, 0.9, 14, col, 4.0)
			if level == 0:
				draw_line(c + Vector2(u * 0.14, -u * 0.18), c + Vector2(u * 0.42, u * 0.18), Color("ff5252"), 5.0)
				draw_line(c + Vector2(u * 0.14, u * 0.18), c + Vector2(u * 0.42, -u * 0.18), Color("ff5252"), 5.0)
		"heart":
			var hp := PackedVector2Array()
			for k in 40:
				var tt := float(k) / 40.0 * TAU
				var hx := 16.0 * pow(sin(tt), 3.0)
				var hy := -(13.0 * cos(tt) - 5.0 * cos(2.0 * tt) - 2.0 * cos(3.0 * tt) - cos(4.0 * tt))
				hp.append(c + Vector2(hx, hy + 1.0) * (u / 38.0))
			draw_colored_polygon(hp, tint)
			draw_polyline(hp + PackedVector2Array([hp[0]]), Color(0, 0, 0, 0.55), 2.5)
		"pause":
			draw_rect(Rect2(c.x - u * 0.24, c.y - u * 0.28, u * 0.17, u * 0.56), tint)
			draw_rect(Rect2(c.x + u * 0.07, c.y - u * 0.28, u * 0.17, u * 0.56), tint)
		"close":
			draw_line(c + Vector2(-u * 0.28, -u * 0.28), c + Vector2(u * 0.28, u * 0.28), tint, 7.0)
			draw_line(c + Vector2(-u * 0.28, u * 0.28), c + Vector2(u * 0.28, -u * 0.28), tint, 7.0)
