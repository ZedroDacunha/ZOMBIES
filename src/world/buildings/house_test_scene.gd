## Cena jogável de validação: câmera independente, física e casa procedural.
class_name HouseTestScene
extends Node3D

const PlayerBodyMotion = preload("res://src/player/character/player_motion_body.gd")

var house_system: HouseSystem
var player_system: PlayerSystem
var camera_rig: CameraRig
var anti_peek_system: AntiPeekSystem
var house_node: Node3D
var player_body: CharacterBody3D
var player_visual: PlayerVisual
var cam: Camera3D
var camera_pivot: Node3D
var spring_arm: SpringArm3D
var house_state: HouseState
var interior_volume: HouseInteriorVolume
var is_player_inside_house: bool = false

@export var house_seed: int = 42
@export var building_id: String = "casa_fronteiriça_01"
@export var player_start: Vector2 = Vector2(6.0, -2.5)
@export_range(1.0, 6.0, 0.1) var interaction_range: float = 3.25
@export_flags_3d_physics var interaction_collision_mask: int = 1
@export var gravity: float = 9.8
@export var max_speed: float = 5.0
@export_flags_3d_physics var anti_peek_collision_mask: int = 1

## Suavidade da rotação do corpo para a direção do movimento (1/s).
## Quanto maior, mais rápido o corpo vira para onde se move.
const BODY_ROTATION_SMOOTH: float = 12.0

var _event_bus: EventBus
var _command_bus: CommandBus
var _last_move_direction: Vector3 = Vector3.ZERO
var _visual_yaw: float = 0.0
var _camera_crouch_offset: float = 0.0
var hud_system: HudSystem
var hud_view: HudView

func _ready() -> void:
	_setup_environment()
	_setup_systems()
	_build_house()
	_build_player()
	_build_interior_volume()
	_build_camera()
	_setup_input()
	_build_hud()
	if DisplayServer.get_name() != "headless" and (hud_view == null or not hud_view.mobile_controls_visible):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if camera_rig != null:
		camera_rig.set_mouse_look_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if house_system != null:
		if house_state != null:
			house_system.save_house(building_id)
		house_system.clear()

func _setup_environment() -> void:
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.22, 0.40, 0.65)
	sky_material.sky_horizon_color = Color(0.74, 0.80, 0.86)
	sky_material.ground_bottom_color = Color(0.19, 0.18, 0.15)
	sky_material.ground_horizon_color = Color(0.56, 0.55, 0.49)
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Preenchimento suave mantém os interiores legíveis no Compatibility.
	environment.ambient_light_color = Color(0.82, 0.83, 0.85)
	environment.ambient_light_energy = 0.72
	environment.ambient_light_sky_contribution = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.95
	environment.tonemap_white = 4.0
	environment.glow_enabled = false
	environment.fog_enabled = false
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(28.0), 0.0)
	sun.light_color = Color(1.0, 0.92, 0.81)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	# Quatro cascatas concentram a resolução nas superfícies próximas.
	# O atlas direcional usa os 4096 px definidos pelo padrão do projeto.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 36.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.27
	sun.directional_shadow_split_3 = 0.55
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.35
	add_child(sun)

	var terrain := MeshInstance3D.new()
	terrain.name = "ExternalTerrain"
	var plane := PlaneMesh.new()
	plane.size = Vector2(100.0, 100.0)
	terrain.mesh = plane
	terrain.position.y = 0.0
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.24, 0.34, 0.19)
	grass.roughness = 0.96
	terrain.material_override = grass
	add_child(terrain)

	var terrain_body := StaticBody3D.new()
	terrain_body.name = "ExternalTerrainCollision"
	var terrain_shape := BoxShape3D.new()
	terrain_shape.size = Vector3(100.0, 0.1, 100.0)
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.shape = terrain_shape
	terrain_collision.position.y = -0.05
	terrain_body.add_child(terrain_collision)
	add_child(terrain_body)

