extends MarginContainer
class_name SpritesheetDialogContent

signal submitted(split: bool, cols: int, rows: int, tag_all: String)
signal cancelled

const PREVIEW_BOX_SIZE := Vector2i(280, 190)

@onready var label_info: Label = %Label_Info
@onready var label_detect_status: Label = %Label_DetectStatus
@onready var spin_cols: SpinBox = %Spin_Cols
@onready var spin_rows: SpinBox = %Spin_Rows
@onready var check_split: CheckBox = %Check_Split
@onready var btn_auto_detect: Button = %Btn_AutoDetect
@onready var check_tag_all: CheckBox = %Check_TagAll
@onready var edit_tag_all: LineEdit = %Line_TagAll
@onready var lbl_tag_exists: Label = get_node_or_null("Panel/HBoxContainer_Main/VBoxContainer/Label_TagExists")
@onready var popup_tag_suggestions: PopupMenu = get_node_or_null("Panel/HBoxContainer_Main/VBoxContainer/TagSuggestionsPopup")
@onready var preview_column: VBoxContainer = get_node_or_null("Panel/HBoxContainer_Main/VBoxContainer_Preview")
@onready var preview_frame: PanelContainer = get_node_or_null("Panel/HBoxContainer_Main/VBoxContainer_Preview/PreviewFrame")
@onready var preview: SpritesheetPreview = %SpritesheetPreview
@onready var btn_cancel: Button = %Btn_Cancel
@onready var btn_ok: Button = %Btn_OK

var _sheet_path: String = ""
var _loaded_image: Image = null


func _ready() -> void:
	_apply_fixed_preview_size()
	btn_cancel.pressed.connect(_on_cancel_pressed)
	btn_ok.pressed.connect(_on_ok_pressed)
	btn_auto_detect.pressed.connect(_on_auto_detect_pressed)
	spin_cols.value_changed.connect(_on_grid_value_changed)
	spin_rows.value_changed.connect(_on_grid_value_changed)
	check_tag_all.toggled.connect(_on_check_tag_all_toggled)
	if edit_tag_all:
		edit_tag_all.text_changed.connect(_on_tag_all_text_changed)
		edit_tag_all.text_submitted.connect(func(_text: String) -> void:
			_on_ok_pressed()
		)
	if popup_tag_suggestions:
		popup_tag_suggestions.popup_window = false
		popup_tag_suggestions.unfocusable = true
		popup_tag_suggestions.exclusive = false
		popup_tag_suggestions.id_pressed.connect(_on_tag_suggestion_id_pressed)


func configure_for_sheet(path: String, img_w: int, img_h: int) -> void:
	_sheet_path = path
	label_info.text = "File: %s\nSize: %dx%d" % [path.get_file(), img_w, img_h]
	_loaded_image = SpritesheetUtils.load_image(path)

	check_split.button_pressed = true
	check_tag_all.button_pressed = false
	edit_tag_all.text = ""
	_update_tag_feedback("")
	if popup_tag_suggestions:
		popup_tag_suggestions.hide()
	spin_cols.value = 1
	spin_rows.value = 1

	if _loaded_image != null and preview != null:
		var texture := ImageTexture.create_from_image(_loaded_image)
		preview.set_preview_texture(texture, Vector2i(_loaded_image.get_width(), _loaded_image.get_height()))

	_apply_detected_layout(SpritesheetUtils.detect_uniform_sheet_layout(path))
	_refresh_preview()


func _on_cancel_pressed() -> void:
	cancelled.emit()


func _on_ok_pressed() -> void:
	var split := check_split.button_pressed
	var cols := int(max(1, spin_cols.value))
	var rows := int(max(1, spin_rows.value))
	var tag_all := ""
	if check_tag_all.button_pressed:
		tag_all = _normalize_tag_input(edit_tag_all.text)
	submitted.emit(split, cols, rows, tag_all)


func _on_auto_detect_pressed() -> void:
	_apply_detected_layout(SpritesheetUtils.detect_uniform_sheet_layout(_sheet_path))
	_refresh_preview()


func _on_grid_value_changed(_value: float) -> void:
	_refresh_preview()


func _on_check_tag_all_toggled(pressed: bool) -> void:
	if not pressed and popup_tag_suggestions:
		popup_tag_suggestions.hide()
	_update_tag_feedback(edit_tag_all.text)


func _apply_detected_layout(result: Dictionary) -> void:
	if result.get("ok", false):
		var detected_cols = max(int(result.get("cols", 1)), 1)
		var detected_rows = max(int(result.get("rows", 1)), 1)
		spin_cols.value = detected_cols
		spin_rows.value = detected_rows
		if label_detect_status:
			label_detect_status.text = "Detected %d columns x %d rows (%d frames)." % [
				detected_cols,
				detected_rows,
				detected_cols * detected_rows
			]
	else:
		if label_detect_status:
			label_detect_status.text = "Could not confidently detect frames. Adjust rows and columns manually."


func _refresh_preview() -> void:
	if preview == null:
		return
	preview.set_grid(int(max(spin_cols.value, 1.0)), int(max(spin_rows.value, 1.0)))


