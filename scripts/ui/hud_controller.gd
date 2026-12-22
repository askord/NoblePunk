extends CanvasLayer

# Интерфейс NoblePunk, оформленный точно по референсу:
# тёплый тёмный дуб, двойная латунная рамка, скруглённые карточки, векторные иконки.

const C_BG := Color(0.115, 0.090, 0.068, 0.94)
const C_BG_CARD := Color(0.165, 0.132, 0.100, 0.95)
const C_BG_BTN := Color(0.205, 0.160, 0.118, 0.96)
const C_BG_BTN_HOVER := Color(0.295, 0.228, 0.156, 1.0)
const C_BG_ACTIVE := Color(0.44, 0.33, 0.15, 0.98)
const C_BRASS := Color(0.84, 0.65, 0.31)
const C_BRASS_SOFT := Color(0.48, 0.38, 0.24, 0.85)
const C_GOLD := Color(0.97, 0.81, 0.38)
const C_PARCHMENT := Color(0.96, 0.92, 0.83)
const C_MUTED := Color(0.76, 0.70, 0.60)
const C_RED := Color(0.91, 0.36, 0.30)
const C_GREEN := Color(0.46, 0.83, 0.54)
const C_PURPLE := Color(0.78, 0.62, 0.92)

@onready var world_node: Node2D = get_parent().get_node("World")

var _is_mobile := false
var _ui_scale := 1.0

# Плавающие верхние островки
var _gear_btn: Button
var _res_pill: PanelContainer
var _res_labels := {}
var _time_pill: PanelContainer
var _time_icon: UIIcon
var _time_label: Label
var _speed_buttons := {}

# Левая панель задач
var _quest_panel: PanelContainer
var _quest_scroll: ScrollContainer
var _quest_list: VBoxContainer
var _quest_title_lbl: Label
var _quest_fold_icon: UIIcon
var _quest_collapsed := false

# Правая панель выбранной клетки
var _inspector_panel: PanelContainer
var _inspector_body: VBoxContainer
var _inspector_open := true

# Нижняя часть: плавающая панель камеры + хроника + сетка 3×2
var _cam_bar: PanelContainer
var _log_panel: PanelContainer
var _log_box: VBoxContainer
var _tile_grid: GridContainer
var _sound_icon: UIIcon
var _sound_lbl: Label
var _trader_btn: Button

var _main_menu: Control
var _main_menu_close_btn: Button
var _has_active_session := false
var _modal_layer: Control
var _intro_index := 0

func _fs(base: int) -> int:
	return int(round(float(base) * _ui_scale))

func _sc(val: float) -> float:
	return val * _ui_scale

func _ready() -> void:
	_is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	# На мобильных чуть крупнее текст и кнопки; сама композиция 1-в-1 как на референсе!
	_ui_scale = 1.12 if _is_mobile else 1.0
	_quest_collapsed = false
	_inspector_open = true

	_build_top_islands()
	_build_quest_panel()
	_build_inspector_panel()
	_build_camera_bar()
	_build_bottom_area()
	_build_main_menu()
	_build_modal_layer()

	GameState.state_changed.connect(_refresh_all)
	GameState.selection_changed.connect(func(_c):
		_inspector_open = true
		_apply_inspector_visibility()
		_refresh_inspector()
	)
	GameState.time_ticked.connect(_on_time_ticked)
	GameState.log_added.connect(func(_e): _refresh_logs())
	GameState.dialogue_requested.connect(_on_dialogue_requested)
	GameState.chapter_completed.connect(_on_chapter_completed)

	get_viewport().size_changed.connect(_relayout)
	_refresh_all()
	_set_hud_visible(not GameState.in_main_menu)
	_relayout()

func _relayout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var m := 14.0
	var top_h := _sc(66.0)

	# 1. Верх-лево: шестерёнка + плашка ресурсов
	_gear_btn.position = Vector2(m, m)
	_gear_btn.size = Vector2(top_h, top_h)

	_res_pill.position = Vector2(m + top_h + 12.0, m)
	_res_pill.custom_minimum_size = Vector2(0, top_h)
	_res_pill.reset_size()
	_res_pill.size.y = top_h

	# 2. Верх-право: плашка времени и скорости
	_time_pill.custom_minimum_size = Vector2(0, top_h)
	_time_pill.reset_size()
	var tp_w := maxf(_time_pill.get_combined_minimum_size().x, _sc(380.0))
	_time_pill.size = Vector2(tp_w, top_h)
	_time_pill.position = Vector2(vp.x - m - tp_w, m)

	# 3. Низ-право: сетка 3×2 крупных кнопок-плиток
	var grid_w := minf(_sc(344.0), vp.x * 0.28)
	var grid_h := _sc(144.0)
	_tile_grid.position = Vector2(vp.x - m - grid_w, vp.y - m - grid_h)
	_tile_grid.size = Vector2(grid_w, grid_h)

	# 4. Низ-лево: хроника поместья (растягивается до сетки 3×2)
	var log_h := _sc(112.0)
	var log_w := vp.x - m * 2.0 - grid_w - 14.0
	_log_panel.position = Vector2(m, vp.y - m - log_h)
	_log_panel.size = Vector2(log_w, log_h)

	# 5. Плавающая плашка камеры над хроникой (по центру экрана)
	var cb_w := _sc(308.0)
	var cb_h := _sc(56.0)
	_cam_bar.size = Vector2(cb_w, cb_h)
	_cam_bar.position = Vector2((vp.x - cb_w) * 0.5, vp.y - m - log_h - 10.0 - cb_h * 0.55)

	# 6. Левая панель задач
	var qw := minf(_sc(356.0), vp.x * 0.29)
	var q_top := m + top_h + 14.0
	_quest_panel.position = Vector2(m, q_top)
	var q_max_h := _log_panel.position.y - q_top - 16.0
	_quest_panel.size = Vector2(qw, _sc(58.0) if _quest_collapsed else q_max_h)

	# 7. Правая панель выбранной клетки
	var iw := minf(_sc(358.0), vp.x * 0.29)
	var i_top := m + top_h + 14.0
	var i_max_h := _tile_grid.position.y - i_top - 16.0
	_inspector_panel.position = Vector2(vp.x - m - iw, i_top)
	_inspector_panel.size = Vector2(iw, i_max_h)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.in_main_menu or not (event is InputEventKey):
		return
	var ek := event as InputEventKey
	if ek.pressed and not ek.echo:
		if ek.keycode == KEY_SPACE:
			GameState.speed = 1 if GameState.speed == 0 else 0
			_refresh_speed_buttons()
		elif ek.keycode == KEY_ESCAPE:
			if _modal_layer.visible and not GameState.chapter_finished:
				_close_modal()

# === СТИЛИ ===
func _panel_style(bg: Color = C_BG, border: Color = C_BRASS, radius: int = 13, bw: int = 2, pad_x: int = 14, pad_y: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.shadow_color = Color(0, 0, 0, 0.42)
	s.shadow_size = 6
	return s

func _btn_style(bg: Color, border: Color, radius: int = 9, bw: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

func _apply_btn_theme(b: Button, border: Color = C_BRASS, bg: Color = C_BG_BTN, radius: int = 9) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", C_PARCHMENT)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.50, 0.46, 0.40))
	b.add_theme_stylebox_override("normal", _btn_style(bg, border, radius, 2))
	b.add_theme_stylebox_override("hover", _btn_style(C_BG_BTN_HOVER, C_GOLD, radius, 2))
	b.add_theme_stylebox_override("pressed", _btn_style(C_BG_ACTIVE, C_GOLD, radius, 2))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.12, 0.10, 0.09, 0.72), Color(0.32, 0.27, 0.21), radius, 1))

func _make_button(txt: String, callback: Callable, accent: Color = C_BRASS, min_h: int = 44, font_sz: int = 14) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, _sc(min_h))
	b.add_theme_font_size_override("font_size", _fs(font_sz))
	_apply_btn_theme(b, accent, C_BG_BTN, 10)
	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		callback.call()
	)
	return b

func _make_icon_action_btn(icon_id: String, txt: String, callback: Callable, accent: Color = C_BRASS, min_h: int = 50, font_sz: int = 14) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, _sc(min_h))
	_apply_btn_theme(b, accent, C_BG_BTN, 10)

	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)

	var ic := UIIcon.new(icon_id, Vector2(_sc(22), _sc(22)), C_PARCHMENT)
	h.add_child(ic)

	var lbl := _make_label(txt, font_sz, C_PARCHMENT, false)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(lbl)

	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		callback.call()
	)
	return b

func _make_icon_only_btn(icon_id: String, callback: Callable, border: Color = C_BRASS_SOFT, bg: Color = C_BG_BTN, sz: Vector2 = Vector2(48, 44), icon_sz: float = 22.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	_apply_btn_theme(b, border, bg, 10)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cc)
	cc.add_child(UIIcon.new(icon_id, Vector2(icon_sz, icon_sz), C_PARCHMENT))
	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		callback.call()
	)
	return b

