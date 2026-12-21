class_name Player
extends CharacterBody2D
## The Batter (Brawler sub-class, light weight class).
##   Primary:   3-hit bat combo. The combo survives slides and throws and only
##              goes on cooldown after the 3rd hit (or if you stop swinging).
##   Secondary: Baseballs. 3 charges, one back every 2.5s. Hold to aim with a
##              laser and charge; a full charge pierces and staggers.
##   Dodge:     Slide (he steals bases). Invulnerable, passes through enemies.
##   Overclock: Fills from dealing/taking damage and time in combat.

const RADIUS := 16.0
const MAX_HP := 100.0
const SPEED_EXPLORE := 360.0  # universal out-of-combat speed
const SPEED_COMBAT := 270.0   # light weight class combat speed
const ACCEL := 3200.0
const SLIDE_SPEED := 820.0
const SLIDE_TIME := 0.26
const SLIDE_COOLDOWN := 1.1
const BALL_MAX := 3
const BALL_RECHARGE := 2.5
const CHARGE_MAX := 0.85
const COMBO_WINDOW := 1.0
const COMBO_COOLDOWN := 0.45
const OC_TIME := 6.0
const OC_MULT := 1.5
const SWINGS := [
	{"dmg": 9.0, "range": 72.0, "arc": 110.0, "recovery": 0.2, "lunge": 160.0, "knock": 200.0},
	{"dmg": 11.0, "range": 72.0, "arc": 110.0, "recovery": 0.22, "lunge": 160.0, "knock": 220.0},
	{"dmg": 26.0, "range": 96.0, "arc": 160.0, "recovery": 0.4, "lunge": 260.0, "knock": 620.0},
]
const THROW_FX := {"range": 44.0, "arc": 70.0}

var main: Main
var hp := MAX_HP
var dead := false
var god_mode := false  # testing only (--god)
var in_combat := false
var aim := Vector2.RIGHT

var move_vel := Vector2.ZERO
var knock := Vector2.ZERO
var invuln := 0.0
var hurt_flash := 0.0

var slide_t := 0.0
var slide_cd := 0.0
var slide_dir := Vector2.ZERO

var combo_step := 0
var combo_timer := 0.0
var combo_cd := 0.0
var attack_lock := 0.0
var swing_fx := 0.0
var swing_angle := 0.0
var swing_def: Dictionary = SWINGS[0]

var balls := BALL_MAX
var ball_timer := BALL_RECHARGE
var charging := false
var charge := 0.0

var overclock := 0.0  # 0..100
var overclock_time := 0.0


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1 | 4
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


func is_overclocked() -> bool:
	return overclock_time > 0.0


func dmg_mult() -> float:
	return OC_MULT if is_overclocked() else 1.0


func _physics_process(delta: float) -> void:
	queue_redraw()
	if dead:
		return
	_tick(delta)

	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() > 4.0:
		aim = to_mouse.normalized()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if slide_t > 0.0:
		slide_t -= delta
		move_vel = slide_dir * SLIDE_SPEED * (1.15 if is_overclocked() else 1.0)
		if slide_t <= 0.0:
			collision_mask = 1 | 4
			move_vel *= 0.4
	else:
		var spd := (SPEED_COMBAT if in_combat else SPEED_EXPLORE) * (1.25 if is_overclocked() else 1.0)
		if attack_lock > 0.0:
			spd *= 0.35
		if charging:
			spd *= 0.6
		move_vel = move_vel.move_toward(input * spd, ACCEL * delta)

	velocity = move_vel + knock
	knock = knock.move_toward(Vector2.ZERO, 1800.0 * delta)
	move_and_slide()

	if Input.is_action_just_pressed("slide") and slide_cd <= 0.0 and slide_t <= 0.0:
		_slide(input)
	if Input.is_action_just_pressed("attack") and attack_lock <= 0.0 and combo_cd <= 0.0 and slide_t <= 0.0:
		_swing()
	if Input.is_action_pressed("throw") and slide_t <= 0.0 and (charging or balls > 0):
		charging = true
		charge = minf(charge + delta, CHARGE_MAX)
	if charging and not Input.is_action_pressed("throw"):
		_throw()
	if Input.is_action_just_pressed("overclock") and overclock >= 100.0 and not is_overclocked():
		overclock = 0.0
		overclock_time = OC_TIME
		main.add_shake(8.0)
		Fx.ring(main.world, global_position, 160.0, Color(0.4, 2.4, 2.8), 0.5)


func _tick(delta: float) -> void:
	var rate := 1.5 if is_overclocked() else 1.0
	invuln = maxf(invuln - delta, 0.0)
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	swing_fx = maxf(swing_fx - delta * 5.0, 0.0)
	slide_cd = maxf(slide_cd - delta * rate, 0.0)
	attack_lock = maxf(attack_lock - delta, 0.0)
	combo_cd = maxf(combo_cd - delta, 0.0)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_step = 0
	if balls < BALL_MAX:
		ball_timer -= delta * rate
		if ball_timer <= 0.0:
			balls += 1
			ball_timer = BALL_RECHARGE
	else:
		ball_timer = BALL_RECHARGE
	if is_overclocked():
		overclock_time = maxf(overclock_time - delta, 0.0)
	elif in_combat:
		gain_overclock(1.5 * delta)


func _slide(input: Vector2) -> void:
	slide_dir = input if input != Vector2.ZERO else aim
	slide_t = SLIDE_TIME
	slide_cd = SLIDE_COOLDOWN
	invuln = maxf(invuln, SLIDE_TIME + 0.05)
	collision_mask = 1  # slide straight through enemies
	attack_lock = 0.0
	charging = false
	charge = 0.0


