class_name Grunt
extends Enemy
## Default melee. Chases, telegraphs, lunges.
## An Officer can take command of it (it shows a yellow stripe). A commanded
## Grunt follows its current order:
##   SURROUND  hold a spot on a ring around the player
##   CHARGE    go straight for the player
##   GUARD     stand between the Officer and the player
## It always swings if the player walks into reach, whatever the order.

enum Order { NONE, SURROUND, CHARGE, GUARD }

const SLOT_R := 170.0

var commander: Enemy = null
var order := Order.NONE
var slot_angle := 0.0     # for SURROUND
var guard_pos := Vector2.ZERO  # for GUARD
var holding := false


func _configure() -> void:
	kind = Kind.GRUNT
	radius = 16.0
	max_hp = 30.0
	speed = 165.0
	parts_value = 1
	body_height = 40.0


func has_commander() -> bool:
	return is_instance_valid(commander) and commander.alive


func _think(_delta: float) -> Vector2:
	var p := main.player
	var to_p := to_player()
	var dist := to_p.length()
	match state:
		S.CHASE:
			holding = false
			if p.dead:
				return Vector2.ZERO
			if dist < 60.0:
				state = S.WINDUP
				attack_dir = to_p.normalized()
				windup_time = 0.45
				t = windup_time
				return Vector2.ZERO
			var current := order if has_commander() else Order.NONE
			match current:
				Order.SURROUND:
					return _go_to(p.global_position + Vector2.from_angle(slot_angle) * SLOT_R, 1.15)
				Order.GUARD:
					return _go_to(guard_pos, 1.25)
			return to_p.normalized() * speed
		S.WINDUP:
			if t <= 0.0:
				state = S.ATTACK
				t = 0.16
				hit_done = false
		S.ATTACK:
			if not hit_done and dist < radius + Player.RADIUS + 14.0:
				hit_done = true
				p.take_damage(10.0, attack_dir * 380.0)
			if t <= 0.0:
				state = S.RECOVER
				t = 0.6
			return attack_dir * 540.0
		S.RECOVER:
			if t <= 0.0:
				state = S.CHASE
	return Vector2.ZERO


func _go_to(point: Vector2, speed_mult: float) -> Vector2:
	var to := point - global_position
	if to.length() < 28.0:
		holding = true
		return Vector2.ZERO
	return to.normalized() * speed * speed_mult


func _draw_telegraph() -> void:
	if state == S.WINDUP:
		var k := 1.0 - t / windup_time
		draw_line(Vector2.ZERO, attack_dir * (40.0 + 70.0 * k), Color(2.5, 0.3, 0.3, 0.4 + 0.6 * k), 4.0)


func _draw_body(col: Color, jitter: Vector2) -> void:
	draw_shape(PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(4, -40), Vector2(-4, -40)]), col, jitter)
	if has_commander():
		# Officer's stripe: this one is taking orders.
		var c := Enemy.color_for(Kind.OFFICER)
		c.a = col.a
		draw_polyline(PackedVector2Array([Vector2(-6, -50), Vector2(0, -55), Vector2(6, -50)]), c, 2.5)