func _make_label(txt: String, size: int = 14, col: Color = C_PARCHMENT, should_wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", _fs(size))
	l.add_theme_color_override("font_color", col)
	if should_wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _sep() -> HSeparator:
	var s := HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = C_BRASS_SOFT
	sb.thickness = 1
	s.add_theme_stylebox_override("separator", sb)
	return s

# === 1. ВЕРХНИЕ ОСТРОВКИ ===
func _build_top_islands() -> void:
	# Шестерёнка настроек
	_gear_btn = _make_icon_only_btn("gear", _open_settings_modal, C_BRASS, C_BG, Vector2(_sc(66), _sc(66)), _sc(30))
	add_child(_gear_btn)

	# Плашка ресурсов (как на референсе: иконка слева, подпись сверху, большое число снизу)
	_res_pill = PanelContainer.new()
	_res_pill.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS_SOFT, 14, 2, 16, 8))
	add_child(_res_pill)

	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", int(_sc(11)))
	rh.alignment = BoxContainer.ALIGNMENT_CENTER
	_res_pill.add_child(rh)

	var res_defs := [
		["wood", "wood", "Дерево"],
		["stone", "stone", "Камень"],
		["gold", "gold", "Золото"],
		["food", "food", "Еда"],
		["fur_squirrel", "fur_squirrel", "Белка"],
		["fur_muskrat", "fur_muskrat", "Ондатра"],
		["crop", "crop", "Урожай"],
		["peasants", "workers", "Рабочие"],
		["weapons", "weapon", "Оружие"],
	]
	for rd in res_defs:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 6)
		chip.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := UIIcon.new(rd[1], Vector2(_sc(24), _sc(24)), C_GOLD)
		chip.add_child(ic)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", -1)
		var l_name := _make_label(rd[2], 10, C_MUTED)
		var l_val := _make_label("0", 16, C_PARCHMENT)
		vb.add_child(l_name)
		vb.add_child(l_val)
		chip.add_child(vb)

		rh.add_child(chip)
		_res_labels[rd[0]] = l_val

	# Правая плашка времени и скорости
	_time_pill = PanelContainer.new()
	_time_pill.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS_SOFT, 14, 2, 14, 8))
	add_child(_time_pill)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	_time_pill.add_child(th)

	_time_icon = UIIcon.new("sun", Vector2(_sc(26), _sc(26)), C_GOLD)
	th.add_child(_time_icon)

	_time_label = _make_label("Д1 · 08:00", 16, C_PARCHMENT)
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	th.add_child(_time_label)

	var pause_b := _make_icon_only_btn("pause", func():
		GameState.speed = 0
		_refresh_speed_buttons()
	, C_BRASS, C_BG_BTN, Vector2(_sc(48), _sc(44)), _sc(20))
	th.add_child(pause_b)
	_speed_buttons[0] = pause_b

	for sp in [[1, "×1"], [2, "×2"], [4, "×4"]]:
		var s_val: int = sp[0]
		var b := _make_button(sp[1], func():
			GameState.speed = s_val
			_refresh_speed_buttons()
		, C_BRASS_SOFT, 44, 15)
		b.custom_minimum_size = Vector2(_sc(50), _sc(44))
		th.add_child(b)
		_speed_buttons[s_val] = b

# === 2. ЛЕВАЯ ПАНЕЛЬ ЗАДАЧ ===
func _build_quest_panel() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS, 14, 2, 12, 10))
	add_child(_quest_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	_quest_panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_quest_title_lbl = _make_label("Задачи (0/5)", 17, C_GOLD)
	_quest_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(_quest_title_lbl)

	var fold_btn := Button.new()
	fold_btn.custom_minimum_size = Vector2(_sc(36), _sc(34))
	_apply_btn_theme(fold_btn, C_BRASS, C_BG_BTN, 8)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fold_btn.add_child(cc)
	_quest_fold_icon = UIIcon.new("chev_up", Vector2(_sc(18), _sc(18)), C_PARCHMENT)
	cc.add_child(_quest_fold_icon)
	fold_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_quest_collapsed = not _quest_collapsed
		_quest_scroll.visible = not _quest_collapsed
		_quest_fold_icon.icon_name = "chev_down" if _quest_collapsed else "chev_up"
		_relayout()
	)
	hdr.add_child(fold_btn)
	root_v.add_child(hdr)

	_quest_scroll = ScrollContainer.new()
	_quest_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quest_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_quest_scroll)

	_quest_list = VBoxContainer.new()
	_quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_list.add_theme_constant_override("separation", 8)
	_quest_scroll.add_child(_quest_list)

# === 3. ПРАВАЯ ПАНЕЛЬ ВЫБРАННОЙ КЛЕТКИ ===
func _build_inspector_panel() -> void:
	_inspector_panel = PanelContainer.new()
	_inspector_panel.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS, 14, 2, 14, 12))
	add_child(_inspector_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_inspector_panel.add_child(outer)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	hdr.add_child(UIIcon.new("home", Vector2(_sc(22), _sc(22)), C_PARCHMENT))
	var h_lbl := _make_label("Выбранная клетка", 14, C_PARCHMENT)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(h_lbl)
	hdr.add_child(_make_icon_only_btn("close", func():
		_inspector_open = false
		_apply_inspector_visibility()
	, C_BRASS_SOFT, C_BG_BTN, Vector2(_sc(34), _sc(34)), _sc(16)))
	outer.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_inspector_body = VBoxContainer.new()
	_inspector_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_inspector_body)

# === 4. ПЛАВАЮЩАЯ ПАНЕЛЬ КАМЕРЫ ===
func _build_camera_bar() -> void:
	_cam_bar = PanelContainer.new()
	_cam_bar.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS, 12, 2, 8, 6))
	add_child(_cam_bar)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 7)
	_cam_bar.add_child(h)

	var btns := [
		["rot_left", func(): world_node.rotate_by_degrees(90.0), "Поворот влево"],
		["rot_right", func(): world_node.rotate_by_degrees(-90.0), "Поворот вправо"],
		["center_shield", func(): world_node.reset_camera(), "Сбросить камеру"],
		["minus", func(): world_node.zoom_by(-0.2), "Отдалить"],
		["plus", func(): world_node.zoom_by(0.2), "Приблизить"],
	]
	for cb in btns:
		var b := _make_icon_only_btn(cb[0], cb[1], C_BRASS_SOFT, C_BG_BTN, Vector2(_sc(50), _sc(42)), _sc(22))
		b.tooltip_text = cb[2]
		h.add_child(b)

# === 5. НИЖНЯЯ ЗОНА (ХРОНИКА + ПЛИТКИ 3×2) ===
func _build_bottom_area() -> void:
	# Хроника поместья
	_log_panel = PanelContainer.new()
	_log_panel.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS_SOFT, 14, 2, 16, 10))
	add_child(_log_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	_log_panel.add_child(lv)

	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 8)
	lh.add_child(UIIcon.new("chat", Vector2(_sc(18), _sc(18)), C_GOLD))
	lh.add_child(_make_label("Хроника поместья", 14, C_GOLD))
	lv.add_child(lh)

	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 3)
	lv.add_child(_log_box)

	# Правая сетка 3×2 крупных кнопок-плиток (точно как на референсе!)
	_tile_grid = GridContainer.new()
	_tile_grid.columns = 3
	_tile_grid.add_theme_constant_override("h_separation", 8)
	_tile_grid.add_theme_constant_override("v_separation", 8)
	add_child(_tile_grid)

	_tile_grid.add_child(_make_big_tile_btn("grid", "Панель", func():
		_inspector_open = not _inspector_open
		_apply_inspector_visibility()
	, C_BRASS_SOFT))

	_trader_btn = _make_big_tile_btn("scales", "Торговец", func(): _open_trader_modal("okolnaya"), C_BRASS)
	_tile_grid.add_child(_trader_btn)

	_tile_grid.add_child(_make_big_tile_btn("people", "Отношения", _open_relations_modal, C_BRASS_SOFT))

	_tile_grid.add_child(_make_big_tile_btn("save", "Сохранить", func():
		GameState.save_game()
	, C_BRASS_SOFT))

	var sound_tile := _make_sound_tile_btn()
	_tile_grid.add_child(sound_tile)

	_tile_grid.add_child(_make_big_tile_btn("menu", "В меню", func():
		_has_active_session = true
		GameState.in_main_menu = true
		_close_modal()
		_main_menu_close_btn.visible = true
		_main_menu.visible = true
		_set_hud_visible(false)
	, C_BRASS_SOFT))

func _make_big_tile_btn(icon_id: String, caption: String, callback: Callable, border: Color = C_BRASS_SOFT) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_btn_theme(b, border, C_BG_CARD, 12)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)

	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(UIIcon.new(icon_id, Vector2(_sc(26), _sc(26)), C_PARCHMENT))
	v.add_child(cc)

	var lbl := _make_label(caption, 12, C_PARCHMENT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lbl)

	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		callback.call()
	)
	return b

func _make_sound_tile_btn() -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_btn_theme(b, C_BRASS_SOFT, C_BG_CARD, 12)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)

	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sound_icon = UIIcon.new("sound_on", Vector2(_sc(26), _sc(26)), C_PARCHMENT)
	cc.add_child(_sound_icon)
	v.add_child(cc)

	_sound_lbl = _make_label("Звук: Вкл", 12, C_PARCHMENT)
	_sound_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sound_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_sound_lbl)

	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		var m := AudioManager.toggle_mute()
		_sound_icon.icon_name = "sound_off" if m else "sound_on"
		_sound_lbl.text = "Звук: Выкл" if m else "Звук: Вкл"
	)
	return b

