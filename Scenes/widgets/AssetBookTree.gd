extends Tree
class_name AssetBookTree

signal asset_drop_requested(asset_id: String, branch_kind: String, branch_value: String, asset_kind: String)

@export var asset_kind: String = "sprite"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	columns = 1
	hide_root = true
	select_mode = Tree.SELECT_SINGLE
	drop_mode_flags = DROP_MODE_ON_ITEM


func _get_drag_data(at_position: Vector2) -> Variant:
	var item := get_item_at_position(at_position)
	var metadata := _get_item_metadata(item)
	if String(metadata.get("item_type", "")) != "asset":
		return null

	var asset_id := String(metadata.get("asset_id", ""))
	if asset_id == "":
		return null

	var preview := Label.new()
	preview.text = asset_id.get_file()
	set_drag_preview(preview)

	return {
		"type": "asset_book_asset",
		"asset_id": asset_id,
		"asset_kind": asset_kind,
	}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false

	var payload := data as Dictionary
	if String(payload.get("type", "")) != "asset_book_asset":
		return false
	if String(payload.get("asset_kind", "")) != asset_kind:
		return false

	return _get_branch_item_from_position(at_position) != null


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return

	var payload := data as Dictionary
	var branch_item := _get_branch_item_from_position(at_position)
	var branch_metadata := _get_item_metadata(branch_item)
	asset_drop_requested.emit(
		String(payload.get("asset_id", "")),
		String(branch_metadata.get("branch_kind", "")),
		String(branch_metadata.get("branch_value", "")),
		asset_kind
	)


func _get_branch_item_from_position(at_position: Vector2) -> TreeItem:
	var item := get_item_at_position(at_position)
	if item == null:
		return null

	var metadata := _get_item_metadata(item)
	if String(metadata.get("item_type", "")) == "branch":
		return item
	if String(metadata.get("item_type", "")) == "asset":
		return item.get_parent()

	return null


func _get_item_metadata(item: TreeItem) -> Dictionary:
	if item == null:
		return {}

	var raw_metadata: Variant = item.get_metadata(0)
	if raw_metadata is Dictionary:
		return raw_metadata as Dictionary

	return {}
