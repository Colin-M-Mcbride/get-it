class_name Prowler
extends Enemy
## Cloaked ambusher. Shown only as a heat-haze warp while it circles toward
## your back (away from where you're aiming). Before it pounces it flashes a
## bright glint, which is your cue to slide. After the pounce it's exposed for
## a moment, then re-cloaks. Hitting it while cloaked briefly reveals it, and a
## heavy hit during the glint knocks it out of the attack.

enum P { STALK, GLINT, POUNCE, EXPOSED }

const CLOAK_SHADER := preload("res://shaders/cloak.gdshader")
const GLINT_TIME := 0.55
const POUNCE_SPEED := 950.0
const POUNCE_TIME := 0.32
const EXPOSED_TIME := 1.6
const STRIKE_RANGE := 320.0
const SHAPE := [Vector2(-15, 0), Vector2(15, 0), Vector2(10, -28), Vector2(0, -44), Vector2(-10, -28)]

var mode := P.STALK
var mode_t := 2.5
var cloak := 0.0  # 0 visible .. 1 fully cloaked
var pounce_dir := Vector2.RIGHT
var flank_side := 1.0
var cloak_view: CloakView


func _configure() -> void:
	kind = Kind.PROWLER
	radius = 17.0
	max_hp = 55.0
	speed = 240.0
	parts_value = 4
	body_height = 44.0
	flank_side = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	super._ready()
	cloak_view = CloakView.new()
	cloak_view.z_index = -1  # under our own drawing so the glint sits on top
	var pts := PackedVector2Array()
	for p: Vector2 in SHAPE:
		pts.append(p * 1.3 + Vector2(0, 4))
	cloak_view.pts = pts
	var mat := ShaderMaterial.new()
	mat.shader = CLOAK_SHADER
	cloak_view.material = mat
	add_child(cloak_view)


func visibility() -> float:
	return 1.0 - cloak


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if alive:
		(cloak_view.material as ShaderMaterial).set_shader_parameter("strength", cloak)
		cloak_view.visible = cloak > 0.02


func _think(delta: float) -> Vector2:
	var p := main.player
	var to_p := to_player()
	var dist := to_p.length()
	mode_t -= delta
	if p.dead:
		cloak = move_toward(cloak, 1.0, delta)
		return Vector2.ZERO

	match mode:
		P.STALK:
			cloak = move_toward(cloak, 1.0, delta * 1.2)
			if mode_t <= 0.0 and dist < STRIKE_RANGE:
				mode = P.GLINT
				mode_t = GLINT_TIME
				return Vector2.ZERO
			# Circle toward the player's back.
			var behind := p.global_position + (-p.aim).rotated(0.6 * flank_side) * 220.0
			if not main.arena.contains(behind, 0.95):
				behind = p.global_position - to_p.normalized() * 220.0
			var to_b := behind - global_position
			if to_b.length() < 20.0:
				return Vector2.ZERO
			return to_b.normalized() * speed
		P.GLINT:
			cloak = move_toward(cloak, 0.55, delta * 4.0)
			if mode_t <= 0.0:
				mode = P.POUNCE
				mode_t = POUNCE_TIME
				pounce_dir = to_p.normalized()
				hit_done = false
				collision_mask = 1  # leap past other enemies
			return Vector2.ZERO
		P.POUNCE:
			cloak = 0.0
			if not hit_done and dist < radius + Player.RADIUS + 16.0:
				hit_done = true
				p.take_damage(18.0, pounce_dir * 500.0)
			if mode_t <= 0.0:
				_expose(EXPOSED_TIME)
			return pounce_dir * POUNCE_SPEED
		P.EXPOSED:
			cloak = 0.0
			if mode_t <= 0.0:
				mode = P.STALK
				mode_t = randf_range(2.5, 4.0)
				flank_side = -flank_side
			return -to_p.normalized() * speed * 0.25
	return Vector2.ZERO


func _expose(duration: float) -> void:
	mode = P.EXPOSED
	mode_t = duration
	collision_mask = BASE_MASK


func _on_hit() -> void:
	if mode == P.STALK:
		cloak = 0.0  # revealed; fades back in under a second


func _on_staggered() -> void:
	_expose(1.2)


func _draw_body(col: Color, jitter: Vector2) -> void:
	if col.a > 0.02:
		draw_shape(PackedVector2Array(SHAPE), col, jitter)
	if mode == P.GLINT and alive:
		var k := 1.0 - mode_t / GLINT_TIME
		var s := sin(clampf(k * 1.4, 0.0, 1.0) * PI) * 0.7 + 0.3
		var eye := Vector2(0, -32)
		var glint := Color(5.0, 4.4, 2.6)
		draw_line(eye - Vector2(46, 0) * s, eye + Vector2(46, 0) * s, glint, 3.0)
		draw_line(eye - Vector2(0, 30) * s, eye + Vector2(0, 30) * s, glint, 3.0)
		draw_line(eye - Vector2(12, 12) * s, eye + Vector2(12, 12) * s, glint, 2.0)
		draw_line(eye - Vector2(12, -12) * s, eye + Vector2(12, -12) * s, glint, 2.0)
		draw_circle(eye, 5.0, Color(6, 6, 6))


## Draws the body silhouette through the cloak shader.
class CloakView:
	extends Node2D

	var pts := PackedVector2Array()

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_colored_polygon(pts, Color.WHITE)
