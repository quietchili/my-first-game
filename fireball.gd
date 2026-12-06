extends Node3D
## A fireball flying in a straight line. When it hits something it explodes
## (flash, sparks, boom) and leaves a scorch mark.

const SPEED := 32.0          # meters per second
const MAX_LIFETIME := 6.0    # seconds before it fizzles out if it never hits anything
const TRAIL_DELAY := 0.07    # seconds after throwing before the ember trail starts
const SFX := preload("res://sfx.gd")
const ScorchMark := preload("res://scorch_mark.gd")

# Light budget: each light costs a lot on this laptop's renderer, so only a few fireballs
# (and impact flashes) get a real light at the same time. The rest still glow; they just
# don't light up the walls.
const MAX_FIREBALL_LIGHTS := 3
const MAX_FLASH_LIGHTS := 2
static var _lights_in_use := 0
static var _flashes_in_use := 0
var _has_light := false

var velocity := Vector3.ZERO
var exclude: Array[RID] = []   # things it can't hit (the player who threw it)
var age := 0.0
var trail: CPUParticles3D


func _ready() -> void:
	# Glowing core.
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.7, 0.3)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.5, 0.1)
	core_mat.emission_energy_multiplier = 6.0
	sphere.material = core_mat
	core.mesh = sphere
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	# Soft orange halo around the core: a cheap stand-in for a glow effect.
	var halo := MeshInstance3D.new()
	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(1.0, 1.0)
	var halo_mat := _soft_dot_material()
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.vertex_color_use_as_albedo = false
	halo_mat.albedo_color = Color(1.0, 0.55, 0.15, 0.55)
	halo_quad.material = halo_mat
	halo.mesh = halo_quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	# It lights up the room around it as it flies (if the light budget allows).
	if _lights_in_use < MAX_FIREBALL_LIGHTS:
		_lights_in_use += 1
		_has_light = true
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.light_energy = 3.0
		light.omni_range = 7.0
		add_child(light)

	# Ember trail. It starts a moment after the throw, so embers don't hang right in front of your face.
	trail = _make_trail()
	trail.emitting = false
	add_child(trail)
	get_tree().create_timer(TRAIL_DELAY).timeout.connect(func():
		if is_instance_valid(trail) and trail.get_parent() == self:
			trail.emitting = true)

	# Crackling fire sound that comes from the fireball's position.
	var crackle := AudioStreamPlayer3D.new()
	crackle.stream = SFX.crackle_loop()
	crackle.unit_size = 3.0
	crackle.volume_db = -6.0
	add_child(crackle)
	crackle.play(randf() * 0.9)


func _exit_tree() -> void:
	if _has_light:
		_lights_in_use -= 1
		_has_light = false


func _physics_process(delta: float) -> void:
	age += delta
	if age > MAX_LIFETIME:
		_leave_trail_behind()
		queue_free()
		return

	# Check the path we're about to travel this frame. If it crosses a surface, we hit it.
	var from := global_position
	var to := from + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		_explode(hit.position, hit.normal)
		return
	global_position = to


func _explode(point: Vector3, normal: Vector3) -> void:
	var world := get_parent()

	# Scorch mark (stays on the wall).
	var mark := ScorchMark.new()
	world.add_child(mark)
	mark.place(point, normal)

	# Everything else is short-lived, grouped so it can be cleaned up together.
	var impact := Node3D.new()
	world.add_child(impact)
	impact.global_position = point

	# Bright flash that fades fast (if the light budget allows).
	if _flashes_in_use < MAX_FLASH_LIGHTS:
		_flashes_in_use += 1
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.6, 0.25)
		flash.light_energy = 10.0
		flash.omni_range = 12.0
		flash.position = normal * 0.4
		impact.add_child(flash)
		var fade := impact.create_tween()
		fade.tween_property(flash, "light_energy", 0.0, 0.5) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		fade.tween_callback(func():
			_flashes_in_use -= 1
			flash.queue_free())

	impact.add_child(_make_sparks(normal))

	var boom := AudioStreamPlayer3D.new()
	boom.stream = SFX.boom()
	boom.unit_size = 8.0
	boom.pitch_scale = randf_range(0.85, 1.15)
	impact.add_child(boom)
	boom.play()

	get_tree().create_timer(2.0).timeout.connect(impact.queue_free)

	_leave_trail_behind()
	queue_free()


## Let the last embers float away instead of vanishing with the fireball.
func _leave_trail_behind() -> void:
	trail.emitting = false
	trail.reparent(get_parent())
	get_tree().create_timer(trail.lifetime + 0.1).timeout.connect(trail.queue_free)


func _make_trail() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 30
	p.lifetime = 0.4
	p.local_coords = false   # embers stay where they were dropped, making a trail
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, 1.5, 0)   # heat rises

	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	quad.material = _soft_dot_material()
	p.mesh = quad

	# Hot yellow -> orange -> fading gray smoke.
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	colors.colors = PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.4, 0.1, 0.8), Color(0.3, 0.3, 0.3, 0.0)])
	p.color_ramp = colors

	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.3))
	p.scale_amount_curve = shrink
	return p


func _make_sparks(normal: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0   # all at once
	p.amount = 40
	p.lifetime = 0.9
	p.direction = normal
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -9.8, 0)

	var bit := BoxMesh.new()
	bit.size = Vector3(0.04, 0.04, 0.04)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.7, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.1)
	mat.emission_energy_multiplier = 5.0
	bit.material = mat
	p.mesh = bit

	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.emitting = true
	return p


## A round, soft-edged dot that always faces the camera (for embers and smoke).
func _soft_dot_material() -> StandardMaterial3D:
	var dot_gradient := Gradient.new()
	dot_gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = dot_gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 64
	dot.height = 64

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = dot
	# Fade out when very close to the camera, so nothing blobs up right in your face.
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 0.5
	mat.distance_fade_max_distance = 2.0
	return mat
