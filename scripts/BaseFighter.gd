extends CharacterBody2D
class_name BaseFighter

const PaintBlobProjectileScene = preload("res://scripts/PaintBlobProjectile.gd")
const PaintPuddleHazardScene = preload("res://scripts/PaintPuddleHazard.gd")

signal ko_triggered(fighter: BaseFighter, killer: BaseFighter, by_ultimate: bool)

@export var player_index: int = 1
@export var fighter_id: String = "enfj"
@export var fighter_name: String = "ENFJ"
@export var theme_color: Color = Color("#10b981")
@export var max_hp: int = 110
@export var move_speed: float = 330.0
@export var jump_force: float = 650.0
@export var gravity_force: float = 1650.0
@export var portrait_texture: Texture2D
@export var target_sprite_height: float = 132.0
@export var sprite_scale_mult: float = 1.0
@export var sprite_y_offset: float = 0.0

var hp: int = 110
var ep: float = 0.0
var facing: int = 1
var is_ko: bool = false
var battle_locked: bool = false:
	set(value):
		battle_locked = value
		if value:
			_on_battle_locked()

# AI 接管支持（任意角色自动支持 1P vs AI 对战）
var is_ai_controlled: bool = false
var practice_full_energy := false
var practice_last_damage := 0
var practice_best_hits := 0
var practice_best_damage := 0
var practice_skip_skill_cooldowns := false
var ai_input: Dictionary = {}

# 战斗手感与进阶机制（二段跳、土狼时间、输入缓冲、完美格挡、连击统计）
var air_jumps_left: int = 1
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var attack_buffer_type: String = ""
var attack_buffer_timer: float = 0.0
var parry_window_timer: float = 0.0
var _was_guard_held: bool = false

var current_combo_hits: int = 0
var current_combo_damage: int = 0
var _combo_expire_timer: float = 0.0

# 传统大乱斗深度机制：护盾耐久/破防、快落/空砸、墙角弹墙、受身
var shield_hp: float = 100.0
var shield_broken_timer: float = 0.0
var fast_falling: bool = false
var air_slamming: bool = false
var _tech_window_timer: float = 0.0
var _wall_bounced_in_stun: bool = false

# 竞技场道具与手持武器系统（全角色通用）
var held_weapon: String = "" # "saber" / "hammer" / "blaster"
var weapon_ammo: int = 0
var speed_buff_timer: float = 0.0
var aegis_buff_timer: float = 0.0
var glide_buff_timer: float = 0.0
var last_horiz_input: float = 0.0
var last_up_held: bool = false

var dash_timer: float = 0.0
var dash_cd: float = 0.0
var dash_dir: int = 1
var dash_ghost_timer: float = 0.0
var invincible_timer: float = 0.0
var can_hit_cancel: bool = false
var hitstun_timer: float = 0.0
var hit_flash_timer: float = 0.0
var block_hit_timer: float = 0.0
var jump_startup_timer: float = 0.0
var landing_timer: float = 0.0
var action_anim_timer: float = 0.0
var action_anim_state: String = ""
var can_cancel_attack: bool = false
var has_hit_target_in_attack: bool = false
var light_attack_hit_registered: bool = false
var heavy_attack_hit_registered: bool = false
var isfp_startup_step_timer: float = 0.0
var isfp_light_active: bool = false
var paint_light_fired := false
var isfp_heavy_active: bool = false
var isfp_skill1_active: bool = false
var isfp_skill1_projectile_spawned: bool = false
var _isfp_prev_facing: int = 1
var _isfp_turn_grace_timer: float = 0.0
var paint_slow_timer: float = 0.0
var paint_slow_mult: float = 1.0
var ink_spray_slow_time := 0.0
var paint_slip_timer: float = 0.0
var paint_slip_dir: float = 0.0
var skill1_buffer_timer: float = 0.0
const INK_FIELD_RADIUS := 170.0
const INK_FIELD_FRONT_OFFSET := 58.0
const INK_FIELD_DURATION := 3.0
const INK_FIELD_BUFFER := 5.0 / 60.0
var _ink_field_time := 0.0
var _ink_field_ring: Sprite2D
var _ink_field_pose: Sprite2D
var _ink_field_owner: BaseFighter
var _ink_field_inputs: Dictionary = {}
var guarding: bool = false
var basic_cd: float = 0.0
var skill1_cd: float = 0.0
var skill2_cd: float = 0.0
var _was_on_floor: bool = true

# 精灵表动画播放器状态
var _sheet_configs: Dictionary = {}
var _sheet_textures: Dictionary = {}
var _current_anim: String = ""
var _anim_time: float = 0.0
var _base_sprite_scale: Vector2 = Vector2.ONE
var _juice_scale: Vector2 = Vector2.ONE
var _juice_rot: float = 0.0
var _breath_time: float = 0.0

# 三档蓄力状态机（U/4 与 I/5 通用）
var _charge_particles: Array[Dictionary] = []
var _charge_particle_timer: float = 0.0
var charging_slot: String = ""
var charge_elapsed: float = 0.0
var charge_level: int = 1
var charge_dir: String = "neutral"
var _last_charge_level: int = 1
var current_attack_damage: int = 10
var current_attack_knockback: Vector2 = Vector2.ZERO
var current_attack_is_ult: bool = false

var _melee_contacts: Dictionary = {}
const COMBAT_FRAME := 1.0 / 60.0
const COMBAT_INPUT_BUFFER := 5.0 * COMBAT_FRAME
var _basic_strike: Callable
var _basic_startup := 0.0
var _basic_recovery := 0.0
var _basic_whiff_extra := 0.0
var _basic_blocked := false
var _weapon_strike := ""
var _combat_buffer: Dictionary = {}
var hitbox_active_timer: float = 0.0

# 记录 BaseFighter 初始默认的 Hitbox 尺寸与偏移（供未定制角色的普攻使用）
var default_hitbox_size: Vector2 = Vector2(48.0, 40.0)
var default_hitbox_pos: Vector2 = Vector2(40.0, -48.0)

var paint_counter_knockback := false
@onready var paint_counter = get_node_or_null("PaintCounter")

var isfp_ultimate_owner: BaseFighter
@onready var paint_ultimate = get_node_or_null("PaintUltimate")

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox_col: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var hitbox_shape: RectangleShape2D = $Hitbox/CollisionShape2D.shape as RectangleShape2D
@onready var anim_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
var rig: FighterRig = null

func _ready() -> void:
	hp = max_hp
	facing = 1 if player_index == 1 else -1

	# 记录在 BaseFighter 编辑器中绘制的初始 Hitbox 尺寸与位置，并确保开局禁用
	if hitbox_shape:
		default_hitbox_size = hitbox_shape.size
	if hitbox_col:
		default_hitbox_pos = hitbox_col.position
		hitbox_col.disabled = true

	load_fighter_sprites(fighter_id)
	_update_facing_visual()

func load_fighter_sprites(fid: String) -> void:
	fighter_id = fid
	var rig_dir: String = "res://assets/fighters/%s/rig" % fid
	if ResourceLoader.exists(rig_dir + "/head.png"):
		if rig == null:
			rig = FighterRig.new()
			rig.name = "FighterRig"
			add_child(rig)
		rig.theme_color = theme_color
		rig.load_parts(rig_dir)
		rig.set_facing(facing)
		rig.visible = true
		if sprite:
			sprite.visible = false
		_play_anim("idle", true)
		return
	elif rig != null:
		rig.visible = false
		if sprite:
			sprite.visible = true

	# 如果本角色已经在场景里使用 AnimationPlayer 编排了专属动画，自动校准缩放并跳过旧系统的强行换图！
	if anim_player != null:
		if sprite and sprite.texture:
			var rows: float = float(maxi(1, sprite.vframes))
			var frame_h: float = sprite.texture.get_size().y / rows
			var sc: float = (target_sprite_height / maxf(1.0, frame_h)) * sprite_scale_mult
			_base_sprite_scale = Vector2(sc, sc)
			sprite.scale = _base_sprite_scale
			sprite.position = Vector2(0.0, -target_sprite_height * 0.5 + sprite_y_offset)
		_play_anim("idle", true)
		return

	_sheet_configs = GameManager.get_sprite_config(fid)
	if _sheet_configs.is_empty():
		var avatar_sheet_path := "res://assets/fighters/%s/concept/avatar_sheet.png" % fid
		if ResourceLoader.exists(avatar_sheet_path):
			_sheet_configs = {
				"idle": {"path": avatar_sheet_path, "cols": 8, "rows": 8, "start": 0, "frames": 64, "fps": 22.0, "loop": true}
			}
	_sheet_textures.clear()
	for state_name in _sheet_configs.keys():
		var cfg: Dictionary = _sheet_configs[state_name] as Dictionary
		var p: String = String(cfg["path"])
		if ResourceLoader.exists(p):
			var texture := load(p) as Texture2D
			if texture != null:
				_sheet_textures[state_name] = texture
				continue
		if cfg.has("fallback_path") and ResourceLoader.exists(String(cfg["fallback_path"])):
			var fb_cfg: Dictionary = cfg.duplicate()
			fb_cfg["path"] = String(cfg["fallback_path"])
			var fallback := load(String(fb_cfg["path"])) as Texture2D
			if fallback == null:
				continue
			fb_cfg["cols"] = int(cfg.get("fallback_cols", cfg["cols"]))
			fb_cfg["rows"] = int(cfg.get("fallback_rows", cfg["rows"]))
			fb_cfg["frames"] = int(cfg.get("fallback_frames", cfg["frames"]))
			fb_cfg["start"] = int(cfg.get("fallback_start", 0))
			_sheet_configs[state_name] = fb_cfg
			_sheet_textures[state_name] = fallback
	_current_anim = ""
	if _sheet_textures.is_empty():
		var tex: Texture2D = GameManager.get_portrait_texture(fid)
		if tex == null:
			tex = portrait_texture
		if tex and sprite:
			sprite.texture = tex
			sprite.hframes = 1
			sprite.vframes = 1
			sprite.frame = 0
			if sprite.material is ShaderMaterial:
				(sprite.material as ShaderMaterial).set_shader_parameter("enable_white_key", 0.0)
			var sc: float = target_sprite_height / maxf(1.0, tex.get_size().y)
			_base_sprite_scale = Vector2(sc, sc)
			sprite.scale = _base_sprite_scale
			sprite.position = Vector2(0.0, -target_sprite_height * 0.5)
	else:
		_play_anim("idle", true)

func trigger_squash(sx: float, sy: float) -> void:
	_juice_scale = Vector2(sx, sy)

func spawn_slash_arc(start_deg: float, end_deg: float, radius: float, color: Color, duration: float = 0.16, _thickness: float = 26.0) -> void:
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_slash_arc(global_position + Vector2(facing * 20.0, -56.0), start_deg, end_deg, radius, color, duration, facing)

func get_active_buff_status() -> String:
	var parts: Array[String] = []
	if shield_broken_timer > 0.0:
		parts.append("破防眩晕 %.1fs" % shield_broken_timer)
	if held_weapon != "" and weapon_ammo > 0:
		var w_label: String = "光束剑" if held_weapon == "saber" else ("雷霆锤" if held_weapon == "hammer" else "激光枪")
		parts.append("%s x%d" % [w_label, weapon_ammo])
	if speed_buff_timer > 0.0:
		parts.append("疾风 %.1fs" % speed_buff_timer)
	if aegis_buff_timer > 0.0:
		parts.append("圣盾 %.1fs" % aegis_buff_timer)
	if glide_buff_timer > 0.0:
		parts.append("花翼 %.1fs" % glide_buff_timer)
	return " · ".join(parts)

func equip_weapon(weapon_id: String, ammo: int) -> void:
	held_weapon = weapon_id
	weapon_ammo = maxi(1, ammo)
	queue_redraw()

func apply_item_buff(buff_id: String, duration: float) -> void:
	if buff_id == "speed":
		speed_buff_timer = maxf(speed_buff_timer, duration)
		air_jumps_left = maxi(air_jumps_left, 2)
	elif buff_id == "aegis":
		aegis_buff_timer = maxf(aegis_buff_timer, duration)
		shield_hp = 100.0
		shield_broken_timer = 0.0
	elif buff_id == "glide":
		glide_buff_timer = maxf(glide_buff_timer, duration)
		air_jumps_left = maxi(air_jumps_left, 1)
	queue_redraw()

func _trigger_held_weapon_bonus(is_heavy: bool) -> void:
	if held_weapon == "" or weapon_ammo <= 0:
		return
	var w := held_weapon
	weapon_ammo -= 1
	if weapon_ammo <= 0:
		held_weapon = ""
	var vfx := BattleVFX.get_current(get_tree())

	if w == "saber":
		# 光束剑：超长距离青金斩击波 + 额外伤害与击飞
		AudioManager.play_sfx("skill_wave", -2.5, 1.32)
		spawn_slash_arc(-95.0, 75.0, 158.0, Color("#22d3ee"), 0.18)
		if vfx:
			vfx.spawn_hit_particles(global_position + Vector2(facing * 90.0, -54.0), Color("#67e8f9"), 10, 260.0)
		for node in get_tree().get_nodes_in_group("fighters"):
			if node == self or not (node is BaseFighter):
				continue
			var t := node as BaseFighter
			if t.is_ko:
				continue
			var dx: float = (t.global_position.x - global_position.x) * float(facing)
			var dy: float = absf(t.global_position.y - global_position.y)
			if dx >= -16.0 and dx <= 178.0 and dy <= 88.0:
				t.take_damage(9 if not is_heavy else 12, Vector2(facing * 360.0, -210.0), self, false)
	elif w == "hammer":
		# 雷霆巨锤：重砸震地裂纹 + 强力击飞与高额破盾
		AudioManager.play_sfx("hit_heavy", -1.0, 0.76)
		GameManager.trigger_shake(11.0, 0.20, Vector2(float(facing), 0.6))
		if vfx:
			vfx.spawn_ground_crack(global_position + Vector2(facing * 72.0, 0.0), 125.0, Color("#ef4444"))
			vfx.spawn_shockwave_ring(global_position + Vector2(facing * 72.0, -24.0), Color("#ef4444"), 16.0, 145.0, 0.28, 6.0)
		for node in get_tree().get_nodes_in_group("fighters"):
			if node == self or not (node is BaseFighter):
				continue
			var t := node as BaseFighter
			if t.is_ko:
				continue
			var dx: float = (t.global_position.x - global_position.x) * float(facing)
			var dy: float = absf(t.global_position.y - global_position.y)
			if dx >= -20.0 and dx <= 156.0 and dy <= 96.0:
				if t.guarding:
					t.shield_hp = maxf(0.0, t.shield_hp - 36.0)
				t.take_damage(15, Vector2(facing * 520.0, -370.0), self, false)
	elif w == "blaster":
		# 棱镜激光枪：射出高速穿透激光弹
		AudioManager.play_sfx("skill_wave", -3.0, 1.55)
		var bolt := SwordWaveProjectile.new()
		bolt.owner_fighter = self
		bolt.velocity = Vector2(facing * 920.0, 0.0)
		bolt.damage = 10
		bolt.knockback = Vector2(facing * 260.0, -110.0)
		bolt.tint_color = Color("#c084fc")
		bolt.wave_scale = 0.75
		bolt.max_lifetime = 0.85
		bolt.global_position = global_position + Vector2(facing * 46.0, -56.0)
		get_parent().add_child(bolt)
		if vfx:
			vfx.spawn_shockwave_ring(global_position + Vector2(facing * 42.0, -56.0), Color("#a855f7"), 6.0, 44.0, 0.16, 3.0)

