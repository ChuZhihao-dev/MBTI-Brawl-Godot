extends Node2D

const MATCH_DURATION: float = 99.0
const GlowshroomBounceScript = preload("res://scripts/GlowshroomBounce.gd")

var p1: BaseFighter
var p2: BaseFighter
var p2_ai: FighterAI
var vfx: BattleVFX
var p1_spawn_pos := Vector2(580.0, 550.0)
var p2_spawn_pos := Vector2(1210.0, 550.0)
var match_time: float = MATCH_DURATION
var match_started: bool = false
var round_ending: bool = false
var match_ended: bool = false
var practice_mode: bool = false
var _practice_cooldowns := false
var _practice_combat := false
var _practice_behavior := 0
var _practice_position := 0
var _is_forest_stage := false
var _top_platform: StaticBody2D
var _top_plat_visual: Sprite2D
var _top_plat_base_y: float = 282.0
var _top_plat_visual_base: Vector2 = Vector2.ZERO
var _top_plat_shake: float = 0.0
var _top_plat_prev_riders: int = 0
var _stage_fx_time: float = 0.0
const PRACTICE_POSITIONS: Array[Vector2] = [Vector2(855.0, 945.0), Vector2(760.0, 1040.0), Vector2(1465.0, 1550.0)]

@onready var camera: Camera2D = $SmashCamera2D
@onready var hud: CanvasLayer = $HUD

func _ready() -> void:
	Engine.time_scale = 1.0
	practice_mode = GameManager.battle_mode == "practice"
	GameManager.is_pause_menu_open = false
	GameManager.hitstop_timer = 0.0
	GameManager.reset_match_state()
	get_tree().paused = false
	AudioManager.start_battle_bgm()

	var stage_meta: Dictionary = GameManager.get_stage_meta()
	_apply_stage_layout(stage_meta)

	# 动态光束与氛围粒子（天空光尘 / 森林萤火虫）
	var atmo := ArenaAtmosphereFX.new()
	atmo.name = "ArenaAtmosphereFX"
	atmo.theme = String(stage_meta.get("atmo_theme", "sky"))
	add_child(atmo)

	vfx = BattleVFX.new()
	vfx.name = "BattleVFX"
	add_child(vfx)

	# 2D HDR Bloom 后期辉光（阈值 1.05：背景和 UI 保持锐利，仅 HDR 特效发光）
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.9
	env.glow_strength = 1.15
	env.glow_bloom = 0.22
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	world_env.environment = env
	add_child(world_env)

	# 舞台左右弹跳机关（天空风柱 / 森林灵菇弹跳伞）
	var bouncer_type: String = String(stage_meta.get("bouncer_type", "wind"))
	var bouncers: Array = stage_meta.get("bouncers", []) as Array
	for i in range(bouncers.size()):
		var bpos: Vector2 = bouncers[i] as Vector2
		var bouncer: Node2D = GlowshroomBounceScript.new() if bouncer_type == "glowshroom" else WindGeyser.new()
		bouncer.name = ("Glowshroom" if bouncer_type == "glowshroom" else "WindGeyser") + ("Left" if i == 0 else "Right")
		bouncer.position = bpos
		add_child(bouncer)

	# 中央顶层悬浮台随机道具与定时炸弹刷新器
	if not practice_mode:
		var spawner := ArenaItemSpawner.new()
		spawner.name = "ArenaItemSpawner"
		spawner.spawn_position = Vector2(900.0, 244.0)
		add_child(spawner)

	var spawns: Array = stage_meta.get("spawns", [Vector2(580.0, 550.0), Vector2(1210.0, 550.0)]) as Array
	p1_spawn_pos = spawns[0] as Vector2
	p2_spawn_pos = spawns[1] as Vector2
	var old_p1 := get_node_or_null("P1")
	if old_p1:
		remove_child(old_p1)
		old_p1.queue_free()
	var old_p2 := get_node_or_null("P2")
	if old_p2:
		remove_child(old_p2)
		old_p2.queue_free()

	if practice_mode:
		p1_spawn_pos.x = PRACTICE_POSITIONS[0].x
		p2_spawn_pos.x = PRACTICE_POSITIONS[0].y
	p1 = _spawn_fighter(GameManager.selected_p1, 1, p1_spawn_pos)
	p2 = _spawn_fighter(GameManager.selected_p2, 2, p2_spawn_pos)

	if GameManager.battle_mode == "ai":
		_spawn_p2_ai(GameManager.ai_difficulty)

	if camera and camera.has_method("set_targets"):
		camera.set_targets(p1, p2)
	if hud and hud.has_method("bind_fighters"):
		hud.bind_fighters(p1, p2)
	if hud and hud.has_method("set_round_scores"):
		hud.set_round_scores(GameManager.p1_rounds, GameManager.p2_rounds)

	if practice_mode:
		_configure_practice_fighters()
		hud.practice_cooldowns_toggled.connect(_set_practice_cooldowns)
		hud.practice_combat_toggled.connect(_set_practice_combat)
		hud.practice_panel.reset_requested.connect(_reset_practice_positions)
		hud.practice_panel.behavior_changed.connect(_set_practice_behavior)
		hud.practice_panel.fighters_selected.connect(_replace_practice_fighters)
		match_started = true
	else:
		_play_round_intro()

