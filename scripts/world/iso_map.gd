extends Node2D

# Изометрическая стилизованная карта поместья NoblePunk.
# Рисует ландшафт, здания, анимации, дым, листья, жителей, прогресс-бары и свет ночью.

const TILE_W := 148.0
const TILE_H := 74.0
const SKIRT_H := 16.0

@onready var canvas_mod: CanvasModulate = $CanvasModulate

var cam_pos := Vector2(0, 0)      # В координатах неповёрнутой сетки (iso coords!)
var cam_zoom := 1.0
var _target_zoom := 1.0
var cam_angle := 0.0
var _target_angle := 0.0
var _last_sort_angle := 999.0
var _dragging := false
var _drag_moved := false
var _drag_start := Vector2.ZERO
var _cam_start := Vector2.ZERO
var _hover_coord := Vector2i(999, 999)
var _touches := {}
var _pinch_dist := 0.0
var _pinch_angle := 0.0
var _time := 0.0

var _smoke: Array = []      # {pos, vel, life, max_life, size, color}
var _leaves: Array = []     # {pos, vel, phase, size, color}
var _popups: Array = []     # {pos, text, color, life, max_life}
var _glow_layer: Node2D
var _rng := RandomNumberGenerator.new()

# Направление сортировки (от дальних к ближним)
var _sorted_coords: Array[Vector2i] = []

func _ready() -> void:
	_rng.randomize()
	_rebuild_sort_order()
	_init_leaves()

	# Отдельный слой свечений поверх затемнения ночи
	_glow_layer = _GlowDrawer.new(self)
	_glow_layer.z_index = 20
	add_child(_glow_layer)

	GameState.fx_event.connect(_on_fx_event)
	GameState.state_changed.connect(_on_state_changed)
	GameState.night_light_triggered.connect(_on_night_light_triggered)
	_center_camera(false)

func _on_state_changed() -> void:
	if _sorted_coords.size() != GameState.tiles.size():
		_rebuild_sort_order()
	queue_redraw()
	if _glow_layer:
		_glow_layer.queue_redraw()

func _on_night_light_triggered() -> void:
	_popups.append({
		"iso": Vector2(-2, 3),
		"offset": Vector2(0, -68),
		"text": "★ Огонёк в старом поместье!",
		"color": Color(1.0, 0.78, 0.34),
		"life": 0.0,
		"max_life": 3.8,
	})

func _on_fx_event(event_type: String, coord: Vector2i, text: String) -> void:
	var col := Color(0.95, 0.88, 0.65)
	match event_type:
		"good": col = Color(0.56, 0.92, 0.60)
		"bad": col = Color(0.98, 0.44, 0.38)
		"alert": col = Color(1.0, 0.76, 0.32)
		"loot": col = Color(0.98, 0.88, 0.48)
		"story": col = Color(0.88, 0.78, 0.98)
	_popups.append({
		"iso": Vector2(coord.x, coord.y),
		"offset": Vector2(0, -56),
		"text": text,
		"color": col,
		"life": 0.0,
		"max_life": 2.8,
	})

func focus_tile(coord: Vector2i) -> void:
	cam_pos = Vector2(coord.x, coord.y)
	GameState.select_tile(coord)

func rotate_by_degrees(deg: float) -> void:
	_target_angle += deg_to_rad(deg)
	AudioManager.play_sfx("click")

func zoom_by(delta_z: float) -> void:
	_target_zoom = clamp(_target_zoom + delta_z, 0.55, 1.95)

func reset_camera() -> void:
	cam_pos = Vector2(0.15, 0.75)
	_target_angle = 0.0
	_target_zoom = 0.95
	AudioManager.play_sfx("click")

func _center_camera(reset_zoom: bool = true) -> void:
	cam_pos = Vector2(0.15, 0.75)
	if reset_zoom:
		_target_zoom = 0.95
		cam_zoom = 0.95
		_target_angle = 0.0
		cam_angle = 0.0

func _rebuild_sort_order() -> void:
	_sorted_coords.clear()
	for c in GameState.tiles.keys():
		_sorted_coords.append(c)
	_resort_by_angle()

func _resort_by_angle() -> void:
	_last_sort_angle = cam_angle
	var cs := cos(cam_angle)
	var sn := sin(cam_angle)
	_sorted_coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ra_x := float(a.x) * cs - float(a.y) * sn
		var ra_y := float(a.x) * sn + float(a.y) * cs
		var rb_x := float(b.x) * cs - float(b.y) * sn
		var rb_y := float(b.x) * sn + float(b.y) * cs
		var da := ra_x + ra_y
		var db := rb_x + rb_y
		if absf(da - db) > 0.001:
			return da < db
		return ra_x < rb_x
	)

func _init_leaves() -> void:
	_leaves.clear()
	var palette := [
		Color(0.76, 0.46, 0.18, 0.65),
		Color(0.82, 0.62, 0.24, 0.58),
		Color(0.62, 0.30, 0.18, 0.55),
		Color(0.46, 0.54, 0.24, 0.48),
	]
	for i in range(28):
		_leaves.append({
			"pos": Vector2(_rng.randf_range(-620, 620), _rng.randf_range(-240, 520)),
			"vel": Vector2(_rng.randf_range(12, 28), _rng.randf_range(8, 20)),
			"phase": _rng.randf_range(0, TAU),
			"size": _rng.randf_range(2.6, 5.2),
			"color": palette[_rng.randi_range(0, palette.size() - 1)],
		})

func _rotate_iso(c: Vector2) -> Vector2:
	var cs := cos(cam_angle)
	var sn := sin(cam_angle)
	return Vector2(c.x * cs - c.y * sn, c.x * sn + c.y * cs)

func _unrotate_iso(rc: Vector2) -> Vector2:
	var cs := cos(-cam_angle)
	var sn := sin(-cam_angle)
	return Vector2(rc.x * cs - rc.y * sn, rc.x * sn + rc.y * cs)

func _iso_to_world(c: Vector2) -> Vector2:
	var rc := _rotate_iso(c)
	return Vector2((rc.x - rc.y) * (TILE_W * 0.5), (rc.x + rc.y) * (TILE_H * 0.5))

func _screen_to_world(sp: Vector2) -> Vector2:
	var vp := get_viewport_rect().size * 0.5
	return (sp - vp) / cam_zoom + _iso_to_world(cam_pos)

func _world_to_iso(wp: Vector2) -> Vector2:
	var hx := wp.x / (TILE_W * 0.5)
	var hy := wp.y / (TILE_H * 0.5)
	var rc := Vector2((hy + hx) * 0.5, (hy - hx) * 0.5)
	return _unrotate_iso(rc)

func _world_delta_to_iso(delta_world: Vector2) -> Vector2:
	var hx := delta_world.x / (TILE_W * 0.5)
	var hy := delta_world.y / (TILE_H * 0.5)
	var rc := Vector2((hy + hx) * 0.5, (hy - hx) * 0.5)
	return _unrotate_iso(rc)

func _pick_tile(screen_pos: Vector2) -> Vector2i:
	var wp := _screen_to_world(screen_pos)
	var iso := _world_to_iso(wp)
	var base := Vector2i(roundi(iso.x), roundi(iso.y))
	if GameState.tiles.has(base):
		return base
	return Vector2i(999, 999)

