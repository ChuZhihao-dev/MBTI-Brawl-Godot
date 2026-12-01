extends Node2D
class_name ArenaItem

enum Kind {
	ENERGY_CRYSTAL,
	HEAL_FRUIT,
	TIME_BOMB,
	PLASMA_SABER,
	HYPER_HAMMER,
	PRISM_BLASTER,
	SPEED_BOOTS,
	AEGIS_SHIELD,
	GRAVITY_VORTEX,
	WIND_BELL_WING
}

const ITEM_TEXTURES: Dictionary = {
	Kind.ENERGY_CRYSTAL: "res://assets/items/energy_crystal.png",
	Kind.HEAL_FRUIT: "res://assets/items/heal_fruit.png",
	Kind.TIME_BOMB: "res://assets/items/time_bomb.png"
}

var kind: Kind = Kind.ENERGY_CRYSTAL
var target_landing_pos: Vector2 = Vector2.ZERO
var _dropping: bool = false
var _drop_vy: float = 0.0
var _elapsed: float = 0.0
var _bomb_fuse: float = 4.2
var _consumed: bool = false
var _sprite: Sprite2D
var _base_scale: float = 1.0

static func get_kind_color(k: Kind) -> Color:
	match k:
		Kind.ENERGY_CRYSTAL:
			return Color("#38bdf8")
		Kind.HEAL_FRUIT:
			return Color("#4ade80")
		Kind.TIME_BOMB:
			return Color("#f97316")
		Kind.PLASMA_SABER:
			return Color("#06b6d4")
		Kind.HYPER_HAMMER:
			return Color("#ef4444")
		Kind.PRISM_BLASTER:
			return Color("#a855f7")
		Kind.SPEED_BOOTS:
			return Color("#facc15")
		Kind.AEGIS_SHIELD:
			return Color("#3b82f6")
		Kind.GRAVITY_VORTEX:
			return Color("#ec4899")
		Kind.WIND_BELL_WING:
			return Color("#6ee7b7")
	return Color.WHITE

func _ready() -> void:
	z_index = 22
	add_to_group("arena_items")
	_setup_sprite()
	if target_landing_pos != Vector2.ZERO and global_position.y < target_landing_pos.y - 4.0:
		_dropping = true
		_drop_vy = 140.0
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.spawn_shockwave_ring(global_position, get_kind_color(kind), 10.0, 68.0, 0.26, 3.8)

