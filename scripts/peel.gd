class_name Peel
extends Node3D
## A banana skin. Whoever steps on it goes flying.

var by: Fighter
var team := -1
var age := 0.0


static func place(at: Vector3, normal: Vector3, who: Fighter, side: int) -> void:
	if normal.y < 0.6:
		Fx.burst(at, Color(1, 0.9, 0.2), 8, 5.0, 0.1)
		return
	var p := Peel.new()
	p.by = who
	p.team = side
	p.position = at
	Fx.stage.add_child(p)


func _ready() -> void:
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var t := Weapons.box(self, Vector3(0.3, 0.05, 0.12), Color(1, 0.88, 0.2), Vector3(cos(a) * 0.14, 0.05, sin(a) * 0.14))
		t.rotation = Vector3(0, -a, -0.3)
	Weapons.ball(self, 0.08, Color(0.5, 0.35, 0.1), Vector3(0, 0.14, 0))
	Sound.play("squish", -4.0)


func _physics_process(dt: float) -> void:
	age += dt
	if age > 12.0:
		queue_free()
		return
	if age < 0.25:
		return
	if not is_instance_valid(by):
		by = null
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if f.state in [Fighter.DEAD, Fighter.RAGDOLL, Fighter.HELD] or f.invincible > 0.0 or (f.team == team and age < 1.5):
			continue
		if absf(f.mover.global_position.x - global_position.x) < 0.4 and absf(f.mover.global_position.y - global_position.y) < 0.35:
			var run := f.mover.velocity.x
			f.take_hit({"from": by, "damage": 6.0, "knock": Vector2(run * 1.1 + f.face * 3.0, 9.5), "launch": true,
				"pos": f.center() - Vector3(0, 0.8, 0), "kind": "hazard", "sfx": "slip"})
			Fx.word(f.center(), "WHOOPS!", Color(1, 0.9, 0.2), 1.0)
			queue_free()
			return
