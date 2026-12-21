class_name Protector
extends Enemy
## Keeps away from you and halves damage to allies inside its aura
## (the aura check itself is Enemy.is_protected()). With no allies left
## it has nowhere to go, so it just runs.


func _configure() -> void:
	kind = Kind.PROTECTOR
	radius = 20.0
	max_hp = 60.0
	speed = 130.0
	parts_value = 3
	body_height = 60.0


func _think(_delta: float) -> Vector2:
	if main.player.dead:
		return Vector2.ZERO
	var to_p := to_player()
	if to_p.length() < 280.0:
		return -to_p.normalized() * speed
	var sum := Vector2.ZERO
	var n := 0
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.alive and e.kind != Kind.PROTECTOR:
			sum += e.global_position
			n += 1
	if n == 0:
		return Vector2.ZERO
	var target := sum / n
	if global_position.distance_to(target) < 90.0:
		return Vector2.ZERO
	return (target - global_position).normalized() * speed


func _draw_telegraph() -> void:
	if state == S.SPAWN:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
	draw_arc(Vector2.ZERO, PROTECT_AURA, 0, TAU, 64, Color(0.3, 1.6, 0.6, 0.3), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.kind != Kind.PROTECTOR and e.visibility() > 0.5 \
				and e.global_position.distance_to(global_position) < PROTECT_AURA:
			draw_line(Vector2(0, -60), e.global_position - global_position + Vector2(0, -e.body_height * 0.75),
					Color(0.4, 2.0, 0.8, 0.35), 2.0)


func _draw_body(col: Color, jitter: Vector2) -> void:
	draw_shape(PackedVector2Array([Vector2(0, -4), Vector2(18, -30), Vector2(0, -56), Vector2(-18, -30)]), col, jitter)