# === МОДАЛЬНЫЙ СЛОЙ И ГЛАВНОЕ МЕНЮ ===
func _build_modal_layer() -> void:
	_modal_layer = ColorRect.new()
	_modal_layer.anchor_right = 1.0
	_modal_layer.anchor_bottom = 1.0
	_modal_layer.color = Color(0.05, 0.04, 0.03, 0.72)
	_modal_layer.visible = false
	add_child(_modal_layer)

func _build_main_menu() -> void:
	_main_menu = Control.new()
	_main_menu.anchor_right = 1.0
	_main_menu.anchor_bottom = 1.0
	add_child(_main_menu)

	var shade := ColorRect.new()
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.color = Color(0.05, 0.04, 0.03, 0.44)
	_main_menu.add_child(shade)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	_main_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(_sc(560), 330)
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.08, 0.06, 0.94), C_BRASS, 16, 3, 28, 24))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	# Верхняя строка главного меню с крестиком ✕ (для возврата в текущую игру!)
	var top_row := HBoxContainer.new()
	var emblem := _make_label("❖  XVIII – XIX ВЕК  ❖", 13, C_BRASS)
	emblem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_row.add_child(emblem)
	_main_menu_close_btn = _make_icon_only_btn("close", func():
		_main_menu.visible = false
		GameState.in_main_menu = false
		_set_hud_visible(true)
	, C_BRASS_SOFT, C_BG_BTN, Vector2(_sc(38), _sc(38)), _sc(18))
	_main_menu_close_btn.tooltip_text = "Вернуться в игру"
	_main_menu_close_btn.visible = _has_active_session
	top_row.add_child(_main_menu_close_btn)
	v.add_child(top_row)

	var title := _make_label("NOBLEPUNK", 44, C_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := _make_label("Глава I: Наследие в упадке", 17, C_PARCHMENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var desc := _make_label("Управляйте запущенным поместьем, раскройте тайну старых руин и верните себе доброе имя — или сгиньте, как мечтает ваша сестра.", 13, C_MUTED, true)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(desc)

	v.add_child(_sep())

	v.add_child(_make_button("Начать игру (Сюжет — Глава I)", func():
		_has_active_session = true
		_main_menu.visible = false
		_set_hud_visible(true)
		GameState.start_new_game()
	, C_GOLD, 48, 16))

	v.add_child(_make_button("Песочница (расширение владений)", _open_sandbox_picker, C_GREEN, 44, 15))

	if GameState.has_save_file:
		v.add_child(_make_button("Продолжить сохранение", func():
			if GameState.load_game():
				_has_active_session = true
				_main_menu.visible = false
				_set_hud_visible(true)
		, C_BRASS, 44, 15))

	var hint_txt := "Касание — выбор · Двумя пальцами — зум и поворот · Кнопки ↺ ↻ — вращение" if _is_mobile else "ЛКМ — выбор · Q/E или ↺ ↻ — поворот камеры · Колесо — зум · Пробел — пауза"
	var hint := _make_label(hint_txt, 11, C_MUTED, true)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

func _set_hud_visible(v: bool) -> void:
	_gear_btn.visible = v
	_res_pill.visible = v
	_time_pill.visible = v
	_quest_panel.visible = v
	_cam_bar.visible = v
	_log_panel.visible = v
	_tile_grid.visible = v
	_inspector_panel.visible = v and _inspector_open

func _apply_inspector_visibility() -> void:
	if not GameState.in_main_menu:
		_inspector_panel.visible = _inspector_open

# === ОБНОВЛЕНИЕ ДАННЫХ ===
func _refresh_all() -> void:
	_res_labels["wood"].text = str(GameState.wood)
	_res_labels["stone"].text = str(GameState.stone)
	_res_labels["gold"].text = str(GameState.gold)
	_res_labels["food"].text = str(int(floor(GameState.food)))
	_res_labels["fur_squirrel"].text = str(GameState.fur_squirrel)
	_res_labels["fur_muskrat"].text = str(GameState.fur_muskrat)
	_res_labels["crop"].text = str(GameState.crop_stock)
	_res_labels["peasants"].text = "%d/%d" % [GameState.get_free_peasants(), GameState.peasants_total]
	_res_labels["weapons"].text = str(GameState.weapons_count)
	_trader_btn.disabled = not GameState.trader_arrived

	_on_time_ticked(GameState.day, GameState.hour)
	_refresh_speed_buttons()
	_refresh_quests()
	_refresh_inspector()
	_refresh_logs()

func _on_time_ticked(d: int, _h: float) -> void:
	_time_icon.icon_name = "moon" if GameState.is_night() else "sun"
	_time_label.text = "Д%d · %s" % [d, GameState.get_time_string()]

func _refresh_speed_buttons() -> void:
	for sp in _speed_buttons.keys():
		var b: Button = _speed_buttons[sp]
		var active: bool = (GameState.speed == sp)
		_apply_btn_theme(b, C_GOLD if active else C_BRASS_SOFT, C_BG_ACTIVE if active else C_BG_BTN, 10)
		b.add_theme_color_override("font_color", C_GOLD if active else C_PARCHMENT)

func _refresh_quests() -> void:
	for ch in _quest_list.get_children():
		ch.queue_free()

	if GameState.sandbox_mode:
		_quest_title_lbl.text = "Сектора (%d/6)" % GameState.get_unlocked_sector_count()
		for sid in ["east_valley", "nw_grove", "north_ridge", "ne_river", "se_road", "sw_wilds"]:
			var sec: Dictionary = StoryData.SANDBOX_SECTORS[sid]
			var owned: bool = GameState.is_sector_unlocked(sid)
			var can_buy: bool = (not owned) and GameState.is_sector_req_met(sid) and GameState.gold >= int(sec["cost_gold"])
			var scard := PanelContainer.new()
			scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var border := C_GREEN if owned else (C_GOLD if can_buy else C_BRASS_SOFT)
			scard.add_theme_stylebox_override("panel", _panel_style(C_BG_CARD, border, 10, 2, 10, 7))
			scard.mouse_filter = Control.MOUSE_FILTER_STOP
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			scard.add_child(h)
			var icw := CenterContainer.new()
			icw.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icw.add_child(UIIcon.new("quest_check" if owned else "quest_diamond", Vector2(_sc(20), _sc(20)), C_GOLD if can_buy else C_MUTED))
			h.add_child(icw)
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.add_theme_constant_override("separation", 1)
			tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var lt := _make_label(sec["name"], 13, C_GREEN if owned else (C_GOLD if can_buy else C_PARCHMENT), true)
			var sub_txt := "Выкуплено!" if owned else ("%d зол. · %s" % [int(sec["cost_gold"]), sec["req_text"]])
			var ls := _make_label(sub_txt, 11, C_MUTED, true)
			lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ls.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_child(lt)
			tv.add_child(ls)
			h.add_child(tv)
			var anc: Vector2i = sec["anchor"]
			scard.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					AudioManager.play_sfx("click")
					world_node.focus_tile(anc)
			)
			_quest_list.add_child(scard)
		_quest_list.add_child(_sep())
		_quest_list.add_child(_make_label("Налог: Д%d (%d зол.) · Оплачено: %d" % [GameState.next_tax_day, GameState.get_current_tax_amount(), GameState.taxes_paid], 12, C_GOLD, true))
		_quest_list.add_child(_make_label("Металл: %d · Изб: +%d · Араб. скакун: %s" % [GameState.metal, GameState.extra_houses, "Есть!" if GameState.arabian_horse_found else "Нет"], 11, C_MUTED, true))
		return

	var done_cnt := 0
	var total_cnt := 0
	for qid in StoryData.QUEST_ORDER:
		var qst: Dictionary = GameState.quests[qid]
		if not qst["unlocked"]:
			continue
		total_cnt += 1
		var done: bool = qst["done"]
		if done:
			done_cnt += 1
		var qdef: Dictionary = StoryData.get_quest_def(qid)

		# Отдельная карточка задачи с ромбом, заголовком и подзаголовком (без обрезки!)
		var qcard := PanelContainer.new()
		qcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qcard.add_theme_stylebox_override("panel", _panel_style(C_BG_CARD, C_GREEN.darkened(0.2) if done else C_BRASS_SOFT, 10, 2, 10, 8))
		qcard.mouse_filter = Control.MOUSE_FILTER_STOP

		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qcard.add_child(h)

		var ic_wrap := CenterContainer.new()
		ic_wrap.custom_minimum_size = Vector2(_sc(24), _sc(24))
		ic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_wrap.add_child(UIIcon.new("quest_check" if done else "quest_diamond", Vector2(_sc(22), _sc(22)), C_GOLD))
		h.add_child(ic_wrap)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lt := _make_label(qdef["short"], 13, C_GREEN if done else C_PARCHMENT, true)
		lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ls := _make_label(qst["progress"], 11, C_MUTED, true)
		ls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ls.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(lt)
		tv.add_child(ls)
		h.add_child(tv)

		var target_id: String = qid
		qcard.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				AudioManager.play_sfx("click")
				_focus_quest(target_id)
		)
		_quest_list.add_child(qcard)

	_quest_title_lbl.text = "Песочница (%d/6 сект.)" % GameState.get_unlocked_sector_count() if GameState.sandbox_mode else "Задачи (%d/%d)" % [done_cnt, total_cnt]
	if GameState.sandbox_mode:
		_quest_list.add_child(_make_label("Следующий налог: Д%d (%d зол.) · Оплачено: %d" % [GameState.next_tax_day, GameState.get_current_tax_amount(), GameState.taxes_paid], 12, C_GOLD, true))
		_quest_list.add_child(_make_label("Металл: %d · Изб построено: +%d · Араб. скакун: %s" % [GameState.metal, GameState.extra_houses, "Найден!" if GameState.arabian_horse_found else "Нет"], 11, C_MUTED, true))

