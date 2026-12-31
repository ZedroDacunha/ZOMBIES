## Apresentação do personagem. O controlador aceita um rig procedural ou importado.
class_name PlayerVisual
extends Node3D

const SkeletonFactory = preload("res://src/player/character/player_skeleton_factory.gd")
const Mannequin = preload("res://src/player/character/player_mannequin.gd")
const RigController = preload("res://src/player/character/player_rig_controller.gd")
const ModelAdapter = preload("res://src/player/character/player_model_adapter.gd")

@export var character_scene: PackedScene
@export var model_yaw_degrees: float = 0.0
## Compatibilidade com cenas que já configuravam rig_scene.
@export var rig_scene: PackedScene
var skeleton: Skeleton3D
var rig_controller: RigController
var _rig_root: Node
var _first_person: bool = false
var _procedural_enabled: bool = true

func _ready() -> void:
	var scene: PackedScene = character_scene if character_scene != null else rig_scene
	if scene != null:
		var space := Node3D.new()
		space.name = "ModelSpace"
		add_child(space)
		_rig_root = space
		space.add_child(scene.instantiate())
		skeleton = ModelAdapter.find_skeleton(space)
		if not ModelAdapter.has_required_bones(skeleton) or not ModelAdapter.normalize_model(space, self, 1.78, deg_to_rad(model_yaw_degrees)):
			push_warning("PlayerVisual: cena sem rig humanoide válido; usando manequim.")
			space.hide()
			space.queue_free()
			_rig_root = null
			skeleton = null
	if skeleton == null:
		skeleton = SkeletonFactory.create_skeleton()
		add_child(skeleton)
		Mannequin.build(skeleton)
	else:
		SkeletonFactory.attach_sockets(skeleton)
		ModelAdapter.align_sockets(skeleton, self)
		ModelAdapter.apply_materials(_rig_root)
	rig_controller = RigController.new(skeleton)
	set_first_person_hidden(_first_person)

func apply_state(state: PlayerState, delta: float) -> void:
	if rig_controller == null:
		return
	rotation.y = state.body_yaw
	if _procedural_enabled:
		rig_controller.pose(state, delta)

## Desligue antes de entregar o esqueleto a um AnimationTree.
func set_procedural_pose_enabled(enabled: bool) -> void:
	if _procedural_enabled == enabled:
		return
	_procedural_enabled = enabled
	if not enabled and skeleton != null:
		skeleton.reset_bone_poses()

## Preserva a sombra da cabeça e mantém o corpo visível ao olhar para baixo.
func set_first_person_hidden(hidden: bool) -> void:
	_first_person = hidden
	if skeleton == null:
		return
	var mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for bone: String in ["Head", "Neck"]:
		var attachment := skeleton.get_node_or_null(NodePath("Visual_" + bone)) as BoneAttachment3D
		if attachment != null:
			for node: Node in attachment.get_children():
				if node is MeshInstance3D:
					(node as MeshInstance3D).cast_shadow = mode
	# Rigs importados podem fornecer seus próprios meshes de cabeça identificados.
	var search_root: Node = _rig_root if _rig_root != null else skeleton
	var imported_meshes: Array[MeshInstance3D] = []
	var found_head: bool = false
	for node: Node in search_root.find_children("*", "GeometryInstance3D", true, false):
		if _rig_root != null and node is MeshInstance3D:
			imported_meshes.append(node as MeshInstance3D)
		var label: String = str(node.name).to_lower()
		var head_part: bool = bool(node.get_meta("first_person_head", false))
		if _rig_root != null:
			for keyword: String in ["head", "hair", "face", "neck", "collar", "strap", "nose", "eye", "iris", "brow", "ear", "lip"]:
				head_part = head_part or label.contains(keyword)
		if head_part:
			(node as GeometryInstance3D).cast_shadow = mode
			found_head = true
	if _rig_root != null and not found_head and imported_meshes.size() == 1:
		# Uma malha fundida não permite separar a cabeça por nome.
		imported_meshes[0].cast_shadow = mode
		if hidden:
			push_warning("PlayerVisual: malha única sem máscara de cabeça; corpo inteiro em sombras na primeira pessoa.")
