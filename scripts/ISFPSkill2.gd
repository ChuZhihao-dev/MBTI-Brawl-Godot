extends Node2D

const NO_HIT = preload("res://assets/fighters/isfp/newframes/skill_i_no_hit_12f_stand_v2.png")
const ON_HIT = preload("res://assets/fighters/isfp/newframes/skill_i_on_hit_12f_stand_v2.png")
const IDLE_TRANSITION = preload("res://assets/fighters/isfp/newframes/skill_i_idle_transition_3f_v2.png")
const LUNGE_SHEET = preload("res://assets/fighters/isfp/newframes/inspiration_dash_sheet_stand_v2.png")
const BACKSTEP_SHEET = preload("res://assets/fighters/isfp/newframes/skill_i_backstep_sheet_v2.png")
const AFTERIMAGE = preload("res://assets/fighters/isfp/newframes/skill_i_paint_afterimage_concept.png")
const UP_DASH_SHEET = preload("res://assets/fighters/isfp/newframes/skill_i_up_slash_sheet.png")
const CUTOUT = preload("res://shaders/cutout_white.gdshader")
const LUNGE_TICKS: Array[int] = [3, 3, 3, 4, 4, 5, 4, 4]
const LUNGE_RELEASE_TICKS: Array[int] = [3, 4, 4, 5, 4, 4]
const BACKSTEP_TICKS: Array[int] = [2, 2, 3, 3, 3, 3, 2, 2]
const UP_DASH_TICKS: Array[int] = [4, 3, 4, 4, 4, 7, 4, 4]
const AFTERIMAGE_LIFETIME := 2.0
const AFTERIMAGE_TRIGGER_RADIUS := 40.0
const AFTERIMAGE_BLAST_RADIUS := 78.0
const STEP := 1.0 / 60.0
const skill2BranchA_NoHitConfig := {
	"startup_ticks": [3, 3, 3, 4],
	"breath_ticks": [12, 12],
	"window_ticks": 120,
	"recovery_ticks": [6, 7, 7, 7, 6, 5],
	"slide_speed": 75.0,
	"cancel_frame": 11,
	"buffer_ticks": 5,
	"cooldown": 1.0,
}
const COUNTER_TICKS: Array[int] = [3, 3, 3, 4, 4, 7]
const RADIUS := 135.0
const IDLE_BLEND_TICKS := 4
const IDLE_TRANSITION_TICKS: Array[int] = [4, 4, 5]
const LUNGE_MAX_CHARGE := 0.95

@onready var fighter: BaseFighter = get_parent()
@onready var pose: Sprite2D = $Pose
@onready var player: AnimationPlayer = $AnimationPlayer

var active := false
var counter_triggered := false
var is_instant_counter := false
var lunge_connected := false
var lunge_charge_elapsed := 0.0
var lunge_charge_ratio := 0.0
var _lunge_particles: Array[Dictionary] = []
var _lunge_particle_timer := 0.0
var _up_dash_connected := false
var _afterimage: Sprite2D
var _afterimage_time_left := 0.0
var _afterimage_speed := 0.0
var _charged_clip: StringName
var _afterimage_striker: BaseFighter
var lunge_material: ShaderMaterial
var applying_pulse := false
var finishing_pulse := false
var phase: StringName
var ticks := 0
var frame := 0
var buffer_ticks := 0
var last_pulse_frame := 0
var connected := false
var absorbed_attacker: BaseFighter
var elapsed_ticks := 0.0
var idle_blend_tick := 0

