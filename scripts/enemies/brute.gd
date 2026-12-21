class_name Brute
extends Enemy
## Elite melee. Slow, tanky, can't be staggered, hard to knock back.
##   Slam:   up close, a telegraphed ground slam you slide out of.
##   Charge: from mid-range, every CHARGE_COOLDOWN seconds. Shows a lane, then
##           bulldozes down it, shoving other enemies aside. If he hits a wall
##           or pillar he's stunned and takes extra damage.

enum Attack { SLAM, CHARGE }

const SLAM_R := 120.0
const CHARGE_COOLDOWN := 30.0
const CHARGE_FIRST := 4.0        # first charge comes soon after he spawns
const CHARGE_WINDUP := 0.85
const CHARGE_SPEED := 780.0
const CHARGE_MAX_TIME := 1.1
const CHARGE_MIN_RANGE := 220.0
const CHARGE_MAX_RANGE := 650.0
const CHARGE_DAMAGE := 30.0
const STUN_TIME := 2.0
const STUN_DAMAGE_MULT := 1.5

var attack := Attack.SLAM
var slam_pos := Vector2.ZERO
var charge_cd := CHARGE_FIRST
var stunned := false


func _configure() -> void:
	kind = Kind.BRUTE
	radius = 30.0
	max_hp = 200.0
	speed = 95.0
	knock_resist = 0.15
	parts_value = 6
	body_height = 74.0
	can_stagger = false


func _think(delta: float) -> Vector2:
	var p := main.player
	var to_p := to_player()
	var dist := to_p.length()
	if state != S.ATTACK:
		charge_cd = maxf(charge_cd - delta, 0.0)
	match state:
		S.CHASE:
			if p.dead:
				return Vector2.ZERO
			if dist < 110.0:
				_begin(Attack.SLAM, to_p, 0.9)
				slam_pos = global_position + attack_dir * 70.0
				return Vector2.ZERO
			if charge_cd <= 0.0 and dist > CHARGE_MIN_RANGE and dist < CHARGE_MAX_RANGE:
				_begin(Attack.CHARGE, to_p, CHARGE_WINDUP)
				return Vector2.ZERO
			return to_p.normalized() * speed
		S.WINDUP:
			if attack == Attack.CHARGE:
				# Keep aiming until the last moment, then commit.
				if t > CHARGE_WINDUP * 0.3:
					attack_dir = attack_dir.slerp(to_p.normalized(), 4.0 * delta).normalized()
				if t <= 0.0:
					state = S.ATTACK
					t = CHARGE_MAX_TIME
					hit_done = false
					collision_mask = 1  # walls only: plough through everyone
			elif t <= 0.0:
				_slam()
		S.ATTACK:
			return _charging()
		S.RECOVER:
			if t <= 0.0:
				stunned = false
				state = S.CHASE
	return Vector2.ZERO


func _begin(kind_of_attack: Attack, to_p: Vector2, windup: float) -> void:
	attack = kind_of_attack
	state = S.WINDUP
	attack_dir = to_p.normalized()
	windup_time = windup
	t = windup


func _charging() -> Vector2:
	var p := main.player
	# Hit the player once.
	if not hit_done and global_position.distance_to(p.global_position) < radius + Player.RADIUS + 10.0:
		hit_done = true
		var side := attack_dir.orthogonal() * signf(attack_dir.orthogonal().dot(p.global_position - global_position))
		p.take_damage(CHARGE_DAMAGE, (attack_dir + side * 0.6).normalized() * 900.0)
		main.add_shake(14.0)
	# Shove other enemies out of the lane.
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e == self or not e.alive:
			continue
		var off := e.global_position - global_position
		if off.length() < radius + e.radius + 12.0:
			var away := attack_dir.orthogonal() * signf(attack_dir.orthogonal().dot(off))
			e.knock = (away + attack_dir * 0.5).normalized() * 600.0 * e.knock_resist
	# Wall or pillar ahead? Crash.
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() is Arena:
			_end_charge(true)
			return Vector2.ZERO
	if t <= 0.0:
		_end_charge(false)
		return Vector2.ZERO
	return attack_dir * CHARGE_SPEED