func _focus_quest(qid: String) -> void:
	match qid:
		"groom_horse": world_node.focus_tile(Vector2i(1, 1))
		"find_blacksmith": world_node.focus_tile(Vector2i(-2, 3))
		"organize_field": world_node.focus_tile(Vector2i(2, -1))
		"restore_manor": world_node.focus_tile(Vector2i(0, 0))
		"sober_hunter": world_node.focus_tile(Vector2i(0, 1))
		"old_manor_light": world_node.focus_tile(Vector2i(-2, 3))

func _refresh_logs() -> void:
	for ch in _log_box.get_children():
		ch.queue_free()
	var shown := mini(2, GameState.logs.size())
	for i in range(shown):
		var e: Dictionary = GameState.logs[i]
		var col := C_PARCHMENT if i == 0 else C_MUTED
		match e["kind"]:
			"good": col = C_GREEN
			"bad": col = C_RED
			"alert": col = C_GOLD
			"story": col = Color(0.88, 0.82, 0.98)
		var line := "[Д%d %02d:00] %s" % [int(e["day"]), int(e["hour"]), e["text"]]
		_log_box.add_child(_make_label(line, 13, col, true))

# === ПРАВАЯ ПАНЕЛЬ ИНСПЕКТОРА ===
func _refresh_inspector() -> void:
	for ch in _inspector_body.get_children():
		ch.queue_free()

	var coord := GameState.selected_coord
	if not GameState.tiles.has(coord):
		return
	var t: Dictionary = GameState.tiles[coord]

	_inspector_body.add_child(_make_label(t["title"], 22, C_GOLD, true))
	_inspector_body.add_child(_make_label(t["desc"], 13, C_MUTED, true))
	_inspector_body.add_child(_sep())

	match t["kind"]:
		"manor":
			_inspector_body.add_child(_make_label("Восстановление поместья:", 14, C_PARCHMENT))
			if GameState.stable_built:
				_inspector_body.add_child(_make_label("✓ Конюшня восстановлена", 14, C_GREEN))
			else:
				_inspector_body.add_child(_make_icon_action_btn("hammer", "Конюшня (500 дер.)", func(): GameState.build_stable(), C_BRASS, 50, 14))

			if GameState.study_built:
				_inspector_body.add_child(_make_label("✓ Кабинет и камин готовы", 14, C_GREEN))
			else:
				_inspector_body.add_child(_make_icon_action_btn("stone", "Кабинет и камин (200 кам., 3000 зол.)", func(): GameState.build_study(), C_BRASS, 50, 12))

			_inspector_body.add_child(_sep())
			_inspector_body.add_child(_make_label("Гнедая лошадь: %s" % ("В стойле!" if GameState.horse_found else ("Замечена (1 дн.)" if GameState.horse_spotted else "Не найдена (3 дн.)")), 13, C_GREEN if GameState.horse_found else C_PARCHMENT, true))
			_inspector_body.add_child(_make_label("Инвентарь: старое ор. %d · металл %d · ценности %d (%dз) · алк. %d" % [GameState.old_weapons, GameState.metal, GameState.valuables_count, GameState.valuables_gold, GameState.alcohol_stock], 12, C_MUTED, true))
			if GameState.arabian_horse_found:
				_inspector_body.add_child(_make_label("✓ Редкий «Арабский скакун» в стойле!", 12, C_GOLD))
			if GameState.sandbox_mode:
				_inspector_body.add_child(_make_label("Налог: %d зол. (на Д%d)" % [GameState.get_current_tax_amount(), GameState.next_tax_day], 12, C_GOLD))
			if GameState.has_dirty_water:
				_inspector_body.add_child(_make_label("✓ Есть фляга грязной речной воды", 12, C_GREEN))
			if GameState.alcohol_stock > 0:
				_inspector_body.add_child(_make_icon_action_btn("gold", "Угостить крестьян (1 алк., +Уваж.)", func(): GameState.use_alcohol_for_peasants(), C_GREEN, 44, 12))
			_inspector_body.add_child(_make_icon_action_btn("butler", "Поговорить с дворецким", _open_butler_briefing, C_GOLD, 48, 13))

		"village":
			_inspector_body.add_child(_make_label("Жителей: %d · Свободно: %d" % [GameState.peasants_total, GameState.get_free_peasants()], 13, C_PARCHMENT))
			_inspector_body.add_child(_make_label("1) Поле и крестьяне:", 14, C_GOLD))
			if not GameState.field_organized:
				_inspector_body.add_child(_make_icon_action_btn("crop", "Примирить и выбрать культуру", _open_crop_modal, C_GOLD, 48, 13))
			else:
				_inspector_body.add_child(_make_label("✓ Культура: %s" % StoryData.CROPS[GameState.selected_crop]["name"], 13, C_GREEN))

			_inspector_body.add_child(_sep())
			_inspector_body.add_child(_make_label("2) Конюх:", 14, C_GOLD))
			if GameState.horse_found:
				_inspector_body.add_child(_make_label("✓ Гнедая лошадь возвращена!", 13, C_GREEN))
			elif GameState.groom_searching_horse:
				_inspector_body.add_child(_make_label("Ищет гнедую: %.1f / %.1f дн." % [GameState.groom_search_progress, GameState.groom_search_duration], 13, C_GOLD))
			elif GameState.groom_healed:
				_inspector_body.add_child(_make_label("Конюх здоров!" + ("" if GameState.stable_built else " (Нужна конюшня!)"), 13, C_GREEN if GameState.stable_built else C_RED, true))
				var days_txt := "1 дн." if GameState.horse_spotted else "3 дн."
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Искать гнедую (%s)" % days_txt, func(): GameState.start_horse_search(), C_GOLD, 46, 13))
			elif GameState.groom_healing:
				_inspector_body.add_child(_make_label("Лечится: %.1f / %.1f дн." % [GameState.groom_heal_progress, GameState.groom_heal_duration], 13, C_GOLD))
			elif GameState.has_medicine:
				var src_t := "1.5 дн." if GameState.medicine_source == "trader" else "3 дн."
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Вылечить конюха (%s)" % src_t, func(): GameState.heal_groom_with_medicine(), C_GREEN, 46, 13))
			else:
				_inspector_body.add_child(_make_label("Нужно лекарство: из руин (охотником) или у торговца (1000 зол.).", 12, C_MUTED, true))

			_inspector_body.add_child(_sep())
			_inspector_body.add_child(_make_label("3) Кузница:", 14, C_GOLD))
			if GameState.blacksmith_found:
				_inspector_body.add_child(_make_label("✓ Кузнец в строю (Оружие: %d · Старое: %d)" % [GameState.weapons_count, GameState.old_weapons], 13, C_GREEN, true))
				var rf_btn := _make_icon_action_btn("weapon", "Перековать старое (%d зол., без мет.)" % int(StoryData.PRICES["reforge_gold"]), func(): GameState.reforge_old_weapon(), C_GOLD, 46, 12)
				rf_btn.disabled = GameState.old_weapons < 1
				_inspector_body.add_child(rf_btn)
				var forge_new := _make_icon_action_btn("hammer", "Выковать новое (1 мет., 150 зол.)", func(): GameState.forge_new_weapon(), C_GOLD if GameState.metal >= 1 else C_BRASS_SOFT, 44, 12)
				forge_new.disabled = GameState.metal < 1
				_inspector_body.add_child(forge_new)
			else:
				_inspector_body.add_child(_make_label("Кузнец пропал две недели назад.", 13, C_RED))

			_inspector_body.add_child(_sep())
			_inspector_body.add_child(_make_label("4) Развитие деревни:", 14, C_GOLD))
			_inspector_body.add_child(_make_icon_action_btn("home", "Новая изба (180д/40к → +1 раб.)", func(): GameState.build_house(), C_BRASS, 44, 12))
			if GameState.is_sector_unlocked("east_valley") and GameState.selected_crop != "":
				if GameState.workshop_built:
					_inspector_body.add_child(_make_label("✓ %s" % StoryData.CROP_WORKSHOPS[GameState.selected_crop], 12, C_GREEN, true))
				else:
					_inspector_body.add_child(_make_icon_action_btn("gold", "Мастерская (220д/80к/600з → +200з/д)", func(): GameState.build_workshop(), C_GOLD, 44, 12))

			if GameState.alcohol_stock > 0:
				_inspector_body.add_child(_make_icon_action_btn("gold", "Угостить крестьян (1 алк., +Уваж.)", func(): GameState.use_alcohol_for_peasants(), C_GREEN, 44, 12))

			if GameState.trader_arrived:
				_inspector_body.add_child(_sep())
				_inspector_body.add_child(_make_icon_action_btn("scales", "Торговый агент (маршруты)", _open_trader_modal, C_GOLD, 46, 13))

		"hunter_hut":
			var h_status := "Трезв" if GameState.hunter_method in ["magic", "threat"] else ("Пьёт, но слушается" if GameState.hunter_method == "drink" else "Беспробудно пьёт")
			var prefix := "Зовёт вас: «граф Бухчанский» (%s)." % h_status if GameState.hunter_calls_count else "Статус: %s" % h_status
			_inspector_body.add_child(_make_label(prefix, 13, C_GREEN if GameState.hunter_sobered else C_RED, true))
			_inspector_body.add_child(_make_label("Охотник: %s" % ("На задании (%s)" % GameState.hunter_away_reason if GameState.hunter_away else "В хижине, ставит силки"), 12, C_MUTED, true))
			if not GameState.hunter_sobered:
				_inspector_body.add_child(_make_icon_action_btn("chat", "Поговорить с охотником", _open_hunter_dialogue, C_GOLD, 48, 13))
			else:
				_inspector_body.add_child(_make_label("Добывает мясо, мех белок (15 зол.) и ондатр (30 зол.).", 12, C_MUTED, true))
			if GameState.hunter_knows_blacksmith and not GameState.blacksmith_found:
				_inspector_body.add_child(_make_label("Намёк: кузнец пил здесь — далеко уйти не мог.", 12, C_GOLD, true))

		"field_usable":
			if not GameState.field_organized:
				_inspector_body.add_child(_make_label("Крестьяне сажают всё подряд. Прибыли нет.", 13, C_MUTED, true))
				_inspector_body.add_child(_make_icon_action_btn("crop", "Выбрать единую культуру", _open_crop_modal, C_GOLD, 48, 13))
			else:
				var cdef: Dictionary = StoryData.CROPS[GameState.selected_crop]
				_inspector_body.add_child(_make_label("Культура: %s" % cdef["name"], 15, C_GREEN))
				_inspector_body.add_child(_make_label("Урожай: %d/дн. · Продажа: %d зол./шт." % [cdef["daily_yield"], cdef["sell_price"]], 13, C_PARCHMENT))
				_inspector_body.add_child(_make_label(cdef["future_hint"], 12, C_MUTED, true))
				if GameState.trader_arrived:
					_inspector_body.add_child(_make_icon_action_btn("scales", "Продать урожай торговцу", _open_trader_modal, C_GOLD, 46, 13))

		"forest":
			if t["busy"]:
				_inspector_body.add_child(_make_label("Здесь сейчас работают люди...", 13, C_GOLD))
			elif t["cleared"]:
				_inspector_body.add_child(_make_label("✓ Чистое поле (для будущих глав).", 13, C_GREEN, true))
			elif t["stumps"]:
				_inspector_body.add_child(_make_label("Остались пни после вырубки.", 13, C_MUTED))
				_inspector_body.add_child(_make_icon_action_btn("wood", "Корчевать пни (+50 дер.)", func(): GameState.start_clear_stumps(coord), C_GOLD, 48, 13))
			else:
				_inspector_body.add_child(_make_label("Осталось рубок: %d / 3 (+150 дер.)" % int(t["chops_left"]), 13, C_PARCHMENT))
				_inspector_body.add_child(_make_icon_action_btn("wood", "Рубить лес (+150 дер.)", func(): GameState.start_chop_forest(coord), C_GOLD, 48, 13))

			if t["has_stone"] and not t["stone_mined"] and not t["busy"]:
				_inspector_body.add_child(_sep())
				_inspector_body.add_child(_make_label("Залежь камня (+120 кам.)!", 13, C_GOLD))
				_inspector_body.add_child(_make_icon_action_btn("stone", "Добыть камень (3 дн., 3 раб.)", func(): GameState.start_mine_stone(coord), C_GOLD, 46, 12))
			elif not t["explored"] and not t["busy"]:
				_inspector_body.add_child(_sep())
				_inspector_body.add_child(_make_label("Неразведанный участок (камень, ценности, оружие):", 12, C_MUTED, true))
				var gg_f := _make_icon_action_btn("center_shield", "Разведать лично (ГГ, 1 дн.)", func(): GameState.start_gg_scout(coord), C_GOLD, 46, 12)
				gg_f.disabled = GameState.gg_away
				_inspector_body.add_child(gg_f)
				_inspector_body.add_child(_make_icon_action_btn("workers", "Крестьянин (2 еды)", func(): GameState.start_explore_biome(coord, false), C_BRASS_SOFT, 44, 13))
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Охотник (быстро)", func(): GameState.start_explore_biome(coord, true), C_BRASS_SOFT, 44, 13))

		"old_manor":
			if GameState.old_manor_explored:
				_inspector_body.add_child(_make_label("✓ Руины осмотрены. Кузнец спасён!", 13, C_GREEN, true))
			elif t["busy"]:
				_inspector_body.add_child(_make_label("Идёт осмотр развалин...", 13, C_GOLD))
			else:
				_inspector_body.add_child(_make_label("Опасно: волки и разбойники. Оружие: %d." % GameState.weapons_count, 12, C_RED, true))
				if GameState.night_light_seen:
					_inspector_body.add_child(_make_label("★ В развалинах мерцает огонёк!", 13, C_GOLD))
				var gg_om := _make_icon_action_btn("center_shield", "Пойти самому (ГГ, 1 дн.)", func(): GameState.start_gg_scout(coord), C_GOLD, 46, 12)
				gg_om.disabled = GameState.gg_away
				_inspector_body.add_child(gg_om)
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Охотник (1 дн., лекарство!)", func(): GameState.start_explore_old_manor(true), C_GOLD, 48, 12))
				_inspector_body.add_child(_make_icon_action_btn("workers", "Крестьянин (2 дн., риск)", func(): GameState.start_explore_old_manor(false), C_BRASS_SOFT, 46, 13))

		"locked_sector":
			if not GameState.sandbox_mode:
				_inspector_body.add_child(_make_label("Эти земли недоступны в сюжетной главе. Расширение территории доступно только в режиме «Песочница».", 13, C_MUTED, true))
			else:
				var sid := str(t.get("sector_id", ""))
				if StoryData.SANDBOX_SECTORS.has(sid):
					var sec: Dictionary = StoryData.SANDBOX_SECTORS[sid]
					var req_ok: bool = GameState.is_sector_req_met(sid)
					var gold_ok: bool = GameState.gold >= int(sec["cost_gold"])
					_inspector_body.add_child(_make_label("Закрытое владение", 13, C_MUTED))
					_inspector_body.add_child(_make_label("Условие: %s %s" % ["✓" if req_ok else "✗", sec["req_text"]], 13, C_GREEN if req_ok else C_RED, true))
					_inspector_body.add_child(_make_label("Цена выкупа: %d зол. (у вас %d)" % [int(sec["cost_gold"]), GameState.gold], 13, C_GOLD if gold_ok else C_RED, true))
					var buy_b := _make_icon_action_btn("gold", "Выкупить владение (%d зол.)" % int(sec["cost_gold"]), func(): GameState.buy_sector(sid), C_GREEN if (req_ok and gold_ok) else C_BRASS_SOFT, 50, 13)
					buy_b.disabled = not (req_ok and gold_ok)
					_inspector_body.add_child(buy_b)

		"ridge":
			if t["busy"]:
				_inspector_body.add_child(_make_label("Идёт добыча камня и руды...", 13, C_GOLD))
			else:
				_inspector_body.add_child(_make_label("Металл на складе: %d шт." % GameState.metal, 13, C_GOLD))
				_inspector_body.add_child(_make_icon_action_btn("stone", "Добыть (80 кам., 2 мет., 2 дн., 2 раб.)", func(): GameState.start_mine_metal(coord), C_GOLD, 48, 12))

		"wilds":
			if GameState.arabian_horse_found:
				_inspector_body.add_child(_make_label("✓ «Арабский скакун» уже найден!", 13, C_GREEN, true))
			elif t["busy"]:
				_inspector_body.add_child(_make_label("Идёт опасная разведка урочища...", 13, C_GOLD))
			else:
				_inspector_body.add_child(_make_label("Дикие земли: высокий шанс найти редкую лошадь «Арабский скакун» и разбойничий клад!", 12, C_GOLD, true))
				var gg_w := _make_icon_action_btn("center_shield", "Разведать лично (ГГ, 1 дн.)", func(): GameState.start_gg_scout(coord), C_GOLD, 46, 12)
				gg_w.disabled = GameState.gg_away
				_inspector_body.add_child(gg_w)
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Охотник (быстро)", func(): GameState.start_explore_biome(coord, true), C_BRASS, 44, 13))
				_inspector_body.add_child(_make_icon_action_btn("workers", "Крестьянин (2 еды)", func(): GameState.start_explore_biome(coord, false), C_BRASS_SOFT, 44, 13))

		"river", "river_bridge", "river_field":
			_inspector_body.add_child(_make_label("Мутная речка из леса. Без кипячения воду пить опасно.", 13, C_MUTED, true))
			if GameState.has_dirty_water:
				_inspector_body.add_child(_make_label("✓ Вы уже набрали флягу грязной воды.", 12, C_GREEN))
			elif not t["busy"]:
				var note := "Можно набрать грязную воду (для охотника!) и поискать ценности." if not GameState.hunter_sobered else "Можно осмотреть берег на предмет находок."
				_inspector_body.add_child(_make_label(note, 12, C_GOLD, true))
				var gg_rv := _make_icon_action_btn("center_shield", "Разведать лично (ГГ, 1 дн.)", func(): GameState.start_gg_scout(coord), C_GOLD, 46, 12)
				gg_rv.disabled = GameState.gg_away
				_inspector_body.add_child(gg_rv)
			if not t["explored"] and not t["busy"] and t["kind"] == "river_field":
				_inspector_body.add_child(_make_icon_action_btn("workers", "Крестьянин (2 еды)", func(): GameState.start_explore_biome(coord, false), C_BRASS_SOFT, 44, 13))

		"field_wild_north":
			_inspector_body.add_child(_make_label("Заросшее северное поле. Для посева нужен плуг (следующие главы), но можно поискать ценности и старое оружие.", 12, C_MUTED, true))
			if not t["explored"] and not t["busy"]:
				var gg_nf := _make_icon_action_btn("center_shield", "Разведать лично (ГГ, 1 дн.)", func(): GameState.start_gg_scout(coord), C_GOLD, 46, 12)
				gg_nf.disabled = GameState.gg_away
				_inspector_body.add_child(gg_nf)
				_inspector_body.add_child(_make_icon_action_btn("workers", "Крестьянин (2 еды)", func(): GameState.start_explore_biome(coord, false), C_BRASS_SOFT, 44, 13))
				_inspector_body.add_child(_make_icon_action_btn("scroll", "Охотник (быстро)", func(): GameState.start_explore_biome(coord, true), C_BRASS_SOFT, 44, 13))
			elif t["explored"]:
				_inspector_body.add_child(_make_label("✓ Участок осмотрен.", 12, C_GREEN))

		_:
			_inspector_body.add_child(_make_label("Эти участки откроются в следующих главах (II–V).", 13, C_MUTED, true))

	if GameState.active_tasks.size() > 0:
		_inspector_body.add_child(_sep())
		_inspector_body.add_child(_make_label("Текущие поручения:", 13, C_GOLD))
		for tk in GameState.active_tasks:
			var pct := int(clampf(float(tk["progress"]) / max(0.01, float(tk["duration"])), 0.0, 1.0) * 100.0)
			_inspector_body.add_child(_make_label("• %s — %d%%" % [tk["label"], pct], 12, C_PARCHMENT))

