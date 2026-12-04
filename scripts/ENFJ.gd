extends BaseFighter
class_name ENFJFighter

const LIGHT_STATES: Array[String] = ["light_1", "light_2", "light_3", "light_4", "light_5"]
const HEAVY_STATES: Array[String] = ["heavy_1", "heavy_2", "heavy_3"]
const HEAVY_CALLOUTS: Array[String] = ["耀光劈斩!", "破晓横扫!", "正气重击!"]
const FORWARD_U := "forward_U"
const DOWN_U := "down_U"
const DIRECTIONAL_U_COOLDOWN := 5.5
const FORWARD_U_HEIGHT := 260.0
const FORWARD_U_WIDTH := 76.0
const DIRECTIONAL_U_ASSETS := "res://assets/fighters/enfj/newframes/"
const FORWARD_U_FOOT_OFFSET := 153.0 # Sole baseline relative to the center of one atlas cell.
const DOWN_U_FOOT_OFFSET := 114.0
const FORWARD_U_TICKS_PER_FRAME := 3
const FORWARD_U_PULSE_TICKS := 30
const FORWARD_U_HOLD_TICKS := 4 * FORWARD_U_PULSE_TICKS
const FORWARD_U_BEAM_FADE_TICKS := 24
const FORWARD_U_FEATHER_TICKS := 48
const DOWN_U_SWORD_CENTERS := [Vector2(97, 267), Vector2(91, 267), Vector2(88, 266)]
const DOWN_U_TRAVEL_TICKS := 4
const DOWN_U_HOLD_TICKS := 60
const DOWN_U_ARC_END_TICKS := 12
const DOWN_U_FADE_TICKS := 48

@export_range(120.0, 160.0, 1.0, "suffix:px") var forward_u_offset_x := 140.0

var forward_u_cd := 0.0
var down_u_cd := 0.0
var _directional_u_frame := 0
var _directional_u_buffer := 0.0
var _down_u_chord_buffer := 0.0
var _buffered_directional_u := ""
var _directional_u_facing := 1
var _forward_u_anchor := Vector2.ZERO
var _forward_u_facing := 1
var _forward_u_tick := 0
var _forward_u_column_tick := 0
var _forward_u_column_fx: Array[Sprite2D] = []
var _down_u_shield: Sprite2D
var _down_u_arc: Sprite2D
var _down_u_fade: Sprite2D
var _down_u_start := Vector2.ZERO
var _down_u_stop := Vector2.ZERO
var _down_u_facing := 1
var _down_u_tick := 0
var _down_u_arc_tick := 0
var _down_u_contacts: Dictionary = {}
var _forward_u_fx_textures: Array[Texture2D] = []
var _down_u_fx_textures: Array[Texture2D] = []
var _directional_u_additive: CanvasItemMaterial

var aura_buff_timer: float = 0.0
var _aura_pulse: float = 0.0
var _last_heavy_idx: int = -1
var _combo_count: int = 0
var _combo_reset_timer: float = 0.0

# 延迟发射与重击挥砍帧同步队列
var _pending_waves: Array[Dictionary] = []
var _aura_sprite: Sprite2D

func _ready() -> void:
	fighter_id = "enfj"
	fighter_name = "ENFJ"
	theme_color = Color("#059669")
	super._ready()
	_setup_aura_sprite()
	_directional_u_additive = CanvasItemMaterial.new()
	_directional_u_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for sheet in ["forward_u_vfx_pillar.png", "forward_u_vfx_shards.png", "forward_u_vfx_feathers.png"]:
		_forward_u_fx_textures.append(load(DIRECTIONAL_U_ASSETS + sheet) as Texture2D)
	for sheet in ["down_u_vfx_shield.png", "down_u_vfx_arc.png", "down_u_vfx_fade.png"]:
		_down_u_fx_textures.append(load(DIRECTIONAL_U_ASSETS + sheet) as Texture2D)

func _make_directional_u_fx(texture: Texture2D, columns: int, depth: int) -> Sprite2D:
	var effect := Sprite2D.new()
	effect.texture = texture
	effect.hframes = columns
	effect.z_as_relative = false
	effect.z_index = depth
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	effect.material = _directional_u_additive
	effect.hide()
	add_child(effect)
	return effect

func _spawn_forward_u_fx() -> void:
	for i in range(_forward_u_fx_textures.size()):
		var effect := _make_directional_u_fx(_forward_u_fx_textures[i], 4, 2 if i == 2 else 0)
		effect.top_level = true
		if effect.texture:
			var ratio := FORWARD_U_HEIGHT / effect.texture.get_height()
			effect.scale = Vector2.ONE * ratio
		effect.global_position = _forward_u_anchor - Vector2(0.0, FORWARD_U_HEIGHT * 0.5)
		effect.visible = i < 2
		_forward_u_column_fx.append(effect)