func _end_charge(crashed: bool) -> void:
	collision_mask = BASE_MASK
	charge_cd = CHARGE_COOLDOWN
	state = S.RECOVER
	stunned = crashed
	t = STUN_TIME if crashed else 0.8
	if crashed:
		main.add_shake(16.0)
		Fx.ring(main.world, global_position + attack_dir * radius, 70.0, Color(2.6, 0.8, 0.2), 0.3)
		Fx.burst(main.world, global_position + attack_dir * radius + Vector2(0, -30), Color(2.6, 1.6, 0.4), 18)
		Fx.text(main.world, global_position + Vector2(0, -body_height - 40.0), "STUNNED", Color(2.6, 2.2, 0.6))


func _slam() -> void:
	state = S.RECOVER
	t = 1.1
	main.add_shake(12.0)
	Fx.ring(main.world, slam_pos, SLAM_R, Color(2.6, 0.8, 0.2), 0.35)
	var p := main.player
	if p.global_position.distance_to(slam_pos) < SLAM_R + Player.RADIUS:
		p.take_damage(25.0, (p.global_position - slam_pos).normalized() * 700.0)


func take_damage(amount: float, knock_vec: Vector2, heavy := false) -> void:
	super.take_damage(amount * (STUN_DAMAGE_MULT if stunned else 1.0), knock_vec, heavy)


func _draw_telegraph() -> void:
	if state != S.WINDUP:
		return
	var k := 1.0 - t / windup_time
	if attack == Attack.SLAM:
		var lp := slam_pos - global_position
		draw_circle(lp, SLAM_R, Color(2.0, 0.3, 0.2, 0.1 + 0.2 * k))
		draw_arc(lp, SLAM_R * k, 0, TAU, 48, Color(2.5, 0.5, 0.2, 0.9), 3.0)
		draw_arc(lp, SLAM_R, 0, TAU, 48, Color(2.5, 0.5, 0.2, 0.6), 2.0)
	else:
		# The lane he's about to charge down, filling up as the windup runs out.
		# It stops at the first wall or pillar, so you can see where he'll crash.
		var length := _lane_length()
		var side := attack_dir.orthogonal() * radius
		var lane := PackedVector2Array([side, side + attack_dir * length, -side + attack_dir * length, -side])
		draw_colored_polygon(lane, Color(2.0, 0.4, 0.15, 0.08 + 0.12 * k))
		var fill := attack_dir * length * k
		draw_colored_polygon(PackedVector2Array([side, side + fill, -side + fill, -side]), Color(2.4, 0.6, 0.2, 0.25))
		draw_line(side, side + attack_dir * length, Color(2.5, 0.6, 0.2, 0.7), 2.0)
		draw_line(-side, -side + attack_dir * length, Color(2.5, 0.6, 0.2, 0.7), 2.0)


func _lane_length() -> float:
	var full := CHARGE_SPEED * CHARGE_MAX_TIME
	var shape := CircleShape2D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, global_position)
	q.motion = attack_dir * full
	q.collision_mask = 1
	var hit := get_world_2d().direct_space_state.cast_motion(q)
	return full * hit[0] if hit.size() > 0 else full


func _draw_body(col: Color, jitter: Vector2) -> void:
	var lean := Vector2.ZERO
	if state == S.ATTACK:
		lean = attack_dir * 8.0  # head-down while charging
	draw_shape(PackedVector2Array([Vector2(-30, 0), Vector2(30, 0), Vector2(38, -42) + lean,
			Vector2(22, -74) + lean, Vector2(-22, -74) + lean, Vector2(-38, -42) + lean]), col, jitter, 6.0)
	if stunned and state == S.RECOVER:
		# Little orbiting sparks over his head.
		var time := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var a := time * 5.0 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * 22.0, -body_height - 8.0 + sin(a) * 7.0), 3.5, Color(2.8, 2.4, 0.6))
