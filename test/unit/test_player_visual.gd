## Testes do rig visual procedural do jogador.
extends "res://addons/gut/test.gd"

func test_visual_builds_survivor_equipment_and_face_details() -> void:
	var visual := PlayerVisual.new()
	visual._build_humanoid()
	for node_name: String in [
		"HairFringe",
		"EyeLeft",
		"EyeRight",
		"JacketZipper",
		"ChestPocketLeft",
		"ChestPocketRight",
		"BackpackTopFlap",
		"BackpackSidePocketLeft",
		"BackpackSidePocketRight",
		"BackpackRearStrapLeft",
		"BackpackRearStrapRight",
		"BackpackCompressionBand",
		"BackpackRearBuckle",
		"BackpackBedroll",
		"BeltBuckle",
	]:
		assert_not_null(visual.get_node_or_null(node_name), "Parte visual ausente: %s" % node_name)
	assert_not_null(visual.left_leg.get_node_or_null("KneePad"))
	assert_not_null(visual.right_leg.get_node_or_null("KneePad"))
	assert_not_null(visual.left_arm)
	assert_not_null(visual.right_arm)
	visual.free()

func test_first_person_mode_keeps_local_meshes_as_shadow_casters() -> void:
	var visual := PlayerVisual.new()
	visual._build_humanoid()
	visual.set_first_person_hidden(true)
	var torso := visual.get_node("Torso") as MeshInstance3D
	assert_eq(torso.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	visual.free()