func _swing() -> void:
	var s: Dictionary = SWINGS[combo_step]
	var finisher := combo_step == SWINGS.size() - 1
	swing_def = s
	swing_angle = aim.angle()
	swing_fx = 1.0
	attack_lock = s["recovery"]
	move_vel = aim * float(s["lunge"])

	var hit_any := false
	var half_arc := deg_to_rad(float(s["arc"])) * 0.5
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not e.alive:
			continue
		var to := e.global_position - global_position
		var d := to.length()
		if d > float(s["range"]) + e.radius:
			continue
		var point_blank := d < e.radius + RADIUS + 6.0
		if not point_blank and absf(angle_difference(aim.angle(), to.angle())) > half_arc:
			continue
		e.take_damage(float(s["dmg"]) * dmg_mult(), to.normalized() * float(s["knock"]), finisher)
		hit_any = true

	if hit_any:
		main.add_shake(3.0 + combo_step * 3.0)
		if finisher:
			main.hitstop(0.06)

	combo_step += 1
	combo_timer = COMBO_WINDOW
	if combo_step >= SWINGS.size():
		combo_step = 0
		combo_timer = 0.0
		combo_cd = COMBO_COOLDOWN


func _throw() -> void:
	var t := charge / CHARGE_MAX
	charging = false
	charge = 0.0
	if balls <= 0:
		return
	balls -= 1
	var b := Baseball.new()
	b.main = main
	b.dir = aim
	b.speed = lerpf(900.0, 1500.0, t)
	b.damage = lerpf(12.0, 30.0, t) * dmg_mult()
	b.pierce = t >= 0.99
	b.position = global_position + aim * 24.0
	main.world.add_child(b)
	swing_def = THROW_FX
	swing_angle = aim.angle()
	swing_fx = 1.0
	main.add_shake(2.0 + t * 4.0)


func gain_overclock(amount: float) -> void:
	if not is_overclocked():
		overclock = minf(overclock + amount, 100.0)


func take_damage(amount: float, knock_vec: Vector2) -> void:
	if dead or invuln > 0.0:
		return
	if not god_mode:
		hp -= amount
	invuln = 0.6
	hurt_flash = 0.2
	knock = knock_vec
	gain_overclock(amount * 0.8)
	main.add_shake(10.0)
	Fx.text(main.world, global_position + Vector2(0, -70), str(int(amount)), Color(2.5, 0.4, 0.5))
	if hp <= 0.0:
		hp = 0.0
		dead = true
		Fx.burst(main.world, global_position + Vector2(0, -20), Color(0.4, 2.2, 2.6), 24)
		main.on_player_died()


func _draw() -> void:
	# Shadow
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, RADIUS + 4.0, Color(0, 0, 0, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dead:
		draw_rect(Rect2(-22, -10, 44, 10), Color(0.2, 0.6, 0.7, 0.6))
		return

	var oc := is_overclocked()
	var lift := Vector2(0, -22)

	# Aim laser while charging a throw
	if charging:
		var t := charge / CHARGE_MAX
		var col := Color(2.5, 0.3, 1.5, 0.3 + 0.5 * t) if t < 0.99 else Color(3.0, 2.6, 0.6, 0.9)
		draw_line(lift + aim * 24.0, lift + aim * 700.0, col, 1.5 + 2.0 * t)

	# Swing arc on the floor
	if swing_fx > 0.0:
		var half := deg_to_rad(float(swing_def["arc"])) * 0.5
		var rng := float(swing_def["range"])
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in 13:
			var a := swing_angle - half + 2.0 * half * i / 12.0
			pts.append(Vector2.from_angle(a) * rng)
		draw_colored_polygon(pts, Color(1.8, 0.4, 1.6, 0.35 * swing_fx))
		draw_arc(Vector2.ZERO, rng, swing_angle - half, swing_angle + half, 16, Color(3, 0.8, 2.5, swing_fx), 3.0)

	var body := Color(0.2, 0.9, 1.0)
	if oc:
		body = Color(1.0, 2.2, 2.6)
	if hurt_flash > 0.0:
		body = Color(3, 3, 3)
	if invuln > 0.0 and slide_t <= 0.0 and int(invuln * 20.0) % 2 == 0:
		body.a = 0.35

	var h := 40.0 if slide_t <= 0.0 else 16.0
	draw_rect(Rect2(-11, -h, 22, h), Color(body.r * 0.3, body.g * 0.3, body.b * 0.3, body.a))
	draw_rect(Rect2(-11, -h, 22, h), body, false, 2.0)
	draw_circle(Vector2(0, -h - 10.0), 9.0, body)
	# Visor
	draw_line(Vector2(-5, -h - 11.0) + Vector2(aim.x * 3.0, 0), Vector2(5, -h - 11.0) + Vector2(aim.x * 3.0, 0), Color(2.6, 0.4, 1.8), 3.0)

	# The bat
	var hand := Vector2(0, -h * 0.6)
	var bat_dir := aim
	if swing_fx > 0.0:
		bat_dir = Vector2.from_angle(swing_angle + (swing_fx - 0.5) * 2.0)
	draw_line(hand, hand + bat_dir * 36.0, Color(2.4, 0.5, 1.8), 5.0)

	if oc:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
		draw_arc(Vector2.ZERO, RADIUS + 12.0, 0, TAU, 32, Color(0.4, 2.4, 2.8, 0.7), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