func _apply_stage_layout(stage_meta: Dictionary) -> void:
	_is_forest_stage = String(stage_meta.get("atmo_theme", "sky")) == "forest"
	_top_platform = get_node_or_null("PlatformTop") as StaticBody2D
	var bg := get_node_or_null("Background") as TextureRect
	var bg_path: String = String(stage_meta.get("bg_path", ""))
	if bg and not bg_path.is_empty() and ResourceLoader.exists(bg_path):
		bg.texture = load(bg_path) as Texture2D

	var ground_data: Dictionary = stage_meta.get("ground", {}) as Dictionary
	if not ground_data.is_empty():
		_configure_static_body("MainGround", ground_data["pos"] as Vector2, ground_data["size"] as Vector2)

	for p in (stage_meta.get("platforms", []) as Array):
		var pd: Dictionary = p as Dictionary
		var node_name: String = String(pd["node"])
		var ppos: Vector2 = pd["pos"] as Vector2
		if node_name == "PlatformTop":
			_top_plat_base_y = ppos.y
		_configure_static_body(node_name, ppos, pd["size"] as Vector2)

	if _is_forest_stage and bg and bg.texture:
		_setup_forest_top_platform_visual(bg.texture)

func _setup_forest_top_platform_visual(stage_tex: Texture2D) -> void:
	# 裁切原图中央藤蔓石板吊台区域，作为纯视觉节点独立震颤（不移动碰撞体，避免人物跟着抖动）
	var tex_size := stage_tex.get_size()
	var scale_ratio: float = 1800.0 / maxf(1.0, tex_size.x)
	var region_rect := Rect2(726.0, 224.0, 462.0, 62.0)
	_top_plat_visual = Sprite2D.new()
	_top_plat_visual.name = "TopPlatformVisualFX"
	_top_plat_visual.texture = stage_tex
	_top_plat_visual.region_enabled = true
	_top_plat_visual.region_rect = region_rect
	_top_plat_visual.scale = Vector2(scale_ratio, scale_ratio)
	_top_plat_visual.z_index = 1
	var center_px := region_rect.position + region_rect.size * 0.5
	_top_plat_visual_base = center_px * scale_ratio
	_top_plat_visual.position = _top_plat_visual_base
	add_child(_top_plat_visual)

func _configure_static_body(node_name: String, body_pos: Vector2, body_size: Vector2) -> void:
	var body := get_node_or_null(node_name) as StaticBody2D
	if body == null:
		return
	body.position = body_pos
	var col := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is RectangleShape2D:
		var rect := (col.shape as RectangleShape2D).duplicate() as RectangleShape2D
		rect.size = body_size
		col.shape = rect

