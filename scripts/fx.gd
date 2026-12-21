class_name Fx
extends Node2D
## Throwaway visual effects: damage numbers, rings, particle bursts, spawn markers.

enum { TEXT, RING, BURST, MARKER }

var kind := TEXT
var life := 0.6
var max_life := 0.6
var color := Color.WHITE
var label := ""
var radius := 40.0
var particles: Array = []  # each: [position, velocity]


static func _make(parent: Node, pos: Vector2, k: int, col: Color, dur: float) -> Fx:
	var f := Fx.new()
	f.kind = k
	f.position = pos
	f.color = col
	f.life = dur
	f.max_life = dur
	parent.add_child(f)
	return f


static func text(parent: Node, pos: Vector2, txt: String, col: Color) -> void:
	var f := _make(parent, pos, TEXT, col, 0.7)
	f.label = txt
	f.z_index = 50
	f.position.x += randf_range(-10, 10)


static func ring(parent: Node, pos: Vector2, r: float, col: Color, dur := 0.35) -> void:
	var f := _make(parent, pos, RING, col, dur)
	f.radius = r
	f.z_index = -5


static func burst(parent: Node, pos: Vector2, col: Color, n := 10) -> void:
	var f := _make(parent, pos, BURST, col, 0.5)
	f.z_index = 20
	for i in n:
		f.particles.append([Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(120, 420)])


static func marker(parent: Node, pos: Vector2, col: Color, dur: float) -> void:
	var f := _make(parent, pos, MARKER, col, dur)
	f.z_index = -5


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if kind == TEXT:
		position.y -= 50.0 * delta
	elif kind == BURST:
		for p in particles:
			p[0] += p[1] * delta
			p[1] *= 0.9
	queue_redraw()


func _draw() -> void:
	var k := life / max_life  # 1 -> 0
	match kind:
		TEXT:
			draw_string(ThemeDB.fallback_font, Vector2(-90, 0), label, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(color, k))
		RING:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
			draw_arc(Vector2.ZERO, radius * (1.2 - 0.4 * k), 0, TAU, 48, Color(color, k), 5.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		BURST:
			for p in particles:
				draw_circle(p[0], 1.0 + 3.0 * k, Color(color, k))
		MARKER:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
			draw_circle(Vector2.ZERO, 30.0, Color(color, 0.15))
			draw_arc(Vector2.ZERO, 10.0 + 30.0 * k, 0, TAU, 32, Color(color, 0.9), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
