class_name SurvivalMode
extends CoopMode
## Waves without end. A new arena after every boss.


func begin() -> void:
	fight.build_next_arena()
	fight.spawn_players()
	fight.say("SURVIVE!", Color(1, 0.85, 0.3))
	Sound.say("fight")
	Sound.music("hands_up")
	fight.wait(2.0, next_wave)


func tick(dt: float) -> void:
	tick_waves(dt)
	fight.hud_left = "WAVE %d" % maxi(1, fight.wave)


func next_wave() -> void:
	if fight.wave > 0 and fight.wave % 5 == 0:
		fight.change_arena()
	super()


func line_up(n: int) -> Array[String]:
	var all := super(n)
	if n % 5 == 0:
		all.resize(int(all.size() * 0.45))
		all.push_front("boss")
	return all


func on_wave(n: int) -> void:
	if n % 5 == 0:
		fight.say("MEGA STICKMAN!", Color(1, 0.3, 0.3))
		Sound.say("boss")
		Sound.music("big_room")
	else:
		super(n)
		Sound.music("hands_up")