func _setup_systems() -> void:
	_event_bus = EventBus.new()
	_command_bus = CommandBus.new()
	var uuid_manager := UuidManager.new()
	uuid_manager.set_seed(house_seed)
	var persistence := ChunkPersistence.new()
	persistence.save_dir = "user://test_house_scene"
	house_system = HouseSystem.new()
	house_system.setup(persistence, uuid_manager, HousePlanBuilder.new(), HouseMeshBuilder.new(), InteriorGenerator.new())

	player_system = PlayerSystem.new()
	player_system.event_bus = _event_bus
	player_system.command_bus = _command_bus
	player_system.setup()
	_command_bus.register("interact", _on_interact_command)
	player_system.player_state.position = player_start

	hud_system = HudSystem.new()
	hud_system.setup(player_system.player_state, _event_bus)

	camera_rig = CameraRig.new()
	camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	camera_rig.yaw = PI
	camera_rig.pitch = 0.0
	camera_rig.camera_position = player_start
	_visual_yaw = camera_rig.yaw
	anti_peek_system = AntiPeekSystem.new()
	anti_peek_system.occlusion_checker = Callable(self, "_is_visibility_path_clear")

func _build_house() -> void:
	var descriptor := HouseDescriptor.new()
	descriptor.building_id = building_id
	descriptor.chunk_id = "chunk_%s" % building_id
	descriptor.seed = house_seed
	descriptor.typology = InteriorGenerator.Typology.CASA_MURADA
	descriptor.lot_width = 12.0
	descriptor.lot_depth = 14.0
	house_state = house_system.create_house(descriptor)
	if house_state == null:
		push_error("HouseTestScene: falha ao criar casa")
		return
	house_node = house_state.scene as Node3D
	if house_node != null:
		add_child(house_node)

## Cria o trigger de interior usando a âncora determinística da planta.
func _build_interior_volume() -> void:
	if house_state == null or house_state.house_plan == null or house_node == null:
		return
	for anchor: Dictionary in house_state.house_plan.anchors:
		if str(anchor.get("type", "")) != "area_interior":
			continue
		var params: Dictionary = anchor.get("params", {})
		var bounds: Dictionary = params.get("bounds", {})
		var volume := HouseInteriorVolume.new()
		volume.name = "InteriorVolume"
		if not volume.configure(bounds, house_state.house_plan.floor_height):
			volume.free()
			return
		volume.occupant_entered.connect(_on_interior_occupant_entered)
		volume.occupant_exited.connect(_on_interior_occupant_exited)
		house_node.add_child(volume)
		interior_volume = volume
		return

func _on_interior_occupant_entered(body: Node3D) -> void:
	if body != player_body or is_player_inside_house:
		return
	is_player_inside_house = true
	_event_bus.emit(EventBus.Channel.WORLD, {
		"type": "house_interior_entered",
		"building_id": building_id,
	})

func _on_interior_occupant_exited(body: Node3D) -> void:
	if body != player_body or not is_player_inside_house:
		return
	is_player_inside_house = false
	_event_bus.emit(EventBus.Channel.WORLD, {
		"type": "house_interior_exited",
		"building_id": building_id,
	})

## Descarrega a casa salvando portas/portão. Pode ser recriada por reload_house().
func unload_house() -> Error:
	var result: Error = house_system.unload_house(building_id)
	if result != OK:
		return result
	house_state = null
	house_node = null
	interior_volume = null
	is_player_inside_house = false
	return OK

func reload_house() -> bool:
	_build_house()
	_build_interior_volume()
	return house_state != null and house_node != null

func _build_player() -> void:
	player_body = CharacterBody3D.new()
	player_body.name = "Player"
	player_body.floor_snap_length = 0.18
	player_body.floor_max_angle = deg_to_rad(48.0)
	var collision := CollisionShape3D.new()
	collision.name = "PlayerCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.78
	collision.shape = capsule
	collision.position.y = 0.89
	player_body.add_child(collision)

	player_visual = preload("res://src/player/character/player_model.tscn").instantiate() as PlayerVisual
	player_visual.name = "VisualRig"
	player_body.add_child(player_visual)
	player_body.position = Vector3(player_start.x, 0.0, player_start.y)
	add_child(player_body)

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	add_child(camera_pivot)
	camera_pivot.global_position = player_body.global_position + Vector3(0.0, camera_rig.third_person_height, 0.0)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "CameraCollisionArm"
	spring_arm.spring_length = camera_rig.third_person_distance
	spring_arm.margin = 0.12
	var collision_shape := SphereShape3D.new()
	collision_shape.radius = 0.18
	spring_arm.shape = collision_shape
	camera_pivot.add_child(spring_arm)

	cam = Camera3D.new()
	cam.name = "PlayerCamera"
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 500.0
	cam.position.x = camera_rig.shoulder_offset
	spring_arm.add_child(cam)
	cam.make_current()
	_update_camera_mode()

