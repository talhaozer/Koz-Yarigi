extends Button

var board
var gear := false
var index := 0

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		board.select_slot(self,event.button_index==MOUSE_BUTTON_RIGHT,event.position)
		accept_event()

func _get_drag_data(_at_position: Vector2) -> Variant:
	var item: Dictionary = board.item_at(self)
	if item.is_empty():
		return null
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(-12,-12)
	icon.size = Vector2(26,26)
	icon.modulate.a = 0.78
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(icon)
	set_drag_preview(preview)
	return board.begin_drag(self,item)

func _can_drop_data(_at_position: Vector2,data: Variant) -> bool:
	return board.accepts_drop(self,data)

func _drop_data(_at_position: Vector2,data: Variant):
	if board.accepts_drop(self,data):
		board.place_drop(self,data)