func _clamp_cam_pos() -> void:
	cam_pos.x = clampf(cam_pos.x, -4.5, 4.5)
	cam_pos.y = clampf(cam_pos.y, -3.5, 5.0)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.in_main_menu:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 2:
				var pts: Array = _touches.values()
				var p0: Vector2 = pts[0]
				var p1: Vector2 = pts[1]
				_pinch_dist = p0.distance_to(p1)
				_pinch_angle = (p1 - p0).angle()
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_pinch_dist = 0.0
		return
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var dist: float = p0.distance_to(p1)
			var ang: float = (p1 - p0).angle()
			if _pinch_dist > 10.0:
				var delta_z: float = (dist - _pinch_dist) * 0.004
				_target_zoom = clamp(_target_zoom + delta_z, 0.55, 1.95)
				var da := wrapf(ang - _pinch_angle, -PI, PI)
				_target_angle += da * 1.15
			_pinch_dist = dist
			_pinch_angle = ang
			_drag_moved = true
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo and ek.keycode == KEY_R:
			reset_camera()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clamp(_target_zoom + 0.12, 0.55, 1.95)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clamp(_target_zoom - 0.12, 0.55, 1.95)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_start = mb.position
				_cam_start = cam_pos
			else:
				if _dragging and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT:
					var picked := _pick_tile(mb.position)
					if picked.x != 999:
						GameState.select_tile(picked)
						AudioManager.play_sfx("click")
				_dragging = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			var diff := mm.position - _drag_start
			if diff.length() > 8.0:
				_drag_moved = true
			cam_pos = _cam_start - _world_delta_to_iso(diff / cam_zoom)
			_clamp_cam_pos()
		else:
			_hover_coord = _pick_tile(mm.position)

func _process(delta: float) -> void:
	_time += delta

	if GameState.in_main_menu:
		# Плавный кинематографический облёт поместья в главном меню
		cam_pos = Vector2(0.15, 0.65)
		_target_angle = _time * 0.08
		cam_angle = _target_angle
		_target_zoom = 0.96
		cam_zoom = lerpf(cam_zoom, _target_zoom, delta * 3.0)
	else:
		# Поворот камеры клавишами Q / E
		if Input.is_key_pressed(KEY_Q):
			_target_angle += delta * 1.5
		if Input.is_key_pressed(KEY_E):
			_target_angle -= delta * 1.5

		# Управление движением с клавиатуры (относительно текущего угла!)
		var move := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1
		if move != Vector2.ZERO:
			var step_world := move.normalized() * (440.0 / cam_zoom) * delta
			cam_pos += _world_delta_to_iso(step_world)
			_clamp_cam_pos()

		cam_zoom = lerpf(cam_zoom, _target_zoom, clampf(delta * 10.0, 0.0, 1.0))
		cam_angle = lerpf(cam_angle, _target_angle, clampf(delta * 8.5, 0.0, 1.0))

	if absf(cam_angle - _last_sort_angle) > 0.01:
		_resort_by_angle()

	# Применяем трансформацию камеры
	var vp := get_viewport_rect().size * 0.5
	position = vp - _iso_to_world(cam_pos) * cam_zoom
	scale = Vector2(cam_zoom, cam_zoom)

	# Атмосферное освещение дня и ночи
	_update_day_night_tint()
	_update_particles(delta)
	queue_redraw()
	if _glow_layer:
		_glow_layer.queue_redraw()

func _get_night_factor() -> float:
	if GameState.in_main_menu:
		return 0.52 # Атмосферные сумерки на стартовом экране
	var h := GameState.hour
	if h >= 7.0 and h <= 17.5:
		return 0.0
	if h > 17.5 and h < 21.5:
		return (h - 17.5) / 4.0
	if h >= 21.5 or h < 4.5:
		return 1.0
	return 1.0 - (h - 4.5) / 2.5

func _update_day_night_tint() -> void:
	if canvas_mod == null:
		return
	var nf := _get_night_factor()
	var day_col := Color(1.0, 0.96, 0.89)
	var dusk_col := Color(0.95, 0.68, 0.52)
	var night_col := Color(0.32, 0.36, 0.54)
	if nf < 0.5:
		canvas_mod.color = day_col.lerp(dusk_col, nf * 2.0)
	else:
		canvas_mod.color = dusk_col.lerp(night_col, (nf - 0.5) * 2.0)

func _update_particles(delta: float) -> void:
	# Дым из труб
	if _rng.randf() < delta * 6.5:
		# Хижина охотника
		if not GameState.hunter_away:
			_emit_smoke(Vector2(0, 1), Vector2(18, -50), 0.7)
		# Поместье (больше дыма, когда восстановлен кабинет)
		if GameState.study_built:
			_emit_smoke(Vector2(0, 0), Vector2(22, -94), 1.2)
		else:
			_emit_smoke(Vector2(0, 0), Vector2(-18, -82), 0.55)
		# Кузница (после возвращения кузнеца)
		if GameState.blacksmith_found:
			_emit_smoke(Vector2(1, 1), Vector2(-34, -44), 0.95, Color(0.38, 0.32, 0.28, 0.55))
		# Дымок от костерка в старом поместье (до разведки)
		if GameState.night_light_seen and not GameState.old_manor_explored:
			_emit_smoke(Vector2(-2, 3), Vector2(0, -34), 0.6, Color(0.86, 0.78, 0.68, 0.35))

	for i in range(_smoke.size() - 1, -1, -1):
		var p: Dictionary = _smoke[i]
		p["life"] += delta
		p["offset"] += p["vel"] * delta
		p["size"] += delta * 6.0
		if p["life"] >= p["max_life"]:
			_smoke.remove_at(i)

	# Осенние листья / пыльца
	for leaf in _leaves:
		leaf["phase"] += delta * 2.2
		leaf["pos"] += (leaf["vel"] + Vector2(sin(leaf["phase"]) * 12.0, 0)) * delta
		if leaf["pos"].x > 640: leaf["pos"].x = -640
		if leaf["pos"].y > 540: leaf["pos"].y = -240

	# Всплывающие подписи событий
	for i in range(_popups.size() - 1, -1, -1):
		var pp: Dictionary = _popups[i]
		pp["life"] += delta
		pp["offset"].y -= delta * 26.0
		if pp["life"] >= pp["max_life"]:
			_popups.remove_at(i)

func _emit_smoke(iso_coord: Vector2, offset: Vector2, strength: float, col: Color = Color(0.88, 0.84, 0.78, 0.42)) -> void:
	_smoke.append({
		"iso": iso_coord,
		"offset": offset + Vector2(_rng.randf_range(-3, 3), 0),
		"vel": Vector2(_rng.randf_range(6, 16), _rng.randf_range(-28, -18)) * (0.8 + 0.25 * strength),
		"life": 0.0,
		"max_life": _rng.randf_range(1.8, 2.8),
		"size": _rng.randf_range(4.0, 7.0) * strength,
		"color": col,
	})