func _ready() -> void:
	lunge_material = ShaderMaterial.new()
	lunge_material.shader = CUTOUT
	lunge_material.set_shader_parameter("enable_white_key", 1.0)
	var library := AnimationLibrary.new()
	_add_clip(library, &"startup", NO_HIT, 0, skill2BranchA_NoHitConfig.startup_ticks)
	_add_clip(library, &"sense", NO_HIT, 4, skill2BranchA_NoHitConfig.breath_ticks, true)
	_add_clip(library, &"recover", NO_HIT, 6, skill2BranchA_NoHitConfig.recovery_ticks)
	_add_clip(library, &"counter", ON_HIT, 6, COUNTER_TICKS)
	_add_clip(library, &"inspiration_dash", LUNGE_SHEET, 0, LUNGE_TICKS)
	_add_clip(library, &"inspiration_dash_release", LUNGE_SHEET, 2, LUNGE_RELEASE_TICKS)
	_add_clip(library, &"backstep", BACKSTEP_SHEET, 0, BACKSTEP_TICKS)
	_add_clip(library, &"up_dash", UP_DASH_SHEET, 0, UP_DASH_TICKS)
	_add_clip(library, &"idle_transition", IDLE_TRANSITION, 0, IDLE_TRANSITION_TICKS)
	player.add_animation_library(&"", library)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func _add_clip(library: AnimationLibrary, clip: StringName, sheet: Texture2D, first: int, durations: Array, loop := false) -> void:
	var animation := Animation.new()
	var path := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(path, NodePath("Pose:frame"))
	animation.value_track_set_update_mode(path, Animation.UPDATE_DISCRETE)
	var texture_track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(texture_track, NodePath("Pose:texture"))
	animation.value_track_set_update_mode(texture_track, Animation.UPDATE_DISCRETE)
	animation.track_insert_key(texture_track, 0.0, sheet)
	var time := 0
	for index in range(durations.size()):
		animation.track_insert_key(path, time * STEP, first + index)
		time += durations[index]
	animation.length = time * STEP
	if loop:
		animation.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(clip, animation)

func _reset_common_state() -> void:
	active = true
	connected = false
	counter_triggered = false
	is_instant_counter = false
	lunge_connected = false
	lunge_charge_elapsed = 0.0
	lunge_charge_ratio = 0.0
	_lunge_particles.clear()
	_lunge_particle_timer = 0.0
	_up_dash_connected = false
	absorbed_attacker = null
	buffer_ticks = 0
	last_pulse_frame = 0
	elapsed_ticks = 0.0
	idle_blend_tick = 0
	pose.self_modulate.a = 1.0
	pose.show_behind_parent = false
	fighter.charging_slot = ""
	fighter.guarding = false
	fighter.attack_buffer_timer = 0.0
	fighter.jump_buffer_timer = 0.0
	fighter.skill1_buffer_timer = 0.0
	fighter.action_anim_state = "skill2"
	fighter.action_anim_timer = 0.0
	fighter.isfp_startup_step_timer = 0.0
	fighter.hitbox_active_timer = 0.0
	fighter.hitbox_col.set_deferred("disabled", true)
	pose.flip_h = fighter.facing < 0

func start() -> void:
	start_parry()

func start_parry() -> void:
	_reset_common_state()
	fighter.sprite.hide()
	pose.show()
	_play(&"startup")

func start_instant_counter() -> void:
	_reset_common_state()
	is_instant_counter = true
	counter_triggered = true
	fighter.sprite.hide()
	pose.show()
	_play(&"counter")
	AudioManager.play_sfx("parry", -4.5, 1.15)

func start_inspiration_dash() -> void:
	_reset_common_state()
	_charged_clip = &"inspiration_dash_release"
	fighter.action_anim_state = "inspiration_dash"
	fighter.sprite.hide()
	pose.show()
	pose.show_behind_parent = true
	phase = &"inspiration_dash_charge"
	ticks = 0
	player.stop()
	pose.texture = LUNGE_SHEET
	pose.hframes = 4
	pose.vframes = 2
	pose.frame = 1
	pose.material = lunge_material
	_align_pose(326.0, 166.0)
	frame = 2
	AudioManager.play_sfx("charge_1", -7.0)
	queue_redraw()

func start_backstep() -> void:
	_start_directional_charge(&"backstep")

func _release_backstep() -> void:
	fighter.sprite.hide()
	pose.show()
	_play(&"backstep")
	fighter.invincible_timer = maxf(fighter.invincible_timer, 0.18)
	AudioManager.play_sfx("dash", -4.0, 1.15)
	_spawn_afterimage()

func _spawn_afterimage() -> void:
	clear_afterimage()
	_afterimage = Sprite2D.new()
	_afterimage.texture = AFTERIMAGE
	_afterimage.top_level = true
	_afterimage.flip_h = fighter.facing < 0
	_afterimage.z_index = fighter.z_index
	_afterimage.modulate.a = 0.85
	_afterimage.scale = Vector2.ONE * (fighter.target_sprite_height / 1080.0)
	add_child(_afterimage)
	_afterimage.global_position = fighter.global_position + Vector2(0.0, -fighter.target_sprite_height * 0.5)
	_afterimage_time_left = AFTERIMAGE_LIFETIME
	_afterimage_speed = float(fighter.facing) * 115.0 if lunge_charge_ratio >= 1.0 else 0.0

