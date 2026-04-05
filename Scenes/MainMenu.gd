# scenes/MainMenu.gd
extends Control

const MENU_BUTTON_BORDER_RAISED := Color(1, 0.930000, 0.960000, 0.28)
const MENU_BUTTON_BORDER_PRESSED := Color(0.180000, 0.030000, 0.090000, 0.72)
const MENU_BUTTON_SHADOW_RAISED := Color(0.180000, 0.030000, 0.090000, 0.34)
const MENU_BUTTON_SHADOW_PRESSED := Color(0.180000, 0.030000, 0.090000, 0.18)
const MENU_BUTTON_BASE_PLATE := Color(0.341176, 0.0705882, 0.184314, 1)
const MENU_BUTTON_BASE_PLATE_BORDER := Color(0.137255, 0.0196078, 0.0745098, 0.9)
const MENU_BUTTON_FACE_NORMAL := Color(0.603922, 0.133333, 0.341176, 1)
const MENU_BUTTON_FACE_HOVER := Color(0.713725, 0.243137, 0.45098, 1)
const MENU_BUTTON_FACE_PRESSED := Color(0.494118, 0.109804, 0.278431, 1)
const MENU_BUTTON_CORNER_RADIUS := 10
const MENU_BUTTON_DEPTH_RELEASED := Vector2(6.0, 8.0)
const MENU_BUTTON_DEPTH_PRESSED := Vector2(3.0, 4.0)
const RECENT_PROJECT_FONT := preload("res://Assets/Gixel.ttf")
const RECENT_PROJECT_FONT_COLOR := Color("616161")

@onready var title_label: Label      = %Title
@onready var recent_heading: Label   = %RecentProjectsLabel
@onready var recent_list: VBoxContainer = %VBoxRecentList
@onready var new_button: Button      = %NewProject
@onready var open_button: Button     = %OpenProject
@onready var remove_button: Button   = %Remove
@onready var quit_button: Button     = %Quit
@onready var new_button_shell: Control = %NewProjectShell
@onready var open_button_shell: Control = %OpenProjectShell
@onready var quit_button_shell: Control = %QuitShell
@onready var new_button_shadow: Panel = %NewProjectShadow
@onready var open_button_shadow: Panel = %OpenProjectShadow
@onready var quit_button_shadow: Panel = %QuitShadow
@onready var new_button_face: PanelContainer = %NewProjectFace
@onready var open_button_face: PanelContainer = %OpenProjectFace
@onready var quit_button_face: PanelContainer = %QuitFace
@onready var new_dialog: FileDialog  = %NewDialog
@onready var open_dialog: FileDialog = %OpenDialog
@onready var notice: AcceptDialog    = %NoticeDialog

var _menu_button_pressed_state: Dictionary = {}
var _menu_button_face_normal_style: StyleBoxFlat
var _menu_button_face_hover_style: StyleBoxFlat
var _menu_button_face_pressed_style: StyleBoxFlat
var _menu_button_shadow_style: StyleBoxFlat
var _selected_recent_path := ""
var _recent_button_group := ButtonGroup.new()