func reset_for_new_round(spawn_pos: Vector2, keep_ep_ratio: float = 0.3) -> void:
	_weapon_strike = ""
	_basic_strike = Callable()
	_combat_buffer.clear()
	_end_ink_field()
	_ink_field_owner = null
	if paint_counter != null:
		paint_counter.finish()
		paint_counter.clear_afterimage()
	paint_counter_knockback = false
	if paint_ultimate != null:
		paint_ultimate.finish()
	isfp_ultimate_owner = null
	hp = max_hp
	ep = 100.0 if practice_full_energy else clampf(ep * keep_ep_ratio, 0.0, 100.0)
	shield_hp = 100.0
	shield_broken_timer = 0.0
	is_ko = false
	guarding = false
	charging_slot = ""
	_charge_particles.clear()
	_charge_particle_timer = 0.0
	charge_elapsed = 0.0
	charge_level = 1
	_last_charge_level = 1
	fast_falling = false
	air_slamming = false
	_tech_window_timer = 0.0
	_wall_bounced_in_stun = false
	held_weapon = ""
	weapon_ammo = 0
	speed_buff_timer = 0.0
	aegis_buff_timer = 0.0
	glide_buff_timer = 0.0
	last_horiz_input = 0.0
	last_up_held = false
	hitstun_timer = 0.0
	hit_flash_timer = 0.0
	block_hit_timer = 0.0
	dash_timer = 0.0
	dash_cd = 0.0
	invincible_timer = 0.0
	basic_cd = 0.0
	skill1_cd = 0.0
	skill2_cd = 0.0
	action_anim_timer = 0.0
	action_anim_state = ""
	can_cancel_attack = false
	can_hit_cancel = false
	isfp_light_active = false
	isfp_heavy_active = false
	isfp_skill1_active = false
	isfp_skill1_projectile_spawned = false
	paint_slow_timer = 0.0
	paint_slow_mult = 1.0
	ink_spray_slow_time = 0.0
	paint_slip_timer = 0.0
	paint_slip_dir = 0.0
	skill1_buffer_timer = 0.0
	light_attack_hit_registered = false
	heavy_attack_hit_registered = false
	current_combo_hits = 0
	current_combo_damage = 0
	_combo_expire_timer = 0.0
	GameManager.combo_updated.emit(player_index, 0, 0)
	velocity = Vector2.ZERO
	global_position = spawn_pos
	facing = 1 if player_index == 1 else -1
	_update_facing_visual()
	if sprite and sprite.material is ShaderMaterial:
		(sprite.material as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	if sprite:
		sprite.offset = Vector2.ZERO
	if hitbox_col:
		hitbox_col.disabled = true
	_play_anim("idle", true)
	queue_redraw()

func _play_anim(state_name: String, force_reset: bool = false) -> void:
	if rig != null and rig.visible:
		rig.play_state(state_name, force_reset, maxf(0.22, action_anim_timer))
		return
	# ----------------- 【AnimationPlayer 优先通道】 -----------------
	if anim_player and anim_player.has_animation(state_name):
		# 蓄力动画播完后保留末帧，直到战斗状态切换。
		if fighter_id == "isfp" and state_name in ["skill1_charge", "skill1"] and anim_player.assigned_animation == state_name and not force_reset:
			return
		# 如果当前已经在播放这个动画，且没有要求强制重播，就让它继续播，不要每帧打断！
		if anim_player.current_animation == state_name and anim_player.is_playing() and not force_reset:
			return
		anim_player.play(state_name)
		# 核心关键：立即将动画推进一步（advance(0)），让 AnimationPlayer 的第 0 秒贴图和切片轨道立即生效！
		anim_player.advance(0.0)
		if fighter_id == "isfp" and sprite.material is ShaderMaterial:
			var use_atlas_key := state_name in ["dash", "paint_light"]
			sprite.material.set_shader_parameter("enable_white_key", 1.0 if use_atlas_key else 0.0)
			sprite.material.set_shader_parameter("hide_atlas_paint_orb", state_name == "paint_light")

		# 此时 sprite.texture 已经是新动画切换后的正式图片了，再进行缩放与踩地高度校准！
		if sprite and sprite.texture:
			var tex_path: String = sprite.texture.resource_path.to_lower()
			var rows: float = float(maxi(1, sprite.vframes))
			var frame_h: float = sprite.texture.get_size().y / rows
			var mult: float = sprite_scale_mult
			var y_off: float = sprite_y_offset

			if state_name == "dash" and tex_path.ends_with("dash_sheet_stand_v2.png"):
				mult = sprite_scale_mult * 392.0 / 432.0
			elif tex_path.ends_with("guard_paint_curtain_sheet.png"):
				mult = sprite_scale_mult * 392.0 / 450.0
			elif state_name == "paint_light":
				mult = sprite_scale_mult * 392.0 / 353.0 * frame_h / 724.0
			elif tex_path.ends_with("jump.png") or state_name == "jump" or state_name == "fall":
				# jump/fall 序列帧人物实际躯干占高 ~288px，统一缩放到与 stand(407px)/move(317px) 完全一致的视觉比例！
				mult = sprite_scale_mult * (407.0 / 288.0)
				y_off = -17.0
			elif rows > 1.0 or tex_path.ends_with("move.png") or tex_path.ends_with("fighter_light.png") or tex_path.ends_with("fighter_thump.png") or tex_path.ends_with("u.png") or state_name == "walk" or state_name == "light" or state_name == "heavy" or state_name == "skill1" or state_name == "skill1_charge":
				# move.png, fighter_light.png 与 fighter_thump.png 躯干高度 ~313-318px / 362px
				mult = sprite_scale_mult * (407.0 / 724.0) / (318.0 / 362.0)
				y_off = sprite_y_offset * 0.4
			else:
				# stand.png 躯干高度 407px / 724px
				mult = sprite_scale_mult
				y_off = sprite_y_offset

			var sc: float = (target_sprite_height / maxf(1.0, frame_h)) * mult
			_base_sprite_scale = Vector2(sc, sc)
			sprite.scale = _base_sprite_scale
			sprite.position = Vector2(0.0, -target_sprite_height * 0.5 + y_off)
			if tex_path.ends_with("guard_paint_curtain_sheet.png"):
				sprite.position.y = -215.0 * sc
		return
	# ---------------------------------------------------------------
	if _sheet_textures.is_empty() or sprite == null:
		return
	var target: String = state_name if _sheet_textures.has(state_name) else "idle"
	if not _sheet_textures.has(target):
		return
	if _current_anim == target and not force_reset:
		return
	_current_anim = target
	_anim_time = 0.0
	var cfg: Dictionary = _sheet_configs[target] as Dictionary
	var tex: Texture2D = _sheet_textures[target] as Texture2D
	var cols: int = int(cfg["cols"])
	var rows: int = int(cfg["rows"])
	sprite.texture = tex
	sprite.hframes = cols
	sprite.vframes = rows
	sprite.frame = int(cfg.get("start", 0))
	if sprite.material is ShaderMaterial:
		var is_jpg: bool = String(cfg["path"]).to_lower().ends_with(".jpg") or String(cfg["path"]).to_lower().ends_with(".jpeg")
		(sprite.material as ShaderMaterial).set_shader_parameter("enable_white_key", 1.0 if is_jpg else 0.0)
	var cell_h: float = tex.get_size().y / float(rows)
	var sc: float = target_sprite_height / maxf(1.0, cell_h)
	if cfg.has("body_reference_height"):
		var idle_tex := _sheet_textures.get("idle") as Texture2D
		var idle_cfg: Dictionary = _sheet_configs.get("idle", {})
		if idle_tex != null:
			var idle_cell_height := idle_tex.get_height() / float(idle_cfg.get("rows", 1))
			var idle_body_height := float(idle_cfg.get("body_reference_height", idle_cell_height))
			sc = target_sprite_height * idle_body_height / (idle_cell_height * float(cfg["body_reference_height"]))
	_base_sprite_scale = Vector2(sc, sc)
	sprite.scale = _base_sprite_scale
	sprite.position = Vector2(0.0, -(cell_h * 0.5 - 3.0) * sc + 4.0 if cfg.has("body_reference_height") else -target_sprite_height * 0.5)

func _advance_anim(delta: float) -> void:
	# 【核心修复】：如果当前 AnimationPlayer 正在播放动画，直接返回，绝不插手覆盖帧！
	if anim_player and anim_player.is_playing():
		return
	if _sheet_textures.is_empty() or _current_anim == "" or sprite == null:
		return
	var cfg: Dictionary = _sheet_configs[_current_anim] as Dictionary
	_anim_time += delta
	var fps: float = float(cfg["fps"])
	var raw_idx: int = int(floor(_anim_time * fps))
	if cfg.has("sequence"):
		var seq: Array = cfg["sequence"] as Array
		if not seq.is_empty():
			var seq_idx: int = (raw_idx % seq.size()) if bool(cfg.get("loop", true)) else mini(seq.size() - 1, raw_idx)
			sprite.frame = int(seq[seq_idx])
			return
	var total: int = maxi(1, int(cfg["frames"]))
	var idx: int = 0
	if bool(cfg.get("loop", true)):
		var loop_start: int = clampi(int(cfg.get("loop_start", 0)), 0, total - 1)
		if raw_idx < total:
			idx = raw_idx
		else:
			var loop_len: int = maxi(1, total - loop_start)
			idx = loop_start + ((raw_idx - loop_start) % loop_len)
	else:
		idx = mini(total - 1, raw_idx)
	sprite.frame = int(cfg.get("start", 0)) + idx

func _act(suffix: String) -> String:
	return ("p1_" if player_index == 1 else "p2_") + suffix

func _is_move_key_held(action: String) -> bool:
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		if key.physical_keycode != 0 and Input.is_physical_key_pressed(key.physical_keycode):
			return true
		if key.keycode != 0 and Input.is_key_pressed(key.keycode):
			return true
	return false

func _read_inputs() -> Dictionary:
	if is_ai_controlled:
		return {
			"horiz": float(ai_input.get("horiz", 0.0)),
			"up_held": bool(ai_input.get("up_held", false)),
			"up_just": bool(ai_input.get("up_just", false)),
			"guard_held": bool(ai_input.get("guard_held", false)),
			"light_just": bool(ai_input.get("light_just", false)),
			"heavy_just": bool(ai_input.get("heavy_just", false)),
			"dash_just": bool(ai_input.get("dash_just", false)),
			"skill1_held": bool(ai_input.get("skill1_held", false)),
			"skill1_just": bool(ai_input.get("skill1_just", false)),
			"skill2_held": bool(ai_input.get("skill2_held", false)),
			"skill2_just": bool(ai_input.get("skill2_just", false)),
			"ult_just": bool(ai_input.get("ult_just", false))
		}
	var left_action := _act("left")
	var right_action := _act("right")
	var filtered_horiz: float = 0.0
	if player_index == 1:
		# 按当前键位读取实际按住的方向，避免动作状态残留造成持续走动。
		filtered_horiz = float(_is_move_key_held(right_action)) - float(_is_move_key_held(left_action))
	else:
		var is_left := Input.is_action_pressed(left_action)
		var is_right := Input.is_action_pressed(right_action)
		if is_left != is_right:
			filtered_horiz = float(is_right) - float(is_left)
		elif is_left:
			var raw_horiz := Input.get_axis(left_action, right_action)
			filtered_horiz = raw_horiz if absf(raw_horiz) > 0.15 else 0.0

	return {
		"horiz": filtered_horiz,
		"up_held": Input.is_action_pressed(_act("up")),
		"up_just": Input.is_action_just_pressed(_act("up")),
		"guard_held": Input.is_action_pressed(_act("guard")),
		"light_just": Input.is_action_just_pressed(_act("light")),
		"heavy_just": Input.is_action_just_pressed(_act("heavy")),
		"dash_just": Input.is_action_just_pressed(_act("dash")),
		"skill1_held": Input.is_action_pressed(_act("skill1")),
		"skill1_just": Input.is_action_just_pressed(_act("skill1")),
		"skill2_held": Input.is_action_pressed(_act("skill2")),
		"skill2_just": Input.is_action_just_pressed(_act("skill2")),
		"ult_just": Input.is_action_just_pressed(_act("ult"))
	}

func set_practice_skill_cooldowns(enabled: bool) -> void:
	practice_skip_skill_cooldowns = not enabled
	if practice_skip_skill_cooldowns:
		skill1_cd = 0.0
		skill2_cd = 0.0

func clear_practice_dummy_input() -> void:
	ai_input.clear()
	guarding = false
	charging_slot = ""
	_charge_particles.clear()
	attack_buffer_timer = 0.0
	jump_buffer_timer = 0.0
	skill1_buffer_timer = 0.0
	if dash_timer > 0.0:
		dash_timer = 0.0
		velocity.x = 0.0

func _get_effective_move_speed() -> float:
	var spd: float = move_speed
	var puddle_multiplier := paint_slow_mult if paint_slow_timer > 0.0 else 1.0
	spd *= minf(puddle_multiplier, 0.7 if ink_spray_slow_time > 0.0 else 1.0)
	if speed_buff_timer > 0.0:
		spd *= 1.32
	return spd

func _get_attack_speed_mult() -> float:
	return 1.20 if speed_buff_timer > 0.0 else 1.0

func _get_melee_range_bonus() -> float:
	return 0.0

func _uses_isfp_dash_sheet() -> bool:
	return fighter_id == "isfp" and anim_player != null and anim_player.has_animation("dash")

func _get_dash_duration() -> float:
	return 0.22

func _use_blink_dash() -> bool:
	return false

func _process_blink_dash(_delta: float) -> void:
	pass

func _update_hit_flash(delta: float) -> void:
	if hit_flash_timer <= 0.0:
		return
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if rig != null and rig.visible:
		rig.set_flash(1.0 if hit_flash_timer > 0.0 else 0.0, Color.WHITE)
	elif sprite:
		if sprite.material is ShaderMaterial:
			sprite.material.set_shader_parameter("flash_amount", 1.0 if hit_flash_timer > 0.0 else 0.0)
		sprite.offset.x = sin(Time.get_ticks_msec() * 0.09) * 5.0 if hit_flash_timer > 0.0 else 0.0

func _physics_process(delta: float) -> void:
	ink_spray_slow_time = maxf(0.0, ink_spray_slow_time - delta)
	dash_timer = maxf(0.0, dash_timer - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	dash_ghost_timer = maxf(0.0, dash_ghost_timer - delta)
	invincible_timer = maxf(0.0, invincible_timer - delta)
	hitstun_timer = maxf(0.0, hitstun_timer - delta)
	block_hit_timer = maxf(0.0, block_hit_timer - delta)
	jump_startup_timer = maxf(0.0, jump_startup_timer - delta)
	landing_timer = maxf(0.0, landing_timer - delta)
	basic_cd = maxf(0.0, basic_cd - delta)
	if basic_cd <= 0.0:
		can_hit_cancel = false
	skill1_cd = maxf(0.0, skill1_cd - delta)
	skill2_cd = maxf(0.0, skill2_cd - delta)
	action_anim_timer = maxf(0.0, action_anim_timer - delta)
	_tick_basic_strike(delta)
	skill1_buffer_timer = maxf(0.0, skill1_buffer_timer - delta)
	_isfp_turn_grace_timer = maxf(0.0, _isfp_turn_grace_timer - delta)
	if paint_slow_timer > 0.0:
		paint_slow_timer = maxf(0.0, paint_slow_timer - delta)
		if paint_slow_timer <= 0.0:
			paint_slow_mult = 1.0
	if paint_slip_timer > 0.0:
		paint_slip_timer = maxf(0.0, paint_slip_timer - delta)
		if is_on_floor():
			velocity.x = move_toward(velocity.x, paint_slip_dir * 180.0, 900.0 * delta)
	if isfp_startup_step_timer > 0.0:
		isfp_startup_step_timer = maxf(0.0, isfp_startup_step_timer - delta)
		if is_on_floor() and absf(velocity.x) < 220.0:
			velocity.x = facing * 120.0

	# ---------------------------------------------------------------
	# 攻击判定生效窗口（Active）与取消窗口（Cancel Window）
	# ---------------------------------------------------------------
	if action_anim_state == "light" and isfp_light_active:
		var elapsed_time: float = 0.20 - action_anim_timer
		# 第 7-9 帧（0.10s <= t <= 0.15s）：激活稳定单次轻击判定
		if elapsed_time >= 5.0 * COMBAT_FRAME - 0.0001 and elapsed_time <= 0.15 and not light_attack_hit_registered:
			_check_isfp_light_hitbox()
			_fire_basic_weapon()
		# 取消窗口：从第 8 帧（命中确认后）或后摇阶段（第 8-12 帧，t >= 0.116s）允许立即派生取消
		if has_hit_target_in_attack:
			can_cancel_attack = true
	elif action_anim_state == "paint_light" and not paint_light_fired and action_anim_timer > 0.0:
		if hitstun_timer > 0.0:
			action_anim_timer = 0.0
			action_anim_state = ""
		elif action_anim_timer <= 0.0751:
			_launch_paint_light_orb()
			_fire_basic_weapon()
	elif action_anim_state == "heavy" and isfp_heavy_active:
		var elapsed_heavy: float = 0.38 - action_anim_timer
		# 重击判定生效期（第 5-8 帧，0.17s <= t <= 0.31s）：向前重击覆盖
		if elapsed_heavy >= 0.17 and elapsed_heavy <= 0.31 and not heavy_attack_hit_registered:
			_check_isfp_heavy_hitbox()
			_fire_basic_weapon()
		# 重击取消窗口：命中确认后（On-Hit Cancel）或后摇阶段（第 10 帧起，t >= 0.33s）允许衔接 dash、技能与大招
		if has_hit_target_in_attack:
			can_cancel_attack = true
	elif action_anim_state == "skill1" and isfp_skill1_active:
		# 第 5-8 帧准时生成投射物
		if (action_anim_timer <= 0.134 or isfp_skill1_projectile_spawned) and not isfp_skill1_projectile_spawned:
			_spawn_isfp_paint_blob()
		# 收招与取消（最后 3 帧，剩余时间 <= 0.05s 时对应第 10-12 帧）：开放提前取消窗口
		if action_anim_timer <= 0.05:
			can_cancel_attack = true
	elif (action_anim_state == "light" or action_anim_state == "heavy" or action_anim_state == "skill1") and has_hit_target_in_attack:
		can_cancel_attack = true
	elif action_anim_timer <= 0.0:
		can_cancel_attack = false
		isfp_light_active = false
		isfp_heavy_active = false
		isfp_skill1_active = false
		isfp_skill1_projectile_spawned = false
		light_attack_hit_registered = false
		heavy_attack_hit_registered = false
	coyote_timer = maxf(0.0, coyote_timer - delta)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	attack_buffer_timer = maxf(0.0, attack_buffer_timer - delta)
	parry_window_timer = maxf(0.0, parry_window_timer - delta)
	_tech_window_timer = maxf(0.0, _tech_window_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	aegis_buff_timer = maxf(0.0, aegis_buff_timer - delta)
	glide_buff_timer = maxf(0.0, glide_buff_timer - delta)
	if hitstun_timer <= 0.0:
		_wall_bounced_in_stun = false
	if shield_broken_timer > 0.0:
		shield_broken_timer = maxf(0.0, shield_broken_timer - delta)
		if shield_broken_timer <= 0.0:
			shield_hp = 55.0

	if _combo_expire_timer > 0.0:
		_combo_expire_timer = maxf(0.0, _combo_expire_timer - delta)
		if _combo_expire_timer <= 0.0:
			current_combo_hits = 0
			current_combo_damage = 0
			GameManager.combo_updated.emit(player_index, 0, 0)

	_update_hit_flash(delta)
	if battle_locked or is_ko or is_instance_valid(isfp_ultimate_owner):
		_end_ink_field()
	if paint_counter != null and (battle_locked or is_ko):
		paint_counter.finish()

	if paint_ultimate != null and paint_ultimate.active:
		return
	if is_instance_valid(isfp_ultimate_owner) and not is_ko and not battle_locked:
		_play_anim("hit")
		queue_redraw()
		return

	if is_instance_valid(_ink_field_owner):
		if _ink_field_owner._ink_field_time > 0.0 and not is_ko and not battle_locked and global_position.distance_to(_ink_field_owner.global_position) <= INK_FIELD_RADIUS:
			_restore_ink_field_proportions()
			var front_x := clampf(_ink_field_owner.global_position.x + float(_ink_field_owner.facing) * INK_FIELD_FRONT_OFFSET, 220.0, 1580.0)
			velocity.x = clampf((front_x - global_position.x) / delta, -230.0, 230.0)
			velocity.y = 0.0 if is_on_floor() else velocity.y + gravity_force * delta
			move_and_slide()
			_advance_anim(delta)
			return
		_ink_field_owner = null

	# 攻击框生效时间倒计时，时间一到自动关闭 Hitbox
	if hitbox_active_timer > 0.0:
		hitbox_active_timer -= delta
		if hitbox_active_timer <= 0.0 and hitbox_col:
			hitbox_col.disabled = true

	if rig != null and rig.visible:
		rig.move_velocity = velocity
		rig.is_grounded = is_on_floor()

	if is_ko:
		guarding = false
		charging_slot = ""
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if not is_on_floor():
			velocity.y += gravity_force * delta
		move_and_slide()
		global_position.x = clampf(global_position.x, 220.0, 1580.0)
		if (rig != null and rig.visible) or _sheet_textures.has("ko"):
			_play_anim("ko")
		elif _sheet_textures.has("hit"):
			_play_anim("hit")
		_advance_anim(delta)
		queue_redraw()
		return

	if battle_locked:
		guarding = false
		charging_slot = ""
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		if not is_on_floor():
			velocity.y += gravity_force * delta
		move_and_slide()
		_play_anim("idle")
		_advance_anim(delta)
		queue_redraw()
		return

	if is_on_floor():
		coyote_timer = 0.10
		air_jumps_left = 1

	var inp: Dictionary = _read_inputs()
	if _process_directional_action(delta, inp):
		return
	_apply_combat_input_buffer(delta, inp)
	if _ink_field_time > 0.0:
		if _tick_ink_field(delta, inp):
			return
		for key in _ink_field_inputs:
			inp[key] = true
		_ink_field_inputs.clear()
	var can_act: bool = hitstun_timer <= 0.0 and shield_broken_timer <= 0.0
	var horiz: float = float(inp["horiz"])
	var guard_held: bool = bool(inp["guard_held"])
	var up_pressed: bool = bool(inp["up_just"])
	var up_held: bool = bool(inp["up_held"])
	last_horiz_input = horiz
	last_up_held = up_held

	if paint_counter != null:
		if paint_counter.active:
			if paint_counter.tick(delta, inp):
				queue_redraw()
				return
		elif can_act and bool(inp["skill2_just"]) and skill2_cd <= 0.0 and dash_timer <= 0.0 and charging_slot == "" and (action_anim_timer <= 0.0 or can_cancel_attack):
			if guard_held:
				paint_counter.start_parry()
			elif up_held:
				jump_buffer_timer = 0.0
				paint_counter.start_up_dash()
			elif horiz != 0.0:
				var h_dir := int(signf(horiz))
				if _isfp_turn_grace_timer > 0.0 and h_dir != _isfp_prev_facing:
					facing = _isfp_prev_facing
					_update_facing_visual()
					_isfp_turn_grace_timer = 0.0
					paint_counter.start_backstep()
				elif h_dir == facing:
					paint_counter.start_inspiration_dash()
				else:
					paint_counter.start_backstep()
			else:
				paint_counter.start_instant_counter()
			paint_counter.tick(delta, inp)
			queue_redraw()
			return

	# 受击硬直期间按下闪避键（L/3）预存受身窗口，落地瞬间触发无敌受身翻滚
	if hitstun_timer > 0.0 and bool(inp["dash_just"]):
		_tech_window_timer = 0.18

	if up_pressed:
		jump_buffer_timer = 0.12
	if bool(inp["light_just"]):
		attack_buffer_type = "light"
		attack_buffer_timer = COMBAT_INPUT_BUFFER
	elif bool(inp["heavy_just"]):
		attack_buffer_type = "heavy"
		attack_buffer_timer = COMBAT_INPUT_BUFFER
	if bool(inp["skill1_just"]):
		skill1_buffer_timer = COMBAT_INPUT_BUFFER

	if guard_held and not _was_guard_held and is_on_floor() and can_act and shield_hp > 0.0:
		parry_window_timer = 0.14
	_was_guard_held = guard_held

	# 0. 必杀大招（O / 6，满 100 能量可释放，可从普攻/重击命中确认取消中顺畅派生）
	if can_act and charging_slot == "" and dash_timer <= 0.0 and ep >= 100.0 and bool(inp["ult_just"]):
		if can_cancel_attack and (action_anim_state == "light" or action_anim_state == "heavy" or action_anim_state == "skill1"):
			action_anim_timer = 0.0
			action_anim_state = ""
			can_cancel_attack = false
		ep = 100.0 if practice_full_energy else 0.0
		guarding = false
		on_ultimate_cast()
		if paint_ultimate != null and paint_ultimate.active:
			return
	# 1. 蓄力小技能处理（支持方向键派生，或由普攻/重击取消窗口提前中断后摇派生）
	elif _process_charge_skill(delta, can_act, horiz, guard_held, up_held, inp):
		if can_cancel_attack and (action_anim_state == "light" or action_anim_state == "heavy" or action_anim_state == "skill1"):
			action_anim_timer = 0.0
			action_anim_state = ""
			can_cancel_attack = false
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	elif can_act:
		# 攻击后摇取消窗口：允许立即取消并衔接 dash（闪避）
		var allow_dash_cancel: bool = can_cancel_attack and (action_anim_state == "light" or action_anim_state == "heavy" or action_anim_state == "skill1") and bool(inp["dash_just"])
		if allow_dash_cancel:
			action_anim_timer = 0.0
			action_anim_state = ""
			can_cancel_attack = false

		# 2. 单向平台下+跳快速穿落 / 护盾防御（带护盾耐久消耗与破防）
		if is_on_floor() and guard_held and up_pressed and global_position.y < 520.0:
			global_position.y += 8.0
			jump_buffer_timer = 0.0
		else:
			guarding = is_on_floor() and guard_held and dash_timer <= 0.0 and shield_hp > 0.0 and shield_broken_timer <= 0.0

		# 2.5 空中快速下落（Fast-Fall）与空中下砸（Down-Slam：空中 S/↓ + 重击）
		if not is_on_floor() and charging_slot == "" and dash_timer <= 0.0:
			if guard_held and bool(inp["heavy_just"]) and not air_slamming and basic_cd <= 0.0:
				air_slamming = true
				fast_falling = false
				attack_buffer_timer = 0.0
				basic_cd = 0.55
				action_anim_state = "heavy"
				action_anim_timer = 0.45
				velocity = Vector2(facing * 120.0, 960.0)
				trigger_squash(0.76, 1.30)
				_play_anim("heavy", true)
				AudioManager.play_sfx("air_slam", -2.5)
			elif guard_held and velocity.y > 40.0 and not fast_falling and not air_slamming:
				fast_falling = true
				velocity.y = maxf(velocity.y, 460.0)

		# 3. 冲刺 / 闪避（L / 3）
		if bool(inp["dash_just"]) and dash_cd <= 0.0 and not guarding:
			dash_dir = int(signf(horiz)) if horiz != 0.0 else facing
			facing = dash_dir
			dash_timer = _get_dash_duration()
			dash_cd = 0.85
			invincible_timer = 0.24 if _use_blink_dash() else 0.16
			dash_ghost_timer = 0.0
			if not _use_blink_dash():
				trigger_squash(1.22, 0.84)
			_update_facing_visual()
			AudioManager.play_sfx("tech_roll" if _use_blink_dash() else "dash", -3.5, randf_range(0.95, 1.08))
			var vfx := BattleVFX.get_current(get_tree())
			if vfx:
				vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0 if _use_blink_dash() else -32.0), theme_color, 8.0, 58.0 if _use_blink_dash() else 48.0, 0.22, 3.5)
				if _use_blink_dash():
					vfx.spawn_ember_burst(global_position + Vector2(0.0, -48.0), Color("#6ee7b7"), 10)

		# 4. 水平移动、土狼跳与二段跳
		var eff_speed: float = _get_effective_move_speed()
		if dash_timer > 0.0:
			if _use_blink_dash():
				_process_blink_dash(delta)
			else:
				velocity.x = dash_dir * eff_speed * 2.2
				# 冲刺取消：冲刺中段可直接取消派生轻/重击！
				if dash_timer < 0.16 and basic_cd <= 0.0 and attack_buffer_timer > 0.0:
					dash_timer = 0.0
					attack_buffer_timer = 0.0
					if attack_buffer_type == "light":
						_perform_light_attack()
						_weapon_strike = "light"
					else:
						_perform_heavy_attack()
						_weapon_strike = "heavy"
				elif dash_ghost_timer <= 0.0 and not _uses_isfp_dash_sheet():
					dash_ghost_timer = 0.042
					var vfx := BattleVFX.get_current(get_tree())
					if vfx:
						if rig != null and rig.visible:
							rig.spawn_ghost_into(vfx, theme_color, 0.22)
						else:
							vfx.spawn_ghost(sprite, theme_color, 0.22)
		elif not guarding:
			# 普攻前摇阶段（Startup 第 1-6 帧）与重击起手允许角色微调朝向与微量惯性移动；其余攻击动作锁死转向
			var in_light_startup: bool = action_anim_state == "light" and isfp_light_active and (0.20 - action_anim_timer < 0.10)
			var in_heavy_startup: bool = action_anim_state == "heavy" and isfp_heavy_active and (0.38 - action_anim_timer < 0.12)
			var in_skill1_startup: bool = action_anim_state == "skill1" and isfp_skill1_active and (0.20 - action_anim_timer < 0.067)
			var can_move_facing: bool = action_anim_timer <= 0.0 or in_light_startup or in_heavy_startup or in_skill1_startup
			if horiz != 0.0:
				if can_move_facing:
					var new_facing: int = int(signf(horiz))
					if new_facing != facing:
						_isfp_prev_facing = facing
						_isfp_turn_grace_timer = 0.16
						facing = new_facing
						_update_facing_visual()
				if action_anim_timer <= 0.0:
					velocity.x = horiz * eff_speed
				elif in_light_startup or in_heavy_startup or in_skill1_startup:
					velocity.x = move_toward(velocity.x, horiz * eff_speed * 0.45, 1200.0 * delta)
				else:
					velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			elif player_index == 1 and not is_ai_controlled and action_anim_timer <= 0.0:
				velocity.x = 0.0
			else:
				velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			if absf(velocity.x) < 5.0 and horiz == 0.0:
				velocity.x = 0.0
			# 地面跳（含土狼时间 + 跳跃缓冲）
			var jump_chord_ready := fighter_id != "isfp" or not up_held or jump_buffer_timer <= 0.055
			if jump_buffer_timer > 0.0 and coyote_timer > 0.0 and jump_chord_ready:
				velocity.y = -jump_force
				coyote_timer = 0.0
				jump_buffer_timer = 0.0
				jump_startup_timer = 0.14
				trigger_squash(0.84, 1.18)
				AudioManager.play_sfx("swing_light", -10.0, 1.35)
				_play_anim("jump", true)
			# 空中二段跳
			elif up_pressed and not is_on_floor() and air_jumps_left > 0:
				air_jumps_left -= 1
				velocity.y = -jump_force * 0.90
				jump_buffer_timer = 0.0
				jump_startup_timer = 0.12
				trigger_squash(0.86, 1.18)
				AudioManager.play_sfx("jump_double", -5.0, randf_range(0.96, 1.08))
				_play_anim("jump", true)
				var vfx := BattleVFX.get_current(get_tree())
				if vfx:
					vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -8.0), Color("#e2e8f0"), 10.0, 56.0, 0.22, 3.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)

		# 5. 普攻（J/1）与重击（K/2）（带预输入缓冲 + 命中取消重击派生）
		var allow_light_cancel: bool = can_cancel_attack and action_anim_state == "light" and attack_buffer_timer > 0.0 and basic_cd <= 0.0
		var allow_heavy_cancel: bool = can_cancel_attack and action_anim_state == "heavy" and attack_buffer_timer > 0.0 and basic_cd <= 0.0
		var allow_hit_heavy_cancel: bool = can_hit_cancel and attack_buffer_timer > 0.0 and attack_buffer_type == "heavy"
		var basic_ready := action_anim_timer <= 0.0 or can_cancel_attack
		if (basic_ready and not guarding and dash_timer <= 0.0 and basic_cd <= 0.0 and attack_buffer_timer > 0.0) or allow_light_cancel or allow_heavy_cancel or allow_hit_heavy_cancel:
			if allow_light_cancel or allow_heavy_cancel or allow_hit_heavy_cancel:
				action_anim_timer = 0.0
				action_anim_state = ""
				can_cancel_attack = false
				can_hit_cancel = false
			attack_buffer_timer = 0.0
			if attack_buffer_type == "light":
				_perform_light_attack()
				_weapon_strike = "light"
			else:
				_perform_heavy_attack()
				_weapon_strike = "heavy"
	else:
		guarding = false
		# 空中受击方向影响（DI）：受击硬直时按左右方向微调击飞轨迹
		if hitstun_timer > 0.0 and horiz != 0.0:
			velocity.x += horiz * 280.0 * delta
		if paint_counter_knockback and hitstun_timer > 0.0:
			velocity.x *= pow(0.84, delta * 60.0)
		else:
			paint_counter_knockback = false
			velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)

	# 护盾耐久消耗与自动恢复
	if guarding:
		if aegis_buff_timer <= 0.0:
			shield_hp = maxf(0.0, shield_hp - 18.0 * delta)
		if shield_hp <= 0.0:
			_trigger_shield_break()
	elif shield_broken_timer <= 0.0:
		shield_hp = minf(100.0, shield_hp + 16.0 * delta)

	# 重力与移动碰撞（支持快落 1.65x、空砸 1.35x 与风铃花翼滑翔缓降）
	if not is_on_floor():
		var is_gliding: bool = glide_buff_timer > 0.0 and last_up_held and velocity.y > 0.0 and not fast_falling and not air_slamming
		var grav_mult: float = 1.65 if fast_falling else (1.35 if air_slamming else (0.28 if is_gliding else 1.0))
		velocity.y += gravity_force * grav_mult * delta
		if is_gliding:
			velocity.y = minf(velocity.y, 175.0)
	move_and_slide()

	# 墙角弹墙（Wall Bounce）：高速受击撞到舞台左右边界时触发反弹连段机会
	if hitstun_timer > 0.0 and not paint_counter_knockback and not _wall_bounced_in_stun and (global_position.x <= 224.0 or global_position.x >= 1576.0) and absf(velocity.x) > 340.0:
		_wall_bounced_in_stun = true
		velocity.x = -velocity.x * 0.72
		velocity.y = minf(velocity.y, -280.0)
		hitstun_timer += 0.16
		trigger_squash(0.75, 1.28)
		AudioManager.play_sfx("wall_bounce", -2.0)
		GameManager.trigger_shake(7.5, 0.14, Vector2(signf(velocity.x), 0.0))
		var wb_vfx := BattleVFX.get_current(get_tree())
		if wb_vfx:
			var wx: float = 224.0 if global_position.x <= 224.0 else 1576.0
			wb_vfx.spawn_wall_impact(Vector2(wx, global_position.y - 48.0), signf(velocity.x), Color("#38bdf8"))
			wb_vfx.spawn_shockwave_ring(Vector2(wx, global_position.y - 48.0), Color("#38bdf8"), 12.0, 96.0, 0.25, 5.0)
			wb_vfx.spawn_floating_text(global_position + Vector2(0.0, -108.0), "WALL BOUNCE!", Color("#38bdf8"), 1.15)
	global_position.x = clampf(global_position.x, 220.0, 1580.0)

	# 落地反馈检测（空砸冲击波 / 受身无敌翻滚 / 普通落地）
	var on_floor_now: bool = is_on_floor()
	if on_floor_now and not _was_on_floor:
		fast_falling = false
		if air_slamming:
			air_slamming = false
			landing_timer = 0.22
			trigger_squash(1.36, 0.68)
			_trigger_air_slam_impact()
		elif hitstun_timer > 0.0 and _tech_window_timer > 0.0:
			_tech_window_timer = 0.0
			hitstun_timer = 0.0
			invincible_timer = 0.28
			var roll_dir: int = int(signf(horiz)) if horiz != 0.0 else -facing
			dash_dir = roll_dir
			dash_timer = 0.18
			velocity = Vector2(float(roll_dir) * 420.0, 0.0)
			trigger_squash(1.24, 0.80)
			AudioManager.play_sfx("tech_roll", -2.5)
			var tech_vfx := BattleVFX.get_current(get_tree())
			if tech_vfx:
				tech_vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -24.0), Color("#34d399"), 10.0, 74.0, 0.22, 4.0)
				tech_vfx.spawn_floating_text(global_position + Vector2(0.0, -96.0), "受身 TECH!", Color("#34d399"), 1.08)
				if sprite and sprite.visible and not (_uses_isfp_dash_sheet() and anim_player.assigned_animation == "dash"):
					tech_vfx.spawn_ghost(sprite, Color("#34d399"), 0.24)
		else:
			landing_timer = 0.14
			trigger_squash(1.18, 0.82)
	_was_on_floor = on_floor_now

	# 60fps 2D 挤压拉伸、呼吸律动与运动前倾（脚底锚定不离地）
	_breath_time += delta
	_juice_scale = _juice_scale.lerp(Vector2.ONE, 1.0 - exp(-15.0 * delta))
	var target_rot: float = 0.0
	if hitstun_timer > 0.0:
		target_rot = -0.18 * float(facing)
	elif dash_timer > 0.0:
		target_rot = 0.18 * float(dash_dir)
	elif absf(velocity.x) > 30.0 and is_on_floor():
		target_rot = 0.06 * signf(velocity.x)
	_juice_rot = lerpf(_juice_rot, target_rot, 1.0 - exp(-16.0 * delta))

	# 自动同步战斗精灵动画状态
	_sync_animation_state()
	var isfp_skill1_pose: bool = fighter_id == "isfp" and anim_player != null and (
		(charging_slot == "skill1" and anim_player.assigned_animation == "skill1_charge")
		or (action_anim_timer > 0.0 and action_anim_state == "skill1" and anim_player.assigned_animation == "skill1")
	)
	if not isfp_skill1_pose:
		_advance_anim(delta)

	if sprite and sprite.visible:
		var use_fake_breath: bool = not isfp_skill1_pose and (_sheet_textures.is_empty() or (_current_anim == "idle" and int((_sheet_configs.get("idle", {}) as Dictionary).get("frames", 1)) <= 1))
		var breath_sy: float = 1.0 + sin(_breath_time * 3.8) * 0.025 if use_fake_breath else 1.0
		var breath_sx: float = 1.0 - sin(_breath_time * 3.8) * 0.015 if use_fake_breath else 1.0
		var final_sx: float = 1.0 if isfp_skill1_pose else _juice_scale.x * breath_sx
		var final_sy: float = 1.0 if isfp_skill1_pose else _juice_scale.y * breath_sy
		sprite.scale = Vector2(_base_sprite_scale.x * final_sx, _base_sprite_scale.y * final_sy)
		sprite.position.y = -target_sprite_height * 0.5 * final_sy + 4.0
		var sheet_cfg: Dictionary = _sheet_configs.get(_current_anim, {})
		if fighter_id == "enfj" and sheet_cfg.has("body_reference_height") and sprite.texture != null:
			sprite.scale = _base_sprite_scale
			var cell_height := sprite.texture.get_height() / float(sprite.vframes)
			sprite.position.y = -(cell_height * 0.5 - 3.0) * sprite.scale.y + 4.0
		if fighter_id == "isfp" and anim_player != null:
			if anim_player.assigned_animation == "dash":
				sprite.position.y = -204.0 * sprite.scale.y
			elif anim_player.assigned_animation == "paint_light":
				sprite.position.y = -189.0 * sprite.scale.y
			elif _uses_paint_guard() and String(anim_player.assigned_animation).begins_with("guard_"):
				sprite.position.y = -215.0 * sprite.scale.y
		sprite.rotation = 0.0 if isfp_skill1_pose else _juice_rot

	queue_redraw()

