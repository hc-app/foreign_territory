extends Area2D
class_name HazardPatch

# damaging ground patch
var damage: float = 1.0 # HealthComponent units per tick
var radius: float = 18.0
var lifetime: float = 4.0
var grow_per_sec: float = 0.0
var max_radius: float = 120.0
var tick: float = 0.5
var color: Color = Color(0.45, 0.31, 0.16, 0.55)
var _shape: CircleShape2D
var _tick_timer: float = 0.0
var _age: float = 0.0


# creates overlap area, only checks player layer
func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	z_index = -1
	var collision := CollisionShape2D.new()
	_shape = CircleShape2D.new()
	_shape.radius = radius
	collision.shape = _shape
	add_child(collision)


# grows, expires, and damage player when standing over
func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	if grow_per_sec > 0.0 and radius < max_radius:
		radius = minf(max_radius, radius + grow_per_sec * delta)
		_shape.radius = radius
	queue_redraw()
	_tick_timer -= delta
	if _tick_timer > 0.0:
		return
	for body in get_overlapping_bodies():
		var target := body as PlayerController
		if target != null:
			target.take_damage(damage)
			_tick_timer = tick


# draw patch and fades it out over ~last half second
func _draw() -> void:
	var fade := 1.0 - clampf((_age - (lifetime - 0.5)) / 0.5, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(color, color.a * fade))