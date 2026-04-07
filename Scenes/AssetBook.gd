extends Control

const UiTokens = preload("res://ProjectSettings/UiTokens.gd")
const AssetBookTree = preload("res://Scenes/widgets/AssetBookTree.gd")

const TAG_SWATCH_SIZE := 13
const CUSTOM_TAG_BRANCH_COLOR := Color(0.68, 0.63, 0.61, 1.0)

@onready var search_sprites: LineEdit = %Search_Sprites
@onready var search_sounds: LineEdit = %Search_Sounds
@onready var tree_sprites: AssetBookTree = %Tree_Sprites
@onready var tree_sounds: AssetBookTree = %Tree_Sounds

var _tag_color_icon_cache: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	if search_sprites:
		search_sprites.text_changed.connect(func(_text: String) -> void:
			_refresh_tree("sprite")
		)
	if search_sounds:
		search_sounds.text_changed.connect(func(_text: String) -> void:
			_refresh_tree("sound")
		)

	if tree_sprites:
		tree_sprites.asset_drop_requested.connect(_on_asset_drop_requested)
	if tree_sounds:
		tree_sounds.asset_drop_requested.connect(_on_asset_drop_requested)

	if not ProjectModel.project_loaded.is_connected(_on_project_data_changed):
		ProjectModel.project_loaded.connect(_on_project_data_changed)
	if not ProjectModel.project_saved.is_connected(_on_project_data_changed):
		ProjectModel.project_saved.connect(_on_project_data_changed)

	refresh_all()


func refresh_all() -> void:
	_refresh_tree("sprite")
	_refresh_tree("sound")


func _on_project_data_changed() -> void:
	call_deferred("refresh_all")


func _on_asset_drop_requested(asset_id: String, branch_kind: String, branch_value: String, _asset_kind: String) -> void:
	if asset_id == "":
		return

	match branch_kind:
		"coded":
			ProjectModel.set_asset_branch_category(asset_id, branch_value)
		"custom":
			ProjectModel.add_custom_tag_to_asset(asset_id, branch_value)

	refresh_all()


func _refresh_tree(asset_kind: String) -> void:
	var tree := _get_tree_for_kind(asset_kind)
	if tree == null:
		return

	tree.clear()
	var root := tree.create_item()

	var preset_assets := {}
	for category in ProjectModel.TAG_CATEGORY_BRANCH_ORDER:
		preset_assets[category] = []

	var custom_branch_assets := {}
	var assets := _get_assets_for_kind(asset_kind)
	assets.sort()

	var filter_text := _get_search_text(asset_kind)
	for asset_id in assets:
		if not _asset_matches_filter(asset_id, filter_text):
			continue

		var branch_category := ProjectModel.get_asset_branch_category(asset_id)
		var custom_tags := ProjectModel.get_asset_custom_tags(asset_id)

		if branch_category != ProjectModel.TAG_CATEGORY_UNLABELED:
			var coded_assets: Array = preset_assets.get(branch_category, [])
			coded_assets.append(asset_id)
			preset_assets[branch_category] = coded_assets
			continue

		if custom_tags.is_empty():
			var unlabeled_assets: Array = preset_assets.get(ProjectModel.TAG_CATEGORY_UNLABELED, [])
			unlabeled_assets.append(asset_id)
			preset_assets[ProjectModel.TAG_CATEGORY_UNLABELED] = unlabeled_assets
			continue

		for custom_tag in custom_tags:
			var branch_tag := String(custom_tag)
			var branch_assets: Array = custom_branch_assets.get(branch_tag, [])
			if not branch_assets.has(asset_id):
				branch_assets.append(asset_id)
			custom_branch_assets[branch_tag] = branch_assets

	for category in ProjectModel.TAG_CATEGORY_BRANCH_ORDER:
		var branch_assets: Array = preset_assets.get(category, [])
		branch_assets.sort()
		var branch_item := _create_branch_item(
			tree,
			root,
			"coded",
			category,
			_get_branch_label(category),
			_get_branch_color(category),
			branch_assets.size()
		)
		for asset_id in branch_assets:
			_create_asset_item(tree, branch_item, asset_id, asset_kind)

	var custom_tags: Array = custom_branch_assets.keys()
	custom_tags.sort()
	for branch_tag_variant in custom_tags:
		var branch_tag := String(branch_tag_variant)
		var branch_assets: Array = custom_branch_assets.get(branch_tag, [])
		branch_assets.sort()
		var custom_branch_item := _create_branch_item(
			tree,
			root,
			"custom",
			branch_tag,
			branch_tag,
			CUSTOM_TAG_BRANCH_COLOR,
			branch_assets.size()
		)
		for asset_id in branch_assets:
			_create_asset_item(tree, custom_branch_item, asset_id, asset_kind)