# === МОДАЛЬНЫЕ ОКНА ===
func _show_modal(content: Control) -> void:
	for ch in _modal_layer.get_children():
		ch.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var desired_w := maxf(float(content.custom_minimum_size.x), _sc(680.0))
	var panel_w := minf(desired_w, vp.x - 48.0)
	var inner_w := panel_w - 48.0

	var modal_box := PanelContainer.new()
	modal_box.add_theme_stylebox_override("panel", _panel_style(C_BG, C_BRASS, 16, 3, 24, 20))
	modal_box.custom_minimum_size = Vector2(panel_w, 0)

	# Даём контенту реальную ширину, чтобы текст разворачивался широко и НЕ сжимался в узкую колонку!
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(inner_w, 0)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(inner_w, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	modal_box.add_child(scroll)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	_modal_layer.add_child(center)
	center.add_child(modal_box)
	_modal_layer.visible = true
	GameState.paused_by_ui = true

	# После расчёта высоты текста ограничиваем высоту окна по экрану (включая прокрутку только если реально нужно)
	var fit_scroll := func():
		if not is_instance_valid(scroll) or not is_instance_valid(content):
			return
		var max_inner_h := vp.y - 104.0
		var need_h := content.get_combined_minimum_size().y
		scroll.custom_minimum_size.y = minf(max_inner_h, maxf(need_h, _sc(120.0)))
	fit_scroll.call_deferred()

func _close_modal() -> void:
	_modal_layer.visible = false
	for ch in _modal_layer.get_children():
		ch.queue_free()
	GameState.paused_by_ui = false

func _open_settings_modal() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(480), 0)
	v.add_theme_constant_override("separation", 10)

	var hdr := HBoxContainer.new()
	var title := _make_label("Настройки", 20, C_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(title)
	hdr.add_child(_make_icon_only_btn("close", _close_modal, C_BRASS_SOFT, C_BG_BTN, Vector2(_sc(38), _sc(38)), _sc(18)))
	v.add_child(hdr)
	v.add_child(_sep())

	v.add_child(_make_label("Масштаб интерфейса:", 14, C_PARCHMENT))
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 8)
	for pair in [["Компакт.", 0.92], ["Обыч.", 1.04], ["Крупн.", 1.20]]:
		var sc_val: float = pair[1]
		var b := _make_button(pair[0], func():
			_ui_scale = sc_val
			_rebuild_all_ui()
		, C_GOLD if absf(_ui_scale - sc_val) < 0.05 else C_BRASS_SOFT, 42, 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sr.add_child(b)
	v.add_child(sr)

	v.add_child(_sep())
	v.add_child(_make_label("Фоновая музыка:", 14, C_PARCHMENT))
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 8)
	mr.alignment = BoxContainer.ALIGNMENT_CENTER
	var vol_lbl := _make_label("%d%%" % int(round(AudioManager.music_volume * 100.0)), 16, C_GOLD)
	vol_lbl.custom_minimum_size = Vector2(_sc(64), 0)
	vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vol_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var minus_b := _make_icon_only_btn("minus", func():
		var nv := AudioManager.change_music_volume(-0.10)
		vol_lbl.text = "%d%%" % int(round(nv * 100.0))
	, C_BRASS, C_BG_BTN, Vector2(_sc(52), _sc(44)), _sc(22))
	var plus_b := _make_icon_only_btn("plus", func():
		var nv := AudioManager.change_music_volume(0.10)
		vol_lbl.text = "%d%%" % int(round(nv * 100.0))
	, C_BRASS, C_BG_BTN, Vector2(_sc(52), _sc(44)), _sc(22))
	var mute_m := _make_icon_action_btn("sound_on" if AudioManager.music_enabled else "sound_off", "Вкл" if AudioManager.music_enabled else "Выкл", func():
		AudioManager.toggle_music()
		_open_settings_modal()
	, C_BRASS_SOFT, 44, 13)
	mute_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mr.add_child(minus_b)
	mr.add_child(vol_lbl)
	mr.add_child(plus_b)
	mr.add_child(mute_m)
	v.add_child(mr)

	v.add_child(_sep())
	v.add_child(_make_icon_action_btn("save", "Сохранить игру", func(): GameState.save_game(), C_BRASS, 44, 14))
	v.add_child(_make_icon_action_btn("center_shield", "Сбросить камеру", func():
		world_node.reset_camera()
		_close_modal()
	, C_BRASS_SOFT, 44, 14))
	v.add_child(_make_icon_action_btn("menu", "Выйти в главное меню", func():
		_has_active_session = true
		GameState.in_main_menu = true
		_close_modal()
		_main_menu_close_btn.visible = true
		_main_menu.visible = true
		_set_hud_visible(false)
	, C_BRASS_SOFT, 44, 14))
	_show_modal(v)

