extends MeshInstance3D
## A burn mark stuck onto the surface a fireball hit, like a sticker lying flat on it.
## It starts glowing hot and cools down to black.
## (A flat sticker works with every graphics card, unlike Godot's "Decal" node.)

const MAX_MARKS := 60        # oldest marks disappear after this many
const COOL_DOWN_TIME := 3.0  # seconds to go from glowing to black

static var _variants: Array = []   # a few different random shapes, built once
static var _all_marks: Array = []
static var _layer := 0             # lifts each new mark a hair higher so overlapping marks don't flicker

var _material: StandardMaterial3D


func _init() -> void:
	if _variants.is_empty():
		for variant in 3:
			_variants.append(_build_textures(variant))
	var pick: Array = _variants.pick_random()

	var quad := QuadMesh.new()
	var s := randf_range(1.1, 1.6)
	quad.size = Vector2(s, s)
	mesh = quad

	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = pick[0]
	_material.emission_enabled = true
	_material.emission_texture = pick[1]
	_material.emission_energy_multiplier = 4.0
	_material.roughness = 1.0
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Put the mark at a point, lying flat on the surface (normal = the way the surface faces),
## with a random spin.
func place(point: Vector3, normal: Vector3) -> void:
	var out := normal.normalized()
	var side := out.cross(Vector3.UP) if absf(out.dot(Vector3.UP)) < 0.99 else out.cross(Vector3.RIGHT)
	side = side.normalized()
	# A flat quad faces along its Z axis, so Z points out of the surface.
	var facing := Basis(side, out.cross(side), out).rotated(out, randf() * TAU)
	_layer = (_layer + 1) % 40
	var lift := 0.004 + _layer * 0.0004
	global_transform = Transform3D(facing, point + out * lift)


func _ready() -> void:
	_all_marks.append(self)
	while _all_marks.size() > MAX_MARKS:
		var oldest = _all_marks.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	create_tween().tween_property(_material, "emission_energy_multiplier", 0.0, COOL_DOWN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _exit_tree() -> void:
	_all_marks.erase(self)


## Makes the burn pattern: a dark blotchy center with a ragged edge, plus a hot glowing core.
static func _build_textures(variant: int) -> Array:
	var px := 128
	var noise := FastNoiseLite.new()
	noise.seed = variant * 1000 + 7
	noise.frequency = 0.045
	var burn := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var glow := Image.create(px, px, false, Image.FORMAT_RGBA8)
	for y in px:
		for x in px:
			var r := Vector2(x, y).distance_to(Vector2(px, px) / 2.0) / (px / 2.0)   # 0 center, 1 edge
			var ragged := r + noise.get_noise_2d(x, y) * 0.3
			var darkness := 1.0 - smoothstep(0.3, 0.85, ragged)
			var color := Color(0.03, 0.025, 0.02).lerp(Color(0.18, 0.12, 0.08), smoothstep(0.2, 0.7, ragged))
			burn.set_pixel(x, y, Color(color.r, color.g, color.b, darkness * 0.92))
			var heat := 1.0 - smoothstep(0.0, 0.5, ragged)
			glow.set_pixel(x, y, Color(1.0 * heat, 0.4 * heat, 0.08 * heat, 1.0))
	return [ImageTexture.create_from_image(burn), ImageTexture.create_from_image(glow)]
