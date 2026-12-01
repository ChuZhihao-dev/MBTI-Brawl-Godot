extends Node2D
class_name GlowshroomBounce

## 萤火森林专属弹跳机关：发光灵菇弹跳伞
@export var launch_velocity_y: float = -890.0
@export var half_width: float = 48.0
@export var cap_height: float = 28.0

var _time: float = 0.0
var _bounce_anim: float = 0.0
var _cooldowns: Dictionary = {}
var _spores: Array[Dictionary] = []

func _ready() -> void:
	z_index = 8
	for i in range(8):
		_spores.append({
			"phase": float(i) / 8.0,
			"x_off": randf_range(-34.0, 34.0),
			"speed": randf_range(0.45, 0.85),
			"r": randf_range(1.8, 3.4)
		})

func _physics_process(delta: float) -> void:
	_time += delta
	if _bounce_anim > 0.0:
		_bounce_anim = maxf(0.0, _bounce_anim - delta * 2.8)
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(0.0, float(_cooldowns[key]) - delta)

	for node in get_tree().get_nodes_in_group("fighters"):
		if not (node is BaseFighter):
			continue
		var f := node as BaseFighter
		if f.is_ko or f.battle_locked:
			continue
		var fid: int = f.get_instance_id()
		if float(_cooldowns.get(fid, 0.0)) > 0.0:
			continue
		var dx: float = absf(f.global_position.x - global_position.x)
		var dy: float = global_position.y - f.global_position.y
		if dx <= half_width and dy >= -14.0 and dy <= 68.0:
			_cooldowns[fid] = 0.65
			_bounce_anim = 1.0
			f.velocity.y = launch_velocity_y
			f.air_jumps_left = 1
			f.trigger_squash(0.76, 1.30)
			AudioManager.play_sfx("wind_boost", -4.0, randf_range(0.92, 1.08))
			var vfx := BattleVFX.get_current(get_tree())
			if vfx:
				vfx.spawn_shockwave_ring(global_position + Vector2(0.0, -24.0), Color("#fde68a"), 12.0, 88.0, 0.28, 4.5)
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -108.0), "灵菇弹跃!", Color("#fcd34d"), 0.88)
	queue_redraw()

func _draw() -> void:
	# 弹性压扁回弹曲线：先压扁再过冲弹起
	var squash_x: float = 1.0
	var squash_y: float = 1.0
	if _bounce_anim > 0.0:
		var wave: float = sin(_bounce_anim * PI * 2.5) * _bounce_anim
		squash_x = 1.0 + wave * 0.22
		squash_y = 1.0 - wave * 0.26
	else:
		# 平时柔和呼吸
		var breath: float = sin(_time * 2.4) * 0.035
		squash_x = 1.0 + breath
		squash_y = 1.0 - breath

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(squash_x, squash_y))

	# 根部草丛/微光底座阴影
	draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(squash_x, squash_y * 0.28))
	draw_circle(Vector2.ZERO, half_width * 0.85, Color(0.22, 0.85, 0.78, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(squash_x, squash_y))

	# 菌柄（略微弯曲的暖白青色）
	var stem := PackedVector2Array([
		Vector2(-10.0, 0.0),
		Vector2(-7.0, -24.0),
		Vector2(7.0, -24.0),
		Vector2(10.0, 0.0)
	])
	draw_colored_polygon(stem, Color(0.84, 0.96, 0.90, 0.88))

	# 菌盖（半椭圆穹顶，青蓝基底 + 琥珀金高光）
	var cap_pts := PackedVector2Array()
	var segs: int = 20
	for i in range(segs + 1):
		var a: float = PI + (float(i) / float(segs)) * PI
		var px: float = cos(a) * (half_width * 0.94)
		var py: float = -22.0 + sin(a) * cap_height
		cap_pts.append(Vector2(px, py))
	cap_pts.append(Vector2(half_width * 0.94, -20.0))
	cap_pts.append(Vector2(-half_width * 0.94, -20.0))
	draw_colored_polygon(cap_pts, Color(0.18, 0.78, 0.86, 0.82))

	# 菌盖内层暖金发光褶与外轮廓
	draw_arc(Vector2(0.0, -21.0), half_width * 0.76, PI * 1.06, PI * 1.94, 18, Color(0.98, 0.78, 0.26, 0.65), 3.0, true)
	draw_arc(Vector2(0.0, -22.0), half_width * 0.94, PI, TAU, 22, Color(0.75, 0.98, 1.0, 0.85), 2.5, true)

	# 菌盖上的发光斑点
	var spots: Array[Vector3] = [
		Vector3(-22.0, -32.0, 4.2),
		Vector3(0.0, -39.0, 5.2),
		Vector3(20.0, -31.0, 3.8),
		Vector3(-9.0, -28.0, 2.8),
		Vector3(11.0, -27.0, 2.6)
	]
	var spot_pulse: float = 0.7 + 0.3 * sin(_time * 3.5)
	for s in spots:
		draw_circle(Vector2(s.x, s.y), s.z, Color(1.0, 0.93, 0.62, 0.85 * spot_pulse))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 缓缓上升的金色孢子微光
	for sp in _spores:
		var p: float = fmod(_time * float(sp["speed"]) + float(sp["phase"]), 1.0)
		var sy: float = -26.0 - p * 86.0
		var sx: float = float(sp["x_off"]) + sin(_time * 2.8 + float(sp["phase"]) * TAU) * 8.0
		var alpha: float = sin(p * PI) * 0.75
		draw_circle(Vector2(sx, sy), float(sp["r"]), Color(1.0, 0.88, 0.45, alpha))