func _process_directional_action(delta: float, input: Dictionary) -> bool:
	var next_frame := _next_directional_u_frame()
	if _directional_u_frame == 12 and next_frame > 12:
		_end_directional_u()
	_directional_u_buffer = maxf(0.0, _directional_u_buffer - delta)
	_down_u_chord_buffer = maxf(0.0, _down_u_chord_buffer - delta)
	var forward_pressed := float(input["horiz"]) * facing > 0.0
	var down_pressed := bool(input["guard_held"])
	var skill_pressed := bool(input["skill1_just"])
	var up_pressed := bool(input["up_held"])
	if skill_pressed and not (down_pressed or forward_pressed or up_pressed) and charging_slot == "" and _directional_u_frame == 0:
		_down_u_chord_buffer = COMBAT_INPUT_BUFFER
	var down_after_u := (down_pressed and not _was_guard_held and bool(input["skill1_held"])
		and not is_zero_approx(_down_u_chord_buffer) and is_zero_approx(down_u_cd)
		and (charging_slot == "" or (charging_slot == "skill1" and charge_dir == "neutral")))
	if not up_pressed and ((skill_pressed and (down_pressed or forward_pressed)) or down_after_u):
		input["skill1_just"] = false
		_combat_buffer.erase("skill1_just")
		skill1_buffer_timer = 0.0
		_down_u_chord_buffer = 0.0
		if down_after_u and charging_slot == "skill1":
			charging_slot = ""
			_charge_particles.clear()
		if charging_slot == "" and _directional_u_frame == 0:
			_directional_u_buffer = COMBAT_INPUT_BUFFER
			_buffered_directional_u = DOWN_U if down_pressed else FORWARD_U

	if _directional_u_frame > 0:
		_was_guard_held = down_pressed
		if action_anim_state == FORWARD_U:
			_forward_u_tick += 1
		else:
			_down_u_tick += 1
		_tick_directional_u(next_frame)
		return true

	if is_zero_approx(_directional_u_buffer) or not is_on_floor() or charging_slot != "":
		return false
	var cooldown := down_u_cd if _buffered_directional_u == DOWN_U else forward_u_cd
	if not is_zero_approx(cooldown):
		return false
	if dash_timer > 0.0 or hitstun_timer > 0.0 or shield_broken_timer > 0.0 or not is_zero_approx(action_anim_timer):
		return false
	if not _sheet_textures.has(_buffered_directional_u):
		return false
	_was_guard_held = down_pressed
	_start_directional_u(_buffered_directional_u)
	return true

func _start_directional_u(move: String) -> void:
	_directional_u_buffer = 0.0
	_directional_u_facing = facing
	var cooldown := 0.0 if practice_skip_skill_cooldowns else DIRECTIONAL_U_COOLDOWN
	if move == DOWN_U:
		down_u_cd = cooldown
		_down_u_tick = 0
	else:
		_clear_forward_u_column()
		_forward_u_tick = 0
		forward_u_cd = cooldown
	guarding = false
	parry_window_timer = 0.0
	can_cancel_attack = false
	can_hit_cancel = false
	jump_buffer_timer = 0.0
	attack_buffer_timer = 0.0
	skill1_buffer_timer = 0.0
	_combat_buffer.clear()
	action_anim_state = move
	action_anim_timer = (12 * FORWARD_U_TICKS_PER_FRAME if move == FORWARD_U else 16) * COMBAT_FRAME
	_play_anim(move, true)
	var foot_offset := DOWN_U_FOOT_OFFSET if move == DOWN_U else FORWARD_U_FOOT_OFFSET
	sprite.position.y = -foot_offset * sprite.scale.y + 4.0
	sprite.rotation = 0.0
	sprite.offset.x = 0.0
	if move == DOWN_U:
		_down_u_shield = _make_directional_u_fx(_down_u_fx_textures[0], 3, 2)
		_down_u_shield.scale = Vector2.ONE * (sprite.scale.x * 113.0 / 670.0)
		_down_u_shield.flip_h = _directional_u_facing < 0
		_down_u_shield.show()
	else:
		AudioManager.play_sfx("skill_wave", -9.0, 1.24)
	_tick_directional_u(1)

func _tick_directional_u(frame: int) -> void:
	_directional_u_frame = frame
	velocity = Vector2.ZERO
	sprite.frame = frame - 1
	if action_anim_state == DOWN_U:
		_tick_down_u(frame)
	else:
		_tick_forward_u(frame)
	if hitstun_timer > 0.0:
		_end_directional_u()
	queue_redraw()

func _next_directional_u_frame() -> int:
	if action_anim_state == FORWARD_U:
		return 1 + floori(float(_forward_u_tick + 1) / FORWARD_U_TICKS_PER_FRAME)
	var tick := _down_u_tick + 1
	return tick + 1 if tick < 8 else 9 + floori((tick - 8) / 2.0)