func _setup_input() -> void:
	_ensure_input_action("move_forward", [KEY_W])
	_ensure_input_action("move_backward", [KEY_S])
	_ensure_input_action("move_left", [KEY_A])
	_ensure_input_action("move_right", [KEY_D])
	_ensure_input_action("toggle_camera", [KEY_C])
	_ensure_input_action("interact", [KEY_E])
	_ensure_input_action("toggle_inventory", [KEY_TAB, KEY_I])

## Garante cada tecla da ação sem duplicar bindings já configurados.
func _ensure_input_action(action_name: String, keycodes: Array[int]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode: int in keycodes:
		var already_bound: bool = false
		for existing_event: InputEvent in InputMap.action_get_events(action_name):
			if existing_event is InputEventKey:
				var existing_key := existing_event as InputEventKey
				if existing_key.physical_keycode == keycode or existing_key.keycode == keycode:
					already_bound = true
					break
		if already_bound:
			continue
		var key_event := InputEventKey.new()
		key_event.physical_keycode = keycode
		InputMap.action_add_event(action_name, key_event)

func _build_hud() -> void:
	var hud_scene: PackedScene = preload("res://src/player/ui/hud_view.tscn")
	hud_view = hud_scene.instantiate() as HudView
	hud_view.setup(hud_system, camera_rig)
	add_child(hud_view)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.is_action_pressed("toggle_inventory"):
				if hud_view != null:
					hud_view.toggle_inventory()
				get_viewport().set_input_as_handled()
				return
			if key_event.keycode == KEY_ESCAPE:
				var inventory_closed: bool = hud_view != null and hud_view.handle_cancel()
				if not inventory_closed and hud_view != null:
					hud_view.release_mouse_cursor()
				elif not inventory_closed and DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				get_viewport().set_input_as_handled()
				return
			if key_event.is_action_pressed("interact"):
				_request_door_interaction()
				get_viewport().set_input_as_handled()
				return
			if key_event.keycode == KEY_C:
				_toggle_camera_mode()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if camera_rig != null and camera_rig.mouse_look_enabled:
			camera_rig.apply_mouse_motion((event as InputEventMouseMotion).relative)
			_apply_camera_rotation()

## O clique só recaptura o mouse quando a interface não consumiu o evento.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_button := event as InputEventMouseButton
	if not mouse_button.pressed:
		return
	if hud_system != null and hud_system.inventory_open:
		return
	if hud_view != null and not hud_view.mouse_capture_requested:
		hud_view.capture_mouse_cursor()

## Escolhe o portão/porta visado pela câmera, respeitando distância e oclusão.
func _find_aimed_interactable() -> ProceduralInteractable:
	if house_node == null or cam == null or player_body == null:
		return null

	var candidates: Array[Node] = house_node.find_children("*", "Node3D", true, false)
	var camera_origin: Vector3 = cam.global_position
	var camera_forward: Vector3 = -cam.global_transform.basis.z.normalized()
	var best_target: ProceduralInteractable
	var best_alignment: float = 0.82
	var best_distance: float = interaction_range

	for candidate in candidates:
		if not candidate is ProceduralInteractable:
			continue
		var interactable := candidate as ProceduralInteractable
		var target_position: Vector3 = interactable.get_interaction_position()
		var offset: Vector3 = target_position - camera_origin
		var camera_distance: float = offset.length()
		var player_distance: float = player_body.global_position.distance_to(target_position)
		if camera_distance <= 0.001 or player_distance > interaction_range:
			continue
		var alignment: float = camera_forward.dot(offset / camera_distance)
		if alignment < 0.82:
			continue

		var exclusions: Array[RID] = [player_body.get_rid()]
		var query := PhysicsRayQueryParameters3D.create(
			camera_origin,
			target_position,
			interaction_collision_mask,
			exclusions
		)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var collider: Node = hit.get("collider") as Node
			if not _is_descendant_of(collider, interactable):
				continue

		if best_target == null or alignment > best_alignment or (
			is_equal_approx(alignment, best_alignment) and player_distance < best_distance
		):
			best_target = interactable
			best_alignment = alignment
			best_distance = player_distance

	return best_target

## Envia uma intenção ao CommandBus; a cena executa apenas a interação validada.

func _toggle_camera_mode() -> void:
	if camera_rig == null:
		return
	camera_rig.toggle()
	_update_camera_mode()

func _request_door_interaction() -> bool:
	var target := _find_aimed_interactable()
	if target == null:
		return false
	return _command_bus.dispatch("interact", {"target_id": target.name})

func _on_interact_command(payload: Variant) -> void:
	if not payload is Dictionary or house_node == null or player_body == null:
		return
	var target_id: String = str(payload.get("target_id", ""))
	if target_id.is_empty():
		return
	var target := house_node.get_node_or_null(NodePath(target_id)) as ProceduralInteractable
	if target == null:
		return
	if player_body.global_position.distance_to(target.global_position) > interaction_range:
		return
	if not target.toggle():
		return
	_event_bus.emit(EventBus.Channel.WORLD, {
		"type": "building_interactable_toggled",
		"interactable_id": target.name,
		"open": target.is_open,
	})

func _is_descendant_of(node: Node, ancestor: Node) -> bool:
	var current: Node = node
	while current != null:
		if current == ancestor:
			return true
		current = current.get_parent()
	return false

func _physics_process(delta: float) -> void:
	if player_system == null or player_body == null:
		return
	player_system.update(delta)
	var input_vector := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
	)
	if input_vector.length_squared() > 1.0:
		input_vector = input_vector.normalized()
	var forward := camera_rig.get_forward_direction()
	var right := camera_rig.get_right_direction()
	var move_direction := (right * input_vector.x + forward * -input_vector.y).normalized()
	var command := MoveCommand.new()
	command.direction = Vector2(move_direction.x, move_direction.z)
	command.intensity = input_vector.length()
	command.view_yaw = camera_rig.yaw
	command.face_view = camera_rig.is_first_person()
	command.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	command.walk = Input.is_physical_key_pressed(KEY_ALT)
	command.crouch = Input.is_physical_key_pressed(KEY_CTRL)
	command.can_stand = PlayerBodyMotion.can_stand(player_body, player_system.locomotion.standing_height) if player_system.player_state.is_crouching else true
	_command_bus.dispatch("move", command)
	PlayerBodyMotion.set_crouching(player_body, player_system.player_state.is_crouching, player_system.locomotion)

	if not player_body.is_on_floor():
		player_body.velocity.y -= gravity * delta
	else:
		player_body.velocity.y = minf(player_body.velocity.y, 0.0)
	var motion: Vector2 = player_system.player_state.velocity
	player_body.velocity.x = motion.x
	player_body.velocity.z = motion.y
	var step_motion := Vector3(motion.x, 0.0, motion.y) * delta
	if not PlayerBodyMotion.try_step(player_body, step_motion, player_system.locomotion.max_step_height):
		player_body.move_and_slide()
	player_system.reconcile_motion(Vector2(player_body.position.x, player_body.position.z), delta)
	player_visual.apply_state(player_system.player_state, delta)
	_update_camera_follow(delta)
	if hud_system != null and hud_view != null:
		hud_system.update()
		hud_view.set_hud_data(hud_system.hud_data)

