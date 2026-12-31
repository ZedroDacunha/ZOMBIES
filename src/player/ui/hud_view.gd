## HudView — apresentação visual minimalista do HUD.
##
## Consome somente HudData/HudSystem e CameraRig. Não lê PlayerState,
## CharacterBody3D ou qualquer propriedade física do jogador.
class_name HudView
extends CanvasLayer

var hud_system: HudSystem
var camera_rig: CameraRig

var health_bar: ProgressBar
var stamina_bar: ProgressBar
var health_icon: HudIcon
var stamina_icon: HudIcon
var backpack_icon: HudIcon
var crosshair: Label
var inventory_button: Button
var inventory_panel: PanelContainer
var mobile_controls_visible: bool = false
var mobile_action_buttons: Dictionary = {}

## Estado solicitado para o cursor; exposto para testes headless.
var mouse_capture_requested: bool = true

var _health_target: float = 1.0
var _stamina_target: float = 1.0
var _health_display: float = 1.0
var _stamina_display: float = 1.0
var _health_critical: bool = false
var _stamina_depleted: bool = false
var _pulse_time: float = 0.0
var _health_fill_style: StyleBoxFlat
var _stamina_fill_style: StyleBoxFlat

func setup(system: HudSystem, rig: CameraRig) -> void:
	hud_system = system
	camera_rig = rig

func _ready() -> void:
	_build_interface()
	if hud_system != null:
		set_hud_data(hud_system.hud_data)
	_sync_inventory_state()

func _process(delta: float) -> void:
	if health_bar == null or stamina_bar == null:
		return

	var safe_delta: float = maxf(delta, 0.0)
	var blend: float = 1.0 - exp(-14.0 * safe_delta)
	_health_display = lerpf(_health_display, _health_target, blend)
	_stamina_display = lerpf(_stamina_display, _stamina_target, blend)
	health_bar.value = _health_display * 100.0
	stamina_bar.value = _stamina_display * 100.0

	_pulse_time += safe_delta
	if _health_fill_style != null:
		if _health_critical:
			var pulse: float = (sin(_pulse_time * 2.2) + 1.0) * 0.5
			_health_fill_style.bg_color = Color(0.58, 0.29, 0.28, 0.72 + pulse * 0.12)
		else:
			_health_fill_style.bg_color = Color(0.72, 0.75, 0.72, 0.84)
	if _stamina_fill_style != null:
		_stamina_fill_style.bg_color = (
			Color(0.48, 0.51, 0.49, 0.58)
			if _stamina_depleted
			else Color(0.75, 0.77, 0.72, 0.84)
		)

## Recebe o snapshot normalizado produzido por HudSystem.
func set_hud_data(data: HudData) -> void:
	if data == null:
		return
	_health_target = clampf(data.health_percent, 0.0, 1.0)
	_stamina_target = clampf(data.stamina_percent, 0.0, 1.0)
	_health_critical = data.health_critical
	_stamina_depleted = data.stamina_depleted

## Alterna o painel placeholder de inventário.
func toggle_inventory() -> bool:
	if hud_system == null:
		return false
	set_inventory_open(not hud_system.inventory_open)
	return hud_system.inventory_open

## Define o inventário e sincroniza cursor, câmera e visibilidade.
func set_inventory_open(open: bool) -> void:
	if hud_system == null:
		return
	hud_system.set_inventory_open(open)
	_sync_inventory_state()

## Esc fecha somente o inventário. Retorna false quando não há painel para fechar.
func handle_cancel() -> bool:
	if hud_system == null or not hud_system.inventory_open:
		return false
	set_inventory_open(false)
	return true

## Libera o cursor sem alterar a permissão de olhar da câmera.
func release_mouse_cursor() -> void:
	mouse_capture_requested = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Recaptura o cursor, normalmente após fechar o inventário ou clicar no mundo.
func capture_mouse_cursor() -> void:
	mouse_capture_requested = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _sync_inventory_state() -> void:
	var is_open: bool = hud_system != null and hud_system.inventory_open
	if inventory_panel != null:
		inventory_panel.visible = is_open
	if crosshair != null:
		crosshair.visible = not is_open
	if camera_rig != null:
		camera_rig.set_mouse_look_enabled(not is_open)
	if is_open:
		release_mouse_cursor()
	else:
		if not mobile_controls_visible:
			capture_mouse_cursor()