func clear_afterimage() -> void:
	if is_instance_valid(_afterimage):
		_afterimage.hide()
		_afterimage.queue_free()
	_afterimage = null
	_afterimage_striker = null

func check_afterimage_attack(attacker: BaseFighter, attack_box: Rect2) -> void:
	if not is_instance_valid(_afterimage) or attacker == fighter:
		return
	var bounds := Rect2(_afterimage.global_position - Vector2(22.0, 37.0), Vector2(44.0, 74.0))
	if attack_box.intersects(bounds):
		_afterimage_striker = attacker

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_afterimage):
		return
	if fighter.is_ko or fighter.battle_locked:
		clear_afterimage()
		return
	_afterimage_time_left -= delta
	if _afterimage_time_left <= 0.0:
		clear_afterimage()
		return
	_afterimage.global_position.x = clampf(_afterimage.global_position.x + _afterimage_speed * delta, 220.0, 1580.0)
	var center := _afterimage.global_position
	_afterimage.modulate.a = 0.85 * clampf(_afterimage_time_left / 0.22, 0.0, 1.0)
	for node in get_tree().get_nodes_in_group("fighters"):
		var target := node as BaseFighter
		if target == null or target == fighter or target.is_ko or target.battle_locked:
			continue
		if target.hitbox_active_timer > 0.0 and not target.hitbox_col.disabled and target.hitbox_shape != null:
			var half_size := target.hitbox_shape.size * 0.5
			check_afterimage_attack(target, target.hitbox_col.global_transform * Rect2(-half_size, half_size * 2.0))
		var target_center := target.global_position + Vector2(0.0, -target.target_sprite_height * 0.5)
		var distance := target_center.distance_to(center)
		if target == _afterimage_striker or distance <= AFTERIMAGE_TRIGGER_RADIUS:
			_burst_afterimage(target, center, distance <= AFTERIMAGE_BLAST_RADIUS)
			return
	_afterimage_striker = null

func _burst_afterimage(target: BaseFighter, center: Vector2, in_range: bool) -> void:
	clear_afterimage()
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_paint_hit_sparks(center, false)
		vfx.spawn_shockwave_ring(center, Color("#f973b6"), 10.0, AFTERIMAGE_BLAST_RADIUS, 0.18, 3.0)
	AudioManager.play_sfx("hit_light", -5.0, 1.18)
	if in_range:
		var side := signf(target.global_position.x - center.x)
		if side == 0.0:
			side = float(fighter.facing)
		if target.take_damage(6, Vector2(side * 180.0, -90.0), fighter, false):
			target.trigger_paint_slip(0.14, side)

func start_up_dash() -> void:
	_start_directional_charge(&"up_dash")

func _start_directional_charge(clip: StringName) -> void:
	_reset_common_state()
	_charged_clip = clip
	fighter.sprite.hide()
	pose.show()
	_play(clip)
	player.pause()
	if clip == &"backstep":
		pose.hide()
		fighter._play_anim("idle", true)
		fighter.sprite.show()
	fighter.velocity.x = 0.0
	phase = &"inspiration_dash_charge"
	AudioManager.play_sfx("charge_1", -7.0)

func _play(clip: StringName) -> void:
	phase = clip
	ticks = 0
	pose.show_behind_parent = false
	var is_transition := clip == &"idle_transition"
	var is_4x2_cutout := clip in [&"inspiration_dash", &"inspiration_dash_release", &"backstep", &"up_dash"]
	pose.frame = 0
	pose.hframes = 3 if is_transition else (4 if is_4x2_cutout else 6)
	pose.vframes = 1 if is_transition else 2
	pose.material = lunge_material if clip in [&"inspiration_dash", &"inspiration_dash_release"] else null
	if is_transition:
		_align_pose(670.0, 325.0)
	elif clip in [&"backstep", &"up_dash"]:
		_align_pose(382.0, 208.0)
	elif is_4x2_cutout:
		_align_pose(326.0, 166.0)
	else:
		_align_pose(326.0, 167.0)
	player.play(clip)
	player.advance(0.0)
	frame = pose.frame + (13 if is_transition else 1)

func _align_pose(art_height: float, sole_from_center: float) -> void:
	var idle_scale := fighter.target_sprite_height * fighter.sprite_scale_mult / 724.0
	pose.scale = Vector2.ONE * (idle_scale * 392.0 / art_height)
	var idle_sole := -fighter.target_sprite_height * 0.5 + 4.0 + 192.0 * idle_scale
	pose.position.y = idle_sole - sole_from_center * pose.scale.y