func _spawn_p2_ai(difficulty: String) -> void:
	p2_ai = FighterAI.new()
	p2_ai.name = "P2_AI"
	add_child(p2_ai)
	p2_ai.setup(p2, p1, difficulty)

func _configure_practice_fighters() -> void:
	for fighter in [p1, p2]:
		fighter.practice_full_energy = true
		fighter.ep = 100.0
	_set_practice_cooldowns(_practice_cooldowns)
	_refresh_practice_controller()

func _set_practice_cooldowns(enabled: bool) -> void:
	_practice_cooldowns = enabled
	p1.set_practice_skill_cooldowns(enabled)
	p2.set_practice_skill_cooldowns(enabled)

func _set_practice_combat(enabled: bool) -> void:
	_practice_combat = enabled
	_refresh_practice_controller()

func _set_practice_behavior(behavior: int) -> void:
	_practice_behavior = behavior
	_refresh_practice_controller()

func _remove_p2_ai() -> void:
	if is_instance_valid(p2_ai):
		p2_ai.set_physics_process(false)
		remove_child(p2_ai)
		p2_ai.queue_free()
	p2_ai = null

func _refresh_practice_controller() -> void:
	_remove_p2_ai()
	p2.is_ai_controlled = true
	p2.clear_practice_dummy_input()
	if _practice_combat or _practice_behavior > 0:
		_spawn_p2_ai("easy")
		p2_ai.practice_behavior = 0 if _practice_combat else _practice_behavior

func _clear_practice_projectiles() -> void:
	for node in get_children():
		if node is PaintBlobProjectile or node is PaintPuddleHazard or node is MysticOrbProjectile or node is SwordWaveProjectile:
			remove_child(node)
			node.queue_free()

func _reset_practice_positions(preset: int) -> void:
	if get_tree().paused:
		return
	_practice_position = clampi(preset, 0, PRACTICE_POSITIONS.size() - 1)
	p1_spawn_pos.x = PRACTICE_POSITIONS[_practice_position].x
	p2_spawn_pos.x = PRACTICE_POSITIONS[_practice_position].y
	_clear_practice_projectiles()
	p1.reset_for_new_round(p1_spawn_pos)
	p2.reset_for_new_round(p2_spawn_pos)
	_refresh_practice_controller()

func _replace_practice_fighters(first_id: String, second_id: String) -> void:
	if first_id == p1.fighter_id and second_id == p2.fighter_id:
		return
	_remove_p2_ai()
	_clear_practice_projectiles()
	for fighter in [p1, p2]:
		remove_child(fighter)
		fighter.queue_free()
	GameManager.selected_p1 = first_id
	GameManager.selected_p2 = second_id
	p1 = _spawn_fighter(first_id, 1, p1_spawn_pos)
	p2 = _spawn_fighter(second_id, 2, p2_spawn_pos)
	p1.reset_for_new_round(p1_spawn_pos)
	p2.reset_for_new_round(p2_spawn_pos)
	_configure_practice_fighters()
	camera.set_targets(p1, p2)
	hud.bind_fighters(p1, p2)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioManager.stop_bgm()

func _get_round_label() -> String:
	if GameManager.p1_rounds == GameManager.rounds_to_win - 1 and GameManager.p2_rounds == GameManager.rounds_to_win - 1:
		return "FINAL ROUND"
	return "ROUND %d" % GameManager.current_round

func _play_round_intro() -> void:
	match_started = false
	round_ending = false
	var is_match_point: bool = (GameManager.p1_rounds >= GameManager.rounds_to_win - 1) or (GameManager.p2_rounds >= GameManager.rounds_to_win - 1)
	AudioManager.set_bgm_intense(is_match_point)
	if p1:
		p1.battle_locked = true
	if p2:
		p2.battle_locked = true
	if hud and hud.has_method("play_round_intro"):
		hud.play_round_intro(func() -> void:
			match_started = true
			if is_instance_valid(p1) and not match_ended:
				p1.battle_locked = false
			if is_instance_valid(p2) and not match_ended:
				p2.battle_locked = false
		, _get_round_label())
	else:
		match_started = true
		if p1:
			p1.battle_locked = false
		if p2:
			p2.battle_locked = false

