extends Node3D
## Builds the world when the game starts: the box room, the lights and the player.

const ROOM_SIZE := Vector3(100, 20, 100)   # inside size of the box (width, height, depth) in meters
const WALL_THICKNESS := 1.0

var grid_material: ShaderMaterial


func _ready() -> void:
	grid_material = ShaderMaterial.new()
	grid_material.shader = load("res://grid.gdshader")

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


## One solid block: something you can see (mesh) and bump into (collision).
func _add_slab(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = grid_material
	body.add_child(mesh_instance)

	add_child(body)


func _add_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.6

	# Glow: only very bright things (like fire) bloom; the white walls stay below the threshold.
	env.glow_enabled = true
	env.glow_hdr_threshold = 2.0

	# Ambient occlusion: soft shadows where surfaces meet (corners, edges, floor-to-wall),
	# the way less light reaches into corners in real life.
	env.ssao_enabled = true
	env.ssao_radius = 2.0          # how far (meters) the corner shadows spread
	env.ssao_intensity = 2.5       # how dark they get
	env.ssao_light_affect = 0.4    # also darken corners that the sun light hits

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# A "sun" light shining at an angle. It lights the whole room evenly no matter
	# how big it is, and each wall gets a slightly different shade so corners are easy to see.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	add_child(sun)


## A tiny dot in the middle of the screen for aiming.
func _add_crosshair() -> void:
	var hud := CanvasLayer.new()
	var dot := ColorRect.new()
	dot.color = Color(0, 0, 0, 0.6)
	dot.size = Vector2(4, 4)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dot)
	add_child(hud)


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