# === ОТРИСОВКА ===
func _draw() -> void:
	# Глубокий лесной атмосферный фон за пределами карты (как на референсе)
	draw_rect(Rect2(-1800, -1200, 3600, 2600), Color(0.065, 0.088, 0.058))
	for i in range(42):
		var bx := sin(float(i) * 1.73) * 820.0
		var by := cos(float(i) * 2.19) * 520.0
		var br := 56.0 + float(i % 5) * 28.0
		var bc := Color(0.11, 0.16, 0.09, 0.24) if i % 2 == 0 else Color(0.08, 0.12, 0.07, 0.30)
		draw_circle(Vector2(bx, by), br, bc)

	# Мягкие концентрические круги (как в Frostpunk вокруг центрального поместья!)
	var center_pt := _iso_to_world(Vector2(0, 0))
	for r_i in range(1, 5):
		var rx := r_i * 195.0
		var ry := r_i * 97.5
		_draw_iso_ellipse(center_pt, rx, ry, Color(0.76, 0.62, 0.34, 0.08 - r_i * 0.012))

	# 1. Земля (все плитки)
	for coord in _sorted_coords:
		_draw_tile_base(coord, GameState.tiles[coord])

	# 1.5. Единая непрерывная река поверх земли (соединяет все речные клетки в одно целое!)
	_draw_continuous_river()

	# 2. Дорожки-тропинки между ключевыми местами
	_draw_roads()

	# 3. Объекты и здания (в правильном изометрическом порядке)
	for coord in _sorted_coords:
		_draw_tile_content(coord, GameState.tiles[coord])

	# 4. Жители (анимированные фигурки)
	_draw_walkers()

	# Дым и осенние листья
	for p in _smoke:
		var a: float = (1.0 - float(p["life"]) / float(p["max_life"])) * float(p["color"].a)
		var c: Color = p["color"]
		c.a = a
		var sp: Vector2 = _iso_to_world(p["iso"]) + (p["offset"] as Vector2)
		draw_circle(sp, float(p["size"]), c)

	for leaf in _leaves:
		var lp: Vector2 = leaf["pos"]
		var sz: float = leaf["size"]
		draw_circle(lp, sz * 0.7, leaf["color"])

	# 6. Прогресс-бары активных работ
	_draw_task_bars()

	# 7. Подсветка наведения и выбора + подписи важных локаций
	_draw_labels_and_selection()

	# 8. Всплывающие уведомления
	_draw_popups()

func _diamond(c: Vector2, hw: float = TILE_W * 0.5, hh: float = TILE_H * 0.5) -> PackedVector2Array:
	return PackedVector2Array([
		c + Vector2(0, -hh),
		c + Vector2(hw, 0),
		c + Vector2(0, hh),
		c + Vector2(-hw, 0),
	])

func _draw_iso_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 48
	for i in range(segs + 1):
		var a := float(i) / segs * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, 1.5, true)

func _tile_quad(coord: Vector2, half: float = 0.5) -> PackedVector2Array:
	return PackedVector2Array([
		_iso_to_world(coord + Vector2(-half, -half)),
		_iso_to_world(coord + Vector2(half, -half)),
		_iso_to_world(coord + Vector2(half, half)),
		_iso_to_world(coord + Vector2(-half, half)),
	])

func _draw_tile_base(coord: Vector2i, t: Dictionary) -> void:
	var c := _iso_to_world(Vector2(coord.x, coord.y))
	var kind: String = t["kind"]
	var top_col := Color(0.32, 0.38, 0.25)
	var skirt_l := Color(0.20, 0.16, 0.12)
	var skirt_r := Color(0.15, 0.12, 0.09)
	var edge_col := Color(0.42, 0.38, 0.28, 0.35)
	var height := SKIRT_H

	match kind:
		"manor":
			top_col = Color(0.44, 0.42, 0.34)
			edge_col = Color(0.78, 0.62, 0.30, 0.55)
			height = 22.0
		"village":
			top_col = Color(0.39, 0.37, 0.27)
		"hunter_hut":
			top_col = Color(0.30, 0.36, 0.23)
		"old_manor":
			top_col = Color(0.25, 0.26, 0.25)
			edge_col = Color(0.62, 0.54, 0.40, 0.32)
		"river", "river_bridge":
			top_col = Color(0.32, 0.39, 0.24) # Луговые берега по бокам реки
			height = SKIRT_H
		"field_usable":
			top_col = Color(0.44, 0.35, 0.22) if GameState.field_organized else Color(0.38, 0.40, 0.24)
		"field_wild", "field_wild_north":
			top_col = Color(0.29, 0.34, 0.21) if kind == "field_wild_north" else Color(0.29, 0.31, 0.20)
		"river_field":
			top_col = Color(0.31, 0.38, 0.23) # Поле/луг по краям речной протоки
		"forest":
			if t["cleared"]:
				top_col = Color(0.40, 0.44, 0.27)
			elif t["stumps"]:
				top_col = Color(0.35, 0.31, 0.22)
			else:
				top_col = Color(0.22, 0.30, 0.19)
		"meadow":
			top_col = Color(0.31, 0.36, 0.24)
		"meadow_locked", "locked_wild":
			top_col = Color(0.20, 0.21, 0.19)
			edge_col = Color(0.25, 0.25, 0.22, 0.18)
			height = 10.0
		"locked_sector":
			if GameState.sandbox_mode:
				top_col = Color(0.20, 0.22, 0.21)
				edge_col = Color(0.68, 0.56, 0.30, 0.42)
				height = 12.0
			else:
				top_col = Color(0.20, 0.21, 0.19)
				edge_col = Color(0.25, 0.25, 0.22, 0.18)
				height = 10.0
		"ridge":
			top_col = Color(0.36, 0.38, 0.40)
			edge_col = Color(0.58, 0.62, 0.66, 0.45)
			height = 22.0
		"wilds":
			top_col = Color(0.24, 0.26, 0.19)
			edge_col = Color(0.54, 0.46, 0.28, 0.35)

	# Лёгкая шахматная вариация
	if ((coord.x + coord.y) & 1) == 1:
		top_col = top_col.darkened(0.05)

	var d := _tile_quad(Vector2(coord.x, coord.y), 0.5)
	# Боковинки — рисуем только передние грани (работает при любом угле поворота!)
	for i in range(4):
		var a: Vector2 = d[i]
		var b: Vector2 = d[(i + 1) % 4]
		var mid := (a + b) * 0.5
		if mid.y >= c.y - 0.5:
			var sc := skirt_l if mid.x < c.x else skirt_r
			draw_colored_polygon(PackedVector2Array([a, b, b + Vector2(0, height), a + Vector2(0, height)]), sc)
	# Верх
	draw_colored_polygon(d, top_col)
	draw_polyline(PackedVector2Array([d[0], d[1], d[2], d[3], d[0]]), edge_col, 1.4, true)

	# Подсветка при наведении / выборе (подсвечиваем весь закрытый сектор сразу!)
	var sel_sid := GameState.get_sector_for_tile(GameState.selected_coord)
	var my_sid := str(t.get("sector_id", ""))
	if coord == _hover_coord and t["interactive"]:
		draw_colored_polygon(d, Color(0.95, 0.84, 0.52, 0.12))
	if coord == GameState.selected_coord:
		draw_colored_polygon(d, Color(0.98, 0.80, 0.32, 0.16))
		draw_polyline(PackedVector2Array([d[0], d[1], d[2], d[3], d[0]]), Color(0.98, 0.82, 0.36, 0.98), 4.0, true)
	elif GameState.sandbox_mode and kind == "locked_sector" and sel_sid != "" and sel_sid == my_sid:
		draw_colored_polygon(d, Color(0.96, 0.78, 0.34, 0.12))
		draw_polyline(PackedVector2Array([d[0], d[1], d[2], d[3], d[0]]), Color(0.88, 0.72, 0.34, 0.65), 2.4, true)

	# Туманная дымка на недоступных землях и закрытых секторах
	if kind == "meadow_locked" or kind == "locked_wild" or kind == "field_wild":
		draw_colored_polygon(d, Color(0.10, 0.11, 0.12, 0.26 if kind == "field_wild" else 0.42))
	elif kind == "locked_sector":
		draw_colored_polygon(d, Color(0.09, 0.12, 0.13, 0.36 if GameState.sandbox_mode else 0.42))