func _tick_forward_u(frame: int) -> void:
	if frame != 6 or _forward_u_tick != 5 * FORWARD_U_TICKS_PER_FRAME:
		return
	_forward_u_column_tick = 0
	_forward_u_facing = _directional_u_facing
	_forward_u_anchor = Vector2(global_position.x + forward_u_offset_x * _forward_u_facing,
		GameManager.get_stage_ground_y())
	_spawn_forward_u_fx()
	AudioManager.play_sfx("skill_wave", -4.5, 0.84)
	_hit_forward_u_column(false)

func _hit_forward_u_column(final_hit: bool) -> void:
	var hitbox := Rect2(_forward_u_anchor - Vector2(FORWARD_U_WIDTH * 0.5, FORWARD_U_HEIGHT),
		Vector2(FORWARD_U_WIDTH, FORWARD_U_HEIGHT))
	var knockback := Vector2(_forward_u_facing * (260.0 if final_hit else 20.0), -120.0 if final_hit else -30.0)
	# Impact profile: hitstop frames, shake pixels, shake frames.
	var impact := Vector3(4, 6, 4) if final_hit else Vector3(2, 3, 2)
	_check_world_attack_box(hitbox, 3, knockback, false, false, impact)

func _advance_forward_u_column() -> void:
	if _forward_u_column_fx.is_empty():
		return
	_forward_u_column_tick += 1
	var fade_tick := _forward_u_column_tick - FORWARD_U_HOLD_TICKS
	if fade_tick >= FORWARD_U_FEATHER_TICKS:
		_clear_forward_u_column()
		return
	if fade_tick <= 0 and _forward_u_column_tick % FORWARD_U_PULSE_TICKS == 0:
		_hit_forward_u_column(fade_tick == 0)
		if _forward_u_column_fx.is_empty():
			return
	var beam_opacity := clampf(1.0 - float(fade_tick) / FORWARD_U_BEAM_FADE_TICKS, 0.0, 1.0)
	for i in range(2):
		var beam := _forward_u_column_fx[i]
		beam.modulate.a = beam_opacity
		beam.visible = beam_opacity > 0.0
		if beam.visible:
			beam.frame = floori(_forward_u_column_tick / 5.0) % 4
	if fade_tick >= 0:
		var feathers := _forward_u_column_fx[2]
		feathers.show()
		feathers.frame = floori(4.0 * fade_tick / FORWARD_U_FEATHER_TICKS)
		feathers.modulate.a = 1.0 - float(fade_tick) / FORWARD_U_FEATHER_TICKS

func _clear_forward_u_column() -> void:
	for effect in _forward_u_column_fx:
		effect.hide()
		effect.queue_free()
	_forward_u_column_fx.clear()

func _tick_down_u(frame: int) -> void:
	if frame <= 3:
		_down_u_shield.frame = frame - 1
		var center: Vector2 = DOWN_U_SWORD_CENTERS[frame - 1] - Vector2(181, 181)
		center.x *= _directional_u_facing
		_down_u_shield.position = sprite.position + center * sprite.scale
	elif frame == 4:
		_clear_down_u_shield()
		_clear_down_u_arc()
		_down_u_facing = _directional_u_facing
		_down_u_arc_tick = 0
		_down_u_start = global_position + Vector2(40.0 * _down_u_facing, -91.0)
		_down_u_stop = _down_u_start + Vector2(48.0 * _down_u_facing, 0.0)
		_down_u_arc = _make_directional_u_fx(_down_u_fx_textures[1], 5, 2)
		_down_u_arc.top_level = true
		_down_u_arc.global_position = _down_u_start
		_down_u_arc.scale = Vector2.ONE * (164.0 / 724.0)
		_down_u_arc.flip_h = _down_u_facing < 0
		_down_u_arc.show()
		AudioManager.play_sfx("swing_heavy", -3.5, 1.06)

