class_name Officer
extends Enemy
## Hangs back and commands every Grunt nearby. Only Grunts take orders;
## Brutes, Protectors and Prowlers do their own thing.
##
## He reads the situation and picks one call, in priority order:
##   REINFORCE  he has no Grunts left: calls in a fresh squad (and backs away
##              if you're close, since there's no one to hide behind).
##   FALL BACK  you got close to him: his Grunts form a wall between you and him
##              while he backs off.
##   CHARGE     3+ of his Grunts are near you (or all of them, if he has
##              fewer than 3): everyone goes in.
##   SURROUND   otherwise: Grunts spread into a ring around you.
##
## A lone Officer is jumpier about losses: each time his squad drops to 2 or
## to 1 he flips a coin, and on heads calls reinforcements early. With two or
## more Officers on the field, each only reinforces once his squad is gone.

enum Call { SURROUND, CHARGE, FALLBACK, REINFORCE }

const FALLBACK_ENTER := 260.0  # you're this close: fall back
const FALLBACK_EXIT := 400.0   # ...until you're this far again
const CHARGE_NEAR_R := 260.0
const CHARGE_NEAR_COUNT := 3
const CHARGE_TIME := 2.5       # a charge commits for at least this long
const REINFORCE_COUNT := 3
const REINFORCE_COOLDOWN := 5.0
const GUARD_DIST := 90.0
const EARLY_REINFORCE_AT := [2, 1]  # lone Officer coin-tosses at these squad sizes

var call := Call.SURROUND
var charge_t := 0.0
var reinforce_cd := 1.0
var shout := ""
var shout_t := 0.0
var last_squad_size := 0


func _configure() -> void:
	kind = Kind.OFFICER
	radius = 20.0
	max_hp = 90.0
	speed = 125.0
	parts_value = 4
	body_height = 62.0


func _think(delta: float) -> Vector2:
	shout_t = maxf(shout_t - delta, 0.0)
	reinforce_cd = maxf(reinforce_cd - delta, 0.0)
	charge_t = maxf(charge_t - delta, 0.0)
	if main.player.dead:
		return Vector2.ZERO

	var squad := _claim_squad()
	var to_p := to_player()
	var dist := to_p.length()
	var threatened := dist < FALLBACK_ENTER or (call == Call.FALLBACK and dist < FALLBACK_EXIT)

	# Losses: a lone Officer may call reinforcements before his squad is gone.
	# Only on a drop (not when he gains Grunts), so it's one toss per loss.
	var size := squad.size()
	if size < last_squad_size and size in EARLY_REINFORCE_AT and _is_lone_officer():
		if randf() < 0.5:
			_reinforce()
	last_squad_size = size

	# Decide.
	var next := Call.SURROUND
	if squad.is_empty():
		next = Call.REINFORCE
	elif threatened:
		next = Call.FALLBACK
	elif charge_t > 0.0 or _near_player(squad) >= mini(CHARGE_NEAR_COUNT, squad.size()):
		next = Call.CHARGE
	if next != call:
		call = next
		match call:
			Call.CHARGE:
				charge_t = CHARGE_TIME
				_shout("CHARGE!")
			Call.FALLBACK:
				_shout("FALL BACK!")
			Call.SURROUND:
				_shout("SURROUND")

	# Act.
	match call:
		Call.REINFORCE:
			if reinforce_cd <= 0.0:
				_reinforce()
		Call.FALLBACK:
			_assign_guard(squad, to_p.normalized())
		Call.CHARGE:
			for g in squad:
				g.order = Grunt.Order.CHARGE
		Call.SURROUND:
			_assign_slots(squad)

	# Move: back off when threatened, otherwise keep watch from mid-range.
	if threatened:
		return -to_p.normalized() * speed * 1.1
	if dist > 520.0:
		return to_p.normalized() * speed * 0.7
	return to_p.normalized().orthogonal() * speed * 0.3


func _reinforce() -> void:
	reinforce_cd = REINFORCE_COOLDOWN
	for i in REINFORCE_COUNT:
		main.summon(Kind.GRUNT, global_position + Vector2.from_angle(randf() * TAU) * 70.0, 0.8, false)
	_shout("REINFORCE!")


func _is_lone_officer() -> bool:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Officer and e.alive:
			return false
	return true


func _claim_squad() -> Array[Grunt]:
	var squad: Array[Grunt] = []
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		var g := e as Grunt  # only Grunts take orders
		if g == null or not g.alive or g.state == S.SPAWN:
			continue
		if g.commander == self or not g.has_commander():
			g.commander = self
			squad.append(g)
	return squad


func _near_player(squad: Array[Grunt]) -> int:
	var n := 0
	for g in squad:
		if g.global_position.distance_to(main.player.global_position) < CHARGE_NEAR_R:
			n += 1
	return n


## Spread the squad evenly around the player, keeping each Grunt's
## order around the circle so they don't cross paths.
func _assign_slots(squad: Array[Grunt]) -> void:
	var c := main.player.global_position
	squad.sort_custom(func(a: Grunt, b: Grunt) -> bool:
		return (a.global_position - c).angle() < (b.global_position - c).angle())
	var base := (squad[0].global_position - c).angle()
	for i in squad.size():
		squad[i].order = Grunt.Order.SURROUND
		squad[i].slot_angle = base + TAU * i / squad.size()


## Fan the squad out in an arc between the officer and the player.
func _assign_guard(squad: Array[Grunt], toward: Vector2) -> void:
	var n := squad.size()
	for i in n:
		var spread := (i - (n - 1) * 0.5) * 0.55
		squad[i].order = Grunt.Order.GUARD
		squad[i].guard_pos = global_position + toward.rotated(spread) * GUARD_DIST


func _shout(text: String) -> void:
	shout = text
	shout_t = 1.2


func _draw_telegraph() -> void:
	var c := Color(2.2, 2.0, 0.4, 0.35)
	if call == Call.SURROUND:
		# Dashed ring around the player showing where the squad is heading.
		var center := to_player()
		for i in 24:
			var a := TAU * i / 24.0
			draw_arc(center, Grunt.SLOT_R, a, a + TAU / 48.0, 4, c, 2.0)
	elif call == Call.FALLBACK:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
		for i in 16:
			var a := TAU * i / 16.0
			draw_arc(Vector2.ZERO, GUARD_DIST, a, a + TAU / 32.0, 4, c, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_body(col: Color, jitter: Vector2) -> void:
	draw_shape(PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(14, -46),
			Vector2(20, -52), Vector2(0, -62), Vector2(-20, -52), Vector2(-14, -46)]), col, jitter)
	draw_line(Vector2(10, -58) + jitter, Vector2(16, -80) + jitter, col, 2.0)
	draw_circle(Vector2(16, -80) + jitter, 3.0, Color(3, 0.5, 0.5, col.a))
	if shout_t > 0.0:
		var a := minf(shout_t / 0.3, 1.0)
		draw_string(ThemeDB.fallback_font, Vector2(-100, -100), shout, HORIZONTAL_ALIGNMENT_CENTER, 200, 20,
				Color(2.4, 2.2, 0.5, a))
