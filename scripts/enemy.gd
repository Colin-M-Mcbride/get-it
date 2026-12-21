class_name Enemy
extends CharacterBody2D
## Base class for every opp. A subclass sets its stats in _configure(),
## steers in _think() (return the velocity it wants), and draws itself in
## _draw_body(). Shared things such as damage, knockback, stagger, death,
## protection auras, shadows and health bars all live here.

enum Kind { GRUNT, BRUTE, PROTECTOR, OFFICER, PROWLER }
enum S { SPAWN, CHASE, WINDUP, ATTACK, RECOVER, STAGGER }

const BASE_MASK := 1 | 2 | 4  # world, player, enemies
const PROTECT_AURA := 230.0

var kind: int = Kind.GRUNT
var main: Main
var radius := 16.0
var max_hp := 30.0
var hp := 30.0
var speed := 160.0
var knock_resist := 1.0
var parts_value := 1
var body_height := 40.0
var can_stagger := true
var alive := true

var state := S.SPAWN
var t := 0.3
var windup_time := 0.45
var attack_dir := Vector2.RIGHT
var hit_done := false
var knock := Vector2.ZERO
var flash := 0.0


static func color_for(k: int) -> Color:
	match k:
		Kind.BRUTE:
			return Color(2.4, 0.9, 0.2)
		Kind.PROTECTOR:
			return Color(0.4, 2.2, 0.8)
		Kind.OFFICER:
			return Color(2.3, 2.1, 0.4)
		Kind.PROWLER:
			return Color(1.3, 0.5, 2.8)
	return Color(2.2, 0.25, 0.45)


func setup(m: Main) -> void:
	main = m
	_configure()
	hp = max_hp


# ---- Overridables ---------------------------------------------------------

func _configure() -> void:
	pass


func _think(_delta: float) -> Vector2:
	return Vector2.ZERO


func _draw_telegraph() -> void:
	pass


func _draw_body(_col: Color, _jitter: Vector2) -> void:
	pass


func _on_hit() -> void:
	pass


func _on_staggered() -> void:
	pass


## 0 = invisible, 1 = fully visible. The Prowler overrides this.
func visibility() -> float:
	return 1.0


# ---- Shared behaviour -----------------------------------------------------

func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = BASE_MASK
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


func _physics_process(delta: float) -> void:
	queue_redraw()
	if not alive:
		return
	flash = maxf(flash - delta, 0.0)
	t -= delta
	var move := Vector2.ZERO
	match state:
		S.SPAWN, S.STAGGER:
			if t <= 0.0:
				state = S.CHASE
		_:
			move = _think(delta)
			if state == S.CHASE:
				move = _steer_around_obstacles(move)
	velocity = move + knock
	knock = knock.move_toward(Vector2.ZERO, 2000.0 * delta)
	move_and_slide()


## If we're pushing head-on into a pillar or wall, slip around it sideways
## instead of getting pinned there.
func _steer_around_obstacles(desired: Vector2) -> Vector2:
	if desired == Vector2.ZERO:
		return desired
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if not c.get_collider() is Arena:
			continue
		var n := c.get_normal()
		if desired.normalized().dot(n) < -0.6:
			var tangent := n.orthogonal()
			if tangent.dot(desired) < 0.0:
				tangent = -tangent
			return (desired.normalized() + tangent * 1.5).normalized() * desired.length()
	return desired


func to_player() -> Vector2:
	return main.player.global_position - global_position


func is_protected() -> bool:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.alive and e.kind == Kind.PROTECTOR \
				and e.global_position.distance_to(global_position) < PROTECT_AURA:
			return true
	return false


func take_damage(amount: float, knock_vec: Vector2, heavy := false) -> void:
	if not alive:
		return
	var shielded := is_protected()
	var dmg := amount * (0.5 if shielded else 1.0)
	hp -= dmg
	flash = 0.1
	knock = knock_vec * knock_resist
	main.player.gain_overclock(dmg * 0.5)
	var col := Color(0.4, 2.0, 0.8) if shielded else Color(2.6, 2.4, 0.8)
	Fx.text(main.world, global_position + Vector2(0, -body_height - 30.0), str(int(round(dmg))), col)
	_on_hit()
	if heavy and can_stagger and state != S.SPAWN:
		state = S.STAGGER
		t = 0.45
		_on_staggered()
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	remove_from_group("enemies")
	main.on_enemy_killed(self)
	Fx.burst(main.world, global_position + Vector2(0, -radius), color_for(kind), 14 + int(radius))
	if parts_value > 0:
		Fx.text(main.world, global_position + Vector2(0, -body_height - 60.0), "+%d parts" % parts_value, Color(0.5, 2.0, 2.4))
	queue_free()


# ---- Drawing --------------------------------------------------------------

func _draw() -> void:
	var vis := visibility()
	var col := color_for(kind)
	if state == S.SPAWN:
		col.a = 1.0 - clampf(t / 0.3, 0.0, 1.0)
	if flash > 0.0:
		col = Color(4, 4, 4)
	col.a *= vis

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, radius + 4.0, Color(0, 0, 0, 0.5 * vis))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	_draw_telegraph()

	var jitter := Vector2.ZERO
	if state == S.WINDUP:
		jitter = Vector2(randf_range(-2, 2), 0)
	elif state == S.STAGGER:
		jitter = Vector2(sin(t * 60.0) * 3.0, 0)
	_draw_body(col, jitter)

	if vis > 0.5 and state != S.SPAWN:
		if is_protected():
			draw_arc(Vector2(0, -body_height * 0.5), body_height * 0.65, 0, TAU, 24, Color(0.4, 2.0, 0.8, 0.5), 2.0)
		if hp < max_hp:
			var w := radius * 2.6
			var y := -body_height - 14.0
			draw_rect(Rect2(-w * 0.5, y, w, 5), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(-w * 0.5, y, w * hp / max_hp, 5), color_for(kind))


## Fill + neon outline + an eye that tracks the player.
func draw_shape(pts: PackedVector2Array, col: Color, jitter: Vector2, eye_size := 3.5) -> void:
	var moved := PackedVector2Array()
	for p in pts:
		moved.append(p + jitter)
	draw_colored_polygon(moved, Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, col.a))
	moved.append(moved[0])
	draw_polyline(moved, col, 2.5)
	var look := to_player().normalized()
	draw_circle(jitter + Vector2(look.x * radius * 0.4, -body_height * 0.7), eye_size, Color(3, 3, 3, col.a))