func _apply_fixed_preview_size() -> void:
	if preview_column:
		preview_column.custom_minimum_size = Vector2(PREVIEW_BOX_SIZE.x, PREVIEW_BOX_SIZE.y + 24)
		preview_column.size_flags_horizontal = 0
		preview_column.size_flags_vertical = 0

	if preview_frame:
		preview_frame.custom_minimum_size = PREVIEW_BOX_SIZE
		preview_frame.size = Vector2(PREVIEW_BOX_SIZE)
		preview_frame.size_flags_horizontal = 0
		preview_frame.size_flags_vertical = 0

	if preview:
		preview.custom_minimum_size = PREVIEW_BOX_SIZE
		preview.size = Vector2(PREVIEW_BOX_SIZE)
		preview.size_flags_horizontal = 0
		preview.size_flags_vertical = 0


func _normalize_tag_input(raw: String) -> String:
	var t := raw.strip_edges().to_lower()
	if t == "":
		return ""
	var parts := t.split(" ", true, 0)
	var filtered: Array = []
	for p in parts:
		if p.strip_edges() != "":
			filtered.append(p)
	return " ".join(filtered)


func _get_default_tag_labels() -> Array[String]:
	return [
		ProjectModel.TAG_CATEGORY_CHARACTERS,
		ProjectModel.TAG_CATEGORY_WALLS,
		ProjectModel.TAG_CATEGORY_DECORATIONS,
		ProjectModel.TAG_CATEGORY_UI,
		ProjectModel.TAG_CATEGORY_BUILDINGS,
	]


func _get_dropdown_tags() -> PackedStringArray:
	var combined: Array[String] = []
	for default_tag in _get_default_tag_labels():
		if not combined.has(default_tag):
			combined.append(default_tag)

	for existing_tag in ProjectModel.get_all_tags():
		var tag_text := String(existing_tag)
		if not combined.has(tag_text):
			combined.append(tag_text)

	combined.sort()
	return PackedStringArray(combined)


func _refresh_tag_suggestions_popup(filter_text: String) -> void:
	if popup_tag_suggestions == null or edit_tag_all == null or not check_tag_all.button_pressed:
		return

	popup_tag_suggestions.clear()
	var normalized_filter := _normalize_tag_input(filter_text)
	var tags := _get_dropdown_tags()
	var match_count := 0
	var max_text_width := 0.0
	var popup_font := popup_tag_suggestions.get_theme_font("font")
	var popup_font_size := popup_tag_suggestions.get_theme_font_size("font_size")
	if popup_font == null:
		popup_font = popup_tag_suggestions.get_theme_default_font()
	if popup_font_size <= 0:
		popup_font_size = popup_tag_suggestions.get_theme_default_font_size()

	for i in range(tags.size()):
		var tag := String(tags[i])
		if normalized_filter != "" and tag.find(normalized_filter) == -1:
			continue
		var exists := ProjectModel.get_all_tags().has(tag)
		var suffix := "existing" if exists else "default"
		var display_text := "%s (%s)" % [tag, suffix]
		popup_tag_suggestions.add_item(display_text, i)
		var item_index := popup_tag_suggestions.get_item_index(i)
		popup_tag_suggestions.set_item_metadata(item_index, tag)
		match_count += 1
		if popup_font:
			max_text_width = maxf(max_text_width, popup_font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, popup_font_size).x)

	if match_count == 0:
		popup_tag_suggestions.hide()
		return

	var popup_position := edit_tag_all.get_screen_position() + Vector2(0.0, edit_tag_all.size.y)
	var popup_height := mini(match_count, 8) * 24 + 8
	var popup_width := maxi(int(edit_tag_all.size.x), int(ceil(max_text_width)) + 56)
	popup_tag_suggestions.position = Vector2i(int(popup_position.x), int(popup_position.y))
	popup_tag_suggestions.size = Vector2i(popup_width, popup_height)
	popup_tag_suggestions.popup()


func _update_tag_feedback(raw: String) -> void:
	if lbl_tag_exists == null or edit_tag_all == null:
		return

	var normalized := _normalize_tag_input(raw)
	if normalized == "":
		lbl_tag_exists.hide()
		edit_tag_all.remove_theme_color_override("font_color")
		return

	var exists := ProjectModel.get_all_tags().has(normalized)
	if exists:
		lbl_tag_exists.text = "Tag already exists."
		lbl_tag_exists.show()
		edit_tag_all.add_theme_color_override("font_color", Color.RED)
	else:
		lbl_tag_exists.text = "Default/new tag."
		lbl_tag_exists.show()
		edit_tag_all.remove_theme_color_override("font_color")


func _on_tag_all_text_changed(new_text: String) -> void:
	_update_tag_feedback(new_text)
	_refresh_tag_suggestions_popup(new_text)


func _on_tag_suggestion_id_pressed(id: int) -> void:
	if popup_tag_suggestions == null or edit_tag_all == null:
		return

	var item_index := popup_tag_suggestions.get_item_index(id)
	if item_index < 0:
		return

	var selected_tag := String(popup_tag_suggestions.get_item_metadata(item_index))
	edit_tag_all.text = selected_tag
	edit_tag_all.caret_column = selected_tag.length()
	_update_tag_feedback(selected_tag)
	popup_tag_suggestions.hide()
	edit_tag_all.grab_focus()
