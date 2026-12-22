class_name PortraitView
extends Control

# Процедурные стилизованные портреты-медальоны 18–19 века в латунной рамке.

@export var character_id: String = "butler":
	set(v):
		character_id = v
		queue_redraw()

func _ready() -> void:
	custom_minimum_size = Vector2(96, 112)

func _draw() -> void:
	var c := size * 0.5
	var rx := minf(size.x, size.y) * 0.43
	var ry := rx * 1.16

	# Фон медальона
	var bg := Color(0.18, 0.14, 0.12)
	match character_id:
		"protagonist": bg = Color(0.24, 0.14, 0.14)
		"butler": bg = Color(0.14, 0.15, 0.20)
		"hunter": bg = Color(0.14, 0.20, 0.14)
		"blacksmith": bg = Color(0.24, 0.16, 0.11)
		"groom": bg = Color(0.20, 0.17, 0.12)
		"trader": bg = Color(0.24, 0.19, 0.12)

	_draw_ellipse(c, rx + 5, ry + 5, Color(0.76, 0.58, 0.24))
	_draw_ellipse(c, rx + 2, ry + 2, Color(0.32, 0.22, 0.10))
	_draw_ellipse(c, rx, ry, bg)

	var skin := Color(0.86, 0.72, 0.60)
	var coat := Color(0.20, 0.20, 0.24)
	var accent := Color(0.84, 0.68, 0.34)
	var hair := Color(0.28, 0.20, 0.14)

	match character_id:
		"protagonist":
			coat = Color(0.46, 0.14, 0.16)
			accent = Color(0.92, 0.88, 0.80) # жабо
			hair = Color(0.24, 0.15, 0.10)
		"butler":
			coat = Color(0.12, 0.12, 0.16)
			accent = Color(0.94, 0.92, 0.88) # галстук/воротник
			hair = Color(0.74, 0.74, 0.72) # седина
		"hunter":
			skin = Color(0.82, 0.64, 0.50)
			coat = Color(0.26, 0.34, 0.19)
			accent = Color(0.56, 0.36, 0.18) # мех
			hair = Color(0.34, 0.22, 0.12)
		"blacksmith":
			skin = Color(0.78, 0.60, 0.46)
			coat = Color(0.30, 0.24, 0.20)
			accent = Color(0.58, 0.24, 0.14)
			hair = Color(0.16, 0.13, 0.12)
		"groom":
			coat = Color(0.42, 0.30, 0.18)
			accent = Color(0.76, 0.60, 0.36)
			hair = Color(0.44, 0.30, 0.16)
		"trader":
			coat = Color(0.48, 0.34, 0.14)
			accent = Color(0.84, 0.22, 0.20)
			hair = Color(0.24, 0.18, 0.14)

	# Плечи
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-rx * 0.72, ry * 0.68),
		c + Vector2(-rx * 0.52, ry * 0.18),
		c + Vector2(rx * 0.52, ry * 0.18),
		c + Vector2(rx * 0.72, ry * 0.68),
	]), coat)
	# Воротник / жабо / акцент
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-rx * 0.20, ry * 0.18),
		c + Vector2(0, ry * 0.52),
		c + Vector2(rx * 0.20, ry * 0.18),
	]), accent)

	# Шея и голова
	draw_rect(Rect2(c + Vector2(-7, 0), Vector2(14, 16)), skin.darkened(0.08))
	_draw_ellipse(c + Vector2(0, -10), 17, 21, skin)

	# Волосы / шапка
	if character_id == "hunter":
		# Охотничья шапка с козырьком и пером
		_draw_ellipse(c + Vector2(0, -27), 21, 9, Color(0.28, 0.22, 0.15))
		draw_line(c + Vector2(14, -28), c + Vector2(24, -40), Color(0.76, 0.22, 0.18), 2.5)
	elif character_id == "trader":
		# Купеческая шляпа
		draw_rect(Rect2(c + Vector2(-15, -36), Vector2(30, 14)), Color(0.24, 0.18, 0.14))
		draw_line(c + Vector2(-24, -22), c + Vector2(24, -22), Color(0.24, 0.18, 0.14), 4.0)
	else:
		_draw_ellipse(c + Vector2(0, -24), 18, 10, hair)

	# Глаза и брови
	draw_circle(c + Vector2(-6, -11), 1.8, Color(0.14, 0.12, 0.10))
	draw_circle(c + Vector2(6, -11), 1.8, Color(0.14, 0.12, 0.10))
	draw_line(c + Vector2(-10, -16), c + Vector2(-3, -15), hair.darkened(0.2), 1.8)
	draw_line(c + Vector2(3, -15), c + Vector2(10, -16), hair.darkened(0.2), 1.8)

	# Особые детали лиц
	if character_id == "butler":
		# Монокль с цепочкой!
		draw_arc(c + Vector2(6, -11), 5.0, 0, TAU, 16, Color(0.92, 0.78, 0.40), 1.3)
		draw_line(c + Vector2(10, -8), c + Vector2(12, 16), Color(0.92, 0.78, 0.40), 1.0)
	elif character_id in ["hunter", "blacksmith", "trader"]:
		# Борода / усы
		_draw_ellipse(c + Vector2(0, 3), 13, 9, hair)
	if character_id == "protagonist":
		# Лёгкая ухмылка молодого дворянина
		draw_line(c + Vector2(-4, 0), c + Vector2(5, -2), Color(0.45, 0.22, 0.18), 1.5)
	elif character_id == "butler":
		draw_line(c + Vector2(-5, 1), c + Vector2(5, 1), Color(0.40, 0.26, 0.22), 1.5)
	elif character_id == "groom":
		draw_line(c + Vector2(-4, 1), c + Vector2(4, 0), Color(0.42, 0.26, 0.22), 1.5)

	# Тонкая внутренняя каёмка медальона
	_draw_ellipse_outline(c, rx, ry, Color(0.90, 0.74, 0.36, 0.85), 2.0)

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(32):
		var a := float(i) / 32.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := float(i) / 32.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)
