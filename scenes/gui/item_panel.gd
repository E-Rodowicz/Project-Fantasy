extends Control

# The inventory's items side. A row of category tabs along the top, then a table of the items in
# the chosen tab: icon, name, a column that depends on the tab, weight and value. inventory_screen
# passes it the keys while the side is entered: A/D change tab, W/S move the cursor, tapping E uses
# the item and holding E opens its info window.
class_name ItemPanel

const SELECTED_COLOUR: Color = Color.YELLOW
# The current tab and the column titles are structural markers, not the cursor, so they're gold.
const GOLD: Color = Color("ffc439")
const DIM_COLOUR: Color = Color(0.4, 0.4, 0.4, 1.0)
const HIDDEN: Color = Color(1, 1, 1, 0)
const CHARGE_SHADER: Shader = preload("res://shaders/charge_reveal.gdshader")
# The title of the column the list is sorted by. The rest stay gold.
const SORTED_TITLE_COLOUR: Color = Color.WHITE

# Every kind of column a tab can use, with its default title, width and alignment. Width 0 takes
# all the spare width (only use it for one column per tab, usually Name).
# A new kind of column: add it here, then give it a line in _cell_text.
const COLUMN_DEFAULTS: Dictionary = {
	"name":      {"title": "Name",   "width": 0,  "align": HORIZONTAL_ALIGNMENT_LEFT},
	"type_icon": {"title": "Type",   "width": 16, "align": HORIZONTAL_ALIGNMENT_CENTER},
	"damage":    {"title": "Dmg",    "width": 24, "align": HORIZONTAL_ALIGNMENT_RIGHT},
	"defence":   {"title": "Def",    "width": 20, "align": HORIZONTAL_ALIGNMENT_RIGHT},
	"slot":      {"title": "Slot",   "width": 32, "align": HORIZONTAL_ALIGNMENT_LEFT},
	"effect":    {"title": "Effect", "width": 44, "align": HORIZONTAL_ALIGNMENT_LEFT},
	"weight":    {"title": "Wt",     "width": 20, "align": HORIZONTAL_ALIGNMENT_RIGHT},
	"value":     {"title": "Val",    "width": 20, "align": HORIZONTAL_ALIGNMENT_RIGHT},
}

