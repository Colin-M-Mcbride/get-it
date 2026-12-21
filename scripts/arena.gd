class_name Arena
extends StaticBody2D
## A diamond-shaped isometric arena floor, its walls, and four pillars.

const PILLAR_R := 36.0
const WALL_H := 70.0

var half_w := 1100.0
var half_h := 550.0
var pillars: Array[Vector2] = []


func _ready() -> void:
	z_index = -10
	collision_layer = 1
	collision_mask = 0
	pillars = [
		Vector2(-half_w * 0.42, 0), Vector2(half_w * 0.42, 0),
		Vector2(0, -half_h * 0.42), Vector2(0, half_h * 0.42),
	]
	var c := corners()
	for i in 4:
		var seg := SegmentShape2D.new()
		seg.a = c[i]
		seg.b = c[(i + 1) % 4]
		var cs := CollisionShape2D.new()
		cs.shape = seg
		add_child(cs)
	for p in pillars:
		var circ := CircleShape2D.new()
		circ.radius = PILLAR_R
		var cs := CollisionShape2D.new()
		cs.shape = circ
		cs.position = p
		add_child(cs)


func corners() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0, -half_h), Vector2(half_w, 0), Vector2(0, half_h), Vector2(-half_w, 0),
	])


func contains(p: Vector2, scale_by := 1.0) -> bool:
	return absf(p.x) / (half_w * scale_by) + absf(p.y) / (half_h * scale_by) <= 1.0


func hits_pillar(p: Vector2, extra := 0.0) -> bool:
	for q in pillars:
		if p.distance_to(q) < PILLAR_R + extra:
			return true
	return false


func _draw() -> void:
	var c := corners()
	var up := Vector2(0, -WALL_H)
	var neon := Color(2.2, 0.35, 1.6)

	# Back walls (top-left and top-right edges) for a sense of depth.
	for pair in [[c[3], c[0]], [c[0], c[1]]]:
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		draw_colored_polygon(PackedVector2Array([a, b, b + up, a + up]), Color(0.07, 0.05, 0.13))
		draw_line(a + up, b + up, Color(0.3, 1.4, 2.2), 3.0)

	draw_colored_polygon(c, Color(0.05, 0.04, 0.10))

	# Isometric grid.
	var n := 14
	var top := c[0]
	var ur := c[1] - c[0]
	var ul := c[3] - c[0]
	for i in range(1, n):
		var f := float(i) / n
		draw_line(top + ur * f, top + ur * f + ul, Color(0.15, 0.5, 0.9, 0.16), 1.5)
		draw_line(top + ul * f, top + ul * f + ur, Color(0.15, 0.5, 0.9, 0.16), 1.5)

	# Centre emblem, squashed to sit flat on the iso floor.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
	draw_arc(Vector2.ZERO, 140, 0, TAU, 64, Color(0.3, 1.2, 2.0, 0.5), 3.0)
	draw_arc(Vector2.ZERO, 110, 0, TAU, 64, Color(0.3, 1.2, 2.0, 0.25), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var border := PackedVector2Array(c)
	border.append(c[0])
	draw_polyline(border, neon, 4.0)


## A pillar drawn as an isometric block. It lives in the y-sorted world
## so the player can walk behind it.
class PillarView:
	extends Node2D

	const H := 110.0

	func _draw() -> void:
		var r := Arena.PILLAR_R + 6.0
		var l := Vector2(-r, 0)
		var f := Vector2(0, r * 0.5)
		var rt := Vector2(r, 0)
		var bk := Vector2(0, -r * 0.5)
		var up := Vector2(0, -H)
		draw_colored_polygon(PackedVector2Array([l, f, f + up, l + up]), Color(0.08, 0.06, 0.16))
		draw_colored_polygon(PackedVector2Array([f, rt, rt + up, f + up]), Color(0.12, 0.09, 0.22))
		draw_colored_polygon(PackedVector2Array([l + up, f + up, rt + up, bk + up]), Color(0.18, 0.14, 0.32))
		var edge := Color(0.3, 1.6, 2.4)
		draw_polyline(PackedVector2Array([l + up, f + up, rt + up, bk + up, l + up]), edge, 2.5)
		draw_line(f, f + up, edge, 2.0)
		draw_line(f + up * 0.35, rt + up * 0.35, Color(2.4, 0.4, 1.8), 3.0)
		draw_line(l + up * 0.35, f + up * 0.35, Color(2.4, 0.4, 1.8), 3.0)