func _build_interface() -> void:
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var hint := Label.new()
	hint.name = "ControlsHint"
	hint.text = "Mouse: Olhar  |  WASD: Mover  |  C: Câmera  |  E: Porta  |  Tab/I: Inventário  |  Esc: Mouse"
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hint.offset_left = 16.0
	hint.offset_top = 12.0
	hint.offset_right = 740.0
	hint.offset_bottom = 34.0
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.82, 0.84, 0.82, 0.72))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	mobile_controls_visible = DisplayServer.is_touchscreen_available() or (DisplayServer.get_name() != "headless" and get_viewport().get_visible_rect().size.x <= 900.0)
	if mobile_controls_visible:
		hint.text = "Arraste o lado direito para olhar"
		hint.offset_right = 360.0
		_build_mobile_controls(root)

	crosshair = Label.new()
	crosshair.name = "Crosshair"
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -6.0
	crosshair.offset_top = -12.0
	crosshair.offset_right = 6.0
	crosshair.offset_bottom = 12.0
	crosshair.add_theme_font_size_override("font_size", 18)
	crosshair.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.62))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	var vitals_anchor := MarginContainer.new()
	vitals_anchor.name = "VitalsAnchor"
	vitals_anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	vitals_anchor.offset_left = 16.0
	vitals_anchor.offset_top = -70.0
	vitals_anchor.offset_right = 224.0
	vitals_anchor.offset_bottom = -14.0
	vitals_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vitals_anchor)
	if mobile_controls_visible:
		vitals_anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		vitals_anchor.offset_left = 16.0
		vitals_anchor.offset_top = 42.0
		vitals_anchor.offset_right = 224.0
		vitals_anchor.offset_bottom = 98.0

	var vitals := VBoxContainer.new()
	vitals.add_theme_constant_override("separation", 5)
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_anchor.add_child(vitals)
	var stamina_row := _make_status_row(HudIcon.Glyph.STAMINA, false)
	var health_row := _make_status_row(HudIcon.Glyph.HEALTH, true)
	vitals.add_child(stamina_row)
	vitals.add_child(health_row)

	inventory_button = Button.new()
	inventory_button.name = "InventoryButton"
	inventory_button.text = ""
	inventory_button.flat = true
	inventory_button.focus_mode = Control.FOCUS_NONE
	inventory_button.mouse_filter = Control.MOUSE_FILTER_STOP
	inventory_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	inventory_button.offset_left = -142.0
	inventory_button.offset_top = -48.0
	inventory_button.offset_right = -16.0
	inventory_button.offset_bottom = -14.0
	inventory_button.add_theme_font_size_override("font_size", 12)
	inventory_button.add_theme_color_override("font_color", Color(0.84, 0.86, 0.82, 0.82))
	var button_content := HBoxContainer.new()
	button_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button_content.add_theme_constant_override("separation", 6)
	button_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backpack_icon = HudIcon.new()
	backpack_icon.glyph = HudIcon.Glyph.BACKPACK
	backpack_icon.custom_minimum_size = Vector2(18.0, 18.0)
	backpack_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button_content.add_child(backpack_icon)
	var shortcut_label := Label.new()
	shortcut_label.text = "TAB / I"
	shortcut_label.add_theme_font_size_override("font_size", 12)
	shortcut_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.82, 0.82))
	shortcut_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button_content.add_child(shortcut_label)
	inventory_button.add_child(button_content)
	inventory_button.pressed.connect(_on_inventory_button_pressed)
	root.add_child(inventory_button)
	if mobile_controls_visible:
		inventory_button.visible = false

	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPlaceholder"
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inventory_panel.offset_left = -176.0
	inventory_panel.offset_top = -104.0
	inventory_panel.offset_right = 176.0
	inventory_panel.offset_bottom = 104.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.04, 0.042, 0.91)
	panel_style.border_color = Color(0.68, 0.72, 0.68, 0.18)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	inventory_panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(inventory_panel)

	var panel_margin := MarginContainer.new()
	panel_margin.add_theme_constant_override("margin_left", 18)
	panel_margin.add_theme_constant_override("margin_top", 16)
	panel_margin.add_theme_constant_override("margin_right", 18)
	panel_margin.add_theme_constant_override("margin_bottom", 16)
	panel_margin.mouse_filter = Control.MOUSE_FILTER_STOP
	inventory_panel.add_child(panel_margin)

	var panel_column := VBoxContainer.new()
	panel_column.add_theme_constant_override("separation", 12)
	panel_column.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_margin.add_child(panel_column)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_column.add_child(header)

	var title := Label.new()
	title.text = "INVENTÁRIO"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.88, 0.9, 0.86, 0.9))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title)

	var close_button := Button.new()
	close_button.text = "X"
	close_button.flat = true
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	close_button.add_theme_font_size_override("font_size", 13)
	close_button.add_theme_color_override("font_color", Color(0.8, 0.82, 0.78, 0.8))
	close_button.pressed.connect(_on_inventory_close_pressed)
	header.add_child(close_button)

	var placeholder_text := Label.new()
	placeholder_text.text = "Sistema de itens em implementação"
	placeholder_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placeholder_text.add_theme_font_size_override("font_size", 13)
	placeholder_text.add_theme_color_override("font_color", Color(0.72, 0.75, 0.72, 0.72))
	placeholder_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_column.add_child(placeholder_text)

	var close_hint := Label.new()
	close_hint.text = "Tab / I ou Esc para fechar"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_hint.add_theme_font_size_override("font_size", 11)
	close_hint.add_theme_color_override("font_color", Color(0.62, 0.65, 0.63, 0.64))
	close_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_column.add_child(close_hint)

	inventory_panel.visible = false


