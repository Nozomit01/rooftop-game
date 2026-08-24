extends CanvasLayer

signal bag_action(action_id: String)
signal device_action(action_id: String)
signal hub_action(action_id: String)
signal final_choice(choice_id: String)

var root_control: Control
var blackout: ColorRect
var glitch_rect: ColorRect
var subtitle_panel: PanelContainer
var subtitle_label: Label
var bag_panel: PanelContainer
var bag_box: VBoxContainer
var device_panel: PanelContainer
var device_box: VBoxContainer
var hub_panel: PanelContainer
var hub_box: VBoxContainer
var choice_panel: PanelContainer
var choice_box: VBoxContainer
var held_device_button: Button
var credits_label: Label
var subtitle_token: int = 0
var modal_open: bool = false


func _ready() -> void:
	layer = 40
	_build_root()
	_build_subtitle()
	_build_bag()
	_build_device()
	_build_hub()
	_build_choice_panel()
	_build_held_device_button()
	_build_credits()


func _build_root() -> void:
	root_control = Control.new()
	root_control.name = "PrototypeUIRoot"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	blackout = ColorRect.new()
	blackout.name = "Blackout"
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.color = Color.BLACK
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blackout.hide()
	root_control.add_child(blackout)

	glitch_rect = ColorRect.new()
	glitch_rect.name = "Glitch"
	glitch_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glitch_rect.color = Color(0.85, 0.02, 0.38, 0.0)
	glitch_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glitch_rect.hide()
	root_control.add_child(glitch_rect)


func _build_subtitle() -> void:
	subtitle_panel = PanelContainer.new()
	subtitle_panel.name = "PrototypeSubtitle"
	subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle_panel.anchor_left = 0.08
	subtitle_panel.anchor_right = 0.92
	subtitle_panel.anchor_top = 1.0
	subtitle_panel.anchor_bottom = 1.0
	subtitle_panel.offset_top = -145.0
	subtitle_panel.offset_bottom = -28.0
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.015, 0.012, 0.018, 0.78), Color(0.45, 0.08, 0.12, 0.9)))
	root_control.add_child(subtitle_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	subtitle_panel.add_child(margin)

	subtitle_label = Label.new()
	subtitle_label.add_theme_font_size_override("font_size", 24)
	subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.9, 1.0))
	subtitle_label.add_theme_color_override("font_outline_color", Color.BLACK)
	subtitle_label.add_theme_constant_override("outline_size", 5)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	margin.add_child(subtitle_label)
	subtitle_panel.hide()


func _build_bag() -> void:
	bag_panel = _modal_panel("СУМКА")
	bag_panel.anchor_left = 0.56
	bag_panel.anchor_top = 0.18
	bag_panel.anchor_right = 0.96
	bag_panel.anchor_bottom = 0.92
	root_control.add_child(bag_panel)
	bag_box = _panel_vbox(bag_panel)
	bag_panel.hide()


func _build_device() -> void:
	device_panel = _modal_panel("ПЛЕЕР")
	device_panel.anchor_left = 0.22
	device_panel.anchor_top = 0.08
	device_panel.anchor_right = 0.78
	device_panel.anchor_bottom = 0.94
	root_control.add_child(device_panel)
	device_box = _panel_vbox(device_panel, true)
	device_panel.hide()


func _build_hub() -> void:
	hub_panel = PanelContainer.new()
	hub_panel.name = "StreetHub"
	hub_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hub_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.03, 0.045, 0.78), Color(0.12, 0.16, 0.22, 1.0)))
	root_control.add_child(hub_panel)

	var hub_margin: MarginContainer = MarginContainer.new()
	hub_margin.add_theme_constant_override("margin_left", 52)
	hub_margin.add_theme_constant_override("margin_right", 52)
	hub_margin.add_theme_constant_override("margin_top", 46)
	hub_margin.add_theme_constant_override("margin_bottom", 46)
	hub_panel.add_child(hub_margin)

	hub_box = VBoxContainer.new()
	hub_box.alignment = BoxContainer.ALIGNMENT_END
	hub_box.add_theme_constant_override("separation", 14)
	hub_margin.add_child(hub_box)
	hub_panel.hide()


func _build_choice_panel() -> void:
	choice_panel = _modal_panel("РЕШЕНИЕ")
	choice_panel.anchor_left = 0.16
	choice_panel.anchor_top = 0.26
	choice_panel.anchor_right = 0.84
	choice_panel.anchor_bottom = 0.82
	root_control.add_child(choice_panel)
	choice_box = _panel_vbox(choice_panel)
	choice_panel.hide()