func _uses_paint_guard() -> bool:
	return fighter_id == "isfp" and anim_player != null and anim_player.has_animation("guard_enter")

func _play_paint_guard_impact() -> void:
	if _uses_paint_guard() and guarding:
		_play_anim("guard_impact", true)

func _sync_animation_state() -> void:
	var has_rig: bool = rig != null and rig.visible
	if hitstun_timer > 0.0 and (has_rig or _sheet_textures.has("hit")):
		_play_anim("hit")
	elif charging_slot != "":
		if fighter_id == "isfp" and charging_slot == "skill1" and charge_dir == "up":
			_play_anim("idle")
			return
		var charge_anim_name := charging_slot + "_charge"
		if anim_player and anim_player.has_animation(charge_anim_name):
			_play_anim(charge_anim_name)
		elif _sheet_textures.has(charge_anim_name):
			_play_anim(charge_anim_name)
	elif block_hit_timer > 0.0 and not _uses_paint_guard() and (has_rig or _sheet_textures.has("block_hit")):
		_play_anim("block_hit")
	elif dash_timer > 0.0:
		_play_anim("dash")
	elif guarding:
		if _uses_paint_guard():
			var previous := anim_player.assigned_animation
			if block_hit_timer > 0.0:
				_play_anim("guard_impact")
			elif previous == &"guard_enter" and anim_player.is_playing():
				pass
			elif previous in [&"guard_enter", &"guard_hold", &"guard_impact"]:
				_play_anim("guard_hold")
			else:
				_play_anim("guard_enter", true)
		else:
			_play_anim("guard")
	elif action_anim_timer > 0.0 and action_anim_state != "":
		if action_anim_state == "stance_shift" or (action_anim_state == "ultimate" and fighter_id == "infj" and not _sheet_textures.has("ultimate")):
			_play_anim("skill")
		elif action_anim_state == "ultimate" and not ((anim_player and anim_player.has_animation("ultimate")) or _sheet_textures.has("ultimate")):
			_play_anim("heavy")
		else:
			_play_anim(action_anim_state)
	elif _uses_paint_guard() and is_on_floor() and shield_broken_timer <= 0.0 and anim_player.assigned_animation in [&"guard_enter", &"guard_hold", &"guard_impact"]:
		block_hit_timer = 0.0
		_play_anim("guard_release", true)
	elif _uses_paint_guard() and is_on_floor() and shield_broken_timer <= 0.0 and anim_player.current_animation == &"guard_release" and anim_player.is_playing():
		pass
	elif not is_on_floor():
		if jump_startup_timer > 0.0 and (has_rig or _sheet_textures.has("jump_startup")):
			_play_anim("jump_startup")
		elif velocity.y > 60.0 and anim_player and anim_player.has_animation("fall") and not (anim_player.current_animation == "jump" and anim_player.is_playing() and anim_player.current_animation_position < 0.40):
			# 在中层或高层下落时（未主动起跳，或起跳上升期结束后进入下落阶段），切换到专属下落动画帧
			_play_anim("fall")
		else:
			_play_anim("jump")
	elif landing_timer > 0.0 and absf(velocity.x) <= 25.0 and (has_rig or _sheet_textures.has("landing")):
		_play_anim("landing")
	elif absf(velocity.x) > 20.0:
		_play_anim("walk")
	else:
		_play_anim("idle")

