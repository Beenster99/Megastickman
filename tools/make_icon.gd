extends SceneTree
## Draws icon.png: godot --headless --path . -s tools/make_icon.gd


func _init() -> void:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ink := Color(0.07, 0.05, 0.12)
	var lines := [[Vector2(120, 104), Vector2(112, 166)], [Vector2(118, 116), Vector2(164, 112)], [Vector2(164, 112), Vector2(212, 100)],
		[Vector2(118, 116), Vector2(88, 142)], [Vector2(88, 142), Vector2(110, 112)],
		[Vector2(112, 166), Vector2(146, 194)], [Vector2(146, 194), Vector2(140, 230)], [Vector2(112, 166), Vector2(82, 196)], [Vector2(82, 196), Vector2(50, 222)]]
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0.36, 0.18, 0.62).lerp(Color(0.95, 0.35, 0.4), y / float(n))
			var a := (p - Vector2(206, 100)).angle()
			if fmod(a + TAU, TAU / 12.0) < TAU / 24.0:
				c = c.lightened(0.14)
			var d := p.distance_to(Vector2(122, 66)) - 34.0
			for l: Array in lines:
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])) - 13.0)
			var fist := p.distance_to(Vector2(214, 99)) - 24.0
			c = c.lerp(ink, clampf(8.5 - minf(d, fist), 0, 1))
			c = c.lerp(Color(1, 0.5, 0.1), clampf(0.5 - d, 0, 1))
			c = c.lerp(Color(1, 0.96, 0.88), clampf(0.5 - fist, 0, 1))
			for e in [Vector2(132, 64), Vector2(148, 64)]:
				var q: Vector2 = (p - e) * Vector2(1.0, 0.55)
				c = c.lerp(ink, clampf(5.0 - q.length(), 0, 1))
			var corner := (p - Vector2(128, 128)).abs() - Vector2(84, 84)
			var r := corner.max(Vector2.ZERO).length() - 42.0
			c.a = clampf(0.5 - r, 0, 1)
			img.set_pixel(x, y, c)
	img.save_png("res://icon.png")
	quit()
