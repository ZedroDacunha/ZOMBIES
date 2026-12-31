## Renderiza vistas de inspeção do personagem. Requer uma janela com renderização ativa.
## Godot --rendering-method gl_compatibility --position -2000,-2000 -s tools/preview_player_base.gd
extends SceneTree

var camera: Camera3D
var visual: PlayerVisual

func _initialize() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root.size = Vector2i(720, 800)
	var world := Node3D.new()
	root.add_child(world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.27, 0.32, 0.38)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.83, 0.88, 1.0)
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.position = Vector3(2, 3, -3)
	light.light_energy = 1.2
	light.shadow_enabled = true
	world.add_child(light)
	light.look_at(Vector3(0, 1, 0))
	visual = preload("res://src/player/character/player_model.tscn").instantiate() as PlayerVisual
	world.add_child(visual)
	camera = Camera3D.new()
	camera.fov = 42.0
	world.add_child(camera)
	camera.current = true
	await _capture("front", Vector3(1.5, 1.35, -3.5), Vector3(0, 0.91, 0))
	await _capture("back", Vector3(-1.5, 1.35, 3.5), Vector3(0, 0.91, 0))
	visual.set_first_person_hidden(true)
	camera.near = 0.05
	camera.fov = 75.0
	await _capture("first_person", Vector3(0, 1.66, 0), Vector3(0, 0.66, -0.12))
	quit()

func _capture(label: String, position: Vector3, target: Vector3) -> void:
	camera.position = position
	camera.look_at(target)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var result: Error = image.save_png("res://.godot/player_preview_%s.png" % label)
	print("Preview ", label, ": ", error_string(result))