func _get_tree_for_kind(asset_kind: String) -> AssetBookTree:
	if asset_kind == "sound":
		return tree_sounds
	return tree_sprites


func _get_search_text(asset_kind: String) -> String:
	var search := search_sprites
	if asset_kind == "sound":
		search = search_sounds
	if search == null:
		return ""
	return search.text.strip_edges().to_lower()


func _get_assets_for_kind(asset_kind: String) -> Array[String]:
	if asset_kind == "sound":
		return ProjectModel.get_audio()
	return ProjectModel.get_sprites()


func _asset_matches_filter(asset_id: String, filter_text: String) -> bool:
	if filter_text == "":
		return true
	return asset_id.get_file().to_lower().find(filter_text) != -1


func _create_branch_item(
	tree: Tree,
	parent: TreeItem,
	branch_kind: String,
	branch_value: String,
	label: String,
	color: Color,
	count: int
) -> TreeItem:
	var branch_item := tree.create_item(parent)
	branch_item.set_text(0, "%s (%d)" % [label, count])
	branch_item.set_metadata(0, {
		"item_type": "branch",
		"branch_kind": branch_kind,
		"branch_value": branch_value,
		"label": label,
	})
	branch_item.set_selectable(0, false)
	branch_item.set_icon(0, _make_tag_color_icon(color))
	branch_item.collapsed = false
	return branch_item


func _create_asset_item(tree: Tree, parent: TreeItem, asset_id: String, asset_kind: String) -> void:
	var asset_item := tree.create_item(parent)
	asset_item.set_text(0, asset_id.get_file())
	asset_item.set_metadata(0, {
		"item_type": "asset",
		"asset_id": asset_id,
		"asset_kind": asset_kind,
	})
	asset_item.set_tooltip_text(0, _build_asset_tooltip(asset_id))
	asset_item.set_custom_color(0, UiTokens.COLOR_BORDER)


func _build_asset_tooltip(asset_id: String) -> String:
	var tooltip := asset_id
	var tags := ProjectModel.get_asset_tags(asset_id)
	if tags.is_empty():
		return "%s\nTags: Unlabeled" % tooltip

	var tag_list: Array[String] = []
	for raw_tag in tags:
		tag_list.append(String(raw_tag))

	var tags_text := ""
	for index in range(tag_list.size()):
		if index > 0:
			tags_text += ", "
		tags_text += tag_list[index]

	return "%s\nTags: %s" % [tooltip, tags_text]


func _get_branch_label(category: String) -> String:
	match ProjectModel.normalize_tag_category(category):
		ProjectModel.TAG_CATEGORY_CHARACTERS:
			return "Characters"
		ProjectModel.TAG_CATEGORY_WALLS:
			return "Walls"
		ProjectModel.TAG_CATEGORY_DECORATIONS:
			return "Decorations"
		ProjectModel.TAG_CATEGORY_UI:
			return "UI"
		ProjectModel.TAG_CATEGORY_BUILDINGS:
			return "Buildings"
		_:
			return "Unlabeled"


func _get_branch_color(category: String) -> Color:
	match ProjectModel.normalize_tag_category(category):
		ProjectModel.TAG_CATEGORY_CHARACTERS:
			return Color(0.38, 0.79, 0.31, 1.0)
		ProjectModel.TAG_CATEGORY_WALLS:
			return Color(0.83, 0.22, 0.22, 1.0)
		ProjectModel.TAG_CATEGORY_DECORATIONS:
			return Color(0.23, 0.48, 0.94, 1.0)
		ProjectModel.TAG_CATEGORY_UI:
			return Color(0.63, 0.34, 0.92, 1.0)
		ProjectModel.TAG_CATEGORY_BUILDINGS:
			return Color(0.96, 0.81, 0.23, 1.0)
		_:
			return Color.WHITE


func _make_tag_color_icon(color: Color) -> Texture2D:
	var cache_key := "%0.3f_%0.3f_%0.3f_%0.3f" % [color.r, color.g, color.b, color.a]
	if _tag_color_icon_cache.has(cache_key):
		return _tag_color_icon_cache[cache_key]

	var image := Image.create(TAG_SWATCH_SIZE, TAG_SWATCH_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(UiTokens.COLOR_BORDER)
	for y in range(1, TAG_SWATCH_SIZE - 1):
		for x in range(1, TAG_SWATCH_SIZE - 1):
			image.set_pixel(x, y, color)

	var texture := ImageTexture.create_from_image(image)
	_tag_color_icon_cache[cache_key] = texture
	return texture
