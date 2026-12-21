class_name Main
extends Node2D
## Builds the arena, spawns the player, and runs the wave loop.
## Everything is drawn in code with shapes, so there are no art files yet.

const ARENA_W := 1100.0  # half-width of the diamond arena
const ARENA_H := 550.0   # half-height (2:1 = classic isometric ratio)
const INTERMISSION := 4.0

# Each wave: how many of each enemy kind to spawn.
const G := Enemy.Kind.GRUNT
const B := Enemy.Kind.BRUTE
const PR := Enemy.Kind.PROTECTOR
const OF := Enemy.Kind.OFFICER
const PW := Enemy.Kind.PROWLER
var waves: Array[Dictionary] = [
	{G: 4},
	{G: 7},
	{PR: 1, G: 6},
	{OF: 1, G: 3},            # Officer calls in more Grunts until he dies
	{PW: 2, G: 4},
	{B: 1, G: 5, PR: 1},
	{OF: 1, PW: 1, B: 1, PR: 1, G: 4},
]

var world: Node2D
var arena: Arena
var player: Player
var camera: Camera2D
var hud: Hud

var wave := 0
var state := "intermission"  # intermission | fighting | clear | dead
var state_timer := INTERMISSION
var pending_spawns := 0
var parts := 0
var kills := 0
var shake := 0.0


func _ready() -> void:
	randomize()
	Engine.time_scale = 1.0
	_setup_input()
	_setup_environment()

	arena = Arena.new()
	arena.half_w = ARENA_W
	arena.half_h = ARENA_H
	add_child(arena)

	world = Node2D.new()
	world.y_sort_enabled = true  # things lower on screen draw in front
	add_child(world)

	for p in arena.pillars:
		var view := Arena.PillarView.new()
		view.position = p
		world.add_child(view)

	player = Player.new()
	player.main = self
	player.position = Vector2(0, 160)
	world.add_child(player)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)

	# Testing flags, passed after "--":  --wave=5  starts at wave 5,  --god  can't die.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wave="):
			wave = clampi(int(arg.trim_prefix("--wave=")) - 1, 0, waves.size() - 1)
		elif arg == "--god":
			player.god_mode = true

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)


func _process(delta: float) -> void:
	match state:
		"intermission":
			state_timer -= delta
			if state_timer <= 0.0:
				_start_wave()
		"fighting":
			if pending_spawns == 0 and get_tree().get_nodes_in_group("enemies").is_empty():
				player.in_combat = false
				if wave >= waves.size():
					state = "clear"
				else:
					state = "intermission"
					state_timer = INTERMISSION

	if Input.is_action_just_pressed("restart"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()

	shake = move_toward(shake, 0.0, 40.0 * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake


func _start_wave() -> void:
	var def: Dictionary = waves[wave]
	wave += 1
	state = "fighting"
	player.in_combat = true
	var i := 0
	for kind: int in def:
		for n in int(def[kind]):
			summon(kind, _spawn_point(), 0.9 + i * 0.12)
			i += 1


## Spawn an enemy after a short warning marker. Used by waves and by Officers.
## Summoned reinforcements give no parts, so an Officer can't be farmed.
func summon(kind: int, pos: Vector2, delay: float, gives_parts := true) -> void:
	if not arena.contains(pos, 0.95) or arena.hits_pillar(pos, 30.0):
		pos = pos.move_toward(Vector2.ZERO, 150.0)
	pending_spawns += 1
	Fx.marker(world, pos, Enemy.color_for(kind), delay)
	get_tree().create_timer(delay, false).timeout.connect(_spawn_enemy.bind(kind, pos, gives_parts))


func _spawn_enemy(kind: int, pos: Vector2, gives_parts: bool) -> void:
	pending_spawns -= 1
	var e := make_enemy(kind)
	e.setup(self)
	if not gives_parts:
		e.parts_value = 0
	e.position = pos
	world.add_child(e)


func make_enemy(kind: int) -> Enemy:
	match kind:
		Enemy.Kind.BRUTE:
			return Brute.new()
		Enemy.Kind.PROTECTOR:
			return Protector.new()
		Enemy.Kind.OFFICER:
			return Officer.new()
		Enemy.Kind.PROWLER:
			return Prowler.new()
	return Grunt.new()


func _spawn_point() -> Vector2:
	for i in 40:
		var p := Vector2(randf_range(-ARENA_W, ARENA_W), randf_range(-ARENA_H, ARENA_H)) * 0.85
		if arena.contains(p, 0.85) and not arena.hits_pillar(p, 50.0) \
				and p.distance_to(player.global_position) > 380.0:
			return p
	return Vector2(0, -ARENA_H * 0.6)


func on_enemy_killed(e: Enemy) -> void:
	kills += 1
	parts += e.parts_value


func on_player_died() -> void:
	state = "dead"
	player.in_combat = false
	add_shake(16.0)


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


## Freeze the game for a split second so big hits feel heavy.
func hitstop(duration: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _setup_environment() -> void:
	RenderingServer.set_default_clear_color(Color(0.02, 0.015, 0.05))
	# Colors brighter than 1.0 glow, which gives the neon look for free.
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _setup_input() -> void:
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("attack", [KEY_J], [MOUSE_BUTTON_LEFT])
	_bind("throw", [KEY_K], [MOUSE_BUTTON_RIGHT])
	_bind("slide", [KEY_SPACE, KEY_SHIFT])
	_bind("overclock", [KEY_Q])
	_bind("restart", [KEY_R])


func _bind(action: String, keys: Array, buttons: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var mb := InputEventMouseButton.new()
		mb.button_index = b
		InputMap.action_add_event(action, mb)