func _build_mobile_controls(root: Control) -> void:
	var look_area := MobileLookArea.new()
	look_area.name = "MobileLookArea"
	look_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look_area.anchor_left = 0.42
	look_area.mouse_filter = Control.MOUSE_FILTER_STOP
	look_area.look_dragged.connect(_on_mobile_look_dragged)
	root.add_child(look_area)

	var dpad := Control.new()
	dpad.name = "MobileDPad"
	dpad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	dpad.offset_left = 18.0
	dpad.offset_top = -174.0
	dpad.offset_right = 190.0
	dpad.offset_bottom = -14.0
	dpad.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(dpad)
	_add_mobile_move_button(dpad, "MoveForward", "↑", "move_forward", Vector2(58.0, 0.0))
	_add_mobile_move_button(dpad, "MoveLeft", "←", "move_left", Vector2(0.0, 56.0))
	_add_mobile_move_button(dpad, "MoveBackward", "↓", "move_backward", Vector2(58.0, 56.0))
	_add_mobile_move_button(dpad, "MoveRight", "→", "move_right", Vector2(116.0, 56.0))

	var actions := VBoxContainer.new()
	actions.name = "MobileActions"
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -88.0
	actions.offset_top = -224.0
	actions.offset_right = -14.0
	actions.offset_bottom = -14.0
	actions.add_theme_constant_override("separation", 8)
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(actions)
	_add_mobile_action_button(actions, "InteractButton", "E", _on_mobile_interact_pressed)
	_add_mobile_action_button(actions, "CameraButton", "C", _on_mobile_camera_pressed)
	_add_mobile_action_button(actions, "InventoryMobileButton", "BOLSA", _on_inventory_button_pressed)

func _add_mobile_move_button(parent: Control, node_name: String, caption: String, action: String, position: Vector2) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.position = position
	button.size = Vector2(56.0, 56.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.9, 0.95))
	button.add_theme_stylebox_override("normal", _mobile_button_style(Color(0.035, 0.045, 0.04, 0.48)))
	button.add_theme_stylebox_override("pressed", _mobile_button_style(Color(0.28, 0.34, 0.28, 0.82)))
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	parent.add_child(button)
	mobile_action_buttons[node_name] = button

func _add_mobile_action_button(parent: VBoxContainer, node_name: String, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(72.0, 58.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.9, 0.95))
	button.add_theme_stylebox_override("normal", _mobile_button_style(Color(0.035, 0.045, 0.04, 0.62)))
	button.add_theme_stylebox_override("pressed", _mobile_button_style(Color(0.28, 0.34, 0.28, 0.86)))
	button.pressed.connect(callback)
	parent.add_child(button)
	mobile_action_buttons[node_name] = button

func _mobile_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.8, 0.84, 0.78, 0.32)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	return style

func _on_mobile_look_dragged(relative: Vector2) -> void:
	if camera_rig == null or hud_system == null or hud_system.inventory_open:
		return
	camera_rig.apply_mouse_motion(relative * 1.35)

func _on_mobile_interact_pressed() -> void:
	var scene := get_parent()
	if scene != null and scene.has_method("_request_door_interaction"):
		scene.call("_request_door_interaction")

func _on_mobile_camera_pressed() -> void:
	var scene := get_parent()
	if scene != null and scene.has_method("_toggle_camera_mode"):
		scene.call("_toggle_camera_mode")

func _make_status_row(icon_glyph: HudIcon.Glyph, is_health: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var icon := HudIcon.new()
	icon.glyph = icon_glyph
	icon.custom_minimum_size = Vector2(18.0, 18.0)
	icon.icon_color = Color(0.82, 0.84, 0.81, 0.84)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(174.0, 8.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.step = 0.1
	bar.value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.035, 0.04, 0.038, 0.48)
	background.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = (
		Color(0.72, 0.75, 0.72, 0.84)
		if is_health
		else Color(0.75, 0.77, 0.72, 0.84)
	)
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)

	if is_health:
		health_bar = bar
		health_icon = icon
		_health_fill_style = fill
	else:
		stamina_bar = bar
		stamina_icon = icon
		_stamina_fill_style = fill
	return row

func _on_inventory_button_pressed() -> void:
	toggle_inventory()

func _on_inventory_close_pressed() -> void:
	set_inventory_open(false)

func _exit_tree() -> void:
	if camera_rig != null:
		camera_rig.set_mouse_look_enabled(true)