func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _build_river_samples() -> Array[Vector2]:
	# Непрерывное русло от северо-восточных полей -> пойма -> мост (1,0) -> мимо деревни (2,1)!
	var ctrl: Array[Vector2] = [
		Vector2(2.65, -2.15),
		Vector2(2.45, -2.05),
		Vector2(2.00, -2.00),
		Vector2(1.12, -1.96),
		Vector2(1.00, -1.00),
		Vector2(1.00, 0.00),
		Vector2(1.85, 0.82),
		Vector2(2.06, 1.04),
		Vector2(2.50, 1.48),
		Vector2(2.75, 1.72),
	]
	var out: Array[Vector2] = []
	var seg_steps := 10
	for i in range(1, ctrl.size() - 2):
		for s in range(seg_steps):
			var t := float(s) / float(seg_steps)
			out.append(_catmull_rom(ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2], t))
	out.append(ctrl[ctrl.size() - 2])
	return out

func _build_ribbon_poly(samples: Array[Vector2], half_w: float) -> PackedVector2Array:
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var n := samples.size()
	for i in range(n):
		var prev := samples[maxi(0, i - 1)]
		var next := samples[mini(n - 1, i + 1)]
		var tang := (next - prev).normalized()
		var norm := Vector2(-tang.y, tang.x)
		var g_left := samples[i] + norm * half_w
		var g_right := samples[i] - norm * half_w
		left_pts.append(_iso_to_world(g_left))
		right_pts.append(_iso_to_world(g_right))
	var poly := PackedVector2Array()
	for p in left_pts:
		poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly.append(right_pts[i])
	return poly

func _draw_continuous_river() -> void:
	var samples := _build_river_samples()
	if samples.size() < 2:
		return

	# 1. Единый песчано-галечный пляж по обеим сторонам русла
	draw_colored_polygon(_build_ribbon_poly(samples, 0.28), Color(0.64, 0.56, 0.39))
	# 2. Единое мелководье
	draw_colored_polygon(_build_ribbon_poly(samples, 0.19), Color(0.24, 0.39, 0.37))
	# 3. Единая глубокая середина реки
	draw_colored_polygon(_build_ribbon_poly(samples, 0.115), Color(0.16, 0.30, 0.33))

	# 4. Непрерывные анимированные струи течения вдоль всей реки
	var total := float(samples.size() - 1)
	for i in range(14):
		var ph := fmod(_time * 0.11 + float(i) / 14.0, 1.0)
		var fidx := ph * total
		var idx := mini(samples.size() - 2, int(fidx))
		var frac := fidx - float(idx)
		var p_curr := samples[idx].lerp(samples[idx + 1], frac)
		var tang := (samples[idx + 1] - samples[idx]).normalized()
		var norm := Vector2(-tang.y, tang.x)
		var lane := (float(i % 3) - 1.0) * 0.055
		var ga := _iso_to_world(p_curr - tang * 0.14 + norm * lane)
		var gb := _iso_to_world(p_curr + tang * 0.14 + norm * lane)
		var alpha := sin(ph * PI) * 0.55
		draw_line(ga, gb, Color(0.64, 0.84, 0.82, alpha), 2.2)

	# 5. Камыши и камешки вдоль берегов
	for i in range(4, samples.size() - 3, 6):
		var tang := (samples[i + 1] - samples[i - 1]).normalized()
		var norm := Vector2(-tang.y, tang.x)
		var side := -1.0 if (i % 12 == 4) else 1.0
		var reed_g := samples[i] + norm * (side * 0.25)
		var rp := _iso_to_world(reed_g)
		draw_line(rp, rp + Vector2(-2, -9), Color(0.25, 0.40, 0.20), 1.8)
		draw_line(rp, rp + Vector2(2, -10), Color(0.32, 0.46, 0.22), 1.6)
		var peb_p := _iso_to_world(samples[i] - norm * (side * 0.21))
		draw_circle(peb_p, 2.2, Color(0.46, 0.43, 0.39))

func _draw_roads() -> void:
	var road_col := Color(0.52, 0.43, 0.30, 0.55)
	var pairs := [
		[Vector2(0, 0), Vector2(1, 1)],
		[Vector2(0, 0), Vector2(0, 1)],
		[Vector2(1, 1), Vector2(1, 0)],
		[Vector2(1, 0), Vector2(2, -1)],
		[Vector2(0, 1), Vector2(-1, 1)],
	]
	for pair in pairs:
		var p1 := _iso_to_world(pair[0])
		var p2 := _iso_to_world(pair[1])
		draw_line(p1, p2, road_col, 6.0, true)

func _draw_tile_content(coord: Vector2i, t: Dictionary) -> void:
	var c := _iso_to_world(Vector2(coord.x, coord.y))
	match t["kind"]:
		"manor":
			_draw_manor(c)
		"village":
			_draw_village(c)
		"hunter_hut":
			_draw_hunter_hut(c)
		"old_manor":
			_draw_old_manor(c)
		"river_bridge":
			_draw_bridge(c)
		"field_usable":
			_draw_usable_field(c)
		"field_wild", "field_wild_north":
			_draw_wild_field(c)
		"river_field":
			# Травка и кустики по луговым берегам поймы (не залезая в центр реки!)
			for side in [-1.0, 1.0]:
				var gp := _iso_to_world(Vector2(coord.x + sin(float(coord.x) * 2.0) * 0.18, coord.y + side * 0.37))
				draw_line(gp, gp + Vector2(-3, -6), Color(0.46, 0.54, 0.30, 0.8), 1.5)
				draw_line(gp, gp + Vector2(3, -7), Color(0.40, 0.48, 0.26, 0.8), 1.5)
		"forest":
			_draw_forest_tile(c, coord, t)
		"ridge":
			_draw_stone_deposit(c + Vector2(0, 4))
			# Жила железной руды / металла
			draw_circle(c + Vector2(-8, -4), 4.5, Color(0.72, 0.78, 0.86))
			draw_circle(c + Vector2(8, -8), 3.5, Color(0.84, 0.70, 0.42))
		"wilds":
			_draw_pine(c + Vector2(-24, 0), 0.82, float(coord.x))
			_draw_pine(c + Vector2(20, -4), 0.76, float(coord.y))
			if not GameState.arabian_horse_found:
				draw_circle(c + Vector2(0, 8), 4.5, Color(0.98, 0.84, 0.38, 0.7 + sin(_time * 4.0) * 0.25))
		"meadow":
			_draw_grass_tufts(c, coord, 4)