func _perform_light_attack() -> void:
	_melee_contacts.clear()
	var is_isfp := fighter_id == "isfp"
	has_hit_target_in_attack = false
	can_cancel_attack = false
	light_attack_hit_registered = false

	if fighter_id == "isfp" and anim_player != null and anim_player.has_animation("paint_light") and _standing_in_own_paint():
		isfp_light_active = false
		paint_light_fired = false
		action_anim_state = "paint_light"
		action_anim_timer = 0.20
		basic_cd = 0.20
		velocity.x = 0.0
		_play_anim("paint_light", true)
		return

	if is_isfp:
		# 严格 12 帧（60 FPS = 0.20s）时间轴切片
		action_anim_state = "light"
		action_anim_timer = 0.20
		basic_cd = 0.20
		isfp_light_active = true
		isfp_startup_step_timer = 0.034 # 第 1-2 帧微弱前进惯性/滑步补偿（~2 帧）
		if is_on_floor():
			velocity.x = facing * 120.0
		_play_anim("light", true)
		trigger_squash(1.08, 0.94)
		# 纯净保留 fighter_light 自身美术表现，移除额外叠加的弧光，甩笔声效清脆跟手
		AudioManager.play_sfx("swing_light", -6.0, randf_range(0.96, 1.08))
	else:
		basic_cd = 0.28 / _get_attack_speed_mult()
		action_anim_state = "light"
		action_anim_timer = 0.26 / _get_attack_speed_mult()
		isfp_light_active = false
		_play_anim("light", true)
		trigger_squash(1.12, 0.90)
		spawn_slash_arc(-65.0, 48.0, 90.0, theme_color.lightened(0.25), 0.14)
		AudioManager.play_sfx("swing_light", -6.0, randf_range(0.94, 1.1))
		_queue_basic_strike(6, 8, 2, _perform_melee.bind(8, Vector2(facing * 240.0, -120.0), false))