func _spawn_fighter(fid: String, player_idx: int, spawn_pos: Vector2) -> BaseFighter:
	var scene: PackedScene = GameManager.get_fighter_scene(fid)
	var fighter: BaseFighter = scene.instantiate() as BaseFighter
	fighter.name = "P1" if player_idx == 1 else "P2"
	fighter.player_index = player_idx
	fighter.position = spawn_pos

	var meta: Dictionary = GameManager.get_fighter_meta(fid)
	fighter.fighter_id = fid
	fighter.fighter_name = String(meta["name"])
	fighter.theme_color = Color(String(meta["color"]))
	fighter.max_hp = int(meta["hp"])
	fighter.hp = fighter.max_hp
	fighter.move_speed = float(meta["speed"])
	fighter.jump_force = float(meta["jump"])

	add_child(fighter)
	fighter.load_fighter_sprites(fid)
	fighter.ko_triggered.connect(_on_fighter_ko)
	return fighter

func _physics_process(delta: float) -> void:
	if not _is_forest_stage or _top_platform == null:
		return
	_stage_fx_time += delta
	var riders: int = 0
	var top_surface_y: float = _top_plat_base_y - 8.0
	for f in [p1, p2]:
		if not is_instance_valid(f) or f.is_ko:
			continue
		if f.is_on_floor() and absf(f.global_position.x - _top_platform.position.x) <= 212.0 and absf(f.global_position.y - top_surface_y) <= 18.0:
			riders += 1

	# 碰撞体位置保持稳定，仅驱动吊台视觉节点产生受重微沉与震颤
	if riders > _top_plat_prev_riders:
		_top_plat_shake = 1.0
	elif riders >= 2:
		_top_plat_shake = maxf(_top_plat_shake, 0.55)
	_top_plat_prev_riders = riders

	_top_plat_shake = maxf(0.0, _top_plat_shake - delta * 2.8)
	if _top_plat_visual:
		var static_dip: float = 0.0 if riders == 0 else (3.5 if riders >= 2 else 2.0)
		var jitter_x: float = sin(_stage_fx_time * 42.0) * 1.8 * _top_plat_shake
		var jitter_y: float = absf(sin(_stage_fx_time * 28.0)) * 2.2 * _top_plat_shake
		_top_plat_visual.position = _top_plat_visual_base + Vector2(jitter_x, static_dip + jitter_y)

	var atmo := get_node_or_null("ArenaAtmosphereFX")
	if atmo and atmo.has_method("set_top_platform_agitated"):
		atmo.call("set_top_platform_agitated", riders > 0 and _top_plat_shake > 0.15)

func _process(delta: float) -> void:
	if practice_mode or match_ended or round_ending or not match_started:
		return
	match_time = maxf(0.0, match_time - delta)
	if hud and hud.has_method("set_timer_value"):
		hud.set_timer_value(int(ceil(match_time)))
	if match_time <= 0.0:
		_finish_by_timeout()

func _on_fighter_ko(loser: BaseFighter, _killer: BaseFighter, by_ultimate: bool) -> void:
	if practice_mode:
		_respawn_practice_fighter.call_deferred(loser)
		return
	if match_ended or round_ending:
		return
	var winner: BaseFighter = p2 if loser == p1 else p1
	_finish_round(winner, "ULTIMATE FINISH!" if by_ultimate else "K.O.!", by_ultimate)

func _respawn_practice_fighter(fighter: BaseFighter) -> void:
	if is_instance_valid(fighter) and fighter.is_inside_tree() and fighter.is_ko:
		var spawn_pos := p1_spawn_pos if fighter == p1 else p2_spawn_pos
		fighter.reset_for_new_round(spawn_pos)