func _draw_box_iso(base: Vector2, w: float, d: float, h: float, col_l: Color, col_r: Color, col_t: Color) -> void:
	var p0 := base + Vector2(0, 0)
	var pl := base + Vector2(-w, -d * 0.5)
	var pr := base + Vector2(w, -d * 0.5)
	var pt := base + Vector2(0, -d)
	var up := Vector2(0, -h)
	draw_colored_polygon(PackedVector2Array([pl, p0, p0 + up, pl + up]), col_l)
	draw_colored_polygon(PackedVector2Array([p0, pr, pr + up, p0 + up]), col_r)
	draw_colored_polygon(PackedVector2Array([pt + up, pr + up, p0 + up, pl + up]), col_t)

func _draw_manor(c: Vector2) -> void:
	# Мощёный дворик (вращается вместе с картой!)
	draw_colored_polygon(_tile_quad(Vector2(0, 0), 0.39), Color(0.54, 0.50, 0.41, 0.72))

	# Конюшня (справа сзади: сгоревшие обломки или восстановленное здание + гнедая!)
	var st_pos := c + Vector2(36, -6)
	if GameState.stable_built:
		_draw_box_iso(st_pos + Vector2(0, 12), 20, 20, 22, Color(0.46, 0.30, 0.18), Color(0.36, 0.23, 0.14), Color(0.30, 0.20, 0.14))
		# Двускатная крыша конюшни
		draw_colored_polygon(PackedVector2Array([
			st_pos + Vector2(-24, -10), st_pos + Vector2(0, -28), st_pos + Vector2(24, -10), st_pos + Vector2(0, -4)
		]), Color(0.48, 0.24, 0.16))
		# Загон и гнедая лошадь!
		draw_polyline(PackedVector2Array([
			st_pos + Vector2(-10, 14), st_pos + Vector2(12, 22), st_pos + Vector2(28, 12)
		]), Color(0.56, 0.38, 0.22), 2.2)
		if GameState.horse_found:
			var bob := sin(_time * 2.5) * 1.2
			var hp := st_pos + Vector2(10, 12 + bob)
			draw_rect(Rect2(hp + Vector2(-6, -7), Vector2(12, 6)), Color(0.46, 0.24, 0.12))
			draw_circle(hp + Vector2(7, -9), 3.2, Color(0.42, 0.20, 0.10))
			draw_line(hp + Vector2(-4, -1), hp + Vector2(-4, 5), Color(0.24, 0.12, 0.08), 1.8)
			draw_line(hp + Vector2(4, -1), hp + Vector2(4, 5), Color(0.24, 0.12, 0.08), 1.8)
	else:
		# Сгоревшие балки конюшни
		draw_colored_polygon(_diamond(st_pos + Vector2(0, 10), 20, 10), Color(0.16, 0.14, 0.12))
		draw_line(st_pos + Vector2(-14, 10), st_pos + Vector2(-8, -4), Color(0.18, 0.15, 0.12), 4.0)
		draw_line(st_pos + Vector2(8, 12), st_pos + Vector2(14, 0), Color(0.20, 0.16, 0.13), 3.5)

	# Главное здание поместья (18–19 век: колонны, фасад, трубы)
	var base := c + Vector2(-8, 12)
	var wall_l := Color(0.84, 0.78, 0.64) if GameState.study_built else Color(0.68, 0.63, 0.54)
	var wall_r := Color(0.72, 0.65, 0.52) if GameState.study_built else Color(0.54, 0.49, 0.42)
	var roof := Color(0.26, 0.30, 0.34) if GameState.study_built else Color(0.28, 0.25, 0.23)

	_draw_box_iso(base, 36, 36, 48, wall_l, wall_r, roof)
	# Крыша-мансарда
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-40, -48), base + Vector2(0, -82), base + Vector2(40, -48), base + Vector2(0, -34)
	]), roof)
	draw_polyline(PackedVector2Array([
		base + Vector2(-40, -48), base + Vector2(0, -82), base + Vector2(40, -48)
	]), Color(0.18, 0.16, 0.16), 2.2)

	# Заплатка / пролом на крыше, если кабинет ещё не восстановлен
	if not GameState.study_built:
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-20, -56), base + Vector2(-6, -66), base + Vector2(0, -54), base + Vector2(-14, -48)
		]), Color(0.14, 0.11, 0.10))

	# Трубы
	draw_rect(Rect2(base + Vector2(-18, -86), Vector2(8, 20)), Color(0.45, 0.32, 0.26))
	draw_rect(Rect2(base + Vector2(12, -88), Vector2(9, 24)), Color(0.52, 0.30, 0.24) if GameState.study_built else Color(0.36, 0.28, 0.24))

	# Колонны входа
	for cx in [-12.0, -4.0, 4.0]:
		draw_line(base + Vector2(cx, -4), base + Vector2(cx, -26), Color(0.92, 0.88, 0.78), 2.6)
	# Дверь
	draw_rect(Rect2(base + Vector2(-6, -15), Vector2(10, 14)), Color(0.28, 0.18, 0.12))

	# Окна (светятся теплее, когда кабинет готов или ночью)
	var win_col := Color(0.98, 0.80, 0.40) if (_get_night_factor() > 0.25 or GameState.study_built) else Color(0.28, 0.32, 0.38)
	for wp in [Vector2(-26, -34), Vector2(-14, -30), Vector2(12, -30), Vector2(24, -34), Vector2(14, -18), Vector2(24, -22)]:
		draw_rect(Rect2(base + wp, Vector2(6, 9)), win_col)

	# Латунный флаг-герб на крыше, когда всё поместье восстановлено
	if GameState.stable_built and GameState.study_built:
		var flag_wave := sin(_time * 4.0) * 3.0
		draw_line(base + Vector2(0, -82), base + Vector2(0, -104), Color(0.82, 0.68, 0.34), 2.0)
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(0, -104), base + Vector2(16, -99 + flag_wave), base + Vector2(0, -93)
		]), Color(0.68, 0.18, 0.16))

func _draw_village(c: Vector2) -> void:
	# 6 домов (строго по ТЗ!)
	var houses := [
		Vector2(-24, -8), Vector2(4, -16), Vector2(30, -4),
		Vector2(-12, 12), Vector2(18, 12), Vector2(42, 12),
	]
	for i in range(houses.size()):
		var hp: Vector2 = c + houses[i]
		_draw_box_iso(hp, 11, 11, 12, Color(0.56, 0.44, 0.30), Color(0.44, 0.34, 0.22), Color(0.42, 0.32, 0.22))
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-13, -12), hp + Vector2(0, -23), hp + Vector2(13, -12), hp + Vector2(0, -8)
		]), Color(0.58, 0.48, 0.28) if i % 2 == 0 else Color(0.50, 0.40, 0.24))
		# Окошко
		var wc := Color(0.95, 0.78, 0.38) if _get_night_factor() > 0.3 else Color(0.24, 0.22, 0.20)
		draw_rect(Rect2(hp + Vector2(2, -9), Vector2(4, 5)), wc)

	# Кузница в деревне
	var fp := c + Vector2(-34, -2)
	_draw_box_iso(fp, 12, 12, 14, Color(0.38, 0.34, 0.32), Color(0.28, 0.24, 0.23), Color(0.24, 0.22, 0.22))
	draw_rect(Rect2(fp + Vector2(-4, -28), Vector2(6, 14)), Color(0.32, 0.28, 0.26))
	if GameState.blacksmith_found:
		# Горящее горно
		var pulse := 0.8 + sin(_time * 7.0) * 0.2
		draw_circle(fp + Vector2(5, -6), 4.0 * pulse, Color(1.0, 0.52, 0.16))

	# Повозка торговца (появляется после примирения крестьян!)
	if GameState.trader_arrived:
		var wp := c + Vector2(-4, 24)
		draw_rect(Rect2(wp + Vector2(-14, -8), Vector2(28, 10)), Color(0.46, 0.30, 0.16))
		# Полог повозки
		draw_colored_polygon(PackedVector2Array([
			wp + Vector2(-14, -8), wp + Vector2(-10, -20), wp + Vector2(10, -20), wp + Vector2(14, -8)
		]), Color(0.84, 0.76, 0.58))
		draw_line(wp + Vector2(-4, -20), wp + Vector2(-4, -8), Color(0.70, 0.20, 0.18), 2.5)
		draw_line(wp + Vector2(5, -20), wp + Vector2(5, -8), Color(0.70, 0.20, 0.18), 2.5)
		draw_circle(wp + Vector2(-9, 3), 4.0, Color(0.22, 0.15, 0.10))
		draw_circle(wp + Vector2(9, 3), 4.0, Color(0.22, 0.15, 0.10))