func _advance_down_u_arc(delta: float) -> void:
	if not is_instance_valid(_down_u_arc):
		return
	_down_u_arc_tick += 1
	if _down_u_arc_tick < DOWN_U_TRAVEL_TICKS:
		_down_u_arc.global_position = _down_u_start.lerp(_down_u_stop,
			float(_down_u_arc_tick) / DOWN_U_TRAVEL_TICKS)
		_down_u_arc.frame = floori(_down_u_arc_tick / 2.0)
		return
	var held_tick := _down_u_arc_tick - DOWN_U_TRAVEL_TICKS
	if held_tick < DOWN_U_HOLD_TICKS:
		_down_u_arc.global_position = _down_u_stop
		_down_u_arc.frame = 2
		_apply_down_u_arc_field(delta)
		return
	var end_tick := held_tick - DOWN_U_HOLD_TICKS
	if end_tick < DOWN_U_ARC_END_TICKS:
		_down_u_arc.frame = 3 + floori(2.0 * end_tick / DOWN_U_ARC_END_TICKS)
		return
	var fade_tick := end_tick - DOWN_U_ARC_END_TICKS
	if fade_tick >= DOWN_U_FADE_TICKS:
		_clear_down_u_arc()
		return
	if fade_tick == 0:
		_down_u_arc.hide()
		_down_u_fade = _make_directional_u_fx(_down_u_fx_textures[2], 4, 2)
		_down_u_fade.top_level = true
		_down_u_fade.global_position = _down_u_stop
		_down_u_fade.scale = _down_u_arc.scale
		_down_u_fade.flip_h = _down_u_arc.flip_h
		_down_u_fade.show()
	_down_u_fade.frame = floori(4.0 * fade_tick / DOWN_U_FADE_TICKS)
	_down_u_fade.modulate.a = 1.0 - float(fade_tick) / DOWN_U_FADE_TICKS

func _apply_down_u_arc_field(delta: float) -> void:
	for projectile in get_tree().get_nodes_in_group("projectiles"):
		if not projectile is Node2D or projectile.is_queued_for_deletion() or not projectile.has_method("reflect"):
			continue
		var owner = projectile.get("owner_fighter")
		if not is_instance_valid(owner) or owner == self:
			continue
		var start: Vector2 = projectile.global_position
		var end: Vector2 = start + projectile.velocity * delta
		if Geometry2D.get_closest_point_to_segment(_down_u_stop, start, end).distance_squared_to(_down_u_stop) <= 80.0 * 80.0:
			projectile.reflect(self)
	var field := Rect2(_down_u_stop - Vector2(78.0, 75.0), Vector2(156.0, 150.0))
	for node in get_tree().get_nodes_in_group("fighters"):
		var target := node as BaseFighter
		if target == null or target == self or target.is_ko or target.battle_locked or target.invincible_timer > 0.0:
			continue
		var id := target.get_instance_id()
		var bounds := target.get_hurtbox_bounds()
		if not _down_u_contacts.has(id) and bounds.has_area() and field.intersects(bounds):
			_down_u_contacts[id] = true
			target.apply_skill_pushback(Vector2(520.0 * _down_u_facing, -130.0))

func _clear_down_u_shield() -> void:
	if is_instance_valid(_down_u_shield):
		_down_u_shield.hide()
		_down_u_shield.queue_free()
	_down_u_shield = null

func _clear_down_u_arc() -> void:
	for effect in [_down_u_arc, _down_u_fade]:
		if is_instance_valid(effect):
			effect.hide()
			effect.queue_free()
	_down_u_arc = null
	_down_u_fade = null
	_down_u_contacts.clear()

func _end_directional_u() -> void:
	_directional_u_frame = 0
	_clear_down_u_shield()
	if action_anim_state in [FORWARD_U, DOWN_U]:
		action_anim_state = ""
		action_anim_timer = 0.0

func _interrupt_move_on_hit() -> void:
	_end_directional_u()
	super._interrupt_move_on_hit()

func _on_ko_entered() -> void:
	_clear_down_u_arc()
	_clear_forward_u_column()
	_end_directional_u()
	super._on_ko_entered()

func _on_battle_locked() -> void:
	_clear_down_u_arc()
	_clear_forward_u_column()
	_directional_u_buffer = 0.0
	_down_u_chord_buffer = 0.0
	_end_directional_u()

func set_practice_skill_cooldowns(enabled: bool) -> void:
	super.set_practice_skill_cooldowns(enabled)
	if enabled:
		forward_u_cd = 0.0
		down_u_cd = 0.0

func _setup_aura_sprite() -> void:
	var aura_path := "res://assets/fighters/enfj/frames/reduced_v2/aura_loop_sheet.png"
	if not ResourceLoader.exists(aura_path):
		return
	var tex: Texture2D = load(aura_path) as Texture2D
	if tex == null:
		return
	_aura_sprite = Sprite2D.new()
	_aura_sprite.name = "AuraLoopSprite"
	_aura_sprite.texture = tex
	_aura_sprite.hframes = 2
	_aura_sprite.vframes = 2
	_aura_sprite.frame = 0
	_aura_sprite.z_index = 2
	var cell_h: float = tex.get_size().y * 0.5
	var sc: float = (target_sprite_height * 1.24) / maxf(1.0, cell_h)
	_aura_sprite.scale = Vector2(sc, sc)
	_aura_sprite.position = Vector2(0.0, -target_sprite_height * 0.52)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura_sprite.material = add_mat
	_aura_sprite.modulate = Color(1.35, 1.38, 1.08, 0.86)
	_aura_sprite.visible = false
	add_child(_aura_sprite)