func _standing_in_own_paint() -> bool:
	if not is_on_floor():
		return false
	for node in get_tree().get_nodes_in_group("paint_puddles"):
		var puddle := node as PaintPuddleHazard
		if puddle != null and puddle.owner_fighter == self and puddle.contains_feet(global_position):
			return true
	return false

func _launch_paint_light_orb() -> void:
	paint_light_fired = true
	var orb := MysticOrbProjectile.new()
	orb.owner_fighter = self
	orb.sprite_texture = load("res://assets/fighters/isfp/newframes/paint_orb.png") as Texture2D
	orb.damage = 8
	orb.velocity = Vector2(760.0 * facing, 0.0)
	orb.knockback = Vector2(220.0 * facing, -90.0)
	orb.hit_radius = 32.0
	orb.max_lifetime = 0.68
	orb.position = get_parent().to_local(global_position + Vector2(62.0 * facing, -74.0))
	get_parent().add_child(orb)
	AudioManager.play_sfx("swing_light", -6.0)

func _check_isfp_light_hitbox() -> void:
	if light_attack_hit_registered:
		return
	var reach := 88.0 if action_anim_timer <= 0.084 else 76.0
	var hit := _check_attack_box(Rect2(-8.0, -96.0, reach + 8.0, 48.0), 8, Vector2(facing * 220.0, -90.0), false, true)
	if hit:
		light_attack_hit_registered = true
		has_hit_target_in_attack = true
		can_cancel_attack = true
		basic_cd = minf(basic_cd, maxf(0.0, 8.0 * COMBAT_FRAME - (0.20 - action_anim_timer)))

func _perform_heavy_attack() -> void:
	_melee_contacts.clear()
	var is_isfp := fighter_id == "isfp"
	has_hit_target_in_attack = false
	can_cancel_attack = false
	heavy_attack_hit_registered = false

	if is_isfp:
		# 不等长帧率节奏（总计 0.38s）：前摇蓄势(0.17s) -> 强力下劈判定(0.17-0.31s) -> 顺畅收招(0.31-0.38s)
		action_anim_state = "heavy"
		action_anim_timer = 0.38
		basic_cd = 0.38
		isfp_heavy_active = true
		isfp_startup_step_timer = 0.05 # 前摇前踏步补偿（防止贴身空挥）
		if is_on_floor():
			velocity.x = facing * 150.0
		_play_anim("heavy", true)
		trigger_squash(1.18, 0.82)
		AudioManager.play_sfx("swing_heavy", -4.0, randf_range(0.92, 1.04))
	else:
		basic_cd = 0.48 / _get_attack_speed_mult()
		action_anim_state = "heavy"
		action_anim_timer = 0.36 / _get_attack_speed_mult()
		isfp_heavy_active = false
		_play_anim("heavy", true)
		trigger_squash(1.20, 0.85)
		spawn_slash_arc(-125.0, 55.0, 118.0, Color("#fde047"), 0.20)
		AudioManager.play_sfx("swing_heavy", -4.0, randf_range(0.92, 1.06))
		_queue_basic_strike(10, 14, 2, _perform_melee.bind(13, Vector2(facing * 360.0, -210.0), true))

func _check_isfp_heavy_hitbox() -> void:
	if heavy_attack_hit_registered:
		return
	var reach := 82.0 if action_anim_timer > 0.16 else 108.0
	var hit := _check_attack_box(Rect2(-6.0, -108.0, reach + 6.0, 62.0), 14, Vector2(facing * 340.0, -230.0), false, true)
	if hit:
		heavy_attack_hit_registered = true
		has_hit_target_in_attack = true
		can_cancel_attack = true
		can_hit_cancel = true

func _check_attack_box(local_box: Rect2, damage: int, knockback: Vector2, is_ultimate := false, deduplicate := false) -> bool:
	if facing < 0:
		local_box.position.x = -local_box.end.x
	return _check_world_attack_box(Rect2(global_position + local_box.position, local_box.size),
		damage, knockback, is_ultimate, deduplicate)

func _check_world_attack_box(attack_box: Rect2, damage: int, knockback: Vector2,
		is_ultimate := false, deduplicate := false, impact: Vector3 = Vector3.ZERO) -> bool:
	var fighters := get_tree().get_nodes_in_group("fighters")
	var hit := false
	for node in fighters:
		var opponent := node as BaseFighter
		if opponent != null and opponent != self and opponent.paint_counter != null:
			opponent.paint_counter.check_afterimage_attack(self, attack_box)
	for node in fighters:
		var target := node as BaseFighter
		if target == null or target == self or target.is_ko or target.battle_locked or target.hp <= 0:
			continue
		if target.invincible_timer > 0.0:
			continue
		var bounds := target.get_hurtbox_bounds()
		if bounds.has_area() and attack_box.intersects(bounds):
			var target_id := target.get_instance_id()
			if deduplicate and _melee_contacts.has(target_id):
				continue
			if deduplicate:
				_melee_contacts[target_id] = true
			if impact == Vector3.ZERO and target.guarding and not is_ultimate and int(signf(global_position.x - target.global_position.x)) == target.facing:
				_basic_blocked = true
			hit = target.take_damage(damage, knockback, self, is_ultimate, impact) or hit
			if hitstun_timer > 0.0 and impact != Vector3.ZERO:
				break
	return hit

func get_hurtbox_bounds() -> Rect2:
	var hurtbox := get_node("Hurtbox/CollisionShape2D") as CollisionShape2D
	var shape := hurtbox.shape as RectangleShape2D
	if hurtbox.disabled or shape == null:
		return Rect2()
	return hurtbox.global_transform * Rect2(-shape.size * 0.5, shape.size)

func apply_skill_pushback(knockback: Vector2) -> void:
	_interrupt_move_on_hit()
	velocity = knockback
	hitstun_timer = maxf(hitstun_timer, 0.2)

func _process_directional_action(_delta: float, _input: Dictionary) -> bool:
	return false

func _on_battle_locked() -> void:
	pass

func _process_charge_skill(delta: float, can_act: bool, horiz: float, guard_held: bool, up_held: bool, inp: Dictionary) -> bool:
	if not can_act:
		charging_slot = ""
		return false

	var aim := ""
	if up_held:
		aim = "up"
	elif guard_held:
		aim = "down"
	elif horiz != 0.0:
		aim = "forward" if int(signf(horiz)) == facing else "back"

	if charging_slot != "":
		var held: bool = bool(inp["skill1_held"]) if charging_slot == "skill1" else bool(inp["skill2_held"])
		if aim != "" and not (fighter_id == "isfp" and charging_slot == "skill1"):
			charge_dir = aim
		charge_elapsed = minf(1.05, charge_elapsed + delta)
		charge_level = 3 if charge_elapsed >= 0.95 else (2 if charge_elapsed >= 0.42 else 1)
		if charge_level > _last_charge_level:
			_last_charge_level = charge_level
			AudioManager.play_sfx("charge_%d" % charge_level, -3.5)
			var vfx := BattleVFX.get_current(get_tree())
			if vfx:
				var ring_col := Color("#facc15") if charge_level >= 3 else Color("#38bdf8")
				if charging_slot != "skill1" or fighter_id != "isfp":
					vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), ring_col, 14.0, 74.0, 0.22, 4.0)
				vfx.spawn_floating_text(global_position + Vector2(0.0, -110.0), "MAX 蓄力!" if charge_level >= 3 else "LV.2 蓄力!", ring_col, 0.92)

		# ISFP U技能（Skill 1）彩色粒子不规则向笔尖聚拢效果更新
		if charging_slot == "skill1" and fighter_id == "isfp" and charge_dir == "up" and paint_counter != null:
			paint_counter.update_upper_paint_charge(delta, charge_elapsed)
		elif charging_slot == "skill1" and (fighter_id == "isfp" or (anim_player and anim_player.has_animation("skill1_charge"))):
			_update_isfp_charge_particles(delta)

		if not held:
			var slot := charging_slot
			var lv := charge_level
			var d := charge_dir
			_pending_isfp_skill1_charge_time = charge_elapsed
			charging_slot = ""
			_charge_particles.clear()
			if paint_counter != null:
				paint_counter.queue_redraw()
			on_charge_skill_release(slot, lv, d)
			if practice_skip_skill_cooldowns:
				skill1_cd = 0.0
				skill2_cd = 0.0
			if fighter_id == "isfp" and slot == "skill1":
				guarding = false
				return true
		return charging_slot != ""

	var trigger_skill1: bool = (bool(inp["skill1_just"]) or skill1_buffer_timer > 0.0) and skill1_cd <= 0.0
	if trigger_skill1:
		skill1_buffer_timer = 0.0
		if fighter_id == "isfp":
			if horiz != 0.0 and not up_held and not guard_held:
				var h_dir := int(signf(horiz))
				if _isfp_turn_grace_timer > 0.0 and h_dir != _isfp_prev_facing:
					facing = _isfp_prev_facing
					_update_facing_visual()
					_isfp_turn_grace_timer = 0.0
					aim = "back"
			if aim != "" and aim != "up":
				_perform_isfp_dir_skill1(aim)
				if practice_skip_skill_cooldowns:
					skill1_cd = 0.0
				return true
		charging_slot = "skill1"
		charge_elapsed = 0.0
		charge_level = 1
		_last_charge_level = 1
		charge_dir = aim if aim != "" else "neutral"
		if fighter_id == "isfp" and aim == "up":
			jump_buffer_timer = 0.0
			jump_startup_timer = 0.0
			velocity.x = 0.0
		AudioManager.play_sfx("charge_1", -7.0)
		return true
	if paint_counter == null and bool(inp["skill2_just"]) and skill2_cd <= 0.0:
		charging_slot = "skill2"
		charge_elapsed = 0.0
		charge_level = 1
		_last_charge_level = 1
		charge_dir = aim if aim != "" else "neutral"
		AudioManager.play_sfx("charge_1", -7.0)
		return true
	return false