func _draw_hunter_hut(c: Vector2) -> void:
	# Сосны вокруг хижины
	_draw_pine(c + Vector2(-34, 4), 0.78)
	_draw_pine(c + Vector2(36, -6), 0.72)

	# Бревенчатая хижина
	var hp := c + Vector2(0, 8)
	_draw_box_iso(hp, 20, 20, 18, Color(0.48, 0.34, 0.20), Color(0.36, 0.25, 0.15), Color(0.32, 0.22, 0.14))
	draw_colored_polygon(PackedVector2Array([
		hp + Vector2(-23, -18), hp + Vector2(0, -34), hp + Vector2(23, -18), hp + Vector2(0, -10)
	]), Color(0.38, 0.32, 0.22))
	draw_rect(Rect2(hp + Vector2(14, -36), Vector2(6, 16)), Color(0.42, 0.36, 0.32))
	# Сушилка со шкурками
	draw_line(c + Vector2(-22, 16), c + Vector2(-10, 16), Color(0.42, 0.28, 0.16), 2.0)
	draw_line(c + Vector2(-20, 16), c + Vector2(-20, 23), Color(0.62, 0.44, 0.28), 3.0)
	draw_line(c + Vector2(-14, 16), c + Vector2(-14, 23), Color(0.48, 0.34, 0.22), 3.0)
	# Бутыль/бочка у крыльца, если ещё пьёт
	if not GameState.hunter_sobered:
		draw_circle(hp + Vector2(-16, 0), 4.0, Color(0.42, 0.26, 0.12))

func _draw_old_manor(c: Vector2) -> void:
	# Мрачные руины за лесом
	var bp := c + Vector2(0, 10)
	_draw_box_iso(bp + Vector2(-16, 0), 16, 16, 30, Color(0.38, 0.38, 0.36), Color(0.28, 0.28, 0.27), Color(0.24, 0.25, 0.24))
	_draw_box_iso(bp + Vector2(18, 2), 14, 14, 20, Color(0.34, 0.34, 0.32), Color(0.25, 0.25, 0.24), Color(0.22, 0.22, 0.22))
	# Сломанная арка / фронтон
	draw_colored_polygon(PackedVector2Array([
		bp + Vector2(-32, -30), bp + Vector2(-16, -46), bp + Vector2(-2, -30)
	]), Color(0.26, 0.26, 0.25))
	# Мёртвое дерево рядом
	draw_line(bp + Vector2(36, 4), bp + Vector2(32, -22), Color(0.22, 0.19, 0.16), 3.0)
	draw_line(bp + Vector2(33, -12), bp + Vector2(44, -20), Color(0.22, 0.19, 0.16), 2.0)

	# Таинственный огонёк в руинах!
	if GameState.night_light_seen and not GameState.old_manor_explored:
		var flicker := 0.75 + sin(_time * 9.0) * 0.25
		draw_circle(bp + Vector2(0, -14), 6.0 * flicker, Color(1.0, 0.68, 0.22, 0.95))

func _draw_bridge(_c: Vector2) -> void:
	# Арочный деревянный мост перекинут ПОПЕРЁК единого русла реки (от деревни к полям!)
	var bc := Vector2(1.0, 0.0)
	var a0 := _iso_to_world(bc + Vector2(-0.38, -0.14))
	var b0 := _iso_to_world(bc + Vector2(-0.38, 0.14))
	var b1 := _iso_to_world(bc + Vector2(0.38, 0.14))
	var a1 := _iso_to_world(bc + Vector2(0.38, -0.14))
	draw_colored_polygon(PackedVector2Array([a0, b0, b1, a1]), Color(0.52, 0.36, 0.20))
	# Доски настила
	for i in range(1, 5):
		var t := float(i) / 5.0
		draw_line(a0.lerp(a1, t), b0.lerp(b1, t), Color(0.34, 0.22, 0.12), 1.5)
	# Перила
	draw_line(a0 + Vector2(0, -9), a1 + Vector2(0, -9), Color(0.36, 0.24, 0.14), 2.8)
	draw_line(b0 + Vector2(0, -9), b1 + Vector2(0, -9), Color(0.36, 0.24, 0.14), 2.8)
	for i in range(4):
		var t := float(i) / 3.0
		var p1 := a0.lerp(a1, t)
		var p2 := b0.lerp(b1, t)
		draw_line(p1, p1 + Vector2(0, -9), Color(0.36, 0.24, 0.14), 2.2)
		draw_line(p2, p2 + Vector2(0, -9), Color(0.36, 0.24, 0.14), 2.2)

func _draw_usable_field(c: Vector2) -> void:
	if not GameState.field_organized:
		# Хаотичные разные грядки — "кто капусту, кто кукурузу, кто яблоки, кто морковь"!
		var patches := [
			[Vector2(-24, 0), Color(0.38, 0.62, 0.34)],
			[Vector2(2, -10), Color(0.84, 0.44, 0.16)],
			[Vector2(18, 6), Color(0.88, 0.72, 0.22)],
			[Vector2(-6, 12), Color(0.76, 0.24, 0.22)],
		]
		for p in patches:
			var pt: Vector2 = c + p[0]
			for k in range(3):
				draw_circle(pt + Vector2((k - 1) * 7, (k % 2) * 4), 4.0, p[1])
		return

	# Аккуратные вспаханные ряды с выбранной культурой!
	var cdef: Dictionary = StoryData.CROPS.get(GameState.selected_crop, {})
	var col: Color = cdef.get("color", Color(0.45, 0.68, 0.35))
	var acc: Color = cdef.get("accent", Color(0.6, 0.8, 0.4))
	for row in range(-2, 3):
		var start := c + Vector2(-30 + row * 8, -4 + row * 5)
		var finish := c + Vector2(18 + row * 8, -22 + row * 5)
		draw_line(start, finish, Color(0.28, 0.20, 0.12), 4.5)
		for s in range(5):
			var sp := start.lerp(finish, float(s) / 4.0)
			if GameState.selected_crop == "apples":
				draw_line(sp, sp + Vector2(0, -10), Color(0.36, 0.24, 0.14), 2.5)
				draw_circle(sp + Vector2(0, -13), 6.5, acc)
				draw_circle(sp + Vector2(-2, -14), 1.8, col)
				draw_circle(sp + Vector2(2, -11), 1.8, col)
			elif GameState.selected_crop == "corn":
				draw_line(sp, sp + Vector2(0, -11 + sin(_time * 2.0 + s) * 1.2), acc, 2.6)
				draw_circle(sp + Vector2(0, -8), 2.3, col)
			else:
				draw_circle(sp + Vector2(0, -2), 4.2, col)
				draw_circle(sp + Vector2(0, -4), 2.2, acc)