func _build_held_device_button() -> void:
	held_device_button = Button.new()
	held_device_button.name = "HeldPlayerButton"
	held_device_button.text = "ПЛЕЕР\n[Esc / тап]"
	held_device_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	held_device_button.position = Vector2(-205.0, -150.0)
	held_device_button.size = Vector2(175.0, 112.0)
	held_device_button.add_theme_font_size_override("font_size", 18)
	held_device_button.add_theme_stylebox_override("normal", _panel_style(Color(0.055, 0.07, 0.075, 0.92), Color(0.45, 0.68, 0.62, 1.0)))
	held_device_button.pressed.connect(_emit_device_action.bind("zoom"))
	root_control.add_child(held_device_button)
	held_device_button.hide()


func _build_credits() -> void:
	credits_label = Label.new()
	credits_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	credits_label.position = Vector2(-360.0, 55.0)
	credits_label.size = Vector2(720.0, 230.0)
	credits_label.add_theme_font_size_override("font_size", 27)
	credits_label.add_theme_color_override("font_color", Color(0.72, 0.4, 0.56, 0.86))
	credits_label.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.02, 0.9))
	credits_label.add_theme_constant_override("outline_size", 7)
	credits_label.text = "КРЫША\n\nпрототип Дмитрия\n\nспасибо, что остался"
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(credits_label)
	credits_label.hide()


func show_bag(cigarette_count: int, held_item: String, cigarette_lit: bool) -> void:
	_close_panels_except(bag_panel)
	_rebuild_box(bag_box)
	bag_box.add_child(_title("СУМКА ЧЕРЕЗ ПЛЕЧО"))
	bag_box.add_child(_body("Смотришь вниз — и всё имущество внезапно становится интерфейсом."))
	bag_box.add_child(_make_button("Пачка сигарет · %d" % cigarette_count, "cigarettes", _emit_bag_action))
	bag_box.add_child(_make_button("Зажигалка", "lighter", _emit_bag_action))
	bag_box.add_child(_make_button("Цифровой плеер", "device", _emit_bag_action))
	var hand_text: String = "В руке: ничего"
	if held_item == "cigarette":
		hand_text = "В руке: %sсигарета" % ("зажжённая " if cigarette_lit else "")
	bag_box.add_child(_body(hand_text))
	bag_box.add_child(_make_button("Закрыть сумку", "close", _emit_bag_action))
	bag_panel.show()
	modal_open = true


func show_device(memory_summary: String, memory_details: String, sticker_ids: PackedStringArray, track_name: String, is_playing: bool, volume_percent: int, episode_ids: PackedStringArray) -> void:
	_close_panels_except(device_panel)
	_rebuild_box(device_box)
	device_box.add_child(_title("ROOF PLAYER / %s" % ("▶" if is_playing else "Ⅱ")))
	device_box.add_child(_body("Трек: %s\nГромкость: %d%%" % [track_name, volume_percent]))

	var controls: HBoxContainer = HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	controls.add_child(_make_button("|◀", "previous", _emit_device_action, true))
	controls.add_child(_make_button("▶ / Ⅱ", "play_pause", _emit_device_action, true))
	controls.add_child(_make_button("▶|", "next", _emit_device_action, true))
	controls.add_child(_make_button("−", "volume_down", _emit_device_action, true))
	controls.add_child(_make_button("+", "volume_up", _emit_device_action, true))
	device_box.add_child(controls)

	var sticker_row: HBoxContainer = HBoxContainer.new()
	sticker_row.add_theme_constant_override("separation", 8)
	if sticker_ids.is_empty():
		var empty_stickers: Label = _body("На корпусе пока ни одной наклейки.")
		empty_stickers.custom_minimum_size = Vector2(360.0, 34.0)
		empty_stickers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		device_box.add_child(empty_stickers)
	else:
		for sticker_id: String in sticker_ids:
			var sticker: Label = Label.new()
			sticker.text = _sticker_symbol(sticker_id)
			sticker.custom_minimum_size = Vector2(52.0, 46.0)
			sticker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sticker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sticker.add_theme_font_size_override("font_size", 25)
			sticker.add_theme_stylebox_override("normal", _panel_style(_sticker_color(sticker_id), Color(0.9, 0.82, 0.65, 0.8)))
			sticker_row.add_child(sticker)
		device_box.add_child(sticker_row)
	device_box.add_child(_body(memory_summary))
	device_box.add_child(_title("ФРАГМЕНТЫ"))
	device_box.add_child(_body(memory_details))

	if not episode_ids.is_empty():
		device_box.add_child(_title("ВОСПОМИНАНИЯ"))
		for episode_id: String in episode_ids:
			device_box.add_child(_make_button("Запустить: %s" % _episode_title(episode_id), "memory:%s" % episode_id, _emit_device_action))

	device_box.add_child(_make_button("Menu / Back", "close", _emit_device_action))
	device_panel.show()
	modal_open = true


