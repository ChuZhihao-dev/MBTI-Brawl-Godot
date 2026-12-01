extends Node2D
class_name ArenaAtmosphereFX

var theme: String = "sky" # "sky" 或 "forest"
var _time: float = 0.0
var _motes: Array[Dictionary] = []

func _ready() -> void:
	z_index = 4
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	var count: int = 38 if theme == "forest" else 42
	for i in range(count):
		_motes.append({
			"x": randf_range(100.0, 1700.0),
			"y": randf_range(60.0, 680.0),
			"vy": randf_range(-12.0, -28.0) if theme == "sky" else randf_range(-14.0, 10.0),
			"vx": randf_range(-8.0, 10.0) if theme == "sky" else randf_range(-18.0, 18.0),
			"r": randf_range(2.0, 5.0) if theme == "sky" else randf_range(2.2, 5.5),
			"phase": randf() * TAU,
			"alpha": randf_range(0.18, 0.48) if theme == "sky" else randf_range(0.32, 0.78),
			"is_spore": (theme == "forest" and i % 3 == 0),
			"scatter_vx": 0.0,
			"scatter_vy": 0.0
		})

func _process(delta: float) -> void:
	_time += delta
	if theme == "forest":
		_apply_fighter_scatter(delta)
	for m: Dictionary in _motes:
		var svx: float = float(m["scatter_vx"])
		var svy: float = float(m["scatter_vy"])
		if theme == "forest":
			var drift_x: float = float(m["vx"]) + sin(_time * 1.4 + float(m["phase"])) * 12.0 + svx
			var drift_y: float = float(m["vy"]) + cos(_time * 1.1 + float(m["phase"])) * 10.0 + svy
			m["x"] = wrapf(float(m["x"]) + drift_x * delta, 60.0, 1740.0)
			m["y"] = wrapf(float(m["y"]) + drift_y * delta, 40.0, 680.0)
			m["scatter_vx"] = lerpf(svx, 0.0, minf(1.0, delta * 3.5))
			m["scatter_vy"] = lerpf(svy, 0.0, minf(1.0, delta * 3.5))
		else:
			m["x"] = float(m["x"]) + float(m["vx"]) * delta
			m["y"] = float(m["y"]) + float(m["vy"]) * delta
			if float(m["y"]) < 30.0:
				m["y"] = 690.0
				m["x"] = randf_range(140.0, 1660.0)
	queue_redraw()

func _apply_fighter_scatter(_delta: float) -> void:
	# 当角色快速冲刺或高速移动经过时，附近萤火虫被轻微惊散
	for node in get_tree().get_nodes_in_group("fighters"):
		if not (node is BaseFighter):
			continue
		var f := node as BaseFighter
		if f.velocity.length() < 340.0:
			continue
		var fpos := f.global_position + Vector2(0.0, -45.0)
		for m: Dictionary in _motes:
			var mpos := Vector2(float(m["x"]), float(m["y"]))
			var diff := mpos - fpos
			var dist := diff.length()
			if dist > 4.0 and dist < 110.0:
				var push := diff.normalized() * (1.0 - dist / 110.0) * 180.0
				m["scatter_vx"] = clampf(float(m["scatter_vx"]) + push.x, -220.0, 220.0)
				m["scatter_vy"] = clampf(float(m["scatter_vy"]) + push.y - 30.0, -220.0, 220.0)

func _draw() -> void:
	if theme == "forest":
		# 林间暮色丁达尔微光束（柔和暖金透射）
		var ray_a: float = 0.045 + 0.018 * sin(_time * 0.75)
		for i in range(3):
			var bx: float = 340.0 + float(i) * 520.0 + sin(_time * 0.35 + float(i)) * 22.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 135.0, 0.0),
				Vector2(bx - 120.0, 770.0),
				Vector2(bx - 255.0, 770.0)
			]), Color(1.0, 0.90, 0.62, ray_a))

		# 萤火虫（暖金呼吸光晕）与青绿微光孢子
		for m: Dictionary in _motes:
			var pulse: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 2.6 + float(m["phase"])))
			var pos := Vector2(float(m["x"]), float(m["y"]))
			var r: float = float(m["r"])
			var a: float = float(m["alpha"]) * pulse
			var col := Color(0.45, 0.95, 0.78, a) if bool(m["is_spore"]) else Color(1.0, 0.86, 0.35, a)
			draw_circle(pos, r * 1.9, Color(col.r, col.g, col.b, a * 0.25))
			draw_circle(pos, r * 0.75, Color(1.0, 0.98, 0.85, a))
	else:
		# 柔和斜射天空阳光丁达尔光束
		var ray_a: float = 0.055 + 0.02 * sin(_time * 0.9)
		for i in range(3):
			var bx: float = 420.0 + float(i) * 430.0 + sin(_time * 0.4 + float(i)) * 28.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 150.0, 0.0),
				Vector2(bx - 90.0, 770.0),
				Vector2(bx - 240.0, 770.0)
			]), Color(1.0, 0.96, 0.80, ray_a))

		# 空气上升暖金光尘
		for m: Dictionary in _motes:
			var pulse: float = 0.65 + 0.35 * sin(_time * 2.2 + float(m["phase"]))
			var pos := Vector2(float(m["x"]), float(m["y"]))
			var r: float = float(m["r"])
			var a: float = float(m["alpha"]) * pulse
			draw_circle(pos, r, Color(1.0, 0.95, 0.72, a))