func _rebuild_all_ui() -> void:
	_close_modal()
	for ch in get_children():
		ch.queue_free()
	_res_labels.clear()
	_speed_buttons.clear()
	_build_top_islands()
	_build_quest_panel()
	_build_inspector_panel()
	_build_camera_bar()
	_build_bottom_area()
	_build_main_menu()
	_build_modal_layer()
	_main_menu.visible = GameState.in_main_menu
	_set_hud_visible(not GameState.in_main_menu)
	_refresh_all()
	_relayout()

func _on_dialogue_requested(payload: Dictionary) -> void:
	match payload.get("type", ""):
		"intro":
			_intro_index = 0
			_show_intro_slide()
		"event":
			_show_event_modal(payload["speaker"], payload["portrait"], payload["title"], payload["text"])

func _show_intro_slide() -> void:
	var slide: Dictionary = StoryData.INTRO_SLIDES[_intro_index]
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(_sc(760), 0)
	h.add_theme_constant_override("separation", 22)

	var pv_wrap := VBoxContainer.new()
	pv_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	var pv := PortraitView.new()
	pv.character_id = slide["portrait"]
	pv.custom_minimum_size = Vector2(_sc(118), _sc(140))
	pv_wrap.add_child(pv)
	h.add_child(pv_wrap)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	h.add_child(v)

	v.add_child(_make_label("%s  ·  %s" % [slide["speaker"], slide["title"]], 18, C_GOLD, true))
	v.add_child(_sep())
	var body := _make_label(slide["text"], 15, C_PARCHMENT, true)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("line_spacing", 4)
	v.add_child(body)
	v.add_child(_sep())

	var foot := HBoxContainer.new()
	foot.add_child(_make_label("%d / %d" % [_intro_index + 1, StoryData.INTRO_SLIDES.size()], 13, C_MUTED))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var is_last: bool = (_intro_index == StoryData.INTRO_SLIDES.size() - 1)
	var next_b := _make_button("Взяться за дела" if is_last else "Далее →", func():
		AudioManager.play_sfx("paper")
		if is_last:
			_close_modal()
		else:
			_intro_index += 1
			_show_intro_slide()
	, C_GOLD, 46, 15)
	next_b.custom_minimum_size.x = _sc(180)
	foot.add_child(next_b)
	v.add_child(foot)

	_show_modal(h)

func _show_event_modal(speaker: String, portrait_id: String, title: String, text: String) -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(_sc(720), 0)
	h.add_theme_constant_override("separation", 20)

	var pv_wrap := VBoxContainer.new()
	pv_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	var pv := PortraitView.new()
	pv.character_id = portrait_id
	pv.custom_minimum_size = Vector2(_sc(112), _sc(132))
	pv_wrap.add_child(pv)
	h.add_child(pv_wrap)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)

	v.add_child(_make_label("%s — %s" % [speaker, title], 18, C_GOLD, true))
	v.add_child(_sep())
	var body := _make_label(text, 15, C_PARCHMENT, true)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("line_spacing", 4)
	v.add_child(body)
	v.add_child(_sep())
	v.add_child(_make_button("Принять к сведению", _close_modal, C_GOLD, 44, 15))

	_show_modal(h)

