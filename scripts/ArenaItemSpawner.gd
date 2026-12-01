extends Node2D
class_name ArenaItemSpawner

@export var spawn_position: Vector2 = Vector2(900.0, 244.0)
@export var spawn_interval_min: float = 6.5
@export var spawn_interval_max: float = 9.5
@export var max_concurrent_items: int = 2

var _drop_zones: Array[Dictionary] = []

var _timer: float = 4.5
var _warning_timer: float = 0.0
var _next_kind: ArenaItem.Kind = ArenaItem.Kind.ENERGY_CRYSTAL
var _next_pos: Vector2 = Vector2(900.0, 524.0)

func _ready() -> void:
	z_index = 18
	_build_drop_zones()

func _build_drop_zones() -> void:
	var ground_y: float = GameManager.get_stage_ground_y() - 32.0
	var meta: Dictionary = GameManager.get_stage_meta()
	var ground: Dictionary = meta["ground"] as Dictionary
	var g_pos: Vector2 = ground["pos"] as Vector2
	var g_sz: Vector2 = ground["size"] as Vector2
	var g_min_x: float = maxf(335.0, g_pos.x - g_sz.x * 0.5 + 140.0)
	var g_max_x: float = minf(1465.0, g_pos.x + g_sz.x * 0.5 - 140.0)
	_drop_zones = [
		{"min_x": g_min_x, "max_x": g_max_x, "y": ground_y, "weight": 0.44}
	]
	var plats: Array[Dictionary] = GameManager.get_stage_platforms()
	var weights: Array[float] = [0.20, 0.20, 0.16]
	for i in range(plats.size()):
		var p: Dictionary = plats[i]
		var cx: float = float(p["center_x"])
		var hw: float = maxf(60.0, float(p["half_w"]) - 42.0)
		var py: float = float(p["top"]) - 32.0
		var w: float = weights[i] if i < weights.size() else 0.16
		_drop_zones.append({
			"min_x": clampf(cx - hw, 120.0, 1680.0),
			"max_x": clampf(cx + hw, 120.0, 1680.0),
			"y": py,
			"weight": w
		})

func _process(delta: float) -> void:
	var active_items := get_tree().get_nodes_in_group("arena_items")
	if active_items.size() >= max_concurrent_items:
		_warning_timer = 0.0
		queue_redraw()
		return

	if _warning_timer > 0.0:
		_warning_timer -= delta
		if _warning_timer <= 0.0:
			_spawn_item()
		queue_redraw()
		return

	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(spawn_interval_min, spawn_interval_max)
		_next_kind = _roll_random_kind()
		_next_pos = _pick_random_drop_pos(active_items)
		_warning_timer = 0.95
		AudioManager.play_sfx("charge_1", -6.5, 1.25)
		queue_redraw()

func _roll_random_kind() -> ArenaItem.Kind:
	var roll: float = randf()
	if GameManager.selected_stage == "firefly_grove":
		# 萤火秘境：略微提升机动/拉扯道具（风铃花翼、疾风之靴、护盾、黑洞）权重，保持总强度期望一致
		if roll < 0.11:
			return ArenaItem.Kind.PLASMA_SABER
		elif roll < 0.21:
			return ArenaItem.Kind.HYPER_HAMMER
		elif roll < 0.32:
			return ArenaItem.Kind.PRISM_BLASTER
		elif roll < 0.46:
			return ArenaItem.Kind.SPEED_BOOTS
		elif roll < 0.58:
			return ArenaItem.Kind.WIND_BELL_WING
		elif roll < 0.70:
			return ArenaItem.Kind.AEGIS_SHIELD
		elif roll < 0.82:
			return ArenaItem.Kind.GRAVITY_VORTEX
		elif roll < 0.90:
			return ArenaItem.Kind.ENERGY_CRYSTAL
		elif roll < 0.95:
			return ArenaItem.Kind.HEAL_FRUIT
		else:
			return ArenaItem.Kind.TIME_BOMB
	else:
		if roll < 0.14:
			return ArenaItem.Kind.PLASMA_SABER
		elif roll < 0.27:
			return ArenaItem.Kind.HYPER_HAMMER
		elif roll < 0.40:
			return ArenaItem.Kind.PRISM_BLASTER
		elif roll < 0.50:
			return ArenaItem.Kind.SPEED_BOOTS
		elif roll < 0.58:
			return ArenaItem.Kind.WIND_BELL_WING
		elif roll < 0.68:
			return ArenaItem.Kind.AEGIS_SHIELD
		elif roll < 0.78:
			return ArenaItem.Kind.GRAVITY_VORTEX
		elif roll < 0.87:
			return ArenaItem.Kind.ENERGY_CRYSTAL
		elif roll < 0.94:
			return ArenaItem.Kind.HEAL_FRUIT
		else:
			return ArenaItem.Kind.TIME_BOMB

func _pick_random_drop_pos(existing: Array[Node]) -> Vector2:
	for _attempt in range(8):
		var z_roll: float = randf()
		var acc: float = 0.0
		var chosen: Dictionary = _drop_zones[0]
		for z in _drop_zones:
			acc += float(z["weight"])
			if z_roll <= acc:
				chosen = z
				break
		var cand := Vector2(randf_range(float(chosen["min_x"]), float(chosen["max_x"])), float(chosen["y"]))
		var too_close: bool = false
		for node in existing:
			if node is Node2D and (node as Node2D).global_position.distance_to(cand) < 230.0:
				too_close = true
				break
		if not too_close:
			return cand
	return Vector2(randf_range(380.0, 1420.0), float(_drop_zones[0]["y"]))

func _spawn_item() -> void:
	var item := ArenaItem.new()
	item.kind = _next_kind
	item.target_landing_pos = _next_pos
	item.global_position = Vector2(_next_pos.x, maxf(40.0, _next_pos.y - 240.0))
	get_parent().add_child(item)

func _draw() -> void:
	if _warning_timer <= 0.0:
		return
	var col := ArenaItem.get_kind_color(_next_kind)
	var t: float = 1.0 - (_warning_timer / 0.95)
	var beam_w: float = lerpf(44.0, 8.0, t)
	var alpha: float = sin(t * PI) * 0.58
	draw_rect(Rect2(_next_pos.x - beam_w * 0.5, 0.0, beam_w, _next_pos.y + 24.0), Color(col.r, col.g, col.b, alpha), true)
	draw_arc(_next_pos, lerpf(56.0, 14.0, t), 0.0, TAU, 28, Color(col.r, col.g, col.b, alpha * 1.45), 3.0, true)
	# 落点地面指示短线
	var pad_w: float = lerpf(46.0, 18.0, t)
	draw_line(Vector2(_next_pos.x - pad_w, _next_pos.y + 26.0), Vector2(_next_pos.x + pad_w, _next_pos.y + 26.0), Color(col.r, col.g, col.b, alpha * 1.5), 3.5, true)
