## Captura imagens da casa de teste para conferência visual (local ou CI).
##
## Uso (precisa de um display; no CI usa xvfb):
##   godot --path . --rendering-driver opengl3 -s res://tools/capture_house.gd -- --out=captures
##
## Não faz parte do jogo: apenas instancia scenes/house_test.tscn, posiciona uma
## câmera própria em pontos fixos e salva um JPG por ponto.
extends SceneTree

const SCENE_PATH: String = "res://scenes/house_test.tscn"
const SETTLE_FRAMES: int = 6

## nome, posição da câmera, alvo e campo de visão vertical.
const SHOTS: Array = [
	["01_rua", Vector3(6.0, 2.6, -8.0), Vector3(6.0, 2.0, 4.0), 60.0],
	["02_esquina", Vector3(-5.5, 5.0, -6.0), Vector3(6.0, 1.6, 6.0), 60.0],
	["03_aerea", Vector3(20.0, 13.0, -7.0), Vector3(6.0, 1.0, 7.0), 55.0],
	["04_varanda", Vector3(9.6, 1.75, 0.7), Vector3(3.6, 1.35, 3.2), 72.0],
	["05_janela_fora", Vector3(1.4, 1.75, 1.3), Vector3(3.0, 1.65, 3.3), 60.0],
	["06_sala", Vector3(5.5, 1.75, 7.8), Vector3(2.4, 1.25, 3.4), 75.0],
	["07_cozinha", Vector3(6.4, 1.75, 3.8), Vector3(10.8, 1.1, 7.6), 75.0],
	["08_quarto", Vector3(5.5, 1.75, 9.0), Vector3(1.8, 1.2, 12.8), 75.0],
	["09_fundos", Vector3(-4.0, 5.0, 20.0), Vector3(6.0, 1.8, 11.0), 60.0],
	["10_lateral", Vector3(20.0, 4.0, 9.0), Vector3(8.0, 2.0, 8.0), 60.0],
]

var _out_dir: String = "captures"

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = argument.trim_prefix("--out=")
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_physics_process(false)
	for child: Node in scene.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
		elif child is CharacterBody3D:
			(child as CharacterBody3D).visible = false

	var camera := Camera3D.new()
	camera.near = 0.05
	camera.far = 500.0
	scene.add_child(camera)
	camera.make_current()

	var failures: int = 0
	for shot: Array in SHOTS:
		camera.fov = float(shot[3])
		camera.look_at_from_position(shot[1] as Vector3, shot[2] as Vector3, Vector3.UP)
		for frame: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = "%s/%s.jpg" % [_out_dir, shot[0]]
		var error: Error = image.save_jpg(path, 0.82)
		if error != OK:
			failures += 1
		print("capture %s -> %s" % [path, error_string(error)])
	quit(1 if failures > 0 else 0)