# Left to right.
# "types": the item types the tab shows. An empty list shows everything.
# "columns": the tab's columns after the icon, in order. "show" picks the kind. Add "title",
# "width" or "align" to change that column on this tab only, e.g. {"show": "effect", "title": "Heals"}.
# "newest_first": lists items by when they were picked up instead of by name.
const TABS: Array = [
	{"id": "latest", "types": [], "newest_first": true,
		"columns": [{"show": "name"}, {"show": "type_icon"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "weapons", "types": ["weapon", "shield"],
		"columns": [{"show": "name"}, {"show": "damage"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "armour", "types": ["armour"],
		"columns": [{"show": "name"}, {"show": "defence"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "accessories", "types": ["accessory"],
		"columns": [{"show": "name"}, {"show": "slot"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "potions", "types": ["potion"],
		"columns": [{"show": "name"}, {"show": "effect"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "consumables", "types": ["consumable"],
		"columns": [{"show": "name"}, {"show": "effect"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "readables", "types": ["readable"],
		"columns": [{"show": "name"}, {"show": "weight"}, {"show": "value"}]},
	{"id": "keys", "types": ["key"],
		"columns": [{"show": "name"}, {"show": "weight"}, {"show": "value"}]},
	# Materials have no tab of their own for now, so they show here.
	{"id": "misc", "types": ["misc", "material"],
		"columns": [{"show": "name"}, {"show": "weight"}, {"show": "value"}]},
]
# Item icons are found by id, e.g. res://art/items/iron_sword.png. Missing ones use placeholder_icon.
const ITEM_ICON_FOLDER: String = "res://art/items/"

# --- LAYOUT (this panel's own pixels) ---
# Space between the panel's edges (so the gold frame) and everything inside it.
const MARGIN: int = 2
const TAB_ICON_INSET: int = 2
# The size tab icons are drawn at. The 16x16 art is shrunk to fit. Only the icon is shrunk.
const TAB_ICON_SIZE: int = 8
# The tab's size when there's no frame art yet. With art, the art's own size is used.
const TAB_SIZE: int = 12
const TAB_GAP: int = 2
const ICON_SIZE: int = 16
# Space between the tabs and the column titles.
const TABS_TO_HEADER: int = 1
const HEADER_HEIGHT: int = 10
const ROW_HEIGHT: int = 18
const COLUMN_GAP: int = 4
# How many rows the cursor keeps between itself and the list's top or bottom before it scrolls.
const SCROLL_MARGIN: int = 1
# Space between an equipped item's name and its E.
const EQUIPPED_GAP: int = 2
# Space between a column's title and its sort arrow.
const SORT_ARROW_GAP: int = 1

# --- TIMING ---
# Holding E on an item: nothing for the delay (so taps never flash), then the row turns white
# left to right, character by character, then it flashes and the info window opens.
const INFO_CHARGE_DELAY: float = 0.2
const INFO_CHARGE_TIME: float = 0.3
# How long the row stays fully lit before it flashes, so the last character is seen.
const INFO_FULL_HOLD: float = 0.12
const FLASH_STEP: float = 0.06
const FLASH_COUNT: int = 4
# Icons are already full colour, so lit they go brighter instead of white. Above 1 brightens.
const ICON_LIT_COLOUR: Color = Color(1.8, 1.8, 1.8, 1.0)
# Held W/S: the pause before it repeats, the gap between steps at first and at full speed, and
# how long it takes to get up to full speed.
const REPEAT_DELAY: float = 0.3
const REPEAT_START_GAP: float = 0.12
const REPEAT_FASTEST_GAP: float = 0.03
const REPEAT_RAMP_TIME: float = 1.5

const LIST_FADE_TIME: float = 0.1
const SCROLL_TIME: float = 0.12
const ROW_SLIDE_TIME: float = 0.15
const USE_FLASH_COLOUR: Color = Color(2.0, 2.0, 2.0, 1.0)
const USE_FLASH_TIME: float = 0.06
const USE_FADE_TIME: float = 0.15

# One per tab, in TABS order. The Latest tab's icon is index 0.
@export var tab_icons: Array[Texture2D] = []
@export var placeholder_icon: Texture2D = null
# The frame behind each tab icon, TAB_SIZE square. Draw it white or light grey: it's tinted gold
# when its tab is open and dim when it isn't. Left empty, a plain 1px outline is used.
@export var tab_frame_texture: Texture2D = null
# Shown just after an equipped item's name.
@export var equipped_icon: Texture2D = null
# Shown next to the sorted column's title. Draw it pointing down: it's flipped to point up when
# the sort is reversed. Left empty, a "v" or "^" stands in.
@export var sort_arrow_texture: Texture2D = null

var tab_borders: Array[Control] = []
var tab_icon_rects: Array[TextureRect] = []
# Everything that changes with the tab (column titles, rows, the empty message) lives in here, so
# switching tab crossfades the old view out and the new one in as a whole.
var list_view: Control = null
# The rows live in here. Scrolling moves this, not the rows.
var row_holder: Control = null
var empty_label: Label = null
# Worked out once from the panel's size.
var list_width: float = 0.0
var list_top: float = 0.0
var list_height: float = 0.0
var tab_size: Vector2 = Vector2.ZERO
var visible_rows: int = 0

var selected_tab: int = 0
var selected_row: int = 0
# The row showing at the top of the list.
var scroll_top: int = 0
var cursor_visible: bool = false

# The items in the current list and their rows, in the same order. Each row's children are:
# icon, name, the tab's column, weight, value.
var list_items: Array[Dictionary] = []
var rows: Array[HBoxContainer] = []

var scroll_tween: Tween = null
var slide_tween: Tween = null
# Each item icon is loaded once, then kept here by item id.
var icon_cache: Dictionary = {}

# How long E has been held, or -1 when it isn't.
var info_hold_timer: float = -1.0
# True while the row is lighting up.
var charging: bool = false
# The row's labels and icons while it lights up, left to right.
var charge_parts: Array[Control] = []
# Where each step of the light-up ends, in canvas x: one per icon, one per character.
var charge_steps: Array[float] = []
# One material for all the row's text and one for its icons. Moving lit_x on them moves the light.
var charge_text_material: ShaderMaterial = null
var charge_icon_material: ShaderMaterial = null
var flash_tween: Tween = null
var flash_parts: Array[Control] = []
# Held W/S: which way (0 when not held), for how long, and the time until the next step.
var held_direction: int = 0
var held_time: float = 0.0
var repeat_timer: float = 0.0
# Which column the list is sorted by, counting from 0 after the icon. -1 is the tab's default order.
var sort_column: int = -1
# True when the sorted column is in its reverse order (Z to A, smallest first, etc.).
var sort_reversed: bool = false

func _ready() -> void:
	charge_text_material = _make_charge_material(false)
	charge_icon_material = _make_charge_material(true)
	# The frame art decides how big a tab is, so it's drawn pixel for pixel. Without art, the outline is TAB_SIZE.
	tab_size = tab_frame_texture.get_size() if tab_frame_texture != null else Vector2(TAB_SIZE, TAB_SIZE)
	list_width = size.x - MARGIN * 2
	list_top = MARGIN + tab_size.y + TABS_TO_HEADER
	# Only whole rows fit, so the list never shows half a row at the bottom.
	list_height = size.y - MARGIN - list_top - HEADER_HEIGHT
	# Rows that fit completely. A part-row can show at the bottom, but the cursor scrolls before reaching it.
	visible_rows = maxi(1, floori(list_height / ROW_HEIGHT))
	_build_tabs()
	_rebuild_list(false)
	_update_tabs()

# --- BUILDING ---
func _build_tabs() -> void:
	for i: int in range(TABS.size()):
		var border: Control = null
		if tab_frame_texture != null:
			# Drawn at its own size, never scaled.
			var frame: TextureRect = TextureRect.new()
			frame.texture = tab_frame_texture
			border = frame
		else:
			# A ReferenceRect normally only draws in the editor. editor_only = false draws it in game too.
			var outline: ReferenceRect = ReferenceRect.new()
			outline.editor_only = false
			outline.border_width = 1.0
			outline.border_color = Color.WHITE
			border = outline
		border.position = Vector2(MARGIN + i * (tab_size.x + TAB_GAP), MARGIN)
		border.size = tab_size
		border.modulate = DIM_COLOUR
		add_child(border)

		var icon: TextureRect = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# Shrinks the art to TAB_ICON_SIZE, keeping its shape.
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(TAB_ICON_SIZE, TAB_ICON_SIZE)
		# Centred in the frame, floored to a whole pixel.
		icon.position = border.position + ((tab_size - icon.size) / 2.0).floor()
		if i < tab_icons.size():
			icon.texture = tab_icons[i]
		icon.modulate = DIM_COLOUR
		add_child(icon)

		tab_borders.append(border)
		tab_icon_rects.append(icon)

func _make_header() -> HBoxContainer:
	var header: HBoxContainer = _make_row_box()
	header.size = Vector2(list_width, HEADER_HEIGHT)
	# An empty box the width of an icon, so the titles line up with the columns below.
	var icon_space: Control = Control.new()
	icon_space.custom_minimum_size = Vector2(ICON_SIZE, 0)
	header.add_child(icon_space)
	var columns: Array = TABS[selected_tab]["columns"]
	for i: int in range(columns.size()):
		var label: Label = _make_label(_setting(columns[i], "title"), columns[i])
		label.add_theme_color_override("font_color", SORTED_TITLE_COLOUR if i == sort_column else GOLD)
		if i == sort_column:
			_add_sort_arrow(label, columns[i])
		header.add_child(label)
	return header
	
func _make_item_row(item: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = _make_row_box()
	row.size = Vector2(list_width, ROW_HEIGHT)
	var icon: TextureRect = TextureRect.new()
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Draws the art at its own size, centred, so pixel art is never stretched.
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture = _icon_for(item)
	row.add_child(icon)
	for column: Dictionary in TABS[selected_tab]["columns"]:
		row.add_child(_make_cell(item, column))
	return row

func _make_row_box() -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", COLUMN_GAP)
	return box

# A column's setting: the tab's own if it gives one, otherwise the default for that kind of column.
# Variant means "any type", since a setting can be text, a number or an alignment.
func _setting(column: Dictionary, key: String) -> Variant:
	return column.get(key, COLUMN_DEFAULTS[column["show"]][key])

# A label sized and aligned for its column. Width 0 takes all the spare width: EXPAND_FILL gives
# it what the other columns don't use, and clip_text cuts off text too long for it.
func _make_label(text: String, column: Dictionary) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = _setting(column, "align")
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var width: int = _setting(column, "width")
	if width == 0:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
	else:
		label.custom_minimum_size.x = width
	return label

# One cell of an item's row. Icon columns get an image, everything else text.
func _make_cell(item: Dictionary, column: Dictionary) -> Control:
	if column["show"] == "type_icon":
		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(_setting(column, "width"), ICON_SIZE)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture = _tab_icon_for(item.get("type", ""))
		return icon
	var label: Label = _make_label(_cell_text(item, column["show"]), column)
	if column["show"] == "name" and PlayerData.is_equipped(item):
		_add_equipped_icon(label)
	return label
	
# The E sits just after the name's text. It's a child of the name, so it scrolls and fades with
# its row, and a name clipped for being too long clips the E with it.
func _add_equipped_icon(label: Label) -> void:
	if equipped_icon == null:
		return
	var text_width: float = _text_width(label.text)
	var icon: TextureRect = TextureRect.new()
	icon.texture = equipped_icon
	icon.size = equipped_icon.get_size()
	# Centred on the row's height, rounded down to a whole pixel.
	icon.position = Vector2(ceilf(text_width) + EQUIPPED_GAP, floorf((ROW_HEIGHT - icon.size.y) / 2.0))
	label.add_child(icon)

# What a text column shows for an item. A new kind of column gets its line here.
func _cell_text(item: Dictionary, kind: String) -> String:
	match kind:
		"name":
			return item.get("name", "Unknown")
		"damage":
			return _damage_text(item)
		"defence":
			return str(item["armour"]) if item.has("armour") else "-"
		"slot":
			return str(item.get("slot", "")).capitalize()
		"effect":
			return _effect_text(item.get("effects", {}))
		"weight":
			# "%.1f" formats a number to one decimal place, so 1 shows as 1.0 and the column stays tidy.
			return "%.1f" % item.get("weight", 0.0)
		"value":
			return str(item.get("value", 0))
	return ""

func _damage_text(item: Dictionary) -> String:
	# Shields sit with the weapons but don't hit anything.
	if item.get("type", "") != "weapon":
		return "-"
	# Includes your stats, so it's what the weapon would really do in your hands.
	var dmg: Dictionary = ItemDB.calculate_damage(item, PlayerData.get_stats_dict())
	return str(dmg["min"]) + "-" + str(dmg["max"])

func _effect_text(effects: Dictionary) -> String:
	if effects.has("heal_percent"):
		return "+" + str(effects["heal_percent"]) + "% HP"
	if effects.has("heal"):
		return "+" + str(effects["heal"]) + " HP"
	return "-"

# The icon of the first tab (after Latest) that shows this type, e.g. the Weapons icon for a sword.
func _tab_icon_for(item_type: String) -> Texture2D:
	for i: int in range(1, TABS.size()):
		if item_type in TABS[i]["types"] and i < tab_icons.size():
			return tab_icons[i]
	return null

func _icon_for(item: Dictionary) -> Texture2D:
	var item_id: String = item.get("id", "")
	if not icon_cache.has(item_id):
		var path: String = ITEM_ICON_FOLDER + item_id + ".png"
		# exists() checks for the file first, so a missing icon falls back instead of erroring.
		icon_cache[item_id] = load(path) if ResourceLoader.exists(path) else placeholder_icon
	return icon_cache[item_id]

# --- THE LIST ---
func _gather_items() -> void:
	list_items.clear()
	var tab: Dictionary = TABS[selected_tab]
	var types: Array = tab["types"]
	for item: Dictionary in PlayerData.inventory:
		if types.is_empty() or item.get("type", "") in types:
			list_items.append(item)
	if tab.get("newest_first", false):
		# add_item puts new items on the end of the inventory, so newest first is that order backwards.
		list_items.reverse()
	else:
		# sort_custom orders the array using a function you give it: it's handed two items and returns
		# true if the first should come first. naturalnocasecmp_to compares text ignoring capitals.
		list_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("name", "")).naturalnocasecmp_to(str(b.get("name", ""))) < 0)
	if sort_column >= 0:
		_apply_sort()
		
# Builds the current tab's view: column titles, rows and the empty message. With crossfade, the
# old view fades out while the new one fades in. Without it, the old one goes at once.
func _rebuild_list(crossfade: bool) -> void:
	_cancel_charge()
	_kill_tween(scroll_tween)
	_kill_tween(slide_tween)
	if list_view != null:
		if crossfade:
			var old_view: Control = list_view
			var fade_out: Tween = old_view.create_tween()
			fade_out.tween_property(old_view, "modulate:a", 0.0, LIST_FADE_TIME)
			fade_out.tween_callback(old_view.queue_free)
		else:
			list_view.queue_free()

	list_view = Control.new()
	list_view.position = Vector2(MARGIN, list_top)
	add_child(list_view)
	list_view.add_child(_make_header())

	var clip: Control = Control.new()
	# clip_contents stops anything outside this box being drawn, so rows scrolled past the
	# edges are cut off cleanly instead of spilling over the titles.
	clip.clip_contents = true
	clip.position = Vector2(0, HEADER_HEIGHT)
	clip.size = Vector2(list_width, list_height)
	list_view.add_child(clip)

	empty_label = Label.new()
	empty_label.text = "Nothing here"
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_label.size = Vector2(list_width, ROW_HEIGHT)
	clip.add_child(empty_label)

	row_holder = Control.new()
	clip.add_child(row_holder)

	rows.clear()
	selected_row = 0
	scroll_top = 0
	_gather_items()
	for i: int in range(list_items.size()):
		var row: HBoxContainer = _make_item_row(list_items[i])
		row.position = Vector2(0, i * ROW_HEIGHT)
		row_holder.add_child(row)
		rows.append(row)
	empty_label.modulate = Color.WHITE if list_items.is_empty() else HIDDEN

	if crossfade:
		list_view.modulate.a = 0.0
		var fade_in: Tween = list_view.create_tween()
		fade_in.tween_property(list_view, "modulate:a", 1.0, LIST_FADE_TIME)
	_update_highlight()

func _change_tab(direction: int) -> void:
	# posmod is % that never goes negative, so -1 wraps round to the last tab and one past the end wraps to 0.
	var new_tab: int = posmod(selected_tab + direction, TABS.size())
	if new_tab == selected_tab:
		return
	selected_tab = new_tab
	_update_tabs()
	sort_column = -1
	sort_reversed = false
	_rebuild_list(true)

# Wraps top to bottom and back, but only on a fresh press. Holding W/S stops at the ends, so a
# held key doesn't loop round the list endlessly.
func _move_cursor(direction: int, wraps: bool) -> void:
	if rows.is_empty():
		return
	var new_row: int = selected_row + direction
	if wraps:
		new_row = posmod(new_row, rows.size())
	else:
		new_row = clampi(new_row, 0, rows.size() - 1)
	if new_row == selected_row:
		return
	_cancel_charge()
	selected_row = new_row
	_update_highlight()
	_scroll_to_cursor()

# Scrolls only when the cursor gets within SCROLL_MARGIN rows of an edge, then glides there.
func _scroll_to_cursor() -> void:
	var margin: int = mini(SCROLL_MARGIN, floori((visible_rows - 1) / 2.0))
	if selected_row < scroll_top + margin:
		scroll_top = selected_row - margin
	elif selected_row > scroll_top + visible_rows - 1 - margin:
		scroll_top = selected_row - visible_rows + 1 + margin
	scroll_top = clampi(scroll_top, 0, maxi(0, rows.size() - visible_rows))
	var target_y: float = -scroll_top * ROW_HEIGHT
	if row_holder.position.y == target_y:
		return
	# Starts from wherever the holder is now, so holding S stays smooth instead of restarting.
	_kill_tween(scroll_tween)
	scroll_tween = create_tween()
	scroll_tween.tween_method(_set_scroll_y, row_holder.position.y, target_y, SCROLL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _set_scroll_y(y: float) -> void:
	row_holder.position.y = roundf(y)

func _set_row_y(y: float, row: Control) -> void:
	row.position.y = roundf(y)

# --- USING ---
func _use_selected() -> void:
	var item: Dictionary = list_items[selected_row]
	# Only consuming does anything yet, and it always uses the item up, so the row goes.
	if PlayerData.use_item(item):
		_remove_row(selected_row)

func _remove_row(index: int) -> void:
	var row: HBoxContainer = rows[index]
	# Out of the lists straight away, so the cursor can carry on while it fades.
	rows.remove_at(index)
	list_items.remove_at(index)
	var fade: Tween = row.create_tween()
	fade.tween_property(row, "modulate", USE_FLASH_COLOUR, USE_FLASH_TIME)
	fade.tween_property(row, "modulate", HIDDEN, USE_FADE_TIME)
	fade.tween_callback(row.queue_free)

	# The rows below slide up into the gap. A tween with nothing in it errors, hence the check.
	_kill_tween(slide_tween)
	if index < rows.size():
		slide_tween = create_tween().set_parallel(true)
		for i: int in range(index, rows.size()):
			# bind() tacks extra arguments onto a function, after the value the tween passes in.
			slide_tween.tween_method(_set_row_y.bind(rows[i]), rows[i].position.y, float(i * ROW_HEIGHT), ROW_SLIDE_TIME).set_delay(USE_FLASH_TIME)

	selected_row = maxi(0, mini(selected_row, rows.size() - 1))
	_update_highlight()
	_scroll_to_cursor()
	UiFade.modulate(empty_label, Color.WHITE if rows.is_empty() else HIDDEN)

# --- INPUT ---
# Returns true if it used the key, so inventory_screen knows it was dealt with.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		# The keyboard's own repeats are swallowed. _update_held_scroll does its own, which speed up.
		if not event.is_echo():
			var direction: int = -1 if event.is_action_pressed("ui_up") else 1
			_move_cursor(direction, true)
			_start_held_scroll(direction)
		return true
	if event.is_action_pressed("ui_left"):
		_change_tab(-1)
		return true
	if event.is_action_pressed("ui_right"):
		_change_tab(1)
		return true
	if event.is_action_pressed("inventory_sort"):
		_cycle_sort()
		return true
	# Starts counting the hold. _process decides whether it was a tap or a hold.
	if event.is_action_pressed("interact") and not rows.is_empty():
		info_hold_timer = 0.0
		return true
	return false

# --- HELD SCROLLING ---
# Holding W/S repeats on its own timer instead of the keyboard's, so it can speed up: a pause after
# the first step, then steps that come closer together the longer it's held.
func _start_held_scroll(direction: int) -> void:
	held_direction = direction
	held_time = 0.0
	repeat_timer = 0.0

func _update_held_scroll(delta: float) -> void:
	if held_direction == 0:
		return
	var action: String = "ui_up" if held_direction < 0 else "ui_down"
	if not Input.is_action_pressed(action) or not cursor_visible:
		held_direction = 0
		return
	held_time += delta
	if held_time < REPEAT_DELAY:
		return
	repeat_timer -= delta
	if repeat_timer > 0.0:
		return
	# How far into the speed-up it is, from 0 (just started repeating) to 1 (full speed).
	var ramp: float = clampf((held_time - REPEAT_DELAY) / REPEAT_RAMP_TIME, 0.0, 1.0)
	# Added rather than set, so a frame that runs a little late doesn't slow the steps down.
	repeat_timer += lerpf(REPEAT_START_GAP, REPEAT_FASTEST_GAP, ramp)
	# Held steps never wrap, so holding stops at the ends.
	_move_cursor(held_direction, false)

# --- INFO WINDOW ---
# Let go before the delay and it was a tap, which uses the item. Hold on and the row lights up,
# flashes, and the info window opens.
func _process(delta: float) -> void:
	_update_held_scroll(delta)
	if info_hold_timer < 0.0:
		return
	if not Input.is_action_pressed("interact") or not cursor_visible or rows.is_empty():
		var was_tap: bool = cursor_visible and not rows.is_empty() and info_hold_timer < INFO_CHARGE_DELAY
		_cancel_charge()
		if was_tap:
			_use_selected()
		return
	info_hold_timer += delta
	if info_hold_timer < INFO_CHARGE_DELAY:
		return
	if not charging:
		_begin_charge()
	var charge_elapsed: float = info_hold_timer - INFO_CHARGE_DELAY
	_apply_charge(clampf(charge_elapsed / INFO_CHARGE_TIME, 0.0, 1.0))
	if charge_elapsed >= INFO_CHARGE_TIME + INFO_FULL_HOLD:
		_complete_charge()

func _make_charge_material(brighten: bool) -> ShaderMaterial:
	var charge_mat: ShaderMaterial = ShaderMaterial.new()
	charge_mat.shader = CHARGE_SHADER
	charge_mat.set_shader_parameter("brighten", brighten)
	charge_mat.set_shader_parameter("brighten_amount", ICON_LIT_COLOUR.r)
	return charge_mat

# Puts the shader on the row's parts and works out where each step ends: an icon's right edge,
# or the right edge of each character in turn.
func _begin_charge() -> void:
	charging = true
	charge_parts.clear()
	charge_steps.clear()
	for child: Node in rows[selected_row].get_children():
		if child is Label:
			var label: Label = child
			label.material = charge_text_material
			for count: int in range(1, label.text.length() + 1):
				charge_steps.append(_canvas_x_of(label, _text_width_to(label, count)))
			charge_parts.append(label)
		elif child is TextureRect:
			var icon: TextureRect = child
			icon.material = charge_icon_material
			charge_steps.append(_canvas_x_of(icon, icon.size.x))
			charge_parts.append(icon)

func _apply_charge(progress: float) -> void:
	if charge_steps.is_empty():
		return
	var total: int = charge_steps.size()
	# +1 lights the first step straight away; mini stops it going past the end.
	var lit: int = mini(total, floori(progress * total) + 1)
	_set_lit_x(charge_steps[lit - 1])

func _set_lit_x(x: float) -> void:
	charge_text_material.set_shader_parameter("lit_x", x)
	charge_icon_material.set_shader_parameter("lit_x", x)

# Where a point along a node sits in canvas space, which is what the shader measures lit_x in.
func _canvas_x_of(node: Control, local_x: float) -> float:
	return (node.get_global_transform() * Vector2(local_x, 0.0)).x

func _complete_charge() -> void:
	var parts: Array[Control] = charge_parts.duplicate()
	_clear_charge()
	_flash(parts)
	_open_info()

# Takes the shader off and puts the light back at the far left, ready for next time.
func _clear_charge() -> void:
	info_hold_timer = -1.0
	charging = false
	for part: Control in charge_parts:
		part.material = null
	charge_parts.clear()
	charge_steps.clear()
	_set_lit_x(-100000.0)

func _cancel_charge() -> void:
	_clear_charge()
	_stop_flash()

# Lit, unlit, lit, unlit, each held for FLASH_STEP. Callbacks switch the colour instantly and
# intervals hold it, so it reads as a flash rather than a fade.
func _flash(parts: Array[Control]) -> void:
	_stop_flash()
	flash_parts = parts
	flash_tween = create_tween()
	for i: int in range(FLASH_COUNT):
		flash_tween.tween_callback(_set_parts_lit.bind(parts, true))
		flash_tween.tween_interval(FLASH_STEP)
		flash_tween.tween_callback(_set_parts_lit.bind(parts, false))
		flash_tween.tween_interval(FLASH_STEP)

# Stops a flash part-way, leaving the row unlit.
func _stop_flash() -> void:
	if flash_tween != null and flash_tween.is_valid():
		flash_tween.kill()
		_set_parts_lit(flash_parts, false)
	flash_parts = []

func _set_parts_lit(parts: Array[Control], lit: bool) -> void:
	for part: Control in parts:
		if part is Label:
			(part as Label).add_theme_color_override("font_color", Color.WHITE if lit else SELECTED_COLOUR)
		else:
			part.modulate = ICON_LIT_COLOUR if lit else Color.WHITE

# How far in from the label's left edge the first `count` characters end. Centred and
# right-aligned text starts partway in, so that offset comes first.
func _text_width_to(label: Label, count: int) -> float:
	if count <= 0:
		return 0.0
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var full_width: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start: float = 0.0
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		start = floorf((label.size.x - full_width) / 2.0)
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		start = label.size.x - full_width
	var part_width: float = font.get_string_size(label.text.substr(0, count), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return minf(ceilf(start + part_width), label.size.x)

func _open_info() -> void:
	var item: Dictionary = list_items[selected_row]
	# Grows out of the whole row, since that's what lit up.
	SkillInfoScreen.open_info(_screen_rect(rows[selected_row]), _icon_for(item), Color.WHITE, item.get("name", ""), item.get("desc", ""))

func _screen_rect(node: Control) -> Rect2:
	var xform: Transform2D = node.get_global_transform_with_canvas()
	return Rect2(xform.origin, node.size * xform.get_scale())

# --- HIGHLIGHT ---
func set_cursor_visible(show_cursor: bool) -> void:
	cursor_visible = show_cursor
	if not show_cursor:
		_cancel_charge()
	_update_highlight()

func _update_tabs() -> void:
	for i: int in range(TABS.size()):
		var is_current: bool = i == selected_tab
		UiFade.modulate(tab_borders[i], GOLD if is_current else DIM_COLOUR)
		UiFade.modulate(tab_icon_rects[i], Color.WHITE if is_current else DIM_COLOUR)

# The selected row's text fades to yellow, but only while the side is entered. Icons, including
# the type icon on Latest, keep their own colours.
func _update_highlight() -> void:
	for i: int in range(rows.size()):
		var colour: Color = SELECTED_COLOUR if cursor_visible and i == selected_row else Color.WHITE
		for child: Node in rows[i].get_children():
			if child is Label:
				UiFade.label_colour(child as Label, colour)

# --- RESET ---
# Called when the tab is shown, since items can change while it's away (e.g. looting).
func refresh() -> void:
	_rebuild_list(false)

# Back to Latest in its default order, with the cursor on the first item. On the same tab and
# order it glides back up rather than rebuilding.
func reset() -> void:
	_cancel_charge()
	if selected_tab != 0 or sort_column != -1:
		selected_tab = 0
		sort_column = -1
		sort_reversed = false
		_update_tabs()
		_rebuild_list(true)
		return
	selected_row = 0
	_update_highlight()
	_scroll_to_cursor()

func _kill_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()

# --- SORTING ---
# Default, then each column in turn left to right: its normal order, then reversed. After the last
# column's reverse, back to default.
func _cycle_sort() -> void:
	var column_count: int = TABS[selected_tab]["columns"].size()
	if sort_column >= 0 and not sort_reversed:
		sort_reversed = true
	else:
		sort_reversed = false
		sort_column += 1
		if sort_column >= column_count:
			sort_column = -1
	_rebuild_list(true)

# Sorts list_items by the chosen column. The items arrive in the default order, and each one is
# paired with its place in it. sort_custom can shuffle items that tie, so a tie falls back to that
# place, which keeps tied items in the default order.
func _apply_sort() -> void:
	var kind: String = TABS[selected_tab]["columns"][sort_column]["show"]
	var entries: Array[Dictionary] = []
	for i: int in range(list_items.size()):
		entries.append({"item": list_items[i], "order": i})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var result: int = _compare(a["item"], b["item"], kind)
		# Flipping the sign swaps which one goes first.
		if sort_reversed:
			result = -result
		if result != 0:
			return result < 0
		return a["order"] < b["order"])
	list_items.clear()
	for entry: Dictionary in entries:
		list_items.append(entry["item"])

# Negative if a goes first, positive if b does, 0 for a tie. A column's own sorting rule goes here.
# Anything without one sorts by the text it shows, A to Z.
func _compare(a: Dictionary, b: Dictionary, kind: String) -> int:
	match kind:
		"type_icon":
			# In the order the tabs appear, so subtracting gives the right sign.
			return _tab_index_for(a.get("type", "")) - _tab_index_for(b.get("type", ""))
		# A match branch can list several patterns, separated by commas.
		"weight", "value", "damage", "defence":
			return _compare_high_first(_number_for(a, kind), _number_for(b, kind))
	return _cell_text(a, kind).naturalnocasecmp_to(_cell_text(b, kind))

func _compare_high_first(x: float, y: float) -> int:
	if x > y:
		return -1
	if x < y:
		return 1
	return 0

# The number a numeric column sorts by. Items it doesn't apply to get -1, so they go last.
func _number_for(item: Dictionary, kind: String) -> float:
	match kind:
		"weight":
			return item.get("weight", 0.0)
		"value":
			return item.get("value", 0)
		"damage":
			if item.get("type", "") != "weapon":
				return -1.0
			# Sorted by the top of the damage range.
			return ItemDB.calculate_damage(item, PlayerData.get_stats_dict())["max"]
		"defence":
			return item.get("armour", -1)
	return 0.0

# Which tab an item type belongs to (after Latest). Types with no tab go after all of them.
func _tab_index_for(item_type: String) -> int:
	for i: int in range(1, TABS.size()):
		if item_type in TABS[i]["types"]:
			return i
	return TABS.size()
	
# The arrow is a child of the title, placed just to the right of the title's text.
func _add_sort_arrow(label: Label, column: Dictionary) -> void:
	var arrow: Control = null
	if sort_arrow_texture != null:
		var arrow_rect: TextureRect = TextureRect.new()
		arrow_rect.texture = sort_arrow_texture
		# flip_v mirrors it top to bottom, so one image covers both directions.
		arrow_rect.flip_v = sort_reversed
		arrow_rect.size = sort_arrow_texture.get_size()
		arrow = arrow_rect
	else:
		var arrow_text: Label = Label.new()
		arrow_text.text = "^" if sort_reversed else "v"
		arrow_text.add_theme_color_override("font_color", SORTED_TITLE_COLOUR)
		arrow_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow_text.size = Vector2(ceilf(_text_width(arrow_text.text)), HEADER_HEIGHT)
		arrow = arrow_text

	var text_width: float = _text_width(label.text)
	var width: float = _setting(column, "width")
	var align: int = _setting(column, "align")
	# Where the title's text starts inside its column: at the left, the middle, or as far right as it goes.
	var text_start: float = 0.0
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		text_start = width - text_width
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		text_start = floorf((width - text_width) / 2.0)
	# Always just to the right of the text.
	var x: float = text_start + ceilf(text_width) + SORT_ARROW_GAP
	# Centred on the header's height, on whole pixels.
	var y: float = floorf((HEADER_HEIGHT - arrow.size.y) / 2.0)
	arrow.position = Vector2(roundf(x), y)
	label.add_child(arrow)

# How wide some text is in the menu's font. Measured with the panel's own theme, since labels
# being built aren't in the scene yet and can't look the font up themselves.
func _text_width(text: String) -> float:
	var font: Font = get_theme_font("font", "Label")
	var font_size: int = get_theme_font_size("font_size", "Label")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
