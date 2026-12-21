class_name Hud
extends Control
## All HUD drawing: health, Overclock, baseballs, slide, combo, wave info.

var main: Main


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _bar(pos: Vector2, sz: Vector2, frac: float, col: Color, label: String) -> void:
	draw_rect(Rect2(pos, sz), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(pos, Vector2(sz.x * clampf(frac, 0, 1), sz.y)), col)
	draw_rect(Rect2(pos, sz), Color(1, 1, 1, 0.25), false, 1.0)
	draw_string(ThemeDB.fallback_font, pos + Vector2(6, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.9, 1.0))


func _center_text(y: float, txt: String, font_size: int, col: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, col)


func _draw() -> void:
	if main == null or main.player == null:
		return
	var p := main.player
	var f := ThemeDB.fallback_font
	var bottom := size.y

	_bar(Vector2(30, bottom - 92), Vector2(320, 18), p.hp / Player.MAX_HP, Color(1.6, 0.25, 0.45), "HP  %d" % ceili(p.hp))
	if p.is_overclocked():
		_bar(Vector2(30, bottom - 46), Vector2(320, 12), p.overclock_time / Player.OC_TIME, Color(0.6, 2.6, 3.0), "OVERCLOCKED")
	else:
		var oc_label := "OVERCLOCK  READY [Q]" if p.overclock >= 100.0 else "OVERCLOCK"
		_bar(Vector2(30, bottom - 46), Vector2(320, 12), p.overclock / 100.0, Color(0.3, 1.4, 1.7), oc_label)

	# Baseballs, with the next one recharging as a ring.
	var bx := 400.0
	var by := bottom - 70.0
	draw_string(f, Vector2(bx - 12, by - 22), "BALLS [RMB]", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.9))
	for i in Player.BALL_MAX:
		var c := Vector2(bx + i * 30.0, by)
		if i < p.balls:
			draw_circle(c, 10, Color(2.4, 2.4, 2.0))
		else:
			draw_circle(c, 10, Color(0.15, 0.15, 0.2))
			if i == p.balls:
				var k := 1.0 - p.ball_timer / Player.BALL_RECHARGE
				draw_arc(c, 10, -PI / 2, -PI / 2 + TAU * k, 24, Color(2.0, 2.0, 1.6), 2.5)

	# Slide cooldown
	var sx := 520.0
	draw_string(f, Vector2(sx - 4, by - 22), "SLIDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.9))
	var slide_ready := p.slide_cd <= 0.0
	draw_circle(Vector2(sx + 18, by), 12, Color(0.2, 1.6, 2.0) if slide_ready else Color(0.15, 0.15, 0.2))
	if not slide_ready:
		draw_arc(Vector2(sx + 18, by), 12, -PI / 2, -PI / 2 + TAU * (1.0 - p.slide_cd / Player.SLIDE_COOLDOWN), 24, Color(0.2, 1.6, 2.0), 2.5)

	# Combo pips
	var cx := 600.0
	draw_string(f, Vector2(cx - 4, by - 22), "COMBO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.9))
	for i in Player.SWINGS.size():
		var lit := i < p.combo_step
		draw_rect(Rect2(cx + i * 20.0, by - 7, 14, 14), Color(2.4, 0.5, 1.8) if lit else Color(0.15, 0.15, 0.2))

	# Top bar: wave and parts
	draw_string(f, Vector2(30, 44), "WAVE %d / %d" % [main.wave, main.waves.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(size.x - 330, 44), "PARTS  %d" % main.parts, HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Color(0.5, 2.0, 2.4))
	draw_string(f, Vector2(size.x - 630, bottom - 24),
			"WASD move   LMB swing   RMB hold/release throw   SPACE slide   Q overclock   R restart",
			HORIZONTAL_ALIGNMENT_RIGHT, 600, 13, Color(0.6, 0.6, 0.75))

	match main.state:
		"intermission":
			if main.wave == 0:
				_center_text(size.y * 0.3, "GET IT?", 64, Color(2.4, 0.5, 1.8))
			_center_text(size.y * 0.3 + 50, "WAVE %d INCOMING  %.1f" % [main.wave + 1, maxf(main.state_timer, 0)], 26, Color(0.9, 0.9, 1.0))
		"clear":
			_center_text(size.y * 0.35, "ARENA CLEAR", 56, Color(0.5, 2.2, 2.6))
			_center_text(size.y * 0.35 + 46, "%d kills   %d parts recovered   [R] run it back" % [main.kills, main.parts], 22, Color(0.9, 0.9, 1.0))
		"dead":
			_center_text(size.y * 0.35, "Your soul has been temporarily revoked.", 40, Color(2.4, 0.4, 0.6))
			_center_text(size.y * 0.35 + 40, "We apologize for the inconvenience.   [R] retry", 22, Color(0.9, 0.9, 1.0))