func _update_camera_follow(delta: float) -> void:
	var target_height: float = camera_rig.eye_height if camera_rig.is_first_person() else camera_rig.third_person_height
	var crouch_target: float = (
		player_system.locomotion.standing_height - player_system.locomotion.crouching_height
		if player_system.player_state.is_crouching else 0.0
	)
	_camera_crouch_offset = move_toward(_camera_crouch_offset, crouch_target, maxf(delta, 0.0) * 1.4)
	target_height -= _camera_crouch_offset
	if camera_rig.is_first_person():
		var state: PlayerState = player_system.player_state
		target_height += sin(state.stride_phase * 2.0) * player_system.locomotion.first_person_bob * state.speed_ratio
	var target := player_body.global_position + Vector3(0.0, target_height, 0.0)
	var weight: float = 1.0 - exp(-camera_rig.transition_speed * delta)
	camera_pivot.global_position = camera_pivot.global_position.lerp(target, weight)
	_apply_camera_rotation()

func _apply_camera_rotation() -> void:
	if camera_pivot == null:
		return
	camera_pivot.rotation = Vector3(camera_rig.pitch, camera_rig.yaw, 0.0)

## Atualiza a rotação do corpo visual com suavidade.
## Quando em movimento, o corpo vira para a direção do movimento (rotação
## calculada pelo PlayerSystem); quando parado, volta ao yaw da câmera.
## A câmera permanece controlada exclusivamente pelo mouse — o WASD nunca
## altera yaw/pitch da câmera, apenas a rotação do corpo.
func _update_visual_yaw(moving: bool, delta: float) -> void:
	var target_yaw: float = _body_yaw(player_system.player_state.rotation) if moving else camera_rig.yaw
	_visual_yaw = _lerp_angle(_visual_yaw, target_yaw, minf(BODY_ROTATION_SMOOTH * delta, 1.0))
	player_visual.rotation.y = _visual_yaw