func show_hub(memory_summary: String, sticker_ids: PackedStringArray, true_available: bool) -> void:
	_close_panels_except(hub_panel)
	_rebuild_box(hub_box)
	var sky_text: Label = _title("Улица. Тот же дом. Рассвет уже закончился.")
	sky_text.add_theme_font_size_override("font_size", 30)
	hub_box.add_child(sky_text)
	hub_box.add_child(_body("Герой курит, глядя куда-то выше крыши. Ходить здесь нельзя, но можно осматриваться: правой кнопкой мыши или свайпом в верхней части экрана."))
	hub_box.add_child(_body(memory_summary))
	if not sticker_ids.is_empty():
		hub_box.add_child(_body("На плеере: %s" % "  ".join(Array(sticker_ids))))
	hub_box.add_child(_make_button("Поднести плеер", "device", _emit_hub_action))
	if true_available:
		hub_box.add_child(_make_button("Встать и пойти по улице", "true", _emit_hub_action))
	hub_box.add_child(_make_button("Бросить сигарету и войти в дом", "next_run", _emit_hub_action))
	hub_panel.show()
	modal_open = true


func show_final_choice(title_text: String, choices: Array[Dictionary]) -> void:
	_close_panels_except(choice_panel)
	_rebuild_box(choice_box)
	choice_box.add_child(_title(title_text))
	for choice: Dictionary in choices:
		choice_box.add_child(_make_button(str(choice.get("text", "...")), str(choice.get("id", "")), _emit_final_choice))
	choice_panel.show()
	modal_open = true


func set_device_held(is_held: bool) -> void:
	held_device_button.visible = is_held and not modal_open


func is_modal_open() -> bool:
	return modal_open


func is_choice_open() -> bool:
	return choice_panel != null and choice_panel.visible


func close_modal() -> void:
	bag_panel.hide()
	device_panel.hide()
	choice_panel.hide()
	if not hub_panel.visible:
		modal_open = false
	held_device_button.visible = held_device_button.visible or false


func show_subtitle(text: String, duration: float = 3.6) -> void:
	subtitle_token += 1
	var token: int = subtitle_token
	subtitle_label.text = text
	subtitle_panel.show()
	await get_tree().create_timer(duration).timeout
	if token == subtitle_token:
		subtitle_panel.hide()


func hide_subtitle() -> void:
	subtitle_token += 1
	subtitle_panel.hide()


func flash_glitch(duration: float = 0.28) -> void:
	glitch_rect.show()
	var elapsed: float = 0.0
	while elapsed < duration:
		glitch_rect.color = Color(
			randf_range(0.25, 0.95),
			randf_range(0.0, 0.12),
			randf_range(0.35, 0.95),
			randf_range(0.18, 0.72)
		)
		glitch_rect.position = Vector2(randf_range(-18.0, 18.0), randf_range(-8.0, 8.0))
		await get_tree().create_timer(0.035).timeout
		elapsed += 0.035
	glitch_rect.position = Vector2.ZERO
	glitch_rect.hide()


func play_first_launch() -> void:
	modal_open = true
	var intro: Control = Control.new()
	intro.name = "FirstLaunchIntro"
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(intro)

	var sky: ColorRect = ColorRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.color = Color(0.035, 0.04, 0.075, 1.0)
	intro.add_child(sky)

	var house: ColorRect = ColorRect.new()
	house.anchor_left = 0.36
	house.anchor_top = 0.24
	house.anchor_right = 0.64
	house.anchor_bottom = 1.0
	house.color = Color(0.055, 0.06, 0.075, 1.0)
	intro.add_child(house)

	var roof_line: ColorRect = ColorRect.new()
	roof_line.anchor_left = 0.33
	roof_line.anchor_top = 0.235
	roof_line.anchor_right = 0.67
	roof_line.anchor_bottom = 0.25
	roof_line.color = Color(0.12, 0.13, 0.15, 1.0)
	intro.add_child(roof_line)

	var figure: ColorRect = ColorRect.new()
	figure.anchor_left = 0.49
	figure.anchor_top = 0.18
	figure.anchor_right = 0.505
	figure.anchor_bottom = 0.24
	figure.color = Color(0.03, 0.02, 0.025, 1.0)
	intro.add_child(figure)

	await get_tree().create_timer(1.2).timeout
	var run_tween: Tween = create_tween()
	run_tween.tween_property(figure, "position:x", 95.0, 0.7)
	await run_tween.finished
	var fall_tween: Tween = create_tween()
	fall_tween.tween_property(figure, "position:y", 220.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.38).timeout
	await flash_glitch(0.42)
	fall_tween.kill()
	intro.queue_free()
	blackout.show()
	await get_tree().create_timer(0.65).timeout
	await show_subtitle("Щёлкнул замок металлической двери.", 1.5)
	blackout.hide()
	modal_open = false


