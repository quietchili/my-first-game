extends Node3D
## Builds the world when the game starts: the box room, the lights and the player.

const ROOM_SIZE := Vector3(100, 20, 100)   # inside size of the box (width, height, depth) in meters
const WALL_THICKNESS := 1.0
const TILE_SIZE := 20.0                 # walls/floor are drawn in pieces about this big (see _add_slab)

var grid_material: ShaderMaterial
var fps_label: Label


func _ready() -> void:
	grid_material = ShaderMaterial.new()
	grid_material.shader = load("res://grid.gdshader")
	# Tell the grid where the room's inside edges are, for the corner shadows.
	grid_material.set_shader_parameter("room_min", Vector3(-ROOM_SIZE.x / 2, 0, -ROOM_SIZE.z / 2))
	grid_material.set_shader_parameter("room_max", Vector3(ROOM_SIZE.x / 2, ROOM_SIZE.y, ROOM_SIZE.z / 2))

	_build_room()
	_add_lighting()
	_add_room_echo()
	_add_player()
	_add_crosshair()


func _build_room() -> void:
	var s := ROOM_SIZE
	var t := WALL_THICKNESS
	# The floor's top surface sits at y = 0. The room is centered on x = 0, z = 0.
	_add_slab(Vector3(0, -t / 2, 0), Vector3(s.x + 2 * t, t, s.z + 2 * t))        # floor
	_add_slab(Vector3(0, s.y + t / 2, 0), Vector3(s.x + 2 * t, t, s.z + 2 * t))   # ceiling
	_add_slab(Vector3(-(s.x / 2 + t / 2), s.y / 2, 0), Vector3(t, s.y, s.z))      # left wall
	_add_slab(Vector3(s.x / 2 + t / 2, s.y / 2, 0), Vector3(t, s.y, s.z))         # right wall
	_add_slab(Vector3(0, s.y / 2, -(s.z / 2 + t / 2)), Vector3(s.x + 2 * t, s.y, t))  # back wall
	_add_slab(Vector3(0, s.y / 2, s.z / 2 + t / 2), Vector3(s.x + 2 * t, s.y, t))     # front wall


## One solid block: something you can bump into (collision) and see (meshes).
func _add_slab(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)

	# The visible part is cut into tiles (about TILE_SIZE meters each). On this laptop's
	# renderer, every light redraws each piece it touches, so smaller pieces = a fireball's
	# light only redraws the floor near it instead of the whole floor.
	var counts := Vector3i(ceili(size.x / TILE_SIZE), ceili(size.y / TILE_SIZE), ceili(size.z / TILE_SIZE))
	var piece := size / Vector3(counts)
	for ix in counts.x:
		for iy in counts.y:
			for iz in counts.z:
				var tile := MeshInstance3D.new()
				var box_mesh := BoxMesh.new()
				box_mesh.size = piece
				tile.mesh = box_mesh
				tile.material_override = grid_material
				tile.position = -size / 2.0 + piece * (Vector3(ix, iy, iz) + Vector3.ONE * 0.5)
				body.add_child(tile)

	add_child(body)


func _add_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.6

	# Corner shadows are drawn by the grid shader, and fireballs fake their glow with a halo
	# sprite. Godot's built-in versions (SSAO, glow) are too slow or unsupported on this laptop.

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# A "sun" light shining at an angle. It lights the whole room evenly no matter
	# how big it is, and each wall gets a slightly different shade so corners are easy to see.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	add_child(sun)


## A tiny dot in the middle of the screen for aiming, plus the FPS counter.
func _add_crosshair() -> void:
	var hud := CanvasLayer.new()
	var dot := ColorRect.new()
	dot.color = Color(0, 0, 0, 0.6)
	dot.size = Vector2(4, 4)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dot)

	# Frames-per-second counter in the top-left corner. Press F3 to show/hide it.
	fps_label = Label.new()
	fps_label.position = Vector2(10, 8)
	fps_label.add_theme_color_override("font_color", Color(0, 0, 0))
	fps_label.visible = false
	hud.add_child(fps_label)
	add_child(hud)


func _process(_delta: float) -> void:
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		fps_label.visible = not fps_label.visible


## A big hard-walled room echoes, so all sound gets a bit of reverb.
func _add_room_echo() -> void:
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.8
	reverb.damping = 0.3
	reverb.wet = 0.2
	reverb.dry = 1.0
	AudioServer.add_bus_effect(0, reverb)


func _add_player() -> void:
	var player: CharacterBody3D = preload("res://player.gd").new()
	player.position = Vector3(0, 0.1, 5)   # just above the floor, a bit back from center
	add_child(player)