# 各角色子类重写此方法，实现完全不同的蓄力与方向派生效果
func on_charge_skill_release(slot: String, level: int, dir: String) -> void:
	var vfx := BattleVFX.get_current(get_tree())
	if slot == "skill1":
		if fighter_id == "isfp" and dir == "up":
			_perform_isfp_dir_skill1("up")
			return
		if fighter_id == "isfp" or (anim_player and anim_player.has_animation("skill1")):
			_perform_isfp_skill1(level, dir, true)
			return
		skill1_cd = 2.8
		action_anim_state = "skill"
		action_anim_timer = 0.42
		_play_anim("skill", true)
		AudioManager.play_sfx("skill_wave", -3.0)
		if dir == "back":
			global_position.x = clampf(global_position.x - facing * 90.0, 220.0, 1580.0)
		if vfx:
			vfx.spawn_floating_text(global_position + Vector2(0.0, -108.0), "%s 技1·LV%d!" % [fighter_name, level], theme_color.lightened(0.2), 1.0)
		# 通用远程/近战差异化：NT/NF 发射能量灵弹，SJ/SP 发动突进冲击
		var meta: Dictionary = GameManager.get_fighter_meta(fighter_id)
		var grp: String = String(meta.get("group", "SP"))
		if grp == "NT" or grp == "NF":
			var orb := MysticOrbProjectile.new()
			orb.owner_fighter = self
			orb.global_position = global_position + Vector2(facing * 36.0, -54.0)
			var ang: float = deg_to_rad(-24.0) if dir == "up" else (deg_to_rad(14.0) if dir == "down" else 0.0)
			var spd: float = 580.0 + level * 70.0
			orb.velocity = Vector2(facing * cos(ang) * spd, sin(ang) * spd)
			orb.damage = 8 + level * 4
			orb.knockback = Vector2(facing * (240.0 + level * 60.0), -170.0)
			orb.orb_radius = 15.0 + level * 3.0
			orb.hit_radius = 30.0 + level * 4.0
			orb.tint_color = theme_color
			get_parent().add_child(orb)
		else:
			velocity.x = facing * (340.0 + level * 70.0)
			spawn_slash_arc(-110.0, 60.0, 118.0 + level * 12.0, theme_color.lightened(0.2), 0.22)
			_perform_melee(8 + level * 4, Vector2(facing * (260.0 + level * 75.0), -260.0 if dir == "down" else -160.0), level >= 2)
	else:
		skill2_cd = 6.0
		action_anim_state = "skill"
		action_anim_timer = 0.30
		_play_anim("skill", true)
		ep = minf(100.0, ep + 10.0 * level)
		AudioManager.play_sfx("aura_buff", -3.0)
		if vfx:
			vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), theme_color, 16.0, 118.0, 0.3, 5.0)
			vfx.spawn_floating_text(global_position + Vector2(0.0, -108.0), "性格共鸣 +%d EP" % int(10 * level), Color("#38bdf8"), 1.0)
		if level >= 2:
			_perform_melee(8 + level * 3, Vector2(facing * 380.0, -220.0), true)

func on_ultimate_cast() -> void:
	if paint_ultimate != null:
		paint_ultimate.start()
		return
	AudioManager.play_sfx("ult_cast", -1.5)
	action_anim_state = "ultimate"
	action_anim_timer = 0.55
	_play_anim("heavy", true)
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.play_ult_cutin(fighter_name, "%s · 性格觉醒奥义!" % fighter_name, GameManager.get_portrait_texture(fighter_id), theme_color, facing)
		vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), Color("#facc15"), 20.0, 190.0, 0.36, 7.0)
	GameManager.trigger_hitstop(0.18)
	_perform_melee(26, Vector2(facing * 520.0, -320.0), true, 175.0, true)

# Character-specific basic attacks schedule their active-frame callback here.
# Return true only for a clean hit; blocked attacks cannot unlock hit cancels.
func _queue_basic_strike(startup_frames: int, recovery_frames: int, whiff_extra_frames: int, strike: Callable) -> void:
	_basic_strike = strike
	_basic_startup = float(startup_frames) * COMBAT_FRAME / _get_attack_speed_mult()
	_basic_recovery = float(recovery_frames) * COMBAT_FRAME
	_basic_whiff_extra = float(whiff_extra_frames) * COMBAT_FRAME
	can_hit_cancel = false
	can_cancel_attack = false
	has_hit_target_in_attack = false
	var minimum_duration := _basic_startup + _basic_recovery
	basic_cd = maxf(basic_cd, minimum_duration)
	action_anim_timer = maxf(action_anim_timer, minimum_duration)

func _tick_basic_strike(delta: float) -> void:
	if not _basic_strike.is_valid():
		return
	if is_ko or battle_locked or hitstun_timer > 0.0 or is_instance_valid(_ink_field_owner):
		_basic_strike = Callable()
		return
	_basic_startup -= delta
	if _basic_startup > 0.00001:
		return
	var strike := _basic_strike
	_basic_strike = Callable()
	_basic_blocked = false
	var hit := bool(strike.call())
	_fire_basic_weapon()
	if not hit:
		var recovery := _basic_recovery + (0.0 if _basic_blocked else _basic_whiff_extra)
		basic_cd = maxf(basic_cd, recovery)
		action_anim_timer = maxf(action_anim_timer, recovery)

func _fire_basic_weapon() -> void:
	if _weapon_strike != "":
		var heavy := _weapon_strike == "heavy"
		_weapon_strike = ""
		_trigger_held_weapon_bonus(heavy)

func _apply_combat_input_buffer(delta: float, input: Dictionary) -> void:
	var attack_locked := action_anim_timer > 0.0 and (action_anim_state.begins_with("light") or action_anim_state.begins_with("heavy") or action_anim_state == "paint_light") and not can_cancel_attack
	var locked := attack_locked or hitstun_timer > 0.0 or shield_broken_timer > 0.0
	for key in ["dash_just", "skill1_just", "skill2_just", "ult_just"]:
		if _combat_buffer.has(key):
			_combat_buffer[key] -= delta
			if _combat_buffer[key] <= 0.0:
				_combat_buffer.erase(key)
		if locked and bool(input[key]):
			_combat_buffer[key] = COMBAT_INPUT_BUFFER
			input[key] = false
		elif not locked and _combat_buffer.has(key):
			_combat_buffer.erase(key)
			input[key] = true

func _perform_melee(damage: int, knockback: Vector2, is_heavy: bool, custom_range: float = -1.0, is_ultimate: bool = false) -> bool:
	var reach: float = (custom_range if custom_range > 0.0 else (118.0 if is_heavy else 92.0)) + _get_melee_range_bonus()
	var box := Rect2(-8.0, -108.0 if is_heavy else -96.0, reach + 8.0, 76.0 if is_heavy else 62.0)
	return _check_attack_box(box, damage, knockback, is_ultimate)

func register_combo_hit(dealt_damage: int) -> void:
	current_combo_hits += 1
	current_combo_damage += dealt_damage
	if practice_full_energy:
		practice_last_damage = dealt_damage
		practice_best_hits = maxi(practice_best_hits, current_combo_hits)
		practice_best_damage = maxi(practice_best_damage, current_combo_damage)
	_combo_expire_timer = 1.65
	GameManager.record_stat(player_index, "max_combo", current_combo_hits)
	GameManager.combo_updated.emit(player_index, current_combo_hits, current_combo_damage)

func _trigger_shield_break() -> void:
	if shield_broken_timer > 0.0:
		return
	guarding = false
	shield_hp = 0.0
	shield_broken_timer = 1.8
	if _uses_paint_guard():
		block_hit_timer = 0.0
		_play_anim("hit", true)
	hitstun_timer = maxf(hitstun_timer, 0.4)
	velocity = Vector2(-facing * 180.0, -240.0)
	AudioManager.play_sfx("shield_break", -1.5)
	GameManager.trigger_hitstop(0.10)
	GameManager.trigger_shake(10.0, 0.20, Vector2(0.0, -1.0))
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		if _uses_paint_guard():
			vfx.spawn_paint_guard_break(global_position + Vector2(facing * 60.0, -60.0), facing)
		else:
			vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), Color("#ef4444"), 16.0, 138.0, 0.34, 6.0)
			vfx.spawn_hit_particles(global_position + Vector2(0.0, -48.0), Color("#fca5a5"), 22, 360.0)
		vfx.spawn_floating_text(global_position + Vector2(0.0, -118.0), "破防! SHIELD BREAK!", Color("#ef4444"), 1.32)

func _trigger_air_slam_impact() -> void:
	AudioManager.play_sfx("hit_heavy", -1.5, 0.84)
	GameManager.trigger_shake(9.5, 0.18, Vector2(0.0, 1.0))
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_ground_crack(global_position, 118.0, theme_color)
		vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -6.0), Color("#facc15"), 18.0, 155.0, 0.30, 6.5)
		vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -6.0), theme_color, 10.0, 110.0, 0.24, 4.5)
		vfx.spawn_hit_particles(global_position + Vector2(0.0, -12.0), Color("#fde047"), 18, 340.0)
		vfx.spawn_floating_text(global_position + Vector2(0.0, -104.0), "重坠震地!", Color("#fde047"), 1.08)
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not (node is BaseFighter):
			continue
		var target := node as BaseFighter
		if target.is_ko:
			continue
		var diff: Vector2 = target.global_position - global_position
		if absf(diff.x) <= 145.0 and absf(diff.y) <= 95.0:
			var push_x: float = signf(diff.x) if absf(diff.x) > 4.0 else float(facing)
			target.take_damage(14, Vector2(push_x * 340.0, -390.0), self, false)