func _open_butler_briefing() -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(_sc(760), 0)
	h.add_theme_constant_override("separation", 20)

	var pv_wrap := VBoxContainer.new()
	pv_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	var pv := PortraitView.new()
	pv.character_id = "butler"
	pv.custom_minimum_size = Vector2(_sc(112), _sc(132))
	pv_wrap.add_child(pv)
	h.add_child(pv_wrap)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 9)
	h.add_child(v)

	v.add_child(_make_label("Дворецкий — Сведения и советы", 18, C_GOLD))
	v.add_child(_sep())
	var free_p := GameState.get_free_peasants()
	var sum := "День %d. Крестьян: %d (%d свободны). Налоги Главы I оплачены из накоплений тёти. Что желаете узнать, сударь?" % [GameState.day, GameState.peasants_total, free_p]
	v.add_child(_make_label(sum, 14, C_PARCHMENT, true))

	v.add_child(_make_button("Как вразумить охотника?" + (" [узнано]" if GameState.butler_hint_hunter else ""), func():
		var ans := GameState.ask_butler("hunter")
		_show_event_modal("Дворецкий", "butler", "Об охотнике", ans)
	, C_GOLD, 44, 13))

	v.add_child(_make_button("Где взять грязную воду?" + (" [узнано]" if GameState.butler_hint_water else ""), func():
		var ans := GameState.ask_butler("water")
		_show_event_modal("Дворецкий", "butler", "О речной воде", ans)
	, C_BRASS, 44, 13))

	v.add_child(_make_button("Где искать ценности и оружие?" + (" [узнано]" if GameState.butler_hint_valuables else ""), func():
		var ans := GameState.ask_butler("valuables")
		_show_event_modal("Дворецкий", "butler", "О схронах и перековке", ans)
	, C_BRASS, 44, 13))

	v.add_child(_make_button("Закрыть", _close_modal, C_BRASS_SOFT, 38, 13))
	_show_modal(h)

func _open_hunter_dialogue() -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(_sc(760), 0)
	h.add_theme_constant_override("separation", 20)

	var pv_wrap := VBoxContainer.new()
	pv_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	var pv := PortraitView.new()
	pv.character_id = "hunter"
	pv.custom_minimum_size = Vector2(_sc(112), _sc(132))
	pv_wrap.add_child(pv)
	h.add_child(pv_wrap)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 9)
	h.add_child(v)

	v.add_child(_make_label("Охотник — Разговор по душам", 18, C_GOLD))
	v.add_child(_sep())
	v.add_child(_make_label("«Ик... А, молодой барин! Зачем пожаловали? Чего вам от меня надо?»", 14, C_PARCHMENT, true))

	if GameState.butler_hint_hunter:
		v.add_child(_make_button("1) Перепить охотника [+Уважение · пьёт, но слушается]", func():
			GameState.sober_hunter("drink")
			_show_event_modal("Охотник", "hunter", "«Граф Бухчанский!»", "После четвёртой кружки охотник уважительно икнул и хлопнул вас по плечу: «Ну ты, барин, крепок! Отныне ты для меня — граф Бухчанский! Пить я, конечно, не брошу, но твои просьбы выполнять стану... Кстати, в тот день, как кузнец пропал, он сидел тут у меня, мы с ним выпили. Далеко уйти он тогда точно не мог».")
		, C_GREEN, 44, 13))

		var magic_b := _make_button("2) Обмануть «магией» (грязная вода) [+Страх]" + ("" if GameState.has_dirty_water else " — нужна грязная вода"), func():
			GameState.sober_hunter("magic")
			_show_event_modal("Охотник", "hunter", "«Проклятие старого рода!»", "Вы незаметно подлили мутную речную воду в его жбан и прошептали «заклинание». Через час он бледный выскочил из кустов, держась за живот: «Чур меня! Колдун! Слушаться буду! А кузнец? Да пили мы с ним тут у меня перед тем, как он сгинул — далеко уйти не мог!»")
		, C_PURPLE, 44, 13)
		magic_b.disabled = not GameState.has_dirty_water
		v.add_child(magic_b)
	else:
		v.add_child(_make_label("Подсказка: вы ещё плохо знаете охотника. Поговорите с дворецким в поместье, чтобы открыть хитрые способы убеждения!", 12, C_GOLD, true))

	v.add_child(_make_button("Пригрозить выселением / изгнанием [+Недоверие]", func():
		GameState.sober_hunter("threat")
		_show_event_modal("Охотник", "hunter", "Хмурое повиновение", "Охотник сплюнул под ноги: «Ладно, ваша милость, не трожь хату. Уймусь. Но добра не ждите... Кстати, кузнец пропал аккурат после того, как мы с ним выпили в моей хижине. Далеко он тогда уйти не мог».")
	, C_RED, 44, 13))

	v.add_child(_make_button("Вернуться позже", _close_modal, C_BRASS_SOFT, 36, 13))
	_show_modal(h)

func _open_crop_modal() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(740), 0)
	v.add_theme_constant_override("separation", 8)

	v.add_child(_make_label("Выбор культуры для поля", 19, C_GOLD))
	v.add_child(_make_label("В Главе I пригодно только одно поле. После выбора приедет торговец и освободятся рабочие!", 13, C_MUTED, true))
	v.add_child(_sep())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	for cid in ["cabbage", "carrot", "corn", "apples"]:
		var cdef: Dictionary = StoryData.CROPS[cid]
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", _panel_style(C_BG_CARD, cdef["color"], 10, 2, 12, 10))
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 5)
		bv.add_child(_make_label("%s · %d зол./шт." % [cdef["name"], cdef["sell_price"]], 15, C_GOLD))
		bv.add_child(_make_label("Урожай: %d ед./день" % cdef["daily_yield"], 13, C_GREEN))
		bv.add_child(_make_label(cdef["desc"], 12, C_PARCHMENT, true))
		var chosen: String = cid
		bv.add_child(_make_button("Засеять: %s" % cdef["name"], func():
			GameState.organize_field_with_crop(chosen)
			_close_modal()
		, C_GOLD, 40, 13))
		box.add_child(bv)
		grid.add_child(box)

	v.add_child(_make_button("Отмена", _close_modal, C_BRASS_SOFT, 36, 13))
	_show_modal(v)