func tick(delta: float, input: Dictionary) -> bool:
	if not active:
		return false
	if fighter.is_ko or fighter.battle_locked or fighter.hitstun_timer > 0.0:
		finish()
		return false
	if phase == &"inspiration_dash_charge":
		if _charged_clip != &"inspiration_dash_release" and not fighter.is_on_floor():
			fighter.velocity.x = 0.0
			fighter.velocity.y += fighter.gravity_force * delta
			fighter.move_and_slide()
			return active
		lunge_charge_elapsed = minf(1.05, lunge_charge_elapsed + delta)
		_update_lunge_charge_particles(delta)
		queue_redraw()
		if not bool(input.get("skill2_held", false)):
			_release_charged_skill()
			return active
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, 1400.0 * delta)
		if not fighter.is_on_floor():
			fighter.velocity.y += fighter.gravity_force * delta
		fighter.move_and_slide()
		fighter.global_position.x = clampf(fighter.global_position.x, 220.0, 1580.0)
		return active
	elapsed_ticks += delta / STEP
	while active and elapsed_ticks >= 0.9999:
		elapsed_ticks -= 1.0
		if not _step(input):
			return false
		if get_tree().paused:
			return true
	if phase == &"backstep":
		var decay := clampf(1.0 - float(ticks) / 14.0, 0.25, 1.0)
		fighter.velocity.x = -float(fighter.facing) * lerpf(540.0, 920.0, lunge_charge_ratio) * decay
	elif phase == &"up_dash":
		var speed := 250.0 if frame in [3, 4] else (115.0 if frame in [2, 5] else 0.0)
		fighter.velocity.x = float(fighter.facing) * speed
	else:
		fighter.velocity.x = 0.0
		if phase == &"startup" and frame <= 3:
			fighter.velocity.x = signf(float(input["horiz"])) * float(skill2BranchA_NoHitConfig.slide_speed)
		elif (phase == &"inspiration_dash" or phase == &"inspiration_dash_release") and frame >= 3 and frame <= 7:
			fighter.velocity.x = fighter.facing * _lunge_speed(delta)
	if not fighter.is_on_floor():
		fighter.velocity.y += fighter.gravity_force * delta
	fighter.move_and_slide()
	fighter.global_position.x = clampf(fighter.global_position.x, 220.0, 1580.0)
	return active

func _step(input: Dictionary) -> bool:
	ticks += 1
	buffer_ticks = maxi(0, buffer_ticks - 1)
	if phase == &"recover" and bool(input["light_just"]):
		buffer_ticks = skill2BranchA_NoHitConfig.buffer_ticks
	if phase == &"up_dash" and frame == 6 and not fighter.is_on_floor():
		return true
	player.advance(STEP)
	frame = pose.frame + (13 if phase == &"idle_transition" else 1)
	match phase:
		&"backstep":
			if not player.is_playing():
				finish()
				return false
		&"up_dash":
			if ticks == UP_DASH_TICKS[0]:
				fighter.velocity.y = -fighter.jump_force * lerpf(1.0, 1.35, lunge_charge_ratio)
			if ticks == UP_DASH_TICKS[0] + UP_DASH_TICKS[1]:
				AudioManager.play_sfx("swing_heavy", -4.0, 1.22)
			if frame in [3, 4, 5] and not _up_dash_connected:
				_up_dash_connected = fighter._check_isfp_attack_box(Rect2(-12.0, -145.0, 122.0, 110.0), 13,
					Vector2(220.0 * fighter.facing, lerpf(-380.0, -620.0, lunge_charge_ratio)))
			if not player.is_playing():
				finish()
				return false
		&"startup":
			if not player.is_playing():
				_play(&"sense")
		&"sense":
			if ticks >= int(skill2BranchA_NoHitConfig.window_ticks):
				_play(&"recover")
		&"recover":
			if frame >= int(skill2BranchA_NoHitConfig.cancel_frame):
				if bool(input["dash_just"]) and fighter.dash_cd <= 0.0:
					finish()
					return false
				if buffer_ticks > 0 and fighter.basic_cd <= 0.0:
					finish()
					fighter.attack_buffer_type = "light"
					fighter.attack_buffer_timer = buffer_ticks * STEP
					return false
			if not player.is_playing():
				_play(&"idle_transition")
		&"counter":
			if frame in [9, 10, 11] and frame != last_pulse_frame:
				last_pulse_frame = frame
				_pulse()
			if frame == 12 and bool(input["dash_just"]) and fighter.dash_cd <= 0.0:
				finish()
				return false
			if not player.is_playing():
				if is_instant_counter:
					finish()
					return false
				_play(&"idle_transition")
		&"inspiration_dash", &"inspiration_dash_release":
			if frame >= 5 and frame <= 7 and not lunge_connected:
				var dmg := int(round(lerpf(12.0, 24.0, lunge_charge_ratio)))
				var kb := Vector2(lerpf(320.0, 520.0, lunge_charge_ratio) * fighter.facing, lerpf(-140.0, -240.0, lunge_charge_ratio))
				lunge_connected = fighter._check_isfp_attack_box(Rect2(-8.0, -110.0, 116.0, 75.0), dmg, kb)
			if not player.is_playing():
				finish()
				return false
		&"idle_transition":
			if bool(input["dash_just"]) and fighter.dash_cd <= 0.0:
				finish()
				return false
			if not player.is_playing():
				finish()
				return false
			if frame == 15:
				_blend_into_idle()
	return true