func _finish_by_timeout() -> void:
	if match_ended or round_ending:
		return
	AudioManager.play_sfx("ko", -2.0)
	var p1_ratio: float = float(p1.hp) / maxf(1.0, float(p1.max_hp)) if p1 else 0.0
	var p2_ratio: float = float(p2.hp) / maxf(1.0, float(p2.max_hp)) if p2 else 0.0
	var winner: BaseFighter = null
	if p1_ratio > p2_ratio:
		winner = p1
	elif p2_ratio > p1_ratio:
		winner = p2
	_finish_round(winner, "TIME UP!", false)

func _finish_round(winner: BaseFighter, reason: String, by_ultimate: bool) -> void:
	round_ending = true
	match_started = false
	if p1:
		p1.battle_locked = true
	if p2:
		p2.battle_locked = true

	if winner == p1:
		GameManager.p1_rounds += 1
	elif winner == p2:
		GameManager.p2_rounds += 1
	if hud and hud.has_method("set_round_scores"):
		hud.set_round_scores(GameManager.p1_rounds, GameManager.p2_rounds)

	var series_done: bool = (GameManager.p1_rounds >= GameManager.rounds_to_win) or (GameManager.p2_rounds >= GameManager.rounds_to_win)
	if series_done:
		match_ended = true
		AudioManager.stop_bgm()
		if reason != "TIME UP!":
			var loser: BaseFighter = p2 if winner == p1 else p1
			var focus_pos: Vector2 = (loser.global_position + Vector2(0.0, -56.0)) if is_instance_valid(loser) else Vector2(900.0, 480.0)
			Engine.time_scale = 0.18
			if camera and camera.has_method("trigger_ko_focus"):
				camera.trigger_ko_focus(focus_pos, 0.52, 1.34)
			if vfx and vfx.has_method("play_dramatic_ko_fx"):
				vfx.play_dramatic_ko_fx(0.52, winner.theme_color if is_instance_valid(winner) else Color("#facc15"))
			var t_restore := get_tree().create_timer(0.46, true, false, true)
			t_restore.timeout.connect(func() -> void:
				Engine.time_scale = 1.0
			)
		if by_ultimate and winner and winner.fighter_id == "enfj" and vfx:
			var t1 := get_tree().create_timer(0.80, true, false, true)
			t1.timeout.connect(func() -> void:
				Engine.time_scale = 1.0
				if is_instance_valid(vfx):
					vfx.play_empathy_finisher(winner.fighter_name, func() -> void:
						if is_instance_valid(hud) and hud.has_method("show_ko_overlay"):
							hud.show_ko_overlay(winner, "ULTIMATE FINISH!")
					)
			)
		else:
			var t2 := get_tree().create_timer(1.25, true, false, true)
			t2.timeout.connect(func() -> void:
				Engine.time_scale = 1.0
				if is_instance_valid(hud) and hud.has_method("show_ko_overlay"):
					hud.show_ko_overlay(winner, reason)
			)
	else:
		# BO3 下一回合准备：保留 30% EP 继承，重置血量、护盾、位置与场上道具
		var banner_text: String = ("%s 拿下本局!" % winner.fighter_name) if winner else "本局平手!"
		if hud and hud.has_method("show_round_banner"):
			hud.show_round_banner(banner_text, winner.theme_color if winner else Color("#38bdf8"))
		var t_next := get_tree().create_timer(1.75)
		t_next.timeout.connect(func() -> void:
			if match_ended or not is_instance_valid(self):
				return
			for item in get_tree().get_nodes_in_group("arena_items"):
				if is_instance_valid(item):
					item.queue_free()
			for proj in get_tree().get_nodes_in_group("projectiles"):
				if is_instance_valid(proj):
					proj.queue_free()
			for cons in get_tree().get_nodes_in_group("infj_constructs"):
				if is_instance_valid(cons):
					cons.queue_free()
			GameManager.current_round += 1
			match_time = MATCH_DURATION
			if hud and hud.has_method("set_timer_value"):
				hud.set_timer_value(int(MATCH_DURATION))
			if is_instance_valid(p1):
				p1.reset_for_new_round(p1_spawn_pos, 0.3)
			if is_instance_valid(p2):
				p2.reset_for_new_round(p2_spawn_pos, 0.3)
			_play_round_intro()
		)