func _setup_sprite() -> void:
	var path: String = String(ITEM_TEXTURES.get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		return
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	var target_h: float = 58.0 if kind == Kind.ENERGY_CRYSTAL else 54.0
	_base_scale = target_h / maxf(1.0, tex.get_size().y)
	_sprite.scale = Vector2(_base_scale, _base_scale)
	add_child(_sprite)

func _get_color() -> Color:
	return get_kind_color(kind)

func _physics_process(delta: float) -> void:
	if _consumed:
		return
	_elapsed += delta

	# 高空空投下落与弹跳着陆
	if _dropping:
		_drop_vy += 1450.0 * delta
		global_position.y += _drop_vy * delta
		if global_position.y >= target_landing_pos.y:
			global_position.y = target_landing_pos.y
			_dropping = false
			_drop_vy = 0.0
			var land_vfx := BattleVFX.get_current(get_tree())
			if land_vfx:
				land_vfx.spawn_shockwave_ring(global_position + Vector2(0.0, 22.0), _get_color(), 8.0, 58.0, 0.22, 3.2)

	if kind == Kind.TIME_BOMB:
		_bomb_fuse -= delta
		if _bomb_fuse <= 0.0:
			_explode_bomb()
			return
	elif _elapsed >= 15.0:
		queue_free()
		return

	if _sprite:
		var bob: float = 0.0 if _dropping else sin(_elapsed * 4.5) * 6.0
		_sprite.position.y = bob
		if kind == Kind.TIME_BOMB:
			var flash_spd: float = 18.0 if _bomb_fuse < 1.4 else 7.5
			var pulse: float = 0.5 + 0.5 * sin(_elapsed * flash_spd)
			var sc: float = _base_scale * (1.0 + pulse * (0.14 if _bomb_fuse < 1.4 else 0.06))
			_sprite.scale = Vector2(sc, sc)
			_sprite.modulate = Color(1.0, 0.45, 0.35, 1.0) if (pulse > 0.65 and _bomb_fuse < 1.6) else Color.WHITE
		else:
			var sc2: float = _base_scale * (1.0 + sin(_elapsed * 3.8) * 0.04)
			_sprite.scale = Vector2(sc2, sc2)

	for node in get_tree().get_nodes_in_group("fighters"):
		if not (node is BaseFighter):
			continue
		var f := node as BaseFighter
		if f.is_ko or f.battle_locked:
			continue
		var center: Vector2 = f.global_position + Vector2(0.0, -48.0)
		if global_position.distance_to(center) <= 54.0:
			if kind == Kind.TIME_BOMB:
				if _elapsed >= 0.50:
					_explode_bomb()
			else:
				_pickup(f)
			return
	queue_redraw()

func _pickup(f: BaseFighter) -> void:
	_consumed = true
	GameManager.record_stat(f.player_index, "items", 1)
	AudioManager.play_sfx("item_pickup", -2.5)
	var vfx := BattleVFX.get_current(get_tree())
	var col := _get_color()
	if vfx:
		vfx.spawn_shockwave_ring(global_position, col, 12.0, 112.0, 0.28, 5.0)
		vfx.spawn_hit_particles(global_position, col.lightened(0.25), 18, 280.0)

	var is_forest: bool = GameManager.selected_stage == "firefly_grove"
	match kind:
		Kind.ENERGY_CRYSTAL:
			f.ep = minf(100.0, f.ep + 45.0)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -112.0), "琥珀露晶 +45 EP!" if is_forest else "能量水晶 +45 EP!", col, 1.12)
		Kind.HEAL_FRUIT:
			f.hp = mini(f.max_hp, f.hp + 25)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -112.0), "林间浆果 +25 HP!" if is_forest else "生命圣果 +25 HP!", col, 1.12)
		Kind.PLASMA_SABER:
			f.equip_weapon("saber", 3)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "光束剑! x3 斩击", col, 1.18)
		Kind.HYPER_HAMMER:
			f.equip_weapon("hammer", 2)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "雷霆巨锤! x2 重砸", col, 1.2)
		Kind.PRISM_BLASTER:
			f.equip_weapon("blaster", 4)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "棱镜激光枪! x4", col, 1.18)
		Kind.SPEED_BOOTS:
			f.apply_item_buff("speed", 6.5)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "疾风之靴! 极速 6.5s", col, 1.16)
		Kind.AEGIS_SHIELD:
			f.apply_item_buff("aegis", 7.0)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "圣盾核心! 满盾减伤", col, 1.16)
		Kind.GRAVITY_VORTEX:
			_spawn_gravity_vortex(f)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "引力黑洞投掷!!", col, 1.18)
		Kind.WIND_BELL_WING:
			f.apply_item_buff("glide", 6.0)
			if vfx:
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -116.0), "风铃花翼! 长按跳滑翔 6s", col, 1.16)
	queue_free()

func _spawn_gravity_vortex(owner_f: BaseFighter) -> void:
	var vortex := _GravityVortexHazard.new()
	vortex.owner_fighter = owner_f
	var target_x: float = clampf(owner_f.global_position.x + float(owner_f.facing) * 210.0, 260.0, 1540.0)
	vortex.global_position = Vector2(target_x, owner_f.global_position.y - 54.0)
	get_parent().add_child(vortex)
	AudioManager.play_sfx("skill_wave", -2.5, 0.72)

func _explode_bomb() -> void:
	_consumed = true
	AudioManager.play_sfx("bomb_explode", -1.0)
	GameManager.trigger_shake(14.0, 0.28, Vector2(0.0, -1.0))
	var vfx := BattleVFX.get_current(get_tree())
	if vfx:
		vfx.trigger_screen_flash(Color("#fb923c"), 0.28, 0.20)
		vfx.spawn_ground_crack(global_position + Vector2(0.0, 26.0), 135.0, Color("#f97316"))
		vfx.spawn_shockwave_ring(global_position, Color("#f97316"), 16.0, 195.0, 0.34, 8.0)
		vfx.spawn_shockwave_ring(global_position, Color("#fde047"), 10.0, 140.0, 0.26, 6.0)
		vfx.spawn_hit_particles(global_position, Color("#fb923c"), 32, 480.0)
	for node in get_tree().get_nodes_in_group("fighters"):
		if not (node is BaseFighter):
			continue
		var f := node as BaseFighter
		if f.is_ko:
			continue
		var center: Vector2 = f.global_position + Vector2(0.0, -48.0)
		if global_position.distance_to(center) <= 175.0:
			var push_x: float = signf(f.global_position.x - global_position.x)
			if push_x == 0.0:
				push_x = 1.0
			f.take_damage(22, Vector2(push_x * 480.0, -340.0), null, false)
			if vfx:
				var bomb_lbl: String = "爆裂松果 BOOM!" if GameManager.selected_stage == "firefly_grove" else "定时炸弹 BOOM!"
				vfx.spawn_floating_text(f.global_position + Vector2(0.0, -118.0), bomb_lbl, Color("#fb923c"), 1.2)
	queue_free()