func _open_trader_modal(selected_route: String = "okolnaya") -> void:
	if not GameState.trader_arrived:
		return
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(780), 0)
	v.add_theme_constant_override("separation", 8)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	var pv := PortraitView.new()
	pv.character_id = "trader"
	pv.custom_minimum_size = Vector2(_sc(68), _sc(80))
	hdr.add_child(pv)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(_make_label("Торговый агент — Маршруты и закупки", 19, C_GOLD))
	hv.add_child(_make_label("Золото: %d · Камень: %d · Дерево: %d · Ценности: %d (%dз) · Условия обновятся на Д%d" % [
		GameState.gold, GameState.stone, GameState.wood, GameState.valuables_count, GameState.valuables_gold, GameState.next_route_refresh_day
	], 12, C_PARCHMENT, true))
	hdr.add_child(hv)
	v.add_child(hdr)

	if GameState.special_order["active"]:
		var so: Dictionary = GameState.special_order
		var rname: String = StoryData.TRADE_ROUTES[so["route_id"]]["name"]
		var iname: String = StoryData.SPECIAL_ORDER_ITEMS[so["item_id"]]
		v.add_child(_make_label("★ ОСОБЫЙ ЗАКАЗ (+50%%, ост. %.1f дн.): «%s» ищет «%s»!" % [float(so["time_left"]), rname, iname], 13, C_GOLD, true))

	if GameState.active_deliveries.size() > 0:
		for d in GameState.active_deliveries:
			var pct := int(clampf(float(d["progress"]) / maxf(0.01, float(d["duration"])), 0.0, 1.0) * 100.0)
			v.add_child(_make_label("Обоз в «%s»: %s → +%d зол. (%d%%)" % [d["route_name"], d["item_label"], int(d["gold_reward"]), pct], 12, C_GREEN, true))

	v.add_child(_sep())
	v.add_child(_make_label("ВЫБЕРИТЕ МАРШРУТ ПРОДАЖИ:", 13, C_GOLD))
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 8)
	var route_ids := ["okolnaya", "podkhrebtovoe"]
	if GameState.is_sector_unlocked("se_road"):
		route_ids.append("county_town")
	for rid in route_ids:
		var rdef: Dictionary = StoryData.TRADE_ROUTES[rid]
		var cond: Dictionary = GameState.route_conditions[rid]
		var is_sel: bool = (selected_route == rid)
		var r_copy: String = rid
		var rb := _make_button("%s (%.1f дн. · %s)" % [rdef["name"], float(rdef["delivery_days"]), cond["note"]], func():
			_open_trader_modal(r_copy)
		, C_GOLD if is_sel else C_BRASS_SOFT, 42, 12)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rrow.add_child(rb)
	v.add_child(rrow)

	var sell_grid := GridContainer.new()
	sell_grid.columns = 2
	sell_grid.add_theme_constant_override("h_separation", 8)
	sell_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(sell_grid)

	var r_mult := func(iid: String) -> float: return GameState.get_route_multiplier(selected_route, iid)

	var val_b := _make_button("Продать ценности (%d шт., +%d зол.)" % [GameState.valuables_count, int(round(GameState.valuables_gold * r_mult.call("valuables")))], func():
		GameState.send_trade_shipment(selected_route, "valuables")
		_open_trader_modal(selected_route)
	, C_GOLD, 40, 12)
	val_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_b.disabled = GameState.valuables_gold < 1
	sell_grid.add_child(val_b)

	var sq_b := _make_icon_action_btn("fur_squirrel", "Белка (%d шт., +%d зол.)" % [GameState.fur_squirrel, int(round(GameState.fur_squirrel * 15 * r_mult.call("fur_squirrel")))], func():
		GameState.send_trade_shipment(selected_route, "fur_squirrel")
		_open_trader_modal(selected_route)
	, C_GREEN, 42, 12)
	sq_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sq_b.disabled = GameState.fur_squirrel < 1
	sell_grid.add_child(sq_b)

	var mu_b := _make_icon_action_btn("fur_muskrat", "Ондатра (%d шт., +%d зол.)" % [GameState.fur_muskrat, int(round(GameState.fur_muskrat * 30 * r_mult.call("fur_muskrat")))], func():
		GameState.send_trade_shipment(selected_route, "fur_muskrat")
		_open_trader_modal(selected_route)
	, C_GREEN, 42, 12)
	mu_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mu_b.disabled = GameState.fur_muskrat < 1
	sell_grid.add_child(mu_b)

	if GameState.selected_crop != "":
		var cdef: Dictionary = StoryData.CROPS[GameState.selected_crop]
		var cr_b := _make_button("%s (%d шт., +%d зол.)" % [cdef["name"], GameState.crop_stock, int(round(GameState.crop_stock * int(cdef["sell_price"]) * r_mult.call("crop")))], func():
			GameState.send_trade_shipment(selected_route, "crop")
			_open_trader_modal(selected_route)
		, C_GREEN, 40, 12)
		cr_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cr_b.disabled = GameState.crop_stock < 1
		sell_grid.add_child(cr_b)

	var wd_b := _make_button("Дерево 50 шт. (+%d зол.)" % int(round(90 * r_mult.call("wood"))), func():
		GameState.send_trade_shipment(selected_route, "wood")
		_open_trader_modal(selected_route)
	, C_BRASS, 40, 12)
	wd_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wd_b.disabled = GameState.wood < 50
	sell_grid.add_child(wd_b)

	var st_b := _make_button("Камень 30 шт. (+%d зол.)" % int(round(180 * r_mult.call("stone"))), func():
		GameState.send_trade_shipment(selected_route, "stone")
		_open_trader_modal(selected_route)
	, C_BRASS, 40, 12)
	st_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_b.disabled = GameState.stone < 30
	sell_grid.add_child(st_b)

	v.add_child(_sep())
	v.add_child(_make_label("КУПИТЬ (ТОВАРЫ ОБЩЕГО ПОЛЬЗОВАНИЯ):", 13, C_GOLD))
	var buy_grid := GridContainer.new()
	buy_grid.columns = 2
	buy_grid.add_theme_constant_override("h_separation", 8)
	buy_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(buy_grid)

	var w_b := _make_button("Оружие (900 зол.)", func():
		GameState.trade_buy("weapon")
		_open_trader_modal(selected_route)
	, C_GOLD, 40, 12)
	w_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_grid.add_child(w_b)

	var a_b := _make_button("Алкоголь (200 зол., +Уваж.)", func():
		GameState.trade_buy("alcohol")
		_open_trader_modal(selected_route)
	, C_GREEN, 40, 12)
	a_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_grid.add_child(a_b)

	var med_btn := _make_button("Лекарство конюху (1000 зол.)", func():
		GameState.trade_buy("medicine")
		_open_trader_modal(selected_route)
	, C_GOLD, 40, 12)
	med_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	med_btn.disabled = (GameState.groom_healed or GameState.groom_healing or GameState.has_medicine)
	buy_grid.add_child(med_btn)

	var bs_b := _make_button("Камень 50 шт. (450 зол.)", func():
		GameState.trade_buy("stone")
		_open_trader_modal(selected_route)
	, C_BRASS, 40, 12)
	bs_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_grid.add_child(bs_b)

	var bf_b := _make_button("Провизия 15 ед. (120 зол.)", func():
		GameState.trade_buy("food")
		_open_trader_modal(selected_route)
	, C_BRASS, 40, 12)
	bf_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_grid.add_child(bf_b)

	v.add_child(_make_button("Закрыть", _close_modal, C_BRASS_SOFT, 38, 13))
	_show_modal(v)

func _open_relations_modal() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(700), 0)
	v.add_theme_constant_override("separation", 7)

	v.add_child(_make_label("Отношения во владениях", 19, C_GOLD))
	v.add_child(_make_label("Все три показателя действуют одновременно. Основной — самый высокий.", 12, C_MUTED, true))
	v.add_child(_sep())

	var rows := [
		["peasants", "Крестьяне (общие)"],
		["butler", "Дворецкий"],
		["hunter", "Охотник" + (" («граф Бухчанский»)" if GameState.hunter_calls_count else "")],
		["blacksmith", "Кузнец" + (" (в деревне)" if GameState.blacksmith_found else " (пропал)")],
		["groom", "Конюх" + (" (здоров)" if GameState.groom_healed else " (сломана нога)")],
		["trader", "Торговец" + ("" if GameState.trader_arrived else " (ещё не приехал)")],
	]

	for entry in rows:
		var who: String = entry[0]
		var title: String = entry[1]
		var r: Dictionary = GameState.relations[who]
		var dom := GameState.get_dominant_status(who)
		var dcol := GameState.get_status_color(dom)

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _panel_style(C_BG_CARD, dcol.darkened(0.30), 8, 1, 12, 8))
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 3)

		var top := HBoxContainer.new()
		top.add_child(_make_label(title, 14, C_PARCHMENT))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(sp)
		top.add_child(_make_label(GameState.get_status_label(dom), 13, dcol))
		rv.add_child(top)

		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 14)
		bars.add_child(_make_label("Уважение: %d" % int(r["respect"]), 12, C_GREEN))
		bars.add_child(_make_label("Страх: %d" % int(r["fear"]), 12, C_PURPLE))
		bars.add_child(_make_label("Недоверие: %d" % int(r["discontent"]), 12, C_RED))
		rv.add_child(bars)

		row.add_child(rv)
		v.add_child(row)

	v.add_child(_make_button("Закрыть", _close_modal, C_BRASS_SOFT, 38, 13))
	_show_modal(v)

func _on_chapter_completed(_cid: int) -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(680), 0)
	v.add_theme_constant_override("separation", 10)

	v.add_child(_make_label("✦  ГЛАВА I ЗАВЕРШЕНА  ✦", 22, C_GOLD))
	v.add_child(_sep())
	v.add_child(_make_label("Поместье наконец дышит: конюшня отстроена, гнедая лошадь в стойле, камин в кабинете согревает стены, кузнец снова у наковальни, а крестьяне работают на общем поле.\n\nВы собирались наладить доход и вернуться к картам и вину... но глядя на далёкие заросшие поля и густой лес, вы понимаете: дел ещё слишком много.", 14, C_PARCHMENT, true))
	v.add_child(_sep())

	var cname: String = StoryData.CROPS.get(GameState.selected_crop, {}).get("name", "-")
	var stats := "Итоги за %d дн. · Культура: %s · Золото: %d · Жители: %d · Статус: %s" % [
		GameState.day, cname, GameState.gold, GameState.peasants_total,
		GameState.get_status_label(GameState.get_dominant_status("peasants"))
	]
	v.add_child(_make_label(stats, 13, C_GOLD, true))

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	btns.add_child(_make_button("Продолжить в песочнице", func():
		_close_modal()
		GameState.enter_sandbox_from_chapter1()
	, C_BRASS, 42, 13))
	btns.add_child(_make_button("Начать заново", func():
		_close_modal()
		GameState.start_new_game()
	, C_GOLD, 42, 13))
	v.add_child(btns)

	_show_modal(v)

func _open_sandbox_picker() -> void:
	_main_menu.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(_sc(760), 0)
	v.add_theme_constant_override("separation", 10)
	v.add_child(_make_label("Песочница — Выбор стартовой культуры", 19, C_GOLD))
	v.add_child(_make_label("Поместье уже частично восстановлено (конюшня, кузнец, торговый агент). Выкупайте 6 соседних секторов, добывайте металл, ищите редкого скакуна и платите налог раз в 7 дней!", 13, C_MUTED, true))
	v.add_child(_sep())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for cid in ["cabbage", "carrot", "corn", "apples"]:
		var cdef: Dictionary = StoryData.CROPS[cid]
		var chosen: String = cid
		var b := _make_button("%s · %s" % [cdef["name"], StoryData.CROP_WORKSHOPS[cid]], func():
			_has_active_session = true
			_close_modal()
			_main_menu.visible = false
			_set_hud_visible(true)
			GameState.start_sandbox_game(chosen)
		, cdef["color"], 52, 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	v.add_child(_make_button("Назад", func():
		_close_modal()
		if GameState.in_main_menu:
			_main_menu.visible = true
	, C_BRASS_SOFT, 38, 13))
	_show_modal(v)