func _ready() -> void:
	title_label.text = "Animation Manager"
	_build_menu_button_styles()
	_setup_menu_button_shell(new_button, new_button_shell, new_button_shadow, new_button_face)
	_setup_menu_button_shell(open_button, open_button_shell, open_button_shadow, open_button_face)
	_setup_menu_button_shell(quit_button, quit_button_shell, quit_button_shadow, quit_button_face)
	_populate_recents()
	call_deferred("_apply_main_menu_window_size")


	# Configure dialogs
	new_dialog.access = FileDialog.ACCESS_FILESYSTEM
	new_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	new_dialog.current_file = "new_project.aam"
	new_dialog.filters = PackedStringArray(["*.aam ; Animation Manager Project"])

	open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	open_dialog.filters = PackedStringArray(["*.aam ; Animation Manager Project"])

	# >>> Use last stored project dir if we have one
	var last_dir := AppState.get_last_project_dir()
	if last_dir != "":
		new_dialog.current_dir = last_dir
		open_dialog.current_dir = last_dir

	# Connect UI
	new_button.pressed.connect(_on_new_pressed)
	open_button.pressed.connect(_on_open_pressed)
	remove_button.pressed.connect(_on_remove_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	new_dialog.file_selected.connect(_on_new_file_selected)
	open_dialog.file_selected.connect(_on_open_file_selected)

func _build_menu_button_styles() -> void:
	_menu_button_face_normal_style = _make_menu_button_face_style(MENU_BUTTON_FACE_NORMAL, false)
	_menu_button_face_hover_style = _make_menu_button_face_style(MENU_BUTTON_FACE_HOVER, false)
	_menu_button_face_pressed_style = _make_menu_button_face_style(MENU_BUTTON_FACE_PRESSED, true)
	_menu_button_shadow_style = _make_menu_button_shadow_style()

func _setup_menu_button_shell(button: Button, shell: Control, shadow: Panel, face: PanelContainer) -> void:
	var max_depth := Vector2(
		max(MENU_BUTTON_DEPTH_RELEASED.x, MENU_BUTTON_DEPTH_PRESSED.x),
		max(MENU_BUTTON_DEPTH_RELEASED.y, MENU_BUTTON_DEPTH_PRESSED.y)
	)

	shell.custom_minimum_size = button.custom_minimum_size + max_depth
	button.flat = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_menu_button_pressed_state[button] = false

	shadow.add_theme_stylebox_override("panel", _menu_button_shadow_style)
	face.add_theme_stylebox_override("panel", _menu_button_face_normal_style)
	_set_menu_button_depth(face, shadow, MENU_BUTTON_DEPTH_RELEASED)

	button.button_down.connect(func() -> void:
		_menu_button_pressed_state[button] = true
		_refresh_menu_button_visual_state(button, face, shadow)
	)
	button.button_up.connect(func() -> void:
		_menu_button_pressed_state[button] = false
		_refresh_menu_button_visual_state(button, face, shadow)
	)
	button.mouse_entered.connect(func() -> void:
		_refresh_menu_button_visual_state(button, face, shadow)
	)
	button.mouse_exited.connect(func() -> void:
		_refresh_menu_button_visual_state(button, face, shadow)
	)
	button.focus_entered.connect(func() -> void:
		_refresh_menu_button_visual_state(button, face, shadow)
	)
	button.focus_exited.connect(func() -> void:
		_refresh_menu_button_visual_state(button, face, shadow)
	)

func _refresh_menu_button_visual_state(button: Button, face: PanelContainer, shadow: Panel) -> void:
	shadow.add_theme_stylebox_override("panel", _menu_button_shadow_style)
	if _menu_button_pressed_state.get(button, false):
		face.add_theme_stylebox_override("panel", _menu_button_face_pressed_style)
		_set_menu_button_depth(face, shadow, MENU_BUTTON_DEPTH_PRESSED)
		return

	if button.is_hovered() or button.has_focus():
		face.add_theme_stylebox_override("panel", _menu_button_face_hover_style)
	else:
		face.add_theme_stylebox_override("panel", _menu_button_face_normal_style)

	_set_menu_button_depth(face, shadow, MENU_BUTTON_DEPTH_RELEASED)

func _make_menu_button_face_style(bg_color: Color, is_pressed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 3 if is_pressed else 2
	style.border_color = MENU_BUTTON_BORDER_PRESSED if is_pressed else MENU_BUTTON_BORDER_RAISED
	style.corner_radius_top_left = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_top_right = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_bottom_right = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_bottom_left = MENU_BUTTON_CORNER_RADIUS
	style.shadow_color = MENU_BUTTON_SHADOW_PRESSED if is_pressed else MENU_BUTTON_SHADOW_RAISED
	style.shadow_size = 1 if is_pressed else 3
	style.shadow_offset = Vector2(0, 1) if is_pressed else Vector2(1, 2)

	if is_pressed:
		style.content_margin_left = 1
		style.content_margin_top = 2
		style.content_margin_right = 0
		style.content_margin_bottom = 1
	else:
		style.content_margin_left = 2
		style.content_margin_top = 1
		style.content_margin_right = 1
		style.content_margin_bottom = 3

	return style

func _make_menu_button_shadow_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = MENU_BUTTON_BASE_PLATE
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = MENU_BUTTON_BASE_PLATE_BORDER
	style.corner_radius_top_left = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_top_right = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_bottom_right = MENU_BUTTON_CORNER_RADIUS
	style.corner_radius_bottom_left = MENU_BUTTON_CORNER_RADIUS
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 2
	style.shadow_offset = Vector2(0, 2)
	return style

func _set_menu_button_depth(face: PanelContainer, shadow: Panel, face_depth: Vector2) -> void:
	var max_depth_x = max(MENU_BUTTON_DEPTH_RELEASED.x, MENU_BUTTON_DEPTH_PRESSED.x)
	var max_depth_y = max(MENU_BUTTON_DEPTH_RELEASED.y, MENU_BUTTON_DEPTH_PRESSED.y)

	shadow.offset_left = 0.0
	shadow.offset_top = 0.0
	shadow.offset_right = -MENU_BUTTON_DEPTH_RELEASED.x
	shadow.offset_bottom = -MENU_BUTTON_DEPTH_RELEASED.y

	face.offset_left = -face_depth.x
	face.offset_top = -face_depth.y
	face.offset_right = -(max_depth_x + face_depth.x)
	face.offset_bottom = -(max_depth_y + face_depth.y)

func _apply_main_menu_window_size() -> void:
	var window := get_window()
	if window == null:
		return
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(1590, 1160)


func debug_print_cwd():
	var dir := DirAccess.open(".")
	if dir:
		print("CWD:", dir.get_current_dir())
	else:
		print("Could not open CWD")

func _populate_recents() -> void:
	for child in recent_list.get_children():
		child.queue_free()

	_selected_recent_path = ""
	var recents := AppState.get_recents()
	recent_heading.visible = not recents.is_empty()
	recent_list.visible = not recents.is_empty()

	for path in recents:
		var entry := Button.new()
		entry.text = _get_recent_project_name(path)
		entry.tooltip_text = path
		entry.flat = true
		entry.add_theme_font_override("font", RECENT_PROJECT_FONT)
		entry.add_theme_color_override("font_color", RECENT_PROJECT_FONT_COLOR)
		entry.add_theme_color_override("font_hover_color", RECENT_PROJECT_FONT_COLOR)
		entry.add_theme_color_override("font_pressed_color", RECENT_PROJECT_FONT_COLOR)
		entry.add_theme_color_override("font_focus_color", RECENT_PROJECT_FONT_COLOR)
		entry.add_theme_color_override("font_hover_pressed_color", RECENT_PROJECT_FONT_COLOR)
		entry.toggle_mode = true
		entry.button_group = _recent_button_group
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.focus_mode = Control.FOCUS_NONE
		entry.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.clip_text = true
		entry.pressed.connect(_on_recent_entry_pressed.bind(path))
		entry.gui_input.connect(_on_recent_entry_gui_input.bind(path))
		recent_list.add_child(entry)

	remove_button.disabled = true

func _on_new_pressed() -> void:
	new_dialog.popup_centered_ratio(0.7)

func _on_open_pressed() -> void:
	open_dialog.popup_centered_ratio(0.7)

func _on_remove_pressed() -> void:
	if _selected_recent_path == "":
		return
	AppState.remove_recent(_selected_recent_path)
	_populate_recents()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_new_file_selected(path: String) -> void:
	var err := AppState.create_new_project(path)
	if err != OK:
		_alert("Could not create project:\n%s" % path)
		return

	# Remember the directory for next launch
	AppState.set_last_project_dir(path.get_base_dir())

	_goto_project(path)

func _on_open_file_selected(path: String) -> void:
	if not AppState.validate_project_file(path):
		_alert("Not a valid Animation Manager project:\n%s" % path)
		return

	AppState.add_recent(path)
	AppState.set_last_project_dir(path.get_base_dir())

	_goto_project(path)

func _on_recent_entry_pressed(path: String) -> void:
	_selected_recent_path = path
	remove_button.disabled = false

func _on_recent_entry_gui_input(event: InputEvent, path: String) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.double_click and mouse_event.pressed:
			_open_recent_project(path)

func _open_recent_project(path: String) -> void:
	if not AppState.validate_project_file(path):
		_alert("Project missing or invalid, removing from Recents:\n%s" % path)
		AppState.remove_recent(path)
		_populate_recents()
		return

	# Also update last dir from this project
	AppState.set_last_project_dir(path.get_base_dir())

	_goto_project(path)

func _get_recent_project_name(path: String) -> String:
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			var project_name: Variant = parsed.get("name", "")
			if project_name is String and String(project_name).strip_edges() != "":
				return String(project_name)

	return path.get_file().get_basename()

func _goto_project(path: String) -> void:
	# Normalize to absolute, open the .aam
	var abs: String = ProjectSettings.globalize_path(path)
	var err: int = ProjectModel.open(abs)
	if err != OK:
		_alert("Could not open project:\n%s\n\nError: %s" % [abs, error_string(err)])
		return

	# Close any open modal to avoid blocking the scene change
	if is_instance_valid(%NoticeDialog) and %NoticeDialog.visible:
		%NoticeDialog.hide()
	if is_instance_valid(new_dialog) and new_dialog.visible:
		new_dialog.hide()
	if is_instance_valid(open_dialog) and open_dialog.visible:
		open_dialog.hide()

	call_deferred("_change_to_workspace_scene")


func _change_to_workspace_scene() -> void:
	var scene_err := get_tree().change_scene_to_file("res://Scenes/workspace.tscn")
	if scene_err != OK:
		_alert("Failed to load Workspace.tscn\nError: %s" % error_string(scene_err))

func _alert(msg: String) -> void:
	notice.title = "Notice"
	notice.dialog_text = msg
	notice.popup_centered()