func _draw() -> void:
	var bob: float = 0.0 if _dropping else sin(_elapsed * 4.5) * 6.0
	var pos := Vector2(0.0, bob)
	var col := _get_color()
	# 柔和外围脉冲光环
	var ring_a: float = 0.72 if (kind == Kind.TIME_BOMB and _bomb_fuse < 1.4) else 0.52
	draw_circle(pos, 26.0, Color(col.r, col.g, col.b, 0.16))
	draw_arc(pos, 32.0 + sin(_elapsed * 6.0) * 3.0, 0.0, TAU, 28, Color(col.r, col.g, col.b, ring_a), 2.8, true)

	if _sprite != null:
		return

	# 16Personalities 扁平低多边形矢量武器/道具图标
	match kind:
		Kind.PLASMA_SABER:
			# 斜向光束剑：青白剑刃 + 金色剑柄
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-18.0, 18.0), pos + Vector2(-10.0, 10.0),
				pos + Vector2(22.0, -22.0), pos + Vector2(14.0, -24.0)
			]), Color("#22d3ee"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-12.0, 12.0), pos + Vector2(18.0, -18.0), pos + Vector2(15.0, -21.0)
			]), Color("#ecfeff"))
			draw_line(pos + Vector2(-20.0, 8.0), pos + Vector2(-8.0, 20.0), Color("#facc15"), 4.5, true)
			draw_line(pos + Vector2(-22.0, 22.0), pos + Vector2(-13.0, 13.0), Color("#334155"), 5.5, true)
		Kind.HYPER_HAMMER:
			# 雷霆巨锤：红金多边形锤头 + 粗壮长柄
			draw_line(pos + Vector2(-16.0, 20.0), pos + Vector2(10.0, -8.0), Color("#78350f"), 6.0, true)
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-4.0, -22.0), pos + Vector2(22.0, -14.0),
				pos + Vector2(14.0, 6.0), pos + Vector2(-12.0, -2.0)
			]), Color("#ef4444"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-4.0, -22.0), pos + Vector2(22.0, -14.0), pos + Vector2(9.0, -8.0)
			]), Color("#fca5a5"))
			draw_line(pos + Vector2(16.0, -14.0), pos + Vector2(10.0, 4.0), Color("#facc15"), 3.5, true)
		Kind.PRISM_BLASTER:
			# 棱镜激光枪：紫青几何枪身 + 能量核心
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-22.0, -8.0), pos + Vector2(24.0, -8.0),
				pos + Vector2(20.0, 4.0), pos + Vector2(-14.0, 6.0)
			]), Color("#9333ea"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-18.0, -8.0), pos + Vector2(24.0, -8.0), pos + Vector2(16.0, -2.0)
			]), Color("#d8b4fe"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-14.0, 4.0), pos + Vector2(-4.0, 4.0),
				pos + Vector2(-10.0, 20.0), pos + Vector2(-20.0, 18.0)
			]), Color("#3b0764"))
			draw_circle(pos + Vector2(18.0, -2.0), 4.5, Color("#38bdf8"))
		Kind.SPEED_BOOTS:
			# 疾风之靴：金黄战靴 + 翠绿羽翼
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-10.0, -14.0), pos + Vector2(4.0, -14.0),
				pos + Vector2(6.0, 6.0), pos + Vector2(20.0, 10.0),
				pos + Vector2(20.0, 18.0), pos + Vector2(-12.0, 18.0)
			]), Color("#eab308"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-10.0, -4.0), pos + Vector2(-24.0, -16.0),
				pos + Vector2(-16.0, -2.0), pos + Vector2(-24.0, 4.0)
			]), Color("#34d399"))
		Kind.AEGIS_SHIELD:
			# 圣盾核心：双层六边形蓝金盾徽
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			for i in range(6):
				var a: float = -PI * 0.5 + TAU * float(i) / 6.0
				outer.append(pos + Vector2(cos(a), sin(a)) * 21.0)
				inner.append(pos + Vector2(cos(a), sin(a)) * 12.0)
			draw_colored_polygon(outer, Color("#2563eb"))
			draw_colored_polygon(inner, Color("#93c5fd"))
		Kind.GRAVITY_VORTEX:
			# 引力黑洞球：深紫核心 + 旋转星环
			draw_circle(pos, 13.0, Color("#3b0764"))
			draw_arc(pos, 18.0, _elapsed * 4.0, _elapsed * 4.0 + PI * 1.3, 18, Color("#f472b6"), 3.2, true)
			draw_arc(pos, 23.0, -_elapsed * 3.0, -_elapsed * 3.0 + PI * 1.1, 18, Color("#c084fc"), 2.2, true)
		Kind.WIND_BELL_WING:
			# 风铃花翼：双翼薄荷青花瓣 + 暖金花蕊核心
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-2.0, -4.0), pos + Vector2(-24.0, -16.0),
				pos + Vector2(-20.0, 2.0), pos + Vector2(-4.0, 10.0)
			]), Color("#34d399"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(2.0, -4.0), pos + Vector2(24.0, -16.0),
				pos + Vector2(20.0, 2.0), pos + Vector2(4.0, 10.0)
			]), Color("#34d399"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-3.0, 2.0), pos + Vector2(-16.0, 14.0), pos + Vector2(-2.0, 12.0)
			]), Color("#a7f3d0"))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(3.0, 2.0), pos + Vector2(16.0, 14.0), pos + Vector2(2.0, 12.0)
			]), Color("#a7f3d0"))
			draw_circle(pos + Vector2(0.0, 2.0), 5.5, Color("#fde68a"))
		_:
			draw_circle(pos, 14.0, col)