func _draw_wild_field(c: Vector2) -> void:
	_draw_grass_tufts(c, Vector2i(int(c.x), int(c.y)), 6)
	# Заросшие колючки/камни
	draw_circle(c + Vector2(-12, 4), 4.0, Color(0.32, 0.36, 0.20))
	draw_circle(c + Vector2(16, -4), 3.5, Color(0.42, 0.38, 0.32))

func _draw_forest_tile(c: Vector2, coord: Vector2i, t: Dictionary) -> void:
	if t["cleared"]:
		_draw_grass_tufts(c, coord, 5)
		if t["has_stone"] and not t["stone_mined"]:
			_draw_stone_deposit(c)
		return
	if t["stumps"]:
		var stump_pts := [Vector2(-24, -4), Vector2(0, -12), Vector2(22, 0), Vector2(-10, 10), Vector2(12, 14)]
		for sp in stump_pts:
			draw_rect(Rect2(c + sp + Vector2(-4, -5), Vector2(8, 6)), Color(0.42, 0.28, 0.16))
			draw_circle(c + sp + Vector2(0, -5), 4.2, Color(0.72, 0.56, 0.36))
		if t["has_stone"] and not t["stone_mined"]:
			_draw_stone_deposit(c)
		return

	# Количество деревьев зависит от оставшихся рубок (3 → 2 → 1)
	var chops: int = int(t["chops_left"])
	var spots := [
		Vector2(-28, -4), Vector2(-6, -14), Vector2(18, -8),
		Vector2(-16, 10), Vector2(8, 8), Vector2(30, 4), Vector2(0, 2),
	]
	var count := 7 if chops == 3 else (5 if chops == 2 else 3)
	for i in range(count):
		var sc := 0.85 + float((i + abs(coord.x)) % 3) * 0.12
		_draw_pine(c + spots[i], sc, float(i + coord.x * 3))

	if t["has_stone"] and not t["stone_mined"]:
		_draw_stone_deposit(c + Vector2(0, 6))
	if t["has_horse_clue"] and not GameState.horse_found:
		draw_circle(c + Vector2(0, 12), 5.0, Color(0.95, 0.78, 0.32, 0.75 + sin(_time * 4.0) * 0.2))

func _draw_stone_deposit(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-16, 4), c + Vector2(-10, -10), c + Vector2(4, -12), c + Vector2(16, 2), c + Vector2(2, 8)
	]), Color(0.56, 0.58, 0.60))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-4, 6), c + Vector2(6, -6), c + Vector2(18, 0), c + Vector2(12, 10)
	]), Color(0.44, 0.46, 0.48))

func _draw_pine(pos: Vector2, sc: float = 1.0, seed_off: float = 0.0) -> void:
	var sway := sin(_time * 1.4 + seed_off) * 1.8 * sc
	draw_rect(Rect2(pos + Vector2(-2.5 * sc, -8 * sc), Vector2(5 * sc, 9 * sc)), Color(0.28, 0.19, 0.12))
	var col_dark := Color(0.16, 0.29, 0.18)
	var col_mid := Color(0.22, 0.37, 0.22)
	var col_top := Color(0.28, 0.44, 0.26)
	draw_colored_polygon(PackedVector2Array([
		pos + Vector2(-16 * sc, -6 * sc), pos + Vector2(sway * 0.5, -24 * sc), pos + Vector2(16 * sc, -6 * sc)
	]), col_dark)
	draw_colored_polygon(PackedVector2Array([
		pos + Vector2(-13 * sc, -16 * sc), pos + Vector2(sway * 0.8, -34 * sc), pos + Vector2(13 * sc, -16 * sc)
	]), col_mid)
	draw_colored_polygon(PackedVector2Array([
		pos + Vector2(-9 * sc, -26 * sc), pos + Vector2(sway, -44 * sc), pos + Vector2(9 * sc, -26 * sc)
	]), col_top)

func _draw_grass_tufts(c: Vector2, coord: Vector2i, n: int) -> void:
	for i in range(n):
		var ox := sin(float(i * 19 + coord.x * 7)) * 34.0
		var oy := cos(float(i * 13 + coord.y * 11)) * 16.0
		var p := c + Vector2(ox, oy)
		draw_line(p, p + Vector2(-3, -6), Color(0.46, 0.52, 0.30, 0.7), 1.4)
		draw_line(p, p + Vector2(2, -7), Color(0.42, 0.48, 0.26, 0.7), 1.4)

func _draw_walkers() -> void:
	for w in GameState.walkers:
		var a := _iso_to_world(Vector2(w["from"].x, w["from"].y))
		var b := _iso_to_world(Vector2(w["to"].x, w["to"].y))
		var p := a.lerp(b, float(w["t"])) + Vector2(0, 8)
		var bounce: float = absf(sin(_time * 8.0 + p.x * 0.05)) * 2.0
		# Тень
		draw_circle(p + Vector2(0, 2), 4.0, Color(0, 0, 0, 0.28))
		# Тело
		draw_rect(Rect2(p + Vector2(-3, -10 - bounce), Vector2(6, 10)), w["color"])
		# Голова
		draw_circle(p + Vector2(0, -13 - bounce), 3.0, Color(0.88, 0.74, 0.62))
		# Шляпа/акцент
		draw_rect(Rect2(p + Vector2(-3.5, -17 - bounce), Vector2(7, 2.5)), w["accent"])

func _draw_task_bars() -> void:
	for task in GameState.active_tasks:
		var p := _iso_to_world(Vector2(task["coord"].x, task["coord"].y)) + Vector2(0, -56)
		var frac := clampf(float(task["progress"]) / max(0.01, float(task["duration"])), 0.0, 1.0)
		var bw := 64.0
		draw_rect(Rect2(p + Vector2(-bw * 0.5 - 2, -6), Vector2(bw + 4, 12)), Color(0.10, 0.08, 0.06, 0.88))
		draw_rect(Rect2(p + Vector2(-bw * 0.5, -4), Vector2(bw * frac, 8)), Color(0.88, 0.68, 0.28))
		draw_rect(Rect2(p + Vector2(-bw * 0.5 - 2, -6), Vector2(bw + 4, 12)), Color(0.76, 0.60, 0.28), false, 1.2)