func _get_effective_move_speed() -> float:
	return move_speed * (1.10 if aura_buff_timer > 0.0 else 1.0)

func _get_attack_speed_mult() -> float:
	return 1.22 if aura_buff_timer > 0.0 else 1.0

func _get_melee_range_bonus() -> float:
	return 28.0 if aura_buff_timer > 0.0 else 0.0

func get_active_buff_status() -> String:
	var base_s: String = super.get_active_buff_status()
	if aura_buff_timer > 0.0:
		var aura_s: String = "气焰共鸣 %.1fs" % aura_buff_timer
		return (aura_s + " · " + base_s) if base_s != "" else aura_s
	return base_s

func reset_for_new_round(spawn_pos: Vector2, keep_ep_ratio: float = 0.3) -> void:
	_clear_down_u_arc()
	_clear_forward_u_column()
	_end_directional_u()
	_directional_u_buffer = 0.0
	_down_u_chord_buffer = 0.0
	forward_u_cd = 0.0
	down_u_cd = 0.0
	aura_buff_timer = 0.0
	_combo_count = 0
	_combo_reset_timer = 0.0
	_pending_waves.clear()
	if _aura_sprite:
		_aura_sprite.visible = false
	super.reset_for_new_round(spawn_pos, keep_ep_ratio)

func _physics_process(delta: float) -> void:
	_advance_down_u_arc(delta)
	_advance_forward_u_column()
	forward_u_cd = maxf(0.0, forward_u_cd - delta)
	down_u_cd = maxf(0.0, down_u_cd - delta)
	if _directional_u_frame > 0 and (hitstun_timer > 0.0 or shield_broken_timer > 0.0
			or is_instance_valid(isfp_ultimate_owner) or is_instance_valid(_ink_field_owner)):
		_end_directional_u()
	if aura_buff_timer > 0.0:
		aura_buff_timer = maxf(0.0, aura_buff_timer - delta)
		_aura_pulse += delta * 6.5
		if int(floor(_aura_pulse)) != int(floor(_aura_pulse - delta * 6.5)):
			var vfx := BattleVFX.get_current(get_tree())
			if vfx:
				vfx.spawn_ember_burst(global_position + Vector2(randf_range(-24.0, 24.0), -28.0), Color("#4ade80"), 3)
	if _aura_sprite:
		_aura_sprite.visible = aura_buff_timer > 0.0 and not is_ko
		if _aura_sprite.visible:
			_aura_sprite.frame = int(floor(_aura_pulse * 1.5)) % 4
			_aura_sprite.modulate.a = clampf(aura_buff_timer * 1.5, 0.0, 0.88)
	if sprite and sprite.material is ShaderMaterial:
		(sprite.material as ShaderMaterial).set_shader_parameter("aura_glow", 1.0 if aura_buff_timer > 0.0 else 0.0)
		(sprite.material as ShaderMaterial).set_shader_parameter("aura_color", Color("#4ade80"))
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_count = 0

	# 受击或战败时取消未挥出的重击前摇与待发剑气
	if hitstun_timer > 0.0 or is_ko or battle_locked:
		if hitstun_timer > 0.0 or is_ko:
			_pending_waves.clear()

	# 处理延迟发射的剑气 / 大招斩波
	if not _pending_waves.is_empty() and not is_ko and not battle_locked:
		var remain: Array[Dictionary] = []
		for item: Dictionary in _pending_waves:
			item["delay"] = float(item["delay"]) - delta
			if float(item["delay"]) <= 0.0:
				_spawn_sword_wave(item)
			else:
				remain.append(item)
		_pending_waves = remain

	super._physics_process(delta)

func _pick_non_repeating_idx(total: int, last_idx: int) -> int:
	if total <= 1:
		return 0
	var idx: int = randi() % total
	if idx == last_idx:
		idx = (idx + 1 + (randi() % (total - 1))) % total
	return idx

func _perform_light_attack() -> void:
	# 顺序 5 段递进轻连招（第 1~4 段快斩压制，第 5 段小幅挑飞收尾）
	var idx: int = _combo_count % LIGHT_STATES.size()
	_combo_count = (_combo_count + 1) % LIGHT_STATES.size()
	var step_num: int = idx + 1
	_combo_reset_timer = 0.92

	var state_name: String = LIGHT_STATES[idx]
	var spd: float = _get_attack_speed_mult()
	basic_cd = (0.22 if step_num < 5 else 0.34) / spd
	action_anim_state = state_name
	action_anim_timer = (0.26 if step_num < 5 else 0.34) / spd
	_play_anim(state_name, true)
	trigger_squash(1.14, 0.90)

	# 空中保留水平惯性并微幅滞空托举；地面小幅踏步前压
	if is_on_floor():
		velocity.x = facing * (125.0 if step_num < 5 else 185.0)
	else:
		velocity.x = lerpf(velocity.x, facing * move_speed * 0.75, 0.25)
		velocity.y = minf(velocity.y, -95.0)

	AudioManager.play_sfx("swing_light", -5.5, 0.96 + float(step_num) * 0.04)

	var dmg: int = 7 + (2 if step_num >= 4 else 0) + (1 if aura_buff_timer > 0.0 else 0)
	var kb_y: float = -210.0 if step_num == 5 else (-110.0 - step_num * 10.0)
	var kb := Vector2(facing * (210.0 + step_num * 28.0), kb_y)
	_queue_basic_strike(6, 9, 4 if step_num == 5 else 2,
		_resolve_light_strike.bind(dmg, kb, 102.0 + float(idx) * 3.0, step_num))