func take_damage(amount: int, knockback: Vector2, attacker: BaseFighter, is_ultimate: bool = false,
		impact: Vector3 = Vector3.ZERO) -> bool:
	if is_ko or hp <= 0 or invincible_timer > 0.0:
		return false
	if amount > 0 and paint_counter != null and paint_counter.absorb(attacker):
		return false
	var counter_hit: bool = is_instance_valid(attacker) and attacker.paint_counter != null and attacker.paint_counter.applying_pulse
	var counter_finisher: bool = counter_hit and attacker.paint_counter.finishing_pulse
	var paint_combo: bool = is_ultimate and is_instance_valid(attacker) and isfp_ultimate_owner == attacker
	var timed_impact := impact != Vector3.ZERO
	var eff_amount: int = maxi(1, int(round(float(amount) * 0.65))) if aegis_buff_timer > 0.0 else amount
	var eff_kb: Vector2 = knockback * (0.78 if aegis_buff_timer > 0.0 else 1.0)
	var vfx := BattleVFX.get_current(get_tree())
	var hit_pos: Vector2 = global_position + Vector2(0.0, -52.0)
	var from_front: bool = attacker == null or int(signf(attacker.global_position.x - global_position.x)) == facing

	# 完美格挡（Perfect Parry）：按下防御瞬间 0.14 秒内受击 -> 0 伤 + 18 EP + 恢复护盾 + 弹反对手！
	if guarding and from_front and not is_ultimate and parry_window_timer > 0.0:
		parry_window_timer = 0.0
		ep = minf(100.0, ep + 18.0)
		shield_hp = minf(100.0, shield_hp + 20.0)
		block_hit_timer = 0.16
		_play_paint_guard_impact()
		GameManager.record_stat(player_index, "parries", 1)
		AudioManager.play_sfx("parry", -1.5)
		if attacker:
			attacker.velocity = Vector2(-signf(eff_kb.x) * 320.0, -140.0)
			attacker.hitstun_timer = maxf(attacker.hitstun_timer, 0.26)
		if vfx and not timed_impact:
			vfx.spawn_hit_fx(hit_pos + Vector2(facing * 20.0, 0.0), Color("#fde047"), true, false)
			vfx.spawn_floating_text(hit_pos + Vector2(0.0, -48.0), "完美格挡! +18 EP", Color("#fde047"), 1.18)
		GameManager.trigger_hitstop(0.11)
		GameManager.trigger_shake(7.0, 0.14, Vector2(signf(eff_kb.x), 0.0))
		return false

	if guarding and from_front and not is_ultimate:
		var chip: int = maxi(1, int(round(eff_amount * 0.3)))
		hp = maxi(0, hp - chip)
		shield_hp = maxf(0.0, shield_hp - float(eff_amount) * 2.2)
		velocity.x = eff_kb.x * 0.25
		block_hit_timer = 0.18
		if shield_hp > 0.0:
			_play_paint_guard_impact()
		AudioManager.play_sfx("block", -2.5, randf_range(0.95, 1.08))
		if vfx and not timed_impact:
			if not _uses_paint_guard():
				vfx.spawn_hit_fx(hit_pos + Vector2(facing * 20.0, 0.0), Color("#38bdf8"), false, true)
			vfx.spawn_floating_text(hit_pos + Vector2(0.0, -34.0), "格挡 -%d" % chip, Color("#7dd3fc"), 0.9)
		# 防御顿帧分层：轻击命中防御 2 帧（0.033s）；重击命中防御 4 帧（0.067s）；高冲击/技能 0.08s
		var block_hitstop: float = 0.033 if (attacker and attacker.action_anim_state == "light") else (0.067 if (attacker and attacker.action_anim_state == "heavy") else 0.08)
		GameManager.trigger_hitstop(block_hitstop)
		GameManager.trigger_shake(4.0 if (attacker and attacker.action_anim_state == "heavy") else 2.5, 0.08, Vector2(signf(eff_kb.x), 0.0))
		if hp <= 0:
			_trigger_ko(attacker, false)
		elif shield_hp <= 0.0:
			_trigger_shield_break()
		return false

	# 连击伤害递减与防无限连击退递增（Pushback Scaling 防止无限压制）
	var scaled_amount: int = eff_amount
	var pushback_mult: float = 1.0
	if attacker and not is_ultimate and not counter_hit and not timed_impact and attacker.current_combo_hits >= 1:
		# 连续命中多次普攻时，逐步提升受击方水平击退距离，避免墙角无限循环
		pushback_mult = 1.0 + float(attacker.current_combo_hits - 1) * 0.18
		if attacker.current_combo_hits >= 2:
			var mult: float = maxf(0.55, 1.0 - float(attacker.current_combo_hits - 1) * 0.07)
			scaled_amount = maxi(2, int(round(float(eff_amount) * mult)))

	var is_light: bool = attacker != null and attacker.action_anim_state in ["light", "paint_light"] and not is_ultimate
	var is_heavy: bool = (scaled_amount >= 11 or is_ultimate or (attacker != null and attacker.action_anim_state == "heavy")) and not is_light
	var actual_damage := mini(hp, scaled_amount)
	hp = maxi(0, hp - scaled_amount)
	ep = minf(100.0, ep + scaled_amount * 0.9)
	if attacker:
		attacker.ep = minf(100.0, attacker.ep + scaled_amount * (0.0 if is_ultimate else 1.1))
		attacker.register_combo_hit(actual_damage if attacker.practice_full_energy else scaled_amount)
		GameManager.record_stat(attacker.player_index, "damage", scaled_amount)
	_interrupt_move_on_hit()
	velocity = Vector2(eff_kb.x * pushback_mult, eff_kb.y)
	# 受击硬直：轻击 10-12 帧（约 0.18s-0.20s）；重击沉稳 14-15 帧（0.24s）；奥义 0.28s
	hitstun_timer = (19.0 / 60.0 if counter_finisher else 0.13) if counter_hit else (0.28 if is_ultimate else (0.24 if is_heavy else (0.18 if is_light else 0.15)))
	paint_counter_knockback = counter_finisher
	# 受击闪白（Hit Flash）：轻击 2 帧（0.033s）；重击 3 帧（0.05s）；奥义 0.18s
	hit_flash_timer = 2.0 / 60.0 if paint_combo or counter_hit or timed_impact else (0.18 if is_ultimate else (0.05 if is_heavy else (0.033 if is_light else 0.1)))
	if timed_impact and rig != null and rig.visible:
		rig.set_flash(1.0, Color.WHITE)
	elif (paint_combo or counter_hit or timed_impact) and sprite and sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("flash_amount", 1.0)
	trigger_squash(0.82, 1.22 if is_heavy else 1.15)
	AudioManager.play_sfx("hit_heavy" if is_heavy else "hit_light", -2.0 if is_heavy else -4.0, randf_range(0.93, 1.08))
	if vfx and not timed_impact:
		var fx_col: Color = attacker.theme_color if attacker else theme_color
		var is_paint: bool = (attacker != null and attacker.fighter_id == "isfp")
		if not (is_paint and is_light):
			vfx.spawn_hit_fx(hit_pos, fx_col, is_heavy and not paint_combo, false, is_paint)
		vfx.spawn_floating_text(hit_pos + Vector2(0.0, -36.0), "-%d" % scaled_amount, Color("#fde047") if is_heavy else Color("#ffffff"), 1.25 if is_ultimate else (1.1 if is_heavy else 0.95))
	if counter_hit:
		if hp <= 0:
			_trigger_ko(attacker, false)
		return true
	if paint_combo:
		if hp <= 0:
			attacker.paint_ultimate.pending_ko = self
		return true
	# 顿帧（Hitstop）：轻击 2-3 帧（0.05s）；重击分层 5 帧（0.083s）；大招 0.11s
	var inspiration_hit := is_instance_valid(attacker) and attacker.action_anim_state == "inspiration_dash"
	var hitstop := 7.0 / 60.0 if inspiration_hit else (0.11 if is_ultimate else (0.083 if is_heavy else 0.05))
	GameManager.trigger_hitstop(impact.x * COMBAT_FRAME if timed_impact else hitstop)
	# 镜头震屏：轻击克制轻巧（2.5px，0.06s）；重击沉稳有力（7.5px，0.14s）；大招震撼（13px，0.22s）
	var shake_amp: float = 13.0 if is_ultimate else (7.5 if is_heavy else (2.5 if is_light else 4.5))
	var shake_dur: float = 0.22 if is_ultimate else (0.14 if is_heavy else (0.06 if is_light else 0.1))
	GameManager.trigger_shake(impact.y if timed_impact else (10.0 if inspiration_hit else shake_amp),
		impact.z * COMBAT_FRAME if timed_impact else (0.16 if inspiration_hit else shake_dur),
		Vector2(signf(eff_kb.x), -0.25))
	if hp <= 0:
		_trigger_ko(attacker, is_ultimate)
	return true

func _interrupt_move_on_hit() -> void:
	_weapon_strike = ""
	_basic_strike = Callable()
	_end_ink_field()
	if paint_ultimate != null and paint_ultimate.active:
		paint_ultimate.finish()
	charging_slot = ""
	if paint_counter != null:
		paint_counter.queue_redraw()
	_charge_particles.clear()
	if paint_counter != null and paint_counter.active:
		paint_counter.finish()
	action_anim_state = ""
	action_anim_timer = 0.0
	isfp_light_active = false
	isfp_heavy_active = false
	isfp_skill1_active = false
	isfp_startup_step_timer = 0.0
	can_cancel_attack = false
	can_hit_cancel = false
	hitbox_active_timer = 0.0
	if hitbox_col:
		hitbox_col.set_deferred("disabled", true)

func _trigger_ko(killer: BaseFighter, by_ultimate: bool) -> void:
	if is_ko:
		return
	is_ko = true
	if paint_counter != null:
		paint_counter.finish()
	AudioManager.play_sfx("ko", -1.0)
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -48.0), Color("#facc15"), 18.0, 220.0, 0.45, 8.0)
		vfx.spawn_floating_text(global_position + Vector2(0.0, -96.0), "K.O.!!", Color("#facc15"), 1.6)
	_on_ko_entered()
	ko_triggered.emit(self, killer, by_ultimate)

func _on_ko_entered() -> void:
	if (rig != null and rig.visible) or _sheet_textures.has("ko"):
		_play_anim("ko", true)

func _update_facing_visual() -> void:
	if rig != null and rig.visible:
		rig.set_facing(facing)
	if sprite:
		sprite.flip_h = facing < 0
	# 让攻击框 Hitbox 跟着人物朝向左右翻转
	if has_node("Hitbox"):
		$Hitbox.scale.x = facing

func _draw() -> void:
	# 脚底实时接地阴影（让 2D 角色稳稳踩在石质竞技场上）
	var on_g: bool = is_on_floor()
	var s_sc: float = 1.0 if on_g else 0.58
	var s_al: float = 0.28 if on_g else 0.12
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(s_sc, 0.28 * s_sc))
	draw_circle(Vector2.ZERO, 38.0, Color(0.05, 0.08, 0.14, s_al))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 仅在没有专属防御动作图时显示默认蓝色防御弧
	if guarding and not is_ko and not _uses_paint_guard() and not _sheet_textures.has("guard"):
		var g_col := Color("#fde047") if parry_window_timer > 0.0 else Color("#38bdf8")
		draw_arc(Vector2(facing * 26.0, -48.0), 38.0, -0.9 if facing > 0 else PI - 0.9, 0.9 if facing > 0 else PI + 0.9, 16, g_col, 4.5 if parry_window_timer > 0.0 else 4.0)
	# 仅在没有专属蓄力动画/特效时显示默认蓄力圆环兜底；ISFP使用笔尖聚拢彩色粒子，绝不显示圆圈进度条
	var is_isfp_skill1_charge: bool = charging_slot == "skill1" and (fighter_id == "isfp" or (anim_player != null and anim_player.has_animation("skill1_charge")))
	var has_charge_art: bool = is_isfp_skill1_charge or _sheet_textures.has(charging_slot + "_charge") or (anim_player != null and anim_player.has_animation(charging_slot + "_charge"))
	if charging_slot != "" and not is_ko and not has_charge_art:
		var col := Color("#facc15") if charge_level >= 3 else (Color("#38bdf8") if charge_level == 2 else theme_color)
		draw_arc(Vector2(0.0, -48.0), 46.0, 0.0, TAU * minf(1.0, charge_elapsed / 1.05), 24, col, 4.0)

	# 绘制 ISFP 笔尖聚拢彩色粒子与微弱光核
	if is_isfp_skill1_charge and not is_ko and not (fighter_id == "isfp" and charge_dir == "up"):
		_draw_isfp_charge_particles()

	# 破防眩晕：头顶旋转金星提示
	if shield_broken_timer > 0.0 and not is_ko:
		var t_dizzy: float = _breath_time * 6.5
		for i in range(3):
			var ang: float = t_dizzy + float(i) * (TAU / 3.0)
			var star_pos := Vector2(cos(ang) * 26.0, -target_sprite_height - 10.0 + sin(ang) * 7.0)
			draw_circle(star_pos, 5.5, Color("#facc15", 0.95))
			draw_circle(star_pos, 2.5, Color("#ffffff", 0.95))

	# 快速下落 / 空砸风压线
	if (fast_falling or air_slamming) and not is_on_floor() and not is_ko:
		var streak_col := Color("#fde047", 0.72) if air_slamming else Color("#e2e8f0", 0.48)
		draw_line(Vector2(-24.0, -86.0), Vector2(-24.0, -124.0), streak_col, 2.5)
		draw_line(Vector2(24.0, -86.0), Vector2(24.0, -124.0), streak_col, 2.5)

	# 圣盾核心：六边形护体光环
	if aegis_buff_timer > 0.0 and not is_ko:
		var hex := PackedVector2Array()
		for i in range(7):
			var a: float = _breath_time * 1.4 + TAU * float(i % 6) / 6.0
			hex.append(Vector2(cos(a) * 52.0, -56.0 + sin(a) * 58.0))
		draw_polyline(hex, Color(0.23, 0.51, 0.96, 0.55 + sin(_breath_time * 8.0) * 0.18), 3.0, true)

	# 手持竞技场武器浮标 + 剩余次数点
	if held_weapon != "" and weapon_ammo > 0 and not is_ko:
		var w_pos := Vector2(float(facing) * 34.0, -96.0 + sin(_breath_time * 5.2) * 4.0)
		var w_col := Color("#22d3ee") if held_weapon == "saber" else (Color("#ef4444") if held_weapon == "hammer" else Color("#a855f7"))
		draw_circle(w_pos, 15.0, Color(w_col.r, w_col.g, w_col.b, 0.24))
		draw_arc(w_pos, 15.0, 0.0, TAU, 18, w_col, 2.2, true)
		if held_weapon == "saber":
			draw_line(w_pos + Vector2(-7.0, 7.0), w_pos + Vector2(8.0, -8.0), Color("#ecfeff"), 3.6, true)
		elif held_weapon == "hammer":
			draw_line(w_pos + Vector2(-6.0, 8.0), w_pos + Vector2(4.0, -4.0), Color("#fde047"), 3.0, true)
			draw_rect(Rect2(w_pos + Vector2(-2.0, -9.0), Vector2(12.0, 8.0)), Color("#ef4444"), true)
		else:
			draw_rect(Rect2(w_pos + Vector2(-9.0, -4.0), Vector2(18.0, 7.0)), Color("#c084fc"), true)
		for i in range(weapon_ammo):
			var px: float = w_pos.x - float(weapon_ammo - 1) * 4.5 + float(i) * 9.0
			draw_circle(Vector2(px, w_pos.y + 21.0), 3.0, w_col)

func _on_hitbox_area_entered(area: Area2D) -> void:
	var target = area.owner
	if target != self and target is BaseFighter and not target.is_ko:
		var target_id: int = target.get_instance_id()
		if _melee_contacts.has(target_id) or hitbox_active_timer <= 0.0:
			return
		_melee_contacts[target_id] = true
		has_hit_target_in_attack = true
		can_cancel_attack = true
		can_hit_cancel = true
		light_attack_hit_registered = true
		heavy_attack_hit_registered = true
		target.take_damage(current_attack_damage, current_attack_knockback, self, current_attack_is_ult)
		if hitbox_col:
			hitbox_col.set_deferred("disabled", true)

var _pending_isfp_skill1_level: int = 1
var _pending_isfp_skill1_dir: String = "neutral"
var _pending_isfp_skill1_charge_time: float = 0.0

func _perform_isfp_skill1(level: int, dir: String, from_charge: bool = false) -> void:
	skill1_cd = 0.0 if practice_skip_skill_cooldowns else 1.0
	action_anim_state = "skill1"
	isfp_skill1_active = true
	isfp_skill1_projectile_spawned = false
	can_cancel_attack = false
	_pending_isfp_skill1_level = level
	_pending_isfp_skill1_dir = dir

	if from_charge:
		# 蓄力松手后，直接无缝衔接第 5 帧动作（跳过前 4 帧蓄力动作，剩余 8 帧 = 0.1333s）
		action_anim_timer = 0.1333333
		_play_anim("skill1", true)
		if anim_player and anim_player.has_animation("skill1"):
			# 核心关键：直接推移到第 5 帧时间点（0.0667s），实现视觉帧与逻辑无缝顺畅续接！
			anim_player.seek(0.0666667, true)
		# 松手即出手：立即生成第 5 帧投射物
		_spawn_isfp_paint_blob()
	else:
		_pending_isfp_skill1_charge_time = 0.0
		action_anim_timer = 0.20 # 完整 12 帧时间轴
		# 第 1-2 帧微弱惯性滑步，不锁死朝向
		isfp_startup_step_timer = 0.034
		if is_on_floor():
			velocity.x = facing * 90.0
		_play_anim("skill1", true)
		trigger_squash(0.92, 1.08)

	AudioManager.play_sfx("swing_light", -5.0, 1.1)

