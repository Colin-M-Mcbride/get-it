class_name Baseball
extends Node2D
## The Batter's secondary. Travels in a straight line, hits the first enemy
## (or several in a row when fully charged).

const LIFT := Vector2(0, -22)  # drawn at chest height, collides at the floor
const PIERCE_MAX := 3          # a piercing ball stops after this many enemies
const PIERCE_FALLOFF := 0.65   # damage and knockback multiplier per enemy passed

var main: Main
var dir := Vector2.RIGHT
var speed := 900.0
var damage := 12.0
var pierce := false
var life := 1.2
var already_hit: Array = []


func _physics_process(delta: float) -> void:
	position += dir * speed * delta
	life -= delta
	if life <= 0.0 or not main.arena.contains(position) or main.arena.hits_pillar(position, 6.0):
		Fx.burst(main.world, position + LIFT, Color(2.5, 2.5, 2.2), 6)
		queue_free()
		return
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not e.alive or e in already_hit:
			continue
		if e.global_position.distance_to(global_position) < e.radius + 8.0:
			# Each enemy it passes through weakens it; only the first is staggered.
			var falloff := pow(PIERCE_FALLOFF, already_hit.size())
			var first := already_hit.is_empty()
			already_hit.append(e)
			e.take_damage(damage * falloff, dir * (450.0 if pierce else 260.0) * falloff, pierce and first)
			main.add_shake(3.0)
			if not pierce or already_hit.size() >= PIERCE_MAX:
				Fx.burst(main.world, position + LIFT, Color(2.5, 2.5, 2.2), 6)
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var col := Color(3.0, 2.6, 0.6) if pierce else Color(2.5, 2.5, 2.2)
	draw_line(LIFT - dir * 34.0, LIFT, Color(col, 0.4), 3.0)
	draw_circle(LIFT, 6.0, col)
