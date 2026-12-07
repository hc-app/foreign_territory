extends Area2D
class_name CombatProjectile

var direction: Vector2 = Vector2.RIGHT
var speed: float = 470.0
var damage: float = 1.0
var hostile: bool = false
var critical_hit: bool = false
var source: Node2D
var lifetime: float = 3.0
var max_hits: int = 1
var primary: bool = false
var energy: bool = false
var secondary: bool = false
var direct_procs: bool = true
var excluded_targets: Array[int] = []
var _hit_targets: Array[int] = []

var sprite_texture: Texture2D
var sprite_frame_count: int = 1
var sprite_fps: float = 10.0
var sprite_scale: float = 1.0
# optional impact animation played where the projectile hits
var impact_texture: Texture2D
var impact_frame_count: int = 1
var impact_fps: float = 10.0

var _sprite: AnimatedSprite2D


# creates the projectile collision area and hit callback
func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 if hostile else 2
	monitoring = true
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0 if hostile else 6.0
	collision.shape = circle
	add_child(collision)
	body_entered.connect(_on_body_entered)
	if sprite_texture != null:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = make_strip_frames(sprite_texture, sprite_frame_count, sprite_fps, true)
		_sprite.rotation = direction.angle()
		_sprite.scale = Vector2.ONE * sprite_scale
		add_child(_sprite)
		_sprite.play()
	queue_redraw()


# moves the projectile until it hits something or expires
func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


# draws a placeholder projectile without requiring an imported sprite
func _draw() -> void:
	if _sprite != null:
		return
	var color := Color(1.0, 0.36, 0.26) if hostile else Color(0.42, 0.96, 1.0)
	if max_hits > 1:
		color = Color(1.0, 0.77, 0.35)
	draw_circle(Vector2.ZERO, 7.0, color)
	draw_circle(Vector2.ZERO, 3.0, Color.WHITE)


# damages a valid target and removes the projectile
func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion() or body == source or not body.has_method("take_damage"):
		return
	if hostile and not body.is_in_group("player"):
		return
	if not hostile and not body.is_in_group("enemies"):
		return
	if excluded_targets.has(body.get_instance_id()) or _hit_targets.has(body.get_instance_id()):
		return
	_hit_targets.append(body.get_instance_id())
	if hostile:
		body.take_damage(damage)
		_spawn_impact(body)
	else:
		var enemy := body as EnemyActor
		var attacker := source as PlayerController
		if enemy == null or not enemy.is_alive():
			return
		enemy.take_damage(damage, critical_hit, attacker, direct_procs and not secondary, energy, true)
		_spawn_impact(enemy)
		if is_instance_valid(attacker) and attacker.relic_controller != null and not secondary:
			attacker.relic_controller.on_projectile_hit(self, enemy)
	if _hit_targets.size() >= max_hits:
		queue_free()

# cuts a horizontal strip image into equal frames for an AnimatedSprite2D
static func make_strip_frames(texture: Texture2D, frame_count: int, fps: float, loop: bool) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", fps)
	frames.set_animation_loop("default", loop)
	var frame_width := texture.get_width() / frame_count
	for i in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * frame_width, 0, frame_width, texture.get_height())
		frames.add_frame("default", atlas)
	return frames

# plays the impact animation stuck to whatever was hit, then fades it out
func _spawn_impact(target: Node2D) -> void:
	if impact_texture == null or target == null:
		return
	var impact := AnimatedSprite2D.new()
	impact.sprite_frames = make_strip_frames(impact_texture, impact_frame_count, impact_fps, false)
	impact.rotation = direction.angle()
	impact.scale = Vector2.ONE * sprite_scale
	# the pack draws the wall on the frame's right edge, so shift it back to meet the hit point
	var frame_width := float(impact_texture.get_width()) / impact_frame_count
	impact.offset = Vector2(-frame_width * 0.5, 0.0)
	impact.z_index = 5
	target.add_child(impact)
	impact.global_position = global_position
	impact.play()
	impact.animation_finished.connect(func() -> void:
		var tween := impact.create_tween()
		tween.tween_interval(0.4)
		tween.tween_property(impact, "modulate:a", 0.0, 0.3)
		tween.tween_callback(impact.queue_free)
	)