func _resolve_light_strike(damage: int, knockback: Vector2, reach: float, step_num: int) -> bool:
	var idx := step_num - 1
	spawn_slash_arc(-75.0 if idx % 2 == 0 else 65.0, 52.0 if idx % 2 == 0 else -75.0, 96.0 + idx * 4.0, Color("#fde047") if step_num == 5 else Color("#6ee7b7"), 0.14, 24.0)
	var hit := _perform_melee(damage, knockback, false, reach)
	if hit:
		can_hit_cancel = step_num < LIGHT_STATES.size()
		if step_num >= 3:
			var vfx := BattleVFX.get_current(get_tree())
			if vfx:
				vfx.spawn_floating_text(global_position + Vector2(facing * 36.0, -104.0), "%d HIT!" % step_num, Color("#fde047") if step_num == 5 else Color("#6ee7b7"), 0.96)
	return hit

func _perform_heavy_attack() -> void:
	var idx: int = _pick_non_repeating_idx(HEAVY_STATES.size(), _last_heavy_idx)
	_last_heavy_idx = idx
	_combo_count = 0
	_combo_reset_timer = 0.0
	can_hit_cancel = false

	var state_name: String = HEAVY_STATES[idx]
	var spd: float = _get_attack_speed_mult()
	basic_cd = 0.46 / spd
	action_anim_state = state_name
	action_anim_timer = 0.44 / spd
	_play_anim(state_name, true)
	trigger_squash(0.88, 1.14)
	if is_on_floor():
		velocity.x = facing * 195.0
	else:
		velocity.x = lerpf(velocity.x, facing * move_speed * 0.8, 0.3)
		velocity.y = minf(velocity.y, -110.0)
	AudioManager.play_sfx("swing_heavy", -3.5, randf_range(0.92, 1.04))

	# 延迟 0.11s 在重击真正挥砍落刀瞬间触发刀光与判定，对齐 5 帧动作节奏
	var damage := 13 + idx + (2 if aura_buff_timer > 0.0 else 0)
	var knockback := Vector2(facing * (360.0 + idx * 40.0), -220.0 - idx * 20.0)
	_queue_basic_strike(7, 15, 3, _execute_heavy_strike.bind(idx, damage, knockback))

func _execute_heavy_strike(idx: int, damage: int, knockback: Vector2) -> bool:
	trigger_squash(1.24, 0.82)
	spawn_slash_arc(-135.0 if idx != 2 else 82.0, 58.0 if idx != 2 else -105.0, 132.0, Color("#fde047"), 0.22, 38.0)
	var hit := _perform_melee(damage, knockback, true, 130.0)
	if hit:
		var vfx := BattleVFX.get_current(get_tree())
		if vfx:
			vfx.spawn_floating_text(global_position + Vector2(facing * 42.0, -116.0), HEAVY_CALLOUTS[idx], Color("#fde047"), 1.05)
	return hit