## Interpola dois ângulos no menor caminho (evitando voltas longas por PI).
func _lerp_angle(from: float, to: float, t: float) -> float:
	var diff: float = atan2(sin(to - from), cos(to - from))
	return from + diff * t

## Converte a rotação de simulação (atan2(dir.y, dir.x)) para o yaw visual
## do Node3D, alinhando o -Z do corpo à direção de olhar.
func _body_yaw(sim_rotation: float) -> float:
	return atan2(-cos(sim_rotation), -sin(sim_rotation))

func _update_camera_mode() -> void:
	if spring_arm == null:
		return
	anti_peek_system.is_third_person = camera_rig.is_third_person()
	if camera_rig.is_first_person():
		spring_arm.spring_length = 0.0
		cam.position = Vector3.ZERO
		player_visual.set_first_person_hidden(true)
	else:
		spring_arm.spring_length = camera_rig.third_person_distance
		cam.position = Vector3(camera_rig.shoulder_offset, 0.0, 0.0)
		player_visual.set_first_person_hidden(false)
	_apply_camera_rotation()

## Retorna se uma entidade 3D está legitimamente visível para o personagem.
func is_entity_visible(entity: Node3D) -> bool:
	if anti_peek_system == null or player_body == null or camera_rig == null:
		return false
	if not is_instance_valid(entity) or not entity.is_inside_tree():
		return false

	var player_position: Vector3 = player_body.global_position
	var eye_position: Vector3 = player_position + Vector3(0.0, camera_rig.eye_height, 0.0)
	var entity_rid := RID()
	if entity is CollisionObject3D:
		entity_rid = (entity as CollisionObject3D).get_rid()

	return anti_peek_system.is_visible(
		player_position,
		eye_position,
		camera_rig.get_forward_direction(),
		entity.global_position,
		entity_rid
	)

## Faz raycast físico em 3D, excluindo o corpo do jogador e o próprio alvo.
func _is_visibility_path_clear(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
	if not is_inside_tree() or player_body == null or not is_instance_valid(player_body):
		return false
	if not origin.is_finite() or not target.is_finite():
		return false
	if origin.distance_squared_to(target) < 0.000001:
		return true

	var excluded: Array[RID] = [player_body.get_rid()]
	if target_rid.is_valid():
		excluded.append(target_rid)

	var query := PhysicsRayQueryParameters3D.create(
		origin,
		target,
		anti_peek_collision_mask,
		excluded
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()
