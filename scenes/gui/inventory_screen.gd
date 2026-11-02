extends Control

# Tells game_menu the player has backed out of a side, so it can take back left/right control.
signal side_exited

enum State {
	IDLE,
	ITEMS_ACTIVE,
	EQUIPMENT_ACTIVE
}

# --- LEFT: ITEMS ---
@onready var item_panel: ItemPanel = $left_side/item_panel
@onready var items_frame: SelectionFrame = $left_side/items_frame

# --- RIGHT: EQUIPMENT (next) ---
@onready var equipment_frame: SelectionFrame = $right_side/equipment_frame

var current_state: State = State.IDLE

func _ready() -> void:
	_refresh_cursors()

# --- SIDE SELECTION ---
func enter_side(side: int) -> void:
	if side == GameMenuManager.Side.LEFT:
		_set_state(State.ITEMS_ACTIVE)
	elif side == GameMenuManager.Side.RIGHT:
		_set_state(State.EQUIPMENT_ACTIVE)

func show_side_selection(side: int, entered: bool) -> void:
	_set_frame(items_frame, side == GameMenuManager.Side.LEFT, entered)
	_set_frame(equipment_frame, side == GameMenuManager.Side.RIGHT, entered)

func _set_frame(frame: SelectionFrame, is_selected: bool, entered: bool) -> void:
	if not is_selected:
		frame.deselect()
	elif entered:
		frame.activate()
	else:
		frame.select()

func on_tab_shown() -> void:
	item_panel.refresh()

func on_tab_hidden() -> void:
	current_state = State.IDLE
	_refresh_cursors()
	item_panel.reset()
	items_frame.hide_instantly()
	equipment_frame.hide_instantly()

func _exit_side() -> void:
	item_panel.reset()
	_set_state(State.IDLE)
	get_viewport().set_input_as_handled()
	side_exited.emit()

func _set_state(new_state: State) -> void:
	current_state = new_state
	_refresh_cursors()

# --- INPUT ---
# Unlike the character screen, echoes aren't thrown away here: the item list wants them for
# holding W/S. Everything else uses is_action_pressed, which ignores echoes by default.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	match current_state:
		State.IDLE:
			return
		State.ITEMS_ACTIVE:
			_input_items(event)
		State.EQUIPMENT_ACTIVE:
			_input_equipment(event)

func _input_items(event: InputEvent) -> void:
	if item_panel.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_exit_side()

# Nothing on this side until the equipment menu is built, but Q still backs out.
func _input_equipment(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_exit_side()

# --- CURSORS ---
func _refresh_cursors() -> void:
	item_panel.set_cursor_visible(current_state == State.ITEMS_ACTIVE)