func on_charge_skill_release(slot: String, level: int, dir: String) -> void:
	var vfx := BattleVFX.get_current(get_tree())
	can_hit_cancel = false
	if slot == "skill1":
		# 三连剑气（U/4）：三档蓄力 + ↑↓←→ 方向派生，按第 11/14/17 帧节奏连发三道圆弧剑气
		skill1_cd = 2.6 if aura_buff_timer <= 0.0 else 2.0
		action_anim_state = "triple_wave"
		action_anim_timer = 0.62
		_play_anim("triple_wave", true)
		AudioManager.play_sfx("skill_wave", -2.5, 0.95 + level * 0.06)
		if not is_on_floor():
			velocity.y = minf(velocity.y, -150.0)
		if level >= 2:
			GameManager.trigger_shake(6.5 if level >= 3 else 3.5, 0.14, Vector2(facing, 0.0))

		var grounded_down: bool = dir == "down" and is_on_floor()
		var callout: String = "三连剑气!"
		if dir == "back":
			callout = "后撤三连斩!"
			if vfx:
				if rig != null and rig.visible:
					rig.spawn_ghost_into(vfx, Color("#34d399"), 0.28)
				else:
					vfx.spawn_ghost(sprite, Color("#34d399"), 0.28)
			global_position.x = clampf(global_position.x - facing * 105.0, 220.0, 1580.0)
		elif dir == "forward":
			callout = "疾风三连斩!"
			velocity.x = facing * 260.0
		elif dir == "up":
			callout = "升空三连斩!"
		elif grounded_down:
			callout = "裂地疾走波!"
		elif dir == "down":
			callout = "俯冲三连斩!"
		if level >= 3:
			callout = "MAX·" + callout

		if vfx:
			vfx.spawn_floating_text(global_position + Vector2(0.0, -114.0), callout, Color("#fde047") if level >= 3 else Color("#6ee7b7"), 1.12 if level >= 3 else 1.0)

		var base_speed: float = (680.0 + level * 110.0) * (1.15 if dir == "forward" else 1.0)
		var base_dmg: int = 5 + level * 2 + (1 if aura_buff_timer > 0.0 else 0)
		var wave_sc: float = 0.85 + level * 0.22
		var delays: Array[float] = [0.12, 0.20, 0.28]

		for i in range(3):
			var vel := Vector2(facing * base_speed, 0.0)
			var y_off: float = -54.0 + float(i - 1) * 14.0
			var kb := Vector2(facing * (210.0 + level * 55.0), -140.0)
			var arc_start: float = -85.0 if i % 2 == 0 else 72.0
			var arc_end: float = 55.0 if i % 2 == 0 else -78.0
			if dir == "up":
				var ang: float = deg_to_rad(-22.0 - float(i) * 13.0)
				vel = Vector2(facing * cos(ang) * base_speed, sin(ang) * base_speed)
				kb.y = -260.0
				arc_start = 48.0
				arc_end = -95.0
			elif grounded_down:
				vel = Vector2(facing * base_speed * 1.12, 0.0)
				y_off = -26.0
				kb = Vector2(facing * (180.0 + level * 40.0), -285.0)
			elif dir == "down":
				var ang2: float = deg_to_rad(18.0 + float(i) * 9.0)
				vel = Vector2(facing * cos(ang2) * base_speed, sin(ang2) * base_speed)
				y_off = -34.0
			_pending_waves.append({
				"delay": delays[i],
				"velocity": vel,
				"damage": base_dmg,
				"knockback": kb,
				"scale": wave_sc,
				"radius": 38.0 + level * 8.0,
				"lifetime": 0.72 + level * 0.14,
				"offset": Vector2(facing * 42.0, y_off),
				"is_ultimate": false,
				"charge_level": level,
				"tint": Color("#facc15") if level >= 3 else Color("#34d399"),
				"arc_start": arc_start,
				"arc_end": arc_end
			})
	else:
		# 气焰共鸣（I/5）：蓄力震荡冲击波 + 施放动作霸体 + 回血回能 + 10 秒强化 Buff
		skill2_cd = 6.5
		action_anim_state = "aura_buff"
		action_anim_timer = 0.56
		_play_anim("aura_buff", true)
		AudioManager.play_sfx("aura_buff", -2.0, 0.96 + level * 0.05)

		aura_buff_timer = 10.0
		var heal_hp: int = 6 + (level - 1) * 4 + (1 if level == 3 else 0)
		var gain_ep: float = 12.0 + (level - 1) * 9.0
		hp = mini(max_hp, hp + heal_hp)
		ep = minf(100.0, ep + gain_ep)

		var radius: float = 155.0 + level * 42.0
		var shock_dmg: int = 6 + level * 3
		if vfx:
			vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), Color("#34d399"), 18.0, radius, 0.36, 7.0)
			vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), Color("#fde047"), 10.0, radius * 0.78, 0.28, 5.0)
			vfx.spawn_hit_particles(global_position + Vector2(0.0, -48.0), Color("#6ee7b7"), 18, 280.0)
			vfx.spawn_floating_text(global_position + Vector2(0.0, -124.0), "气焰共鸣! +%dHP" % heal_hp, Color("#4ade80"), 1.1)

		for node in get_tree().get_nodes_in_group("fighters"):
			if node == self or not (node is BaseFighter):
				continue
			var target := node as BaseFighter
			if target.is_ko:
				continue
			var dist: float = target.global_position.distance_to(global_position)
			if dist <= radius:
				var push_dir: float = signf(target.global_position.x - global_position.x)
				if push_dir == 0.0:
					push_dir = float(facing)
				target.take_damage(shock_dmg, Vector2(push_dir * (310.0 + level * 60.0), -230.0), self, false)