class _GravityVortexHazard extends Node2D:
	var owner_fighter: BaseFighter
	var _elapsed: float = 0.0
	var _duration: float = 2.6
	var _tick_timer: float = 0.25

	func _ready() -> void:
		z_index = 20
		add_to_group("projectiles")

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			_finish_pop()
			queue_free()
			return
		_tick_timer -= delta
		var do_tick: bool = _tick_timer <= 0.0
		if do_tick:
			_tick_timer = 0.48
		for node in get_tree().get_nodes_in_group("fighters"):
			if not (node is BaseFighter):
				continue
			var f := node as BaseFighter
			if f == owner_fighter or f.is_ko or f.battle_locked:
				continue
			var f_center: Vector2 = f.global_position + Vector2(0.0, -48.0)
			var to_center: Vector2 = global_position - f_center
			var dist: float = to_center.length()
			if dist <= 235.0 and dist > 12.0:
				var pull_dir: Vector2 = to_center / dist
				var pull_str: float = lerpf(540.0, 220.0, dist / 235.0)
				f.velocity += pull_dir * pull_str * delta
				if do_tick and dist <= 130.0:
					f.take_damage(3, pull_dir * 90.0 + Vector2(0.0, -80.0), owner_fighter, false)
		queue_redraw()

	func _finish_pop() -> void:
		var vfx := BattleVFX.get_current(get_tree())
		if vfx:
			vfx.spawn_shockwave_ring(global_position, Color("#ec4899"), 16.0, 160.0, 0.28, 6.0)
			vfx.spawn_hit_particles(global_position, Color("#f472b6"), 20, 360.0)
		AudioManager.play_sfx("hit_heavy", -3.5, 1.15)
		for node in get_tree().get_nodes_in_group("fighters"):
			if not (node is BaseFighter):
				continue
			var f := node as BaseFighter
			if f == owner_fighter or f.is_ko:
				continue
			if (f.global_position + Vector2(0.0, -48.0)).distance_to(global_position) <= 155.0:
				f.take_damage(8, Vector2(0.0, -420.0), owner_fighter, false)

	func _draw() -> void:
		var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
		var alpha: float = clampf(sin(t * PI) * 2.2, 0.0, 1.0)
		draw_circle(Vector2.ZERO, 24.0 + sin(_elapsed * 12.0) * 4.0, Color(0.18, 0.03, 0.30, 0.85 * alpha))
		draw_arc(Vector2.ZERO, 150.0 * (1.0 - fmod(_elapsed * 0.9, 1.0)), 0.0, TAU, 32, Color(0.93, 0.28, 0.60, 0.45 * alpha), 2.5, true)
		for i in range(4):
			var a: float = _elapsed * 5.5 + float(i) * (PI * 0.5)
			draw_arc(Vector2.ZERO, 52.0 + float(i) * 14.0, a, a + 1.4, 16, Color(0.75, 0.52, 0.99, 0.72 * alpha), 3.0, true)