func _lunge_speed(delta: float) -> float:
	var base_speed := 340.0 if frame == 3 else (450.0 if frame <= 5 else (430.0 if frame == 6 else 300.0))
	var speed := base_speed * lerpf(1.0, 1.85, lunge_charge_ratio)
	if lunge_connected:
		return speed * 0.35
	for node in get_tree().get_nodes_in_group("fighters"):
		var target := node as BaseFighter
		if target == null or target == fighter or target.is_ko or target.invincible_timer > 0.0:
			continue
		var gap := target.global_position - fighter.global_position
		var ahead := gap.x * fighter.facing
		if ahead >= -8.0 and absf(gap.y) <= 64.0:
			speed = minf(speed, maxf(0.0, ahead - 26.0) / delta)
	return speed

func _release_charged_skill() -> void:
	lunge_charge_ratio = clampf(lunge_charge_elapsed / LUNGE_MAX_CHARGE, 0.0, 1.0)
	_lunge_particles.clear()
	queue_redraw()
	if _charged_clip == &"backstep":
		_release_backstep()
		return
	if _charged_clip == &"up_dash":
		_play(&"up_dash")
		return
	fighter.sprite.hide()
	fighter.action_anim_state = "inspiration_dash"
	pose.self_modulate.a = 1.0
	buffer_ticks = 0
	lunge_connected = false
	_play(&"inspiration_dash_release")
	AudioManager.play_sfx("swing_heavy", -5.0, lerpf(1.08, 1.28, lunge_charge_ratio))

func _update_lunge_charge_particles(delta: float) -> void:
	var center_local := Vector2(0.0, -48.0)
	var charge_progress := clampf(lunge_charge_elapsed / LUNGE_MAX_CHARGE, 0.0, 1.0)
	var spawn_interval := lerpf(0.028, 0.009, charge_progress)
	_lunge_particle_timer -= delta
	if _lunge_particle_timer <= 0.0:
		_lunge_particle_timer = spawn_interval
		var cols: Array[Color] = [
			Color("#fde047"), Color("#ff4d94"), Color("#22d3ee"), Color("#a3e635")
		]
		var count := 2 if charge_progress >= 0.4 else 1
		for _i in range(count):
			var spawn_r := randf_range(64.0, 96.0 + 30.0 * charge_progress)
			var ang := randf_range(0.0, TAU)
			var start_p := center_local + Vector2(cos(ang) * spawn_r * 1.2, sin(ang) * spawn_r * 0.95)
			_lunge_particles.append({
				"pos": start_p,
				"color": cols[randi() % cols.size()],
				"life": 0.0,
				"max_life": randf_range(0.26, 0.38) / (1.0 + 0.45 * charge_progress),
				"size": randf_range(2.8, 5.2)
			})
	var alive: Array[Dictionary] = []
	for p in _lunge_particles:
		p["life"] += delta
		var t := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var ease_t := t * t
		p["current_pos"] = (p["pos"] as Vector2).lerp(center_local, ease_t)
		if t < 1.0:
			alive.append(p)
	_lunge_particles = alive

func update_upper_paint_charge(delta: float, elapsed: float) -> void:
	if elapsed <= delta * 2.0:
		_lunge_particles.clear()
		_lunge_particle_timer = 0.0
	lunge_charge_elapsed = elapsed
	_update_lunge_charge_particles(delta)
	queue_redraw()