func _perform_isfp_dir_skill1(dir: String) -> void:
	skill1_cd = 0.0 if practice_skip_skill_cooldowns else 1.0
	guarding = false
	can_cancel_attack = false
	isfp_skill1_active = false
	var vfx := BattleVFX.get_current(get_tree())
	var tip_pos: Vector2 = global_position + Vector2(facing * 52.0, -56.0)
	match dir:
		"back":
			# 反向 + U：原地生成颜料滩并向后撤一步
			_spawn_isfp_puddle_at(global_position, false)
			action_anim_state = "skill"
			action_anim_timer = 0.22
			velocity.x = -float(facing) * 460.0
			_play_anim("dash", true)
			trigger_squash(1.16, 0.86)
			if vfx:
				vfx.spawn_paint_hit_sparks(global_position + Vector2(0.0, -14.0), false)
			AudioManager.play_sfx("dash", -4.0, 1.12)
		"forward":
			# 正向 + U：飞彩横扫，快速水平低空颜料波
			action_anim_state = "skill"
			action_anim_timer = 0.24
			velocity.x = float(facing) * 260.0
			_play_anim("light", true)
			trigger_squash(0.90, 1.10)
			spawn_slash_arc(-45.0, 45.0, 115.0, Color("#f59e0b"), 0.18)
			if vfx:
				vfx.spawn_brush_tip_splatter(tip_pos, facing)
			var blob := PaintBlobProjectileScene.new()
			blob.owner_fighter = self
			blob.global_position = tip_pos
			blob.charge_level = 2
			blob.dir_param = "forward_wave"
			blob.gravity_accel = 180.0
			blob.velocity = Vector2(float(facing) * 720.0, -25.0)
			blob.damage = 11
			_add_isfp_projectile(blob)
			AudioManager.play_sfx("swing_heavy", -4.0, 1.18)
		"up":
			jump_buffer_timer = 0.0
			jump_startup_timer = 0.0
			action_anim_state = "skill"
			action_anim_timer = 0.24
			_play_anim("skill1", true)
			trigger_squash(0.92, 1.08)
			spawn_slash_arc(-135.0, -25.0, 115.0, Color("#06b6d4"), 0.20)
			if vfx:
				vfx.spawn_brush_tip_splatter(global_position + Vector2(facing * 24.0, -86.0), facing)
			var progress := clampf(_pending_isfp_skill1_charge_time / 0.95, 0.0, 1.0)
			var full_charge := progress >= 1.0
			var origin := global_position + Vector2(0.0, -55.0)
			for index in range(8):
				var angle := TAU * float(index) / 8.0 - PI / 8.0
				var direction := Vector2(cos(angle), sin(angle) * lerpf(0.48, 1.0, progress)).normalized()
				var blob := PaintBlobProjectileScene.new()
				blob.owner_fighter = self
				blob.global_position = origin
				blob.dir_param = "up_fountain"
				blob.gravity_accel = 0.0
				blob.velocity = direction * lerpf(420.0, 1100.0, progress)
				blob.max_lifetime = 2.7 if full_charge else lerpf(0.35, 0.85, progress)
				blob.damage = 5
				_add_isfp_projectile(blob)
			AudioManager.play_sfx("swing_light", -3.0, 1.25)
		"down":
			_start_ink_field()

func _start_ink_field() -> void:
	_ink_field_time = INK_FIELD_DURATION
	_ink_field_inputs.clear()
	action_anim_state = ""
	action_anim_timer = 0.0
	dash_timer = 0.0
	fast_falling = false
	air_slamming = false
	velocity.x = 0.0
	_ink_field_ring = Sprite2D.new()
	_ink_field_ring.texture = preload("res://assets/fighters/isfp/newframes/isfp_u_ink_ripples.png")
	_ink_field_ring.hframes = 2
	_ink_field_ring.vframes = 2
	_ink_field_ring.z_as_relative = false
	_ink_field_ring.z_index = 0
	_ink_field_ring.modulate = Color(0.91, 0.94, 0.98, 0.62)
	var cell := _ink_field_ring.texture.get_size() * 0.5
	_ink_field_ring.scale = Vector2(INK_FIELD_RADIUS * 2.27, 130.0) / cell
	add_child(_ink_field_ring)
	_ink_field_pose = Sprite2D.new()
	_ink_field_pose.texture = preload("res://assets/fighters/isfp/newframes/isfp_u_ink_kneel.png")
	_ink_field_pose.flip_h = facing < 0
	_ink_field_pose.scale = Vector2.ONE * (target_sprite_height * 0.86 / _ink_field_pose.texture.get_height())
	_ink_field_pose.position.y = -target_sprite_height * 0.39
	add_child(_ink_field_pose)
	sprite.hide()
	_lock_ink_field_targets()

func _lock_ink_field_targets() -> void:
	for node in get_tree().get_nodes_in_group("fighters"):
		var target := node as BaseFighter
		if target == null or target == self or target.is_ko or target.battle_locked or target.invincible_timer > 0.0 or is_instance_valid(target.isfp_ultimate_owner):
			continue
		if target._ink_field_owner == self or global_position.distance_to(target.global_position) > INK_FIELD_RADIUS:
			continue
		target._interrupt_move_on_hit()
		target._ink_field_owner = self
		target._restore_ink_field_proportions()
		target.guarding = false
		target.dash_timer = 0.0
		target.velocity = Vector2.ZERO
		target.attack_buffer_timer = 0.0
		target.jump_buffer_timer = 0.0
		target.skill1_buffer_timer = 0.0

func _restore_ink_field_proportions() -> void:
	_juice_scale = Vector2.ONE
	_juice_rot = 0.0
	sprite.scale = _base_sprite_scale
	sprite.rotation = 0.0
	if rig != null:
		rig.trigger_squash(1.0, 1.0)

func _tick_ink_field(delta: float, input: Dictionary) -> bool:
	for key in _ink_field_inputs.keys():
		_ink_field_inputs[key] -= delta
		if _ink_field_inputs[key] <= 0.0:
			_ink_field_inputs.erase(key)
	for key in ["light_just", "heavy_just", "dash_just", "skill2_just", "ult_just"]:
		if bool(input.get(key, false)):
			_ink_field_inputs[key] = INK_FIELD_BUFFER
	if not bool(input["skill1_held"]) or _ink_field_time <= delta:
		var buffered := _ink_field_inputs.duplicate()
		_end_ink_field()
		_ink_field_inputs = buffered
		return false
	_ink_field_time -= delta
	_ink_field_ring.frame = int((INK_FIELD_DURATION - _ink_field_time) * 12.0) % 4
	_lock_ink_field_targets()
	velocity.x = 0.0
	if not is_on_floor():
		velocity.y += gravity_force * delta
	move_and_slide()
	return true

func _end_ink_field() -> void:
	if _ink_field_time <= 0.0:
		return
	_ink_field_time = 0.0
	_ink_field_inputs.clear()
	_ink_field_pose.hide()
	_ink_field_pose.queue_free()
	_ink_field_ring.hide()
	_ink_field_ring.queue_free()
	sprite.show()

func _add_isfp_projectile(blob: Node) -> void:
	var p := get_parent()
	if p:
		p.add_child(blob)
	elif is_inside_tree():
		get_tree().root.add_child(blob)

func _spawn_isfp_puddle_at(pos: Vector2, enhanced: bool) -> void:
	var existing := get_tree().get_nodes_in_group("paint_puddles")
	if existing.size() >= 2:
		var oldest: Node = existing[0]
		if is_instance_valid(oldest):
			oldest.queue_free()
	var land_y: float = GameManager.get_stage_ground_y()
	for plat in GameManager.get_stage_platforms():
		var py: float = float(plat["top"])
		var h_w: float = float(plat["half_w"])
		var px: float = float(plat["center_x"])
		if pos.y <= py + 18.0 and absf(pos.x - px) <= h_w:
			land_y = py
			break
	var puddle := PaintPuddleHazardScene.new()
	puddle.owner_fighter = self
	puddle.global_position = Vector2(clampf(pos.x, 220.0, 1580.0), land_y)
	puddle.is_temp = false
	if enhanced:
		puddle.lifetime = 5.0
		puddle.base_radius_x = 105.0
	var p := get_parent()
	if p:
		p.add_child(puddle)
	elif is_inside_tree():
		get_tree().root.add_child(puddle)

func _spawn_isfp_paint_blob() -> void:
	if isfp_skill1_projectile_spawned:
		return
	isfp_skill1_projectile_spawned = true

	# 笔尖坐标：基于 ISFP 角色锚点，朝向翻转时 x 轴向外延伸
	var tip_pos: Vector2 = global_position + Vector2(facing * 52.0, -56.0)

	# 笔尖短促甩彩粒子，体现“随手一甩”的轻巧节奏
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_brush_tip_splatter(tip_pos, facing)

	# 生成抛物线彩色颜料块：远近仅由蓄力时间长短控制，不再受左右方向键影响
	var charge_progress: float = clampf(_pending_isfp_skill1_charge_time / 0.95, 0.0, 1.0)
	var blob := PaintBlobProjectileScene.new()
	blob.owner_fighter = self
	blob.global_position = tip_pos
	blob.charge_level = _pending_isfp_skill1_level
	blob.charge_elapsed = _pending_isfp_skill1_charge_time
	blob.dir_param = "neutral"

	var base_vx: float = lerpf(310.0, 640.0, charge_progress)
	var base_vy: float = lerpf(-250.0, -345.0, charge_progress)

	blob.velocity = Vector2(facing * base_vx, base_vy)
	blob.damage = 9 + (_pending_isfp_skill1_level - 1) * 3
	_add_isfp_projectile(blob)

func trigger_paint_slip(duration: float, slip_direction: float) -> void:
	paint_slip_timer = duration
	paint_slip_dir = slip_direction
	hit_flash_timer = 0.033 # 短暂 2 帧受击闪白与打滑微硬直
	trigger_squash(1.22, 0.80)
	AudioManager.play_sfx("tech_roll", -5.0, 1.25)
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_floating_text(global_position + Vector2(0.0, -88.0), "打滑 SLIP!", Color("#f59e0b"), 0.92)

func _update_isfp_charge_particles(delta: float) -> void:
	# 笔尖局部坐标（相对于角色 CharacterBody2D 原点）
	var tip_local := Vector2(float(facing) * 52.0, -56.0)

	# 随蓄力时间增加生成频率（蓄力越长，聚拢越密集明显）
	var charge_progress: float = clampf(charge_elapsed / 0.95, 0.0, 1.0)
	var spawn_interval: float = lerpf(0.045, 0.016, charge_progress)

	_charge_particle_timer -= delta
	if _charge_particle_timer <= 0.0:
		_charge_particle_timer = spawn_interval
		var cols: Array[Color] = [
			Color("#f59e0b"), Color("#ec4899"), Color("#06b6d4"), Color("#84cc16")
		]
		# 不规则从周围聚拢（生成半径从 35px 到 55px，受时间加成）
		var spawn_r: float = randf_range(32.0, 50.0 + 15.0 * charge_progress)
		var ang: float = randf_range(0.0, TAU)
		var start_p := tip_local + Vector2(cos(ang) * spawn_r * 1.15, sin(ang) * spawn_r * 0.85)

		_charge_particles.append({
			"pos": start_p,
			"tip": tip_local,
			"color": cols[randi() % cols.size()],
			"life": 0.0,
			"max_life": randf_range(0.24, 0.36) / (1.0 + 0.5 * charge_progress),
			"size": randf_range(1.6, 2.8)
		})

	# 更新所有活动聚拢粒子的生命与轨迹
	var alive_particles: Array[Dictionary] = []
	for p in _charge_particles:
		p["life"] += delta
		var t: float = clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		# 平滑缓动朝向笔尖聚拢（缓入加速聚拢感）
		var ease_t: float = t * t
		p["current_pos"] = (p["pos"] as Vector2).lerp(tip_local, ease_t)
		if t < 1.0:
			alive_particles.append(p)
	_charge_particles = alive_particles

func _draw_isfp_charge_particles() -> void:
	var tip_local := Vector2(float(facing) * 52.0, -56.0)
	var charge_progress: float = clampf(charge_elapsed / 0.95, 0.0, 1.0)

	# 1. 绘制各个聚拢彩色微粒（低饱和柔和透明度，不完全遮挡角色动作）
	for p in _charge_particles:
		var t: float = clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var cpos: Vector2 = p.get("current_pos", p["pos"])
		# 透明度适度降低（0.35 - 0.65），亮度适中柔和
		var alpha: float = sin(t * PI) * 0.55
		var col: Color = p["color"]
		col.a = alpha
		var sz: float = float(p["size"]) * (1.0 - t * 0.4)
		draw_circle(cpos, sz, col)

	# 2. 笔尖中心微弱彩色聚能光核：大小严格限制，绝不超过投掷物大小（最大半径 11px <= 投掷物半径 12-15px）
	var core_rad: float = lerpf(3.0, 10.5, charge_progress)
	var pulse: float = 1.0 + sin(_breath_time * 14.0) * 0.12
	var final_rad: float = core_rad * pulse

	var core_col := Color("#f59e0b")
	if charge_level == 2:
		core_col = Color("#ec4899")
	elif charge_level >= 3:
		core_col = Color("#06b6d4")

	# 外层微弱柔和光晕（透明度 0.22）
	core_col.a = 0.22 + 0.12 * charge_progress
	draw_circle(tip_local, final_rad * 1.15, core_col)
	# 核心轻微微光（透明度 0.45）
	core_col.a = 0.45 + 0.15 * charge_progress
	draw_circle(tip_local, final_rad * 0.65, core_col)