func _draw_labels_and_selection() -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var marks := [
		[Vector2i(1, 1), "Деревня", true],
		[Vector2i(0, 1), "Охотник", true],
		[Vector2i(2, -1), "Поле", false],
		[Vector2i(-2, 3), "Старое поместье", false],
		[Vector2i(-2, -1), "Сев.-зап. лес", false],
		[Vector2i(1, -2), "Пойма реки", false],
	]
	for m in marks:
		var coord: Vector2i = m[0]
		var txt: String = m[1]
		var has_badge: bool = m[2]
		var p := _iso_to_world(Vector2(coord.x, coord.y))
		var pos := p + Vector2(0, -54.0)
		var fsz := 16
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
		var extra_r := 28.0 if has_badge else 0.0
		var box_w := sz.x + 26.0 + extra_r
		var box_h := 32.0
		var box := Rect2(pos - Vector2(box_w * 0.5, box_h * 0.5), Vector2(box_w, box_h))

		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.085, 0.065, 0.92)
		sb.border_color = Color(0.84, 0.65, 0.31, 0.92)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(16)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 4
		draw_style_box(sb, box)

		draw_string(font, Vector2(box.position.x + 13.0, pos.y + 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.97, 0.92, 0.80))

		if has_badge:
			var bc := Vector2(box.end.x - 16.0, pos.y)
			draw_circle(bc, 12.0, Color(0.86, 0.64, 0.24))
			draw_arc(bc, 12.0, 0, TAU, 20, Color(0.18, 0.13, 0.08), 1.6)
			# Мини-силуэт жителя внутри круглой золотой метки
			draw_circle(bc + Vector2(0, -3.5), 3.0, Color(0.16, 0.11, 0.07))
			draw_arc(bc + Vector2(0, 5.5), 5.0, PI * 1.1, TAU * 0.9, 12, Color(0.16, 0.11, 0.07), 2.2)

	# Пилюли выкупа закрытых секторов — ТОЛЬКО в режиме Песочницы!
	if GameState.sandbox_mode:
		for sid in StoryData.SANDBOX_SECTORS.keys():
			if GameState.is_sector_unlocked(sid):
				continue
			var sec: Dictionary = StoryData.SANDBOX_SECTORS[sid]
			var anc: Vector2i = sec["anchor"]
			var sp := _iso_to_world(Vector2(anc.x, anc.y)) + Vector2(0, -14.0)
			var can_buy: bool = GameState.is_sector_req_met(sid) and GameState.gold >= int(sec["cost_gold"])
			var req_ok: bool = GameState.is_sector_req_met(sid)
			var lbl := "%s · %d з." % [sec["name"], int(sec["cost_gold"])]
			var fsz := 13
			var sz := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
			var box := Rect2(sp - Vector2(sz.x * 0.5 + 12.0, 14.0), Vector2(sz.x + 24.0, 28.0))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.10, 0.085, 0.068, 0.88)
			sb.border_color = Color(0.46, 0.84, 0.54, 0.96) if can_buy else (Color(0.86, 0.68, 0.32, 0.88) if req_ok else Color(0.46, 0.44, 0.42, 0.72))
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(14)
			draw_style_box(sb, box)
			var tcol := Color(0.62, 0.94, 0.68) if can_buy else (Color(0.96, 0.88, 0.70) if req_ok else Color(0.72, 0.70, 0.68))
			draw_string(font, Vector2(box.position.x + 12.0, sp.y + 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, tcol)

	# Дополнительные маркеры событий (огонёк в руинах, лекарство)
	if GameState.night_light_seen and not GameState.old_manor_explored:
		_draw_marker(Vector2i(-2, 3), "?", Color(1.0, 0.60, 0.22))
	if GameState.has_medicine and not GameState.groom_healed and not GameState.groom_healing:
		_draw_marker(Vector2i(1, 1), "✚", Color(0.48, 0.88, 0.56))

func _draw_marker(coord: Vector2i, sym: String, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var bob := sin(_time * 4.5 + coord.x) * 4.0
	var p := _iso_to_world(Vector2(coord.x, coord.y)) + Vector2(38, -58 + bob)
	draw_circle(p, 13.0, Color(0.12, 0.09, 0.07, 0.94))
	draw_arc(p, 13.0, 0, TAU, 24, col, 2.4)
	var sz := font.get_string_size(sym, HORIZONTAL_ALIGNMENT_CENTER, -1, 17)
	draw_string(font, p + Vector2(-sz.x * 0.5, 6), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)

func _draw_popups() -> void:
	var font := ThemeDB.fallback_font
	for pp in _popups:
		var a := 1.0 - float(pp["life"]) / float(pp["max_life"])
		var col: Color = pp["color"]
		col.a = a
		var sh := Color(0, 0, 0, a * 0.85)
		var txt: String = pp["text"]
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 17)
		var base: Vector2 = _iso_to_world(pp["iso"]) + (pp["offset"] as Vector2)
		var pos: Vector2 = base - Vector2(sz.x * 0.5, 0)
		draw_string(font, pos + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, sh)
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)


# Внутренний класс для рисования свечений поверх CanvasModulate (ночь, окна, огонёк в руинах!)
class _GlowDrawer extends Node2D:
	var owner_map: Node2D
	func _init(m: Node2D) -> void:
		owner_map = m
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _draw() -> void:
		var nf: float = owner_map._get_night_factor()
		var t: float = owner_map._time
		var pulse := 0.88 + sin(t * 3.8) * 0.12

		# Окна поместья и камин
		if nf > 0.15 or GameState.study_built:
			var mp: Vector2 = owner_map._iso_to_world(Vector2(0, 0)) + Vector2(-6, -22)
			var strength := (0.28 if GameState.study_built else 0.14) * maxf(0.35, nf) * pulse
			_soft_glow(mp, 92.0 if GameState.study_built else 58.0, Color(1.0, 0.72, 0.34, strength))

		# Деревня (окна и повозка торговца)
		if nf > 0.2:
			var vp: Vector2 = owner_map._iso_to_world(Vector2(1, 1))
			_soft_glow(vp, 70.0, Color(1.0, 0.68, 0.30, 0.18 * nf * pulse))
			if GameState.blacksmith_found:
				_soft_glow(vp + Vector2(-30, -6), 34.0, Color(1.0, 0.42, 0.12, 0.28 * nf * pulse))

		# Хижина охотника
		if nf > 0.2 and not GameState.hunter_away:
			var hp: Vector2 = owner_map._iso_to_world(Vector2(0, 1)) + Vector2(0, -4)
			_soft_glow(hp, 46.0, Color(1.0, 0.62, 0.24, 0.20 * nf * pulse))

		# ТАИНСТВЕННЫЙ ОГОНЁК В СТАРОМ ПОМЕСТЬЕ (ярко виден ночью!)
		if GameState.night_light_seen and not GameState.old_manor_explored:
			var op: Vector2 = owner_map._iso_to_world(Vector2(-2, 3)) + Vector2(0, -6)
			var f := 0.72 + sin(t * 7.5) * 0.28
			_soft_glow(op, 62.0 * f, Color(1.0, 0.56, 0.14, (0.36 + 0.32 * nf) * f))
			draw_circle(op, 4.5 * f, Color(1.0, 0.90, 0.56, 0.95))

		# Фонарики у жителей ночью
		if nf > 0.45:
			for w in GameState.walkers:
				var a: Vector2 = owner_map._iso_to_world(Vector2(w["from"].x, w["from"].y))
				var b: Vector2 = owner_map._iso_to_world(Vector2(w["to"].x, w["to"].y))
				var p := a.lerp(b, float(w["t"])) + Vector2(4, -2)
				_soft_glow(p, 18.0, Color(1.0, 0.78, 0.38, 0.22 * nf))

	func _soft_glow(pos: Vector2, radius: float, col: Color) -> void:
		for i in range(4):
			var r := radius * (1.0 - float(i) * 0.22)
			var c := col
			c.a = col.a * (0.35 + float(i) * 0.2)
			draw_circle(pos, r, c)
