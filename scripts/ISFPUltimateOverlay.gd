extends Control

var frame := 0
var shatter_age := 0.0
var burst_origin := Vector2(0.54, 0.46)
var bursting := false
var shatter_duration := 0.4

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func begin_frame(next_frame: int) -> void:
	frame = next_frame
	queue_redraw()

func burst(screen_fraction: Vector2) -> void:
	burst_origin = screen_fraction.clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))
	bursting = true
	queue_redraw()

func _physics_process(delta: float) -> void:
	if bursting and not GameManager.is_pause_menu_open:
		shatter_age += delta
		queue_redraw()

func _draw() -> void:
	if frame >= 1 and frame <= 5:
		var opacity := [0.14, 0.28, 0.24, 0.18, 0.08]
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.12, opacity[frame - 1]))