func play_ending_transition() -> void:
	await flash_glitch(0.5)
	blackout.show()
	await get_tree().create_timer(0.7).timeout
	blackout.hide()


func play_true_cinematic() -> void:
	modal_open = true
	_close_panels_except(null)
	blackout.show()
	await show_subtitle("Шаги по пустой улице.", 2.0)
	blackout.color = Color(0.035, 0.04, 0.055, 1.0)
	await show_subtitle("Чужое дыхание. Зубы скрипят так сильно, что больно.", 2.8)
	await show_subtitle("Пальцы царапают щёку. Глаза закрываются.", 2.8)
	await show_subtitle("Разбег.", 1.0)

	var falling_view: ColorRect = ColorRect.new()
	falling_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	falling_view.color = Color(0.11, 0.12, 0.16, 1.0)
	root_control.add_child(falling_view)
	var ground: ColorRect = ColorRect.new()
	ground.anchor_left = 0.0
	ground.anchor_top = 0.88
	ground.anchor_right = 1.0
	ground.anchor_bottom = 1.0
	ground.color = Color(0.22, 0.22, 0.22, 1.0)
	falling_view.add_child(ground)
	var fall_tween: Tween = create_tween()
	fall_tween.tween_property(ground, "anchor_top", 0.0, 1.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await fall_tween.finished
	await flash_glitch(0.12)
	falling_view.queue_free()
	blackout.color = Color.BLACK
	blackout.show()
	await get_tree().create_timer(2.2).timeout
	modal_open = false


func show_post_true_credits() -> void:
	credits_label.modulate.a = 0.0
	credits_label.show()
	var tween: Tween = create_tween()
	tween.tween_property(credits_label, "modulate:a", 1.0, 6.0)


func _close_panels_except(exception: Control) -> void:
	for panel: Control in [bag_panel, device_panel, hub_panel, choice_panel]:
		if panel != null and panel != exception:
			panel.hide()
	if exception != hub_panel and not hub_panel.visible:
		modal_open = false


func _modal_panel(panel_name: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.022, 0.03, 0.97), Color(0.46, 0.1, 0.14, 0.95)))
	return panel


func _panel_vbox(panel: PanelContainer, scrollable: bool = false) -> VBoxContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var content_parent: Control = margin
	if scrollable:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		margin.add_child(scroll)
		content_parent = scroll
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 11)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_parent.add_child(box)
	return box


func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = border
	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_left = 9
	style.corner_radius_bottom_right = 9
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _title(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 25)
	label.add_theme_color_override("font_color", Color(0.95, 0.74, 0.69, 1.0))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _body(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.88, 1.0))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_button(text: String, action_id: String, callback: Callable, compact: bool = false) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(62.0 if compact else 0.0, 48.0 if compact else 56.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18 if compact else 20)
	button.pressed.connect(callback.bind(action_id))
	return button


func _rebuild_box(box: VBoxContainer) -> void:
	for child: Node in box.get_children():
		child.queue_free()


func _emit_bag_action(action_id: String) -> void:
	bag_action.emit(action_id)


func _emit_device_action(action_id: String) -> void:
	device_action.emit(action_id)


func _emit_hub_action(action_id: String) -> void:
	hub_action.emit(action_id)


func _emit_final_choice(action_id: String) -> void:
	choice_panel.hide()
	modal_open = false
	final_choice.emit(action_id)


func _sticker_symbol(ending_id: String) -> String:
	match ending_id:
		"jump":
			return "↓"
		"leave":
			return "□"
		"perfect":
			return "○"
		"absurd":
			return "!?"
	return "?"


func _sticker_color(ending_id: String) -> Color:
	match ending_id:
		"jump":
			return Color(0.38, 0.05, 0.08, 1.0)
		"leave":
			return Color(0.08, 0.2, 0.16, 1.0)
		"perfect":
			return Color(0.2, 0.2, 0.22, 1.0)
		"absurd":
			return Color(0.72, 0.12, 0.55, 1.0)
	return Color(0.15, 0.15, 0.15, 1.0)


func _episode_title(episode_id: String) -> String:
	match episode_id:
		"mirror_walk":
			return "Коридор без отражения"
		"pink_teeth":
			return "Розовые зубы города"
		"assembly_line":
			return "Конвейер правильных деталей"
		_:
			return episode_id.replace("_", " ")
