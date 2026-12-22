class_name UIIcon
extends Control

# Чёткие векторные иконки для интерфейса NoblePunk в стиле референса.
# Рисуются процедурно без внешних PNG/эмодзи — идеально резкие на любом экране Android и ПК.

@export var icon_name: String = "gear":
	set(v):
		icon_name = v
		queue_redraw()

@export var icon_color: Color = Color(0.95, 0.88, 0.74):
	set(v):
		icon_color = v
		queue_redraw()

func _init(p_name: String = "gear", p_size: Vector2 = Vector2(22, 22), p_color: Color = Color(0.95, 0.88, 0.74)) -> void:
	icon_name = p_name
	icon_color = p_color
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.42
	var col := icon_color
	var lw := maxf(1.8, s * 0.095)

	match icon_name:
		"gear":
			draw_arc(c, r * 0.52, 0, TAU, 20, col, lw * 1.1)
			draw_circle(c, r * 0.20, col)
			for i in range(8):
				var a := float(i) * TAU / 8.0
				var dir := Vector2(cos(a), sin(a))
				draw_line(c + dir * r * 0.60, c + dir * r * 0.96, col, lw * 1.35)

		"wood":
			# Молоток / топор для древесины
			draw_line(c + Vector2(-r * 0.65, r * 0.70), c + Vector2(r * 0.40, -r * 0.45), Color(0.76, 0.52, 0.28), lw * 1.15)
			var head := PackedVector2Array([
				c + Vector2(-r * 0.15, -r * 0.75),
				c + Vector2(r * 0.72, -r * 0.20),
				c + Vector2(r * 0.45, r * 0.15),
				c + Vector2(-r * 0.35, -r * 0.38),
			])
			draw_colored_polygon(head, Color(0.86, 0.82, 0.74))

		"stone":
			# Кирпичики для камня
			var bc := Color(0.78, 0.40, 0.28)
			var bc2 := Color(0.64, 0.31, 0.22)
			draw_rect(Rect2(c + Vector2(-r * 0.82, -r * 0.05), Vector2(r * 0.78, r * 0.48)), bc)
			draw_rect(Rect2(c + Vector2(r * 0.04, -r * 0.05), Vector2(r * 0.78, r * 0.48)), bc2)
			draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.60), Vector2(r * 0.84, r * 0.48)), bc.lightened(0.08))

		"gold":
			# Золотые слитки / монеты
			var gc := Color(0.96, 0.76, 0.24)
			var gc2 := Color(0.82, 0.58, 0.14)
			draw_rect(Rect2(c + Vector2(-r * 0.82, r * 0.05), Vector2(r * 0.78, r * 0.50)), gc2)
			draw_rect(Rect2(c + Vector2(r * 0.04, r * 0.05), Vector2(r * 0.78, r * 0.50)), gc)
			draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.52), Vector2(r * 0.84, r * 0.50)), gc.lightened(0.14))

		"food":
			# Буханка хлеба
			var fc := Color(0.82, 0.54, 0.28)
			draw_circle(c + Vector2(-r * 0.32, r * 0.10), r * 0.46, fc)
			draw_circle(c + Vector2(r * 0.32, r * 0.10), r * 0.46, fc)
			draw_rect(Rect2(c + Vector2(-r * 0.76, r * 0.08), Vector2(r * 1.52, r * 0.46)), fc.darkened(0.12))
			draw_line(c + Vector2(-r * 0.28, -r * 0.20), c + Vector2(-r * 0.10, r * 0.06), Color(0.56, 0.32, 0.14), lw * 0.85)
			draw_line(c + Vector2(r * 0.12, -r * 0.20), c + Vector2(r * 0.30, r * 0.06), Color(0.56, 0.32, 0.14), lw * 0.85)

		"fur":
			# Мех / шкурка (общая)
			var pelt := Color(0.76, 0.62, 0.48)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.68, -r * 0.55),
				c + Vector2(r * 0.68, -r * 0.55),
				c + Vector2(r * 0.52, r * 0.68),
				c + Vector2(0, r * 0.35),
				c + Vector2(-r * 0.52, r * 0.68),
			]), pelt)
			draw_line(c + Vector2(0, -r * 0.42), c + Vector2(0, r * 0.28), Color(0.45, 0.34, 0.24), lw * 0.8)

		"fur_squirrel":
			# Рыжая шкурка белки с пышным закрученным хвостом!
			var sq := Color(0.88, 0.46, 0.16)
			var sq_hi := Color(0.98, 0.68, 0.34)
			# Пушистый хвост (справа, вверх)
			draw_circle(c + Vector2(r * 0.44, -r * 0.18), r * 0.36, sq)
			draw_circle(c + Vector2(r * 0.30, -r * 0.50), r * 0.28, sq_hi)
			draw_circle(c + Vector2(r * 0.46, r * 0.18), r * 0.28, sq.darkened(0.08))
			# Тело и голова белки
			draw_circle(c + Vector2(-r * 0.16, r * 0.22), r * 0.38, sq)
			draw_circle(c + Vector2(-r * 0.28, -r * 0.24), r * 0.30, sq.lightened(0.06))
			# Ушки и глазик
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.48, -r * 0.46), c + Vector2(-r * 0.38, -r * 0.82), c + Vector2(-r * 0.22, -r * 0.52)
			]), sq)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.18, -r * 0.50), c + Vector2(-r * 0.04, -r * 0.80), c + Vector2(r * 0.04, -r * 0.44)
			]), sq)
			draw_circle(c + Vector2(-r * 0.40, -r * 0.26), maxf(1.2, s * 0.055), Color(0.14, 0.10, 0.08))

		"fur_muskrat":
			# Тёмно-бурая шкурка ондатры с капелькой воды (водяной зверь)!
			var mk := Color(0.42, 0.30, 0.22)
			var mk_hi := Color(0.58, 0.44, 0.33)
			# Тонкий хвостик
			draw_line(c + Vector2(r * 0.24, r * 0.46), c + Vector2(r * 0.80, r * 0.64), Color(0.24, 0.19, 0.16), lw * 0.9)
			# Тельце (вытянутое) и светлая полоска
			draw_circle(c + Vector2(-r * 0.08, r * 0.22), r * 0.42, mk)
			draw_circle(c + Vector2(-r * 0.20, -r * 0.18), r * 0.32, mk_hi)
			draw_circle(c + Vector2(-r * 0.34, -r * 0.22), maxf(1.2, s * 0.055), Color(0.12, 0.09, 0.08))
			# Маленькие круглые ушки
			draw_circle(c + Vector2(-r * 0.08, -r * 0.44), r * 0.12, mk.darkened(0.1))
			# Голубая капелька воды справа сверху (маркер «водяная ондатра»)
			var dc := c + Vector2(r * 0.54, -r * 0.36)
			draw_circle(dc + Vector2(0, r * 0.10), r * 0.22, Color(0.36, 0.72, 0.92))
			draw_colored_polygon(PackedVector2Array([
				dc + Vector2(-r * 0.20, r * 0.04), dc + Vector2(0, -r * 0.32), dc + Vector2(r * 0.20, r * 0.04)
			]), Color(0.36, 0.72, 0.92))

		"crop":
			# Колос пшеницы / урожай
			var yc := Color(0.92, 0.74, 0.28)
			draw_line(c + Vector2(-r * 0.48, r * 0.74), c + Vector2(r * 0.48, -r * 0.74), yc, lw)
			for i in range(3):
				var t := float(i) * 0.28 - 0.18
				var p := c + Vector2(r * t * 1.4, -r * t * 1.4)
				draw_line(p, p + Vector2(-r * 0.36, -r * 0.12), yc, lw * 0.95)
				draw_line(p, p + Vector2(r * 0.12, r * 0.36), yc, lw * 0.95)

		"workers", "people":
			# Два силуэта людей
			draw_circle(c + Vector2(-r * 0.26, -r * 0.34), r * 0.27, col)
			draw_arc(c + Vector2(-r * 0.26, r * 0.62), r * 0.52, PI, TAU, 16, col, lw * 1.1)
			draw_circle(c + Vector2(r * 0.36, -r * 0.24), r * 0.22, col.darkened(0.14))
			draw_arc(c + Vector2(r * 0.38, r * 0.62), r * 0.42, PI * 1.05, TAU * 0.98, 14, col.darkened(0.14), lw)

		"weapon":
			# Скрещённые клинки
			draw_line(c + Vector2(-r * 0.68, r * 0.68), c + Vector2(r * 0.68, -r * 0.68), Color(0.90, 0.86, 0.78), lw * 1.1)
			draw_line(c + Vector2(-r * 0.68, -r * 0.68), c + Vector2(r * 0.68, r * 0.68), Color(0.90, 0.86, 0.78), lw * 1.1)
			draw_line(c + Vector2(-r * 0.55, r * 0.22), c + Vector2(-r * 0.22, r * 0.55), Color(0.84, 0.60, 0.28), lw)
			draw_line(c + Vector2(r * 0.55, r * 0.22), c + Vector2(r * 0.22, r * 0.55), Color(0.84, 0.60, 0.28), lw)

		"sun":
			var sc := Color(0.99, 0.82, 0.32)
			draw_circle(c, r * 0.44, sc)
			for i in range(8):
				var a := float(i) * TAU / 8.0
				var dir := Vector2(cos(a), sin(a))
				draw_line(c + dir * r * 0.62, c + dir * r * 0.96, sc, lw * 0.95)

		"moon":
			draw_circle(c, r * 0.66, Color(0.88, 0.82, 0.58))
			draw_circle(c + Vector2(r * 0.32, -r * 0.18), r * 0.58, Color(0.11, 0.09, 0.07))

		"pause":
			draw_rect(Rect2(c + Vector2(-r * 0.44, -r * 0.58), Vector2(r * 0.30, r * 1.16)), col)
			draw_rect(Rect2(c + Vector2(r * 0.14, -r * 0.58), Vector2(r * 0.30, r * 1.16)), col)

		"home":
			var roof := PackedVector2Array([
				c + Vector2(-r * 0.86, 0),
				c + Vector2(0, -r * 0.78),
				c + Vector2(r * 0.86, 0),
			])
			draw_colored_polygon(roof, Color(0.82, 0.40, 0.28))
			draw_rect(Rect2(c + Vector2(-r * 0.58, 0), Vector2(r * 1.16, r * 0.72)), Color(0.94, 0.88, 0.74))
			draw_rect(Rect2(c + Vector2(-r * 0.18, r * 0.24), Vector2(r * 0.36, r * 0.48)), Color(0.42, 0.28, 0.18))

		"quest_diamond":
			var d := PackedVector2Array([
				c + Vector2(0, -r * 0.82),
				c + Vector2(r * 0.82, 0),
				c + Vector2(0, r * 0.82),
				c + Vector2(-r * 0.82, 0),
			])
			draw_colored_polygon(d, col)
			draw_circle(c, r * 0.18, Color(0.24, 0.16, 0.08))

		"quest_check":
			var d := PackedVector2Array([
				c + Vector2(0, -r * 0.82),
				c + Vector2(r * 0.82, 0),
				c + Vector2(0, r * 0.82),
				c + Vector2(-r * 0.82, 0),
			])
			draw_colored_polygon(d, Color(0.32, 0.70, 0.42))
			draw_line(c + Vector2(-r * 0.35, 0), c + Vector2(-r * 0.08, r * 0.30), Color(0.98, 0.96, 0.90), lw * 1.1)
			draw_line(c + Vector2(-r * 0.08, r * 0.30), c + Vector2(r * 0.42, -r * 0.30), Color(0.98, 0.96, 0.90), lw * 1.1)

		"chat":
			draw_rect(Rect2(c + Vector2(-r * 0.78, -r * 0.62), Vector2(r * 1.56, r * 1.02)), col, false, lw)
			draw_line(c + Vector2(-r * 0.36, r * 0.40), c + Vector2(-r * 0.56, r * 0.78), col, lw)
			draw_line(c + Vector2(-r * 0.42, -r * 0.22), c + Vector2(r * 0.42, -r * 0.22), col, lw * 0.8)
			draw_line(c + Vector2(-r * 0.42, r * 0.08), c + Vector2(r * 0.18, r * 0.08), col, lw * 0.8)

		"rot_left":
			draw_arc(c, r * 0.62, PI * 0.85, TAU + PI * 0.55, 22, col, lw * 1.1)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.72, -r * 0.02),
				c + Vector2(-r * 0.34, -r * 0.52),
				c + Vector2(-r * 0.92, -r * 0.44),
			]), col)

		"rot_right":
			draw_arc(c, r * 0.62, -PI * 0.35, PI * 1.35, 22, col, lw * 1.1)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.72, -r * 0.02),
				c + Vector2(r * 0.34, -r * 0.52),
				c + Vector2(r * 0.92, -r * 0.44),
			]), col)

		"center_shield":
			var sh := PackedVector2Array([
				c + Vector2(0, -r * 0.78),
				c + Vector2(r * 0.68, -r * 0.46),
				c + Vector2(r * 0.58, r * 0.22),
				c + Vector2(0, r * 0.82),
				c + Vector2(-r * 0.58, r * 0.22),
				c + Vector2(-r * 0.68, -r * 0.46),
			])
			draw_colored_polygon(sh, col)
			draw_circle(c + Vector2(0, -r * 0.05), r * 0.24, Color(0.18, 0.14, 0.10))

		"minus":
			draw_line(c + Vector2(-r * 0.64, 0), c + Vector2(r * 0.64, 0), col, lw * 1.25)

		"plus":
			draw_line(c + Vector2(-r * 0.64, 0), c + Vector2(r * 0.64, 0), col, lw * 1.25)
			draw_line(c + Vector2(0, -r * 0.64), c + Vector2(0, r * 0.64), col, lw * 1.25)

		"grid":
			var g := r * 0.62
			var gap := r * 0.14
			draw_rect(Rect2(c + Vector2(-g - gap * 0.5, -g - gap * 0.5), Vector2(g, g)), col)
			draw_rect(Rect2(c + Vector2(gap * 0.5, -g - gap * 0.5), Vector2(g, g)), col)
			draw_rect(Rect2(c + Vector2(-g - gap * 0.5, gap * 0.5), Vector2(g, g)), col)
			draw_rect(Rect2(c + Vector2(gap * 0.5, gap * 0.5), Vector2(g, g)), col)

		"scales":
			draw_line(c + Vector2(0, -r * 0.68), c + Vector2(0, r * 0.68), col, lw)
			draw_line(c + Vector2(-r * 0.42, r * 0.68), c + Vector2(r * 0.42, r * 0.68), col, lw)
			draw_line(c + Vector2(-r * 0.72, -r * 0.44), c + Vector2(r * 0.72, -r * 0.44), col, lw)
			draw_arc(c + Vector2(-r * 0.62, r * 0.08), r * 0.28, 0, PI, 12, col, lw * 0.9)
			draw_arc(c + Vector2(r * 0.62, r * 0.08), r * 0.28, 0, PI, 12, col, lw * 0.9)
			draw_line(c + Vector2(-r * 0.72, -r * 0.44), c + Vector2(-r * 0.86, r * 0.06), col, lw * 0.7)
			draw_line(c + Vector2(-r * 0.72, -r * 0.44), c + Vector2(-r * 0.36, r * 0.06), col, lw * 0.7)
			draw_line(c + Vector2(r * 0.72, -r * 0.44), c + Vector2(r * 0.36, r * 0.06), col, lw * 0.7)
			draw_line(c + Vector2(r * 0.72, -r * 0.44), c + Vector2(r * 0.86, r * 0.06), col, lw * 0.7)

		"save":
			draw_rect(Rect2(c + Vector2(-r * 0.70, -r * 0.70), Vector2(r * 1.40, r * 1.40)), col)
			draw_rect(Rect2(c + Vector2(-r * 0.40, -r * 0.70), Vector2(r * 0.80, r * 0.48)), Color(0.18, 0.14, 0.10))
			draw_rect(Rect2(c + Vector2(-r * 0.44, r * 0.10), Vector2(r * 0.88, r * 0.56)), Color(0.18, 0.14, 0.10))

		"sound_on":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.74, -r * 0.28),
				c + Vector2(-r * 0.32, -r * 0.28),
				c + Vector2(r * 0.16, -r * 0.68),
				c + Vector2(r * 0.16, r * 0.68),
				c + Vector2(-r * 0.32, r * 0.28),
				c + Vector2(-r * 0.74, r * 0.28),
			]), col)
			draw_arc(c + Vector2(r * 0.22, 0), r * 0.34, -0.9, 0.9, 12, col, lw * 0.9)
			draw_arc(c + Vector2(r * 0.22, 0), r * 0.60, -0.85, 0.85, 14, col, lw * 0.9)

		"sound_off":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.74, -r * 0.28),
				c + Vector2(-r * 0.32, -r * 0.28),
				c + Vector2(r * 0.16, -r * 0.68),
				c + Vector2(r * 0.16, r * 0.68),
				c + Vector2(-r * 0.32, r * 0.28),
				c + Vector2(-r * 0.74, r * 0.28),
			]), col.darkened(0.2))
			draw_line(c + Vector2(r * 0.34, -r * 0.34), c + Vector2(r * 0.82, r * 0.34), Color(0.90, 0.32, 0.26), lw)
			draw_line(c + Vector2(r * 0.82, -r * 0.34), c + Vector2(r * 0.34, r * 0.34), Color(0.90, 0.32, 0.26), lw)

		"menu":
			for dy in [-r * 0.46, 0.0, r * 0.46]:
				draw_line(c + Vector2(-r * 0.68, dy), c + Vector2(r * 0.68, dy), col, lw * 1.2)

		"close":
			draw_line(c + Vector2(-r * 0.54, -r * 0.54), c + Vector2(r * 0.54, r * 0.54), col, lw * 1.2)
			draw_line(c + Vector2(r * 0.54, -r * 0.54), c + Vector2(-r * 0.54, r * 0.54), col, lw * 1.2)

		"chev_up":
			draw_line(c + Vector2(-r * 0.54, r * 0.24), c + Vector2(0, -r * 0.34), col, lw * 1.2)
			draw_line(c + Vector2(0, -r * 0.34), c + Vector2(r * 0.54, r * 0.24), col, lw * 1.2)

		"chev_down":
			draw_line(c + Vector2(-r * 0.54, -r * 0.24), c + Vector2(0, r * 0.34), col, lw * 1.2)
			draw_line(c + Vector2(0, r * 0.34), c + Vector2(r * 0.54, -r * 0.24), col, lw * 1.2)

		"hammer":
			draw_line(c + Vector2(-r * 0.56, r * 0.62), c + Vector2(r * 0.34, -r * 0.34), Color(0.82, 0.62, 0.34), lw * 1.2)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.08, -r * 0.68),
				c + Vector2(r * 0.68, -r * 0.16),
				c + Vector2(r * 0.44, r * 0.18),
				c + Vector2(-r * 0.30, -r * 0.34),
			]), Color(0.95, 0.92, 0.86))

		"scroll":
			draw_rect(Rect2(c + Vector2(-r * 0.56, -r * 0.68), Vector2(r * 1.12, r * 1.36)), col, false, lw)
			draw_line(c + Vector2(-r * 0.30, -r * 0.28), c + Vector2(r * 0.30, -r * 0.28), col, lw * 0.85)
			draw_line(c + Vector2(-r * 0.30, r * 0.04), c + Vector2(r * 0.30, r * 0.04), col, lw * 0.85)
			draw_line(c + Vector2(-r * 0.30, r * 0.34), c + Vector2(r * 0.12, r * 0.34), col, lw * 0.85)

		"butler":
			draw_rect(Rect2(c + Vector2(-r * 0.62, r * 0.05), Vector2(r * 1.24, r * 0.55)), Color(0.94, 0.89, 0.78))
			draw_line(c + Vector2(-r * 0.52, r * 0.18), c + Vector2(-r * 0.52, r * 0.76), Color(0.76, 0.56, 0.30), lw)
			draw_line(c + Vector2(r * 0.52, r * 0.18), c + Vector2(r * 0.52, r * 0.76), Color(0.76, 0.56, 0.30), lw)
			draw_circle(c + Vector2(0, -r * 0.28), r * 0.28, Color(0.86, 0.70, 0.42))

		_:
			draw_circle(c, r * 0.5, col)