func on_ultimate_cast() -> void:
	# 耀光破阵斩（O/6）：全屏特写 + 蓄力后释放超大耀金圆弧斩波 + 贴身破阵重劈（补齐近身盲区）
	AudioManager.play_sfx("ult_cast", -1.0)
	can_hit_cancel = false
	action_anim_state = "ultimate"
	action_anim_timer = 0.78
	_play_anim("ultimate", true)

	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.play_ult_cutin("ENFJ", "耀光破阵斩!!", GameManager.get_portrait_texture("enfj"), Color("#059669"), facing)
		vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -52.0), Color("#fde047"), 22.0, 210.0, 0.4, 8.0)
		if rig != null and rig.visible:
			rig.spawn_ghost_into(vfx, Color("#fde047"), 0.35)
		else:
			vfx.spawn_ghost(sprite, Color("#fde047"), 0.35)
	GameManager.trigger_hitstop(0.22)
	GameManager.trigger_shake(10.0, 0.25, Vector2(facing, 0.0))

	_pending_waves.append({
		"delay": 0.34,
		"velocity": Vector2(facing * 980.0, 0.0),
		"damage": 34,
		"knockback": Vector2(facing * 560.0, -340.0),
		"scale": 2.35,
		"radius": 96.0,
		"lifetime": 1.35,
		"offset": Vector2(facing * 56.0, -64.0),
		"is_ultimate": true,
		"tint": Color("#fde047"),
		"arc_start": -150.0,
		"arc_end": 65.0
	})

func _spawn_sword_wave(cfg: Dictionary) -> void:
	var is_ult: bool = bool(cfg["is_ultimate"])
	var wave := SwordWaveProjectile.new()
	wave.owner_fighter = self
	wave.global_position = global_position + (cfg["offset"] as Vector2)
	wave.velocity = cfg["velocity"] as Vector2
	wave.damage = int(cfg["damage"])
	wave.knockback = cfg["knockback"] as Vector2
	wave.wave_scale = float(cfg["scale"])
	wave.hit_radius = float(cfg["radius"])
	wave.max_lifetime = float(cfg["lifetime"])
	wave.is_ultimate = is_ult
	wave.charge_level = int(cfg.get("charge_level", 1))
	wave.tint_color = cfg["tint"] as Color

	if cfg.has("arc_start"):
		spawn_slash_arc(float(cfg["arc_start"]), float(cfg["arc_end"]), 165.0 if is_ult else 104.0, wave.tint_color, 0.26 if is_ult else 0.14)

	# 大招爆发瞬间同步执行贴身破阵劈砍，并将命中目标写入 wave._hit_ids 防止同一帧重复扣血
	if is_ult:
		for node in get_tree().get_nodes_in_group("fighters"):
			if node == self or not (node is BaseFighter):
				continue
			var target := node as BaseFighter
			if target.is_ko:
				continue
			var diff: Vector2 = target.global_position - global_position
			if (int(signf(diff.x)) == facing or absf(diff.x) < 42.0) and absf(diff.x) < 145.0 and absf(diff.y) < 115.0:
				wave._hit_ids[target.get_instance_id()] = true
				target.take_damage(wave.damage, wave.knockback, self, true)

	get_parent().add_child(wave)
	AudioManager.play_sfx("skill_wave", -1.5 if wave.is_ultimate else -5.0, 0.78 if wave.is_ultimate else randf_range(1.0, 1.16))
	if wave.is_ultimate:
		GameManager.trigger_shake(12.0, 0.22, Vector2(facing, 0.0))

func _draw() -> void:
	# 气焰共鸣期间若无独立外围贴图则回退到 HDR 菱形能量环
	if aura_buff_timer > 0.0 and not is_ko and _aura_sprite == null:
		var pulse: float = 0.5 + 0.5 * sin(_aura_pulse)
		var base_r: float = 52.0 + pulse * 8.0
		draw_arc(Vector2(0.0, -52.0), base_r, 0.0, TAU, 32, Color(0.28, 1.35, 0.75, 0.46 + pulse * 0.22), 4.5, true)
		draw_arc(Vector2(0.0, -52.0), base_r + 10.0, _aura_pulse * 0.45, _aura_pulse * 0.45 + PI * 1.45, 24, Color(1.45, 1.32, 0.42, 0.62), 3.0, true)
		for i in range(6):
			var ang: float = _aura_pulse * 0.75 + float(i) * (TAU / 6.0)
			var p := Vector2(cos(ang) * (base_r + 6.0), -52.0 + sin(ang) * 34.0 - pulse * 10.0)
			var diamond := PackedVector2Array([
				p + Vector2(0.0, -7.5),
				p + Vector2(4.5, 0.0),
				p + Vector2(0.0, 7.5),
				p + Vector2(-4.5, 0.0)
			])
			draw_colored_polygon(diamond, Color(1.45, 1.38, 0.55, 0.82))
	super._draw()