func _draw() -> void:
	var upper_paint_charge := fighter.charging_slot == "skill1" and fighter.charge_dir == "up"
	if fighter.is_ko or (not upper_paint_charge and (not active or phase != &"inspiration_dash_charge")):
		return
	var center_local := Vector2(0.0, -48.0)
	var charge_progress := clampf(lunge_charge_elapsed / LUNGE_MAX_CHARGE, 0.0, 1.0)
	for p in _lunge_particles:
		var t := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var cpos: Vector2 = p.get("current_pos", p["pos"])
		var col: Color = p["color"]
		var alpha := sin(t * PI) * 0.92
		col.a = alpha
		var sz := float(p["size"]) * (1.0 - t * 0.35)
		draw_circle(cpos, sz * 1.65, Color(col.r, col.g, col.b, alpha * 0.38))
		draw_circle(cpos, sz, col)
		draw_circle(cpos, sz * 0.45, Color(1.0, 1.0, 1.0, alpha * 0.85))
	var core_rad := lerpf(6.0, 19.0, charge_progress)
	var pulse := 1.0 + sin(lunge_charge_elapsed * 16.0) * 0.14
	var final_rad := core_rad * pulse
	var core_col := Color("#fde047") if charge_progress < 0.44 else (Color("#ff4d94") if charge_progress < 0.99 else Color("#22d3ee"))
	draw_circle(center_local, final_rad * 1.7, Color(core_col.r, core_col.g, core_col.b, 0.28 + 0.18 * charge_progress))
	draw_circle(center_local, final_rad * 1.05, Color(core_col.r, core_col.g, core_col.b, 0.55 + 0.25 * charge_progress))
	draw_circle(center_local, final_rad * 0.5, Color(1.0, 1.0, 1.0, 0.72 + 0.24 * charge_progress))

func _blend_into_idle() -> void:
	if idle_blend_tick == 0:
		fighter._play_anim("idle", true)
		fighter.anim_player.pause()
		fighter.sprite.position.y = -fighter.target_sprite_height * 0.5 + 4.0
		fighter.sprite.rotation = 0.0
		fighter.sprite.show()
	idle_blend_tick += 1
	pose.self_modulate.a = 1.0 - smoothstep(0.0, float(IDLE_BLEND_TICKS), float(idle_blend_tick))

func absorb(attacker: BaseFighter) -> bool:
	if not active or not is_instance_valid(attacker) or attacker == fighter:
		return false
	if phase == &"counter" and frame <= 11:
		return attacker == absorbed_attacker
	if phase != &"sense":
		return false
	absorbed_attacker = attacker
	counter_triggered = true
	_play(&"counter")
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.trigger_screen_flash(Color("#fff3d0"), 0.16, 0.12)
	AudioManager.play_sfx("parry", -3.0)
	return true

func _pulse() -> void:
	var center := fighter.global_position - Vector2(0.0, 55.0)
	var vfx := BattleVFX.get_current(get_tree())
	finishing_pulse = frame == 11
	applying_pulse = true
	var pulse_dmg := 6 if is_instant_counter else 8
	for node in get_tree().get_nodes_in_group("fighters"):
		var target := node as BaseFighter
		if target == null or target == fighter or target.is_ko or target.battle_locked:
			continue
		var delta := (target.global_position - Vector2(0.0, 55.0)) - center
		if delta.length_squared() > RADIUS * RADIUS:
			continue
		var side := signf(delta.x) if absf(delta.x) > 0.01 else float(fighter.facing)
		var knockback := Vector2(side * 480.0, -180.0) if finishing_pulse else Vector2.ZERO
		var interrupted := target.take_damage(pulse_dmg, knockback, fighter, false)
		connected = connected or interrupted
	applying_pulse = false
	if finishing_pulse:
		if vfx:
			vfx.spawn_paint_hit_sparks(center, true)
		if connected:
			GameManager.trigger_shake(7.0, 6.0 * STEP)
			GameManager.trigger_hitstop(8.0 * STEP)
	finishing_pulse = false

func finish() -> void:
	if not active:
		return
	active = false
	absorbed_attacker = null
	_lunge_particles.clear()
	queue_redraw()
	player.stop()
	pose.hide()
	pose.show_behind_parent = false
	pose.self_modulate.a = 1.0
	fighter.sprite.show()
	fighter.velocity.x = 0.0
	fighter.action_anim_state = ""
	fighter.skill2_cd = 0.0 if fighter.practice_skip_skill_cooldowns else skill2BranchA_NoHitConfig.cooldown
	fighter._play_anim("idle", true)
