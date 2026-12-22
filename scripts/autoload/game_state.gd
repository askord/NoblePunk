extends Node

# Центральное состояние симуляции NoblePunk.
# Архитектура рассчитана на 5 глав (chapter_id: 1..5).

signal state_changed
signal log_added(entry: Dictionary)
signal dialogue_requested(payload: Dictionary)
signal selection_changed(coord: Vector2i)
signal time_ticked(day: int, hour: float)
signal chapter_completed(chapter_id: int)
signal night_light_triggered
signal fx_event(event_type: String, coord: Vector2i, text: String)

const SAVE_PATH := "user://noblepunk_save.json"

# --- Режимы ---
var in_main_menu: bool = true
var game_over: bool = false
var chapter_finished: bool = false
var sandbox_mode: bool = false
var chapter_id: int = 1
var has_save_file: bool = false

# --- Время (реальное время с паузой и ускорением) ---
var day: int = 1
var hour: float = 8.0
var speed: int = 1
var paused_by_ui: bool = false
const SECONDS_PER_DAY_AT_1X := 28.0

# --- Ресурсы Главы 1 ---
var wood: int = 100
var stone: int = 20
var gold: int = 450
var food: float = 28.0
var fur_squirrel: int = 3
var fur_muskrat: int = 1
var crop_stock: int = 0
var selected_crop: String = ""

# --- Новые предметы (ПРАВКИ 1 + Песочница) ---
var old_weapons: int = 0
var metal: int = 0             # Металл из «Каменного кряжа» → ковка нового оружия!
var valuables_count: int = 0
var valuables_gold: int = 0
var alcohol_stock: int = 0
var has_dirty_water: bool = false

# --- Песочница: сектора, налоги, развитие ---
var unlocked_sectors := {}     # sector_id -> bool
var workshop_built: bool = false
var extra_houses: int = 0
var arabian_horse_found: bool = false
var taxes_paid: int = 0
var next_tax_day: int = 7

# --- Снаряжение / особые предметы ---
var weapons_count: int = 0
var has_medicine: bool = false
var medicine_source: String = "" # "ruins" (3 дня) или "trader" (1.5 дня)

# --- Подсказки дворецкого (ПРАВКИ 1) ---
var butler_hint_hunter: bool = false
var butler_hint_water: bool = false
var butler_hint_valuables: bool = false

# --- Поместье и сюжетные флаги ---
var stable_built: bool = false
var study_built: bool = false
var horse_found: bool = false
var horse_spotted: bool = false
var stone_deposit_discovered: bool = false

var intro_shown: bool = false
var field_organized: bool = false
var trader_arrived: bool = false
var hunter_sobered: bool = false
var hunter_method: String = "" # "drink", "magic", "threat"
var hunter_calls_count: bool = false
var hunter_knows_blacksmith: bool = false
var night_light_seen: bool = false
var old_manor_explored: bool = false
var blacksmith_found: bool = false
var groom_healed: bool = false
var groom_healing: bool = false
var groom_heal_progress: float = 0.0
var groom_heal_duration: float = 3.0
var groom_searching_horse: bool = false
var groom_search_progress: float = 0.0
var groom_search_duration: float = 3.0

# --- Торговые маршруты и особые заказы (ПРАВКИ 1) ---
var route_conditions := {
	"okolnaya": {"mult": 1.0, "note": "Обычный спрос"},
	"podkhrebtovoe": {"mult": 1.5, "note": "Высокий спрос (+50%)"},
}
var next_route_refresh_day: int = 4
var special_order := {
	"active": false,
	"route_id": "okolnaya",
	"item_id": "wood",
	"time_left": 0.0,
}
var _special_order_cooldown: float = 0.8
var active_deliveries: Array = []

# --- Население и личная разведка ГГ ---
var peasants_total: int = 6
var peasants_assigned: int = 0
var peasants_on_field: int = 0
var hunter_away: bool = false
var hunter_away_reason: String = ""
var gg_away: bool = false
var gg_away_reason: String = ""
var hunter_trap_timer: float = 0.0
var field_yield_timer: float = 0.0
var food_eat_timer: float = 0.0

# --- Отношения (база крестьян в Главе I: 0 уважения, 15 страха, 50 недоверия!) ---
var relations := {}

# --- Задачи / Квесты ---
var quests := {}

# --- Активные поручения ---
var active_tasks: Array = []
var next_task_id: int = 1

# --- Карта ---
var tiles: Dictionary = {}
var selected_coord: Vector2i = Vector2i(0, 0)

# --- Хроника и жители ---
var logs: Array = []
var walkers: Array = []

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	has_save_file = FileAccess.file_exists(SAVE_PATH)
	reset_new_game(true)

func reset_new_game(stay_in_menu: bool = false) -> void:
	in_main_menu = stay_in_menu
	game_over = false
	chapter_finished = false
	sandbox_mode = false
	chapter_id = 1
	day = 1
	hour = 8.0
	speed = 1
	paused_by_ui = false

	wood = 100
	stone = 20
	gold = 450
	food = 28.0
	fur_squirrel = 3
	fur_muskrat = 1
	crop_stock = 0
	selected_crop = ""

	old_weapons = 0
	metal = 0
	valuables_count = 0
	valuables_gold = 0
	alcohol_stock = 0
	has_dirty_water = false

	unlocked_sectors = {}
	for sid in StoryData.SANDBOX_SECTORS.keys():
		unlocked_sectors[sid] = false
	workshop_built = false
	extra_houses = 0
	arabian_horse_found = false
	taxes_paid = 0
	next_tax_day = 7

	weapons_count = 0
	has_medicine = false
	medicine_source = ""

	butler_hint_hunter = false
	butler_hint_water = false
	butler_hint_valuables = false

	stable_built = false
	study_built = false
	horse_found = false
	horse_spotted = false
	stone_deposit_discovered = false

	intro_shown = false
	field_organized = false
	trader_arrived = false
	hunter_sobered = false
	hunter_method = ""
	hunter_calls_count = false
	hunter_knows_blacksmith = false
	night_light_seen = false
	old_manor_explored = false
	blacksmith_found = false
	groom_healed = false
	groom_healing = false
	groom_heal_progress = 0.0
	groom_heal_duration = 3.0
	groom_searching_horse = false
	groom_search_progress = 0.0
	groom_search_duration = 3.0

	route_conditions = {
		"okolnaya": {"mult": 1.0, "note": "Обычный спрос"},
		"podkhrebtovoe": {"mult": 1.5, "note": "Выгода +50%"},
		"county_town": {"mult": 1.85, "note": "Крупный торг +85%"},
	}
	next_route_refresh_day = 4
	special_order = {"active": false, "route_id": "okolnaya", "item_id": "wood", "time_left": 0.0}
	_special_order_cooldown = 0.6
	active_deliveries.clear()

	peasants_total = 6
	peasants_assigned = 0
	peasants_on_field = 0
	hunter_away = false
	hunter_away_reason = ""
	gg_away = false
	gg_away_reason = ""
	hunter_trap_timer = 0.0
	field_yield_timer = 0.0
	food_eat_timer = 0.0
	active_tasks.clear()
	next_task_id = 1
	logs.clear()
	walkers.clear()

	# СТРОГО ПО ПРАВКАМ 1: базовые статы крестьян = 0 уважения, 15 страха, 50 недоверия!
	relations = {
		"peasants": {"respect": 0, "fear": 15, "discontent": 50},
		"butler": {"respect": 52, "fear": 5, "discontent": 12},
		"hunter": {"respect": 8, "fear": 10, "discontent": 46},
		"blacksmith": {"respect": 22, "fear": 5, "discontent": 22},
		"groom": {"respect": 24, "fear": 8, "discontent": 26},
		"trader": {"respect": 20, "fear": 0, "discontent": 12},
	}

	quests = {
		"groom_horse": {"unlocked": true, "done": false, "progress": "Конюх сломал ногу; лошадь сбежала"},
		"find_blacksmith": {"unlocked": true, "done": false, "progress": "Пропал две недели назад"},
		"organize_field": {"unlocked": true, "done": false, "progress": "Крестьяне сажают кто что хочет"},
		"restore_manor": {"unlocked": true, "done": false, "progress": "Конюшня (0/500 дер.), кабинет (0/200 кам., 0/3000 зол.)"},
		"sober_hunter": {"unlocked": true, "done": false, "progress": "Охотник пьёт — спросите дворецкого"},
		"old_manor_light": {"unlocked": false, "done": false, "progress": "???"},
	}

	_build_map()
	selected_coord = Vector2i(0, 0)
	_spawn_ambient_walkers()
	add_log("Вы прибыли в запущенное поместье покойной тёти. Жители относятся к вам с недоверием.", "story")
	state_changed.emit()

func start_new_game() -> void:
	reset_new_game(false)
	speed = 1
	paused_by_ui = true
	if not intro_shown:
		intro_shown = true
		dialogue_requested.emit({"type": "intro"})
	state_changed.emit()

func start_sandbox_game(crop_id: String = "apples") -> void:
	reset_new_game(false)
	sandbox_mode = true
	intro_shown = true
	_enable_sandbox_sector_tiles()
	wood = 250
	stone = 60
	gold = 900
	food = 42.0
	weapons_count = 1
	old_weapons = 1
	valuables_count = 1
	valuables_gold = 220

	stable_built = true
	blacksmith_found = true
	hunter_sobered = true
	hunter_method = "drink"
	hunter_calls_count = true
	old_manor_explored = true
	groom_healed = true
	horse_found = true
	night_light_seen = true
	butler_hint_hunter = true
	butler_hint_water = true
	butler_hint_valuables = true
	next_tax_day = 7

	for qid in StoryData.QUEST_ORDER:
		quests[qid]["unlocked"] = true
		quests[qid]["done"] = true
	organize_field_with_crop(crop_id)
	relations["peasants"] = {"respect": 24, "fear": 10, "discontent": 22}
	add_log("Режим «Песочница» начат! Выкупайте соседние сектора за золото, чтобы добыть металл, найти редкого скакуна и развить имение. Первый налог на Д7.", "story")
	speed = 1
	paused_by_ui = false
	state_changed.emit()

func enter_sandbox_from_chapter1() -> void:
	chapter_finished = false
	sandbox_mode = true
	_enable_sandbox_sector_tiles()
	next_tax_day = day + 7
	speed = 1
	add_log("Вы перешли в свободную песочницу! Теперь можно выкупать новые сектора вокруг поместья. Следующий налог на Д%d." % next_tax_day, "story")
	state_changed.emit()

func _enable_sandbox_sector_tiles() -> void:
	for sid in StoryData.SANDBOX_SECTORS.keys():
		var sec: Dictionary = StoryData.SANDBOX_SECTORS[sid]
		for sc in sec["tiles"]:
			var c: Vector2i = sc
			if tiles.has(c):
				tiles[c]["interactive"] = true

func _build_map() -> void:
	tiles.clear()
	# --- ЦЕНТР ---
	_set_tile(0, 0, "manor", "Поместье", true, "Центр ваших владений. Крыша протекает, камины обвалены, конюшня сгорела от молнии. Здесь ждёт дворецкий.")
	# --- ЮГО-ВОСТОК И ЮГ ---
	_set_tile(1, 1, "village", "Деревня", true, "Шесть обветшалых изб и пустая кузница. Здесь живут крестьяне и конюх.")
	_set_tile(0, 1, "hunter_hut", "Хижина охотника", true, "Покосившийся сруб у самой кромки леса. Внутри пахнет брагой и дымом.")
	_set_tile(-2, 3, "old_manor", "Старое поместье", true, "Заброшенные руины в глубине за лесом. Оттуда иногда тянет холодным туманом.")
	# --- РЕКА И МОСТ ---
	_set_tile(1, 0, "river_bridge", "Мост через речку", true, "Старый деревянный мост через мутную речку, ведущий на поля.")
	_set_tile(2, 1, "river", "Грязная речка", true, "Вода здесь мутная и пахнет илом — пить её без кипячения опасно.")
	# --- ВОСТОК (4 клетки полей; 1 пригодно в Главе I) ---
	_set_tile(2, -1, "field_usable", "Поле (пригодное)", true, "Единственное расчищенное поле в Главе I. Сейчас заросло вперемешку всякой мелочью.")
	_set_tile(2, 0, "field_wild", "Заросшее поле", false, "Заросшая бурьяном пашня. Будет доступна в следующих главах.")
	_set_tile(3, -1, "field_wild", "Заброшенное поле", false, "Требует расчистки и плуга (следующие главы).")
	_set_tile(3, 0, "field_wild", "Дальнее поле", false, "Заливается рекой весной. Недоступно в Главе I.")
	# --- ЮГ / ЮГО-ЗАПАД (6 клеток леса) ---
	var south_forest := [
		Vector2i(-1, 1), Vector2i(-1, 2), Vector2i(0, 2),
		Vector2i(-2, 1), Vector2i(-2, 2), Vector2i(-1, 3),
	]
	for c in south_forest:
		_add_forest_tile(c, "Густой лес", "Разросшийся лес. Можно рубить (+150 дер., 3 рубки → пни → корчёвка) или разведать.")

	# --- НОВЫЕ СЕВЕРНЫЕ ТЕРРИТОРИИ (ПРАВКИ 1) ---
	# Северо-запад: дополнительные участки с лесом
	var nw_forest := [
		Vector2i(-1, 0), Vector2i(-2, 0), Vector2i(-2, -1), Vector2i(-3, -1),
	]
	for c in nw_forest:
		_add_forest_tile(c, "Северо-западный лес", "Старая чаща на северо-западе. Ходят слухи, что здесь попадаются ценности и старое оружие.")

	# Север: по 1 клетке поля, за ними по 1 клетке леса
	_set_tile(-1, -1, "field_wild_north", "Северное поле", true, "Старая северная межа. Для посева нужен плуг, но участок можно осмотреть в поисках находок.")
	_add_forest_tile(Vector2i(-2, -2), "Северный лес", "Глухой ельник за северным полем.")
	_set_tile(0, -1, "field_wild_north", "Дальнее северное поле", true, "Заросшая пашня к северу от поместья. Можно разведать на предмет ценностей.")
	_add_forest_tile(Vector2i(0, -2), "Северный бор", "Высокие сосны на северном склоне.")

	# Северо-восток: поля с рекой
	_set_tile(1, -1, "river_field", "Речная пойма", true, "Поле у северного русла речки. Влажная почва; здесь легко набрать мутной речной воды.")
	_set_tile(1, -2, "river_field", "Северо-восточное поле (река)", true, "Поле с речной протокой на северо-востоке. Отличное место для разведки.")
	_set_tile(2, -2, "river_field", "Заливной луг (река)", true, "Берег реки на северо-восточной границе владений.")

	# Красивая рамка: сектора расширения (видны в тумане, кликабельны для выкупа!)
	for c in [Vector2i(1, 2), Vector2i(0, 3)]:
		_set_tile(c.x, c.y, "meadow", "Околица", false, "Тихий луг на границе владений.")
	for sid in StoryData.SANDBOX_SECTORS.keys():
		var sec: Dictionary = StoryData.SANDBOX_SECTORS[sid]
		for sc in sec["tiles"]:
			var coord: Vector2i = sc
			_set_tile(coord.x, coord.y, "locked_sector", sec["name"], false, sec["biome_desc"])
			tiles[coord]["sector_id"] = sid
	for c in [Vector2i(-3, -3), Vector2i(0, -3)]:
		if not tiles.has(c):
			_set_tile(c.x, c.y, "locked_wild", "Дальние владения", false, "Закрыто туманом.")

func _add_forest_tile(c: Vector2i, title: String, desc: String) -> void:
	_set_tile(c.x, c.y, "forest", title, true, desc)
	tiles[c]["chops_left"] = 3
	tiles[c]["stumps"] = false
	tiles[c]["cleared"] = false

func _set_tile(x: int, y: int, kind: String, title: String, interactive: bool, desc: String) -> void:
	var c := Vector2i(x, y)
	tiles[c] = {
		"coord": c,
		"kind": kind,
		"title": title,
		"interactive": interactive,
		"desc": desc,
		"chops_left": 0,
		"stumps": false,
		"cleared": false,
		"explored": false,
		"busy": false,
		"has_stone": false,
		"stone_mined": false,
		"has_horse_clue": false,
	}

func _spawn_ambient_walkers() -> void:
	walkers.clear()
	walkers.append({"id": "butler", "from": Vector2i(0, 0), "to": Vector2i(0, 0), "t": 0.0, "speed": 0.15, "color": Color(0.18, 0.16, 0.22), "accent": Color(0.86, 0.72, 0.36), "role": "butler"})
	walkers.append({"id": "hunter", "from": Vector2i(0, 1), "to": Vector2i(0, 1), "t": 0.0, "speed": 0.18, "color": Color(0.35, 0.42, 0.24), "accent": Color(0.75, 0.45, 0.22), "role": "hunter"})
	for i in range(3):
		walkers.append({"id": "p_%d" % i, "from": Vector2i(1, 1), "to": Vector2i(0, 0) if i == 0 else Vector2i(1, 1), "t": _rng.randf(), "speed": 0.16 + 0.04 * i, "color": Color(0.60, 0.46, 0.32), "accent": Color(0.88, 0.80, 0.65), "role": "peasant"})

func _process(delta: float) -> void:
	if in_main_menu or game_over or chapter_finished or paused_by_ui or speed <= 0:
		return
	var sim_dt := delta * float(speed)
	var day_delta := sim_dt / SECONDS_PER_DAY_AT_1X
	_advance_time(day_delta)

func _advance_time(day_delta: float) -> void:
	var prev_hour := hour
	hour += day_delta * 24.0
	if hour >= 24.0:
		hour -= 24.0
		day += 1
		_on_new_day()

	# Ночной огонёк в старом поместье
	if not night_light_seen and prev_hour < 21.0 and hour >= 21.0:
		night_light_seen = true
		quests["old_manor_light"]["unlocked"] = true
		quests["old_manor_light"]["progress"] = "На юго-западе в руинах горит огонёк!"
		add_log("Ночью, ложась спать, вы замечаете таинственный огонёк в развалинах старого поместья!", "alert")
		night_light_triggered.emit()
		fx_event.emit("alert", Vector2i(-2, 3), "Огонёк в руинах!")
		AudioManager.play_sfx("alert")
		state_changed.emit()

	# Охотник ставит силки
	if not hunter_away:
		var trap_rate := 1.0 if hunter_sobered else 0.55
		hunter_trap_timer += day_delta * trap_rate
		if hunter_trap_timer >= 0.85:
			hunter_trap_timer -= 0.85
			_hunter_collect_traps()

	# Урожай с поля
	if field_organized and selected_crop != "":
		field_yield_timer += day_delta
		if field_yield_timer >= 1.0:
			field_yield_timer -= 1.0
			_harvest_field()

	# Потребление еды
	food_eat_timer += day_delta
	if food_eat_timer >= 0.5:
		food_eat_timer -= 0.5
		_consume_food()

	# Обновление особых заказов торговца (длятся 1 день!)
	if trader_arrived:
		if special_order["active"]:
			special_order["time_left"] -= day_delta
			if special_order["time_left"] <= 0.0:
				special_order["active"] = false
				_special_order_cooldown = 1.2
				add_log("Срок особого торгового запроса истёк.", "info")
				state_changed.emit()
		else:
			_special_order_cooldown -= day_delta
			if _special_order_cooldown <= 0.0:
				_spawn_special_order()

	# Доставка караванов по маршрутам (Окольная 0.5 дн., Подхребтовое 1.5 дн.)
	var arrived: Array = []
	for del in active_deliveries:
		del["progress"] += day_delta
		if del["progress"] >= del["duration"]:
			arrived.append(del)
	for del in arrived:
		active_deliveries.erase(del)
		gold += int(del["gold_reward"])
		_change_relation("trader", 3, 0, -1)
		add_log("Обоз из «%s» вернулся! Выручка за «%s»: +%d зол." % [del["route_name"], del["item_label"], int(del["gold_reward"])], "good")
		AudioManager.play_sfx("coin")
		fx_event.emit("loot", Vector2i(1, 1), "+%d зол.!" % int(del["gold_reward"]))
		_update_quest_texts()
		state_changed.emit()

	# Лечение конюха
	if groom_healing:
		groom_heal_progress += day_delta
		if groom_heal_progress >= groom_heal_duration:
			groom_healing = false
			groom_healed = true
			add_log("Конюх встал на ноги и готов отправиться на поиски гнедой лошади!", "good")
			_change_relation("groom", 15, 0, -10)
			_update_quest_texts()
			AudioManager.play_sfx("chime")
			fx_event.emit("good", Vector2i(1, 1), "Конюх здоров!")
			state_changed.emit()

	# Поиск гнедой лошади
	if groom_searching_horse:
		groom_search_progress += day_delta
		if groom_search_progress >= groom_search_duration:
			groom_searching_horse = false
			if stable_built:
				horse_found = true
				add_log("Конюх привёл гнедую лошадь и поставил её в восстановленную конюшню!", "good")
				_change_relation("groom", 20, 0, -10)
				_change_relation("peasants", 10, 0, -5)
				AudioManager.play_sfx("victory")
				fx_event.emit("good", Vector2i(0, 0), "Лошадь дома!")
				_check_quests()
			else:
				add_log("Конюх привёл гнедую, но конюшня не восстановлена! Лошадь испугалась и снова сбежала!", "bad")
				_change_relation("groom", -8, 0, 12)
				AudioManager.play_sfx("alert")
				fx_event.emit("bad", Vector2i(0, 0), "Лошадь сбежала!")
				_update_quest_texts()
			state_changed.emit()

	# Активные поручения
	var completed: Array = []
	for task in active_tasks:
		task["progress"] += day_delta
		if task["progress"] >= task["duration"]:
			completed.append(task)
	for task in completed:
		active_tasks.erase(task)
		_complete_task(task)

	_update_walkers(day_delta)
	time_ticked.emit(day, hour)

func _on_new_day() -> void:
	add_log("Наступил день %d." % day, "info")
	AudioManager.play_sfx("day")
	# Пассивные бонусы выкупленных секторов и мастерской
	if is_sector_unlocked("ne_river"):
		food += 4.0
		fx_event.emit("loot", Vector2i(2, -3), "+4 еды (река)")
	if workshop_built:
		gold += 200
		fx_event.emit("loot", Vector2i(1, 1), "+200 зол. (мастерская)")
	# Периодические налоги в режиме песочницы
	if sandbox_mode and day >= next_tax_day:
		var tax := get_current_tax_amount()
		if gold >= tax:
			gold -= tax
			taxes_paid += 1
			_change_relation("butler", 5, 0, -2)
			add_log("Уплачен налог в казну: -%d зол. Следующий налог через 7 дней." % tax, "info")
		else:
			gold = 0
			_change_relation("peasants", -6, 4, 12)
			_change_relation("butler", -6, 0, 10)
			add_log("Не хватило денег на налог (%d зол.)! Репутация и доверие упали." % tax, "bad")
			AudioManager.play_sfx("alert")
		next_tax_day = day + 7
	# Условия торговли меняются раз в 3 дня!
	if day >= next_route_refresh_day:
		_refresh_route_conditions()
		next_route_refresh_day = day + 3
	_check_relation_events()
	_update_quest_texts()
	state_changed.emit()

func _refresh_route_conditions() -> void:
	var ok_choices := [
		{"mult": 0.85, "note": "Спрос упал (-15%)"},
		{"mult": 1.0, "note": "Обычный спрос"},
		{"mult": 1.15, "note": "Хороший спрос (+15%)"},
	]
	var pod_choices := [
		{"mult": 1.35, "note": "Спокойный торг (+35%)"},
		{"mult": 1.50, "note": "Высокий спрос (+50%)"},
		{"mult": 1.70, "note": "Дефицит товара (+70%)"},
	]
	var ct_choices := [
		{"mult": 1.70, "note": "Ровный рынок (+70%)"},
		{"mult": 1.85, "note": "Крупный торг (+85%)"},
		{"mult": 2.10, "note": "Ярмарка (+110%)"},
	]
	route_conditions["okolnaya"] = ok_choices[_rng.randi_range(0, ok_choices.size() - 1)]
	route_conditions["podkhrebtovoe"] = pod_choices[_rng.randi_range(0, pod_choices.size() - 1)]
	route_conditions["county_town"] = ct_choices[_rng.randi_range(0, ct_choices.size() - 1)]
	add_log("Обновились торговые условия на маршрутах!", "story")

func _spawn_special_order() -> void:
	var items := ["wood", "stone", "fur_squirrel", "fur_muskrat", "valuables"]
	if selected_crop != "":
		items.append("crop")
	var routes := ["okolnaya", "podkhrebtovoe"]
	if is_sector_unlocked("se_road"):
		routes.append("county_town")
	var rid: String = routes[_rng.randi_range(0, routes.size() - 1)]
	var iid: String = items[_rng.randi_range(0, items.size() - 1)]
	special_order = {
		"active": true,
		"route_id": rid,
		"item_id": iid,
		"time_left": 1.0, # Длится ровно 1 день!
	}
	var rname: String = StoryData.TRADE_ROUTES[rid]["name"]
	var iname: String = StoryData.SPECIAL_ORDER_ITEMS[iid]
	add_log("Особый запрос от «%s»: нужен товар «%s» (+50%% к цене, 1 день)!" % [rname, iname], "alert")
	state_changed.emit()

func _hunter_collect_traps() -> void:
	var meat := 3.5 if hunter_sobered else 2.0
	food += meat
	var roll := _rng.randf()
	if roll < 0.55:
		fur_squirrel += 1
		fx_event.emit("loot", Vector2i(0, 1), "+1 мех белки")
	elif roll < 0.85:
		fur_muskrat += 1
		fx_event.emit("loot", Vector2i(0, 1), "+1 мех ондатры")
	else:
		fur_squirrel += 1
		fur_muskrat += 1
		fx_event.emit("loot", Vector2i(0, 1), "+2 меха!")
	state_changed.emit()

func _harvest_field() -> void:
	var cdef: Dictionary = StoryData.CROPS[selected_crop]
	var yield_amt: int = cdef["daily_yield"]
	var bonus := 1 if get_dominant_status("peasants") == "respect" else 0
	var valley_bonus := 3 if is_sector_unlocked("east_valley") else 0
	var total := yield_amt + bonus + valley_bonus
	crop_stock += total
	food += float(total) * 0.45
	fx_event.emit("loot", Vector2i(2, -1), "+%d %s" % [total, cdef["name"].to_lower()])
	state_changed.emit()

func _consume_food() -> void:
	var need := float(max(2, peasants_total)) * 0.42
	if food >= need:
		food -= need
	else:
		food = 0.0
		_change_relation("peasants", -2, 0, 5)
		add_log("В деревне не хватает провизии! Недоверие крестьян растёт.", "bad")
		state_changed.emit()

func _update_walkers(day_delta: float) -> void:
	for w in walkers:
		if w["id"] == "hunter" and hunter_away:
			w["to"] = Vector2i(-2, 3)
		elif w["id"] == "hunter":
			w["to"] = Vector2i(0, 1)
		w["t"] += day_delta * 10.0 * w["speed"]
		if w["t"] >= 1.0:
			w["t"] = 0.0
			w["from"] = w["to"]
			if w["role"] == "peasant":
				var targets := [Vector2i(1, 1), Vector2i(0, 0)]
				if field_organized:
					targets.append(Vector2i(2, -1))
				if active_tasks.size() > 0:
					targets.append(active_tasks[0]["coord"])
				w["to"] = targets[_rng.randi_range(0, targets.size() - 1)]
			elif w["role"] == "butler":
				w["to"] = Vector2i(0, 0)
			elif w["role"] == "hunter":
				w["to"] = Vector2i(0, 1) if not hunter_away else Vector2i(-2, 3)

# --- Свободные рабочие ---
func get_free_peasants() -> int:
	return max(0, peasants_total - peasants_on_field - peasants_assigned)

# --- Отношения (все 3 показателя работают одновременно) ---
func get_dominant_status(who: String) -> String:
	var r: Dictionary = relations.get(who, {"respect": 0, "fear": 0, "discontent": 0})
	var resp: int = r["respect"]
	var fear: int = r["fear"]
	var disc: int = r["discontent"]
	if resp >= fear and resp >= disc:
		return "respect"
	if fear >= resp and fear >= disc:
		return "fear"
	return "discontent"

func get_status_label(status: String) -> String:
	match status:
		"respect": return "Уважение"
		"fear": return "Страх"
		"discontent": return "Недоверие"
	return "Нейтрально"

func get_status_color(status: String) -> Color:
	match status:
		"respect": return Color(0.42, 0.78, 0.50)
		"fear": return Color(0.72, 0.56, 0.86)
		"discontent": return Color(0.88, 0.36, 0.30)
	return Color(0.8, 0.76, 0.68)

func _change_relation(who: String, d_respect: int, d_fear: int, d_discontent: int) -> void:
	if not relations.has(who):
		return
	var r: Dictionary = relations[who]
	r["respect"] = clamp(int(r["respect"]) + d_respect, 0, 100)
	r["fear"] = clamp(int(r["fear"]) + d_fear, 0, 100)
	r["discontent"] = clamp(int(r["discontent"]) + d_discontent, 0, 100)

func _check_relation_events() -> void:
	var r: Dictionary = relations["peasants"]
	if int(r["fear"]) >= 45 and peasants_total > 3:
		if _rng.randf() < float(r["fear"]) * 0.0025:
			peasants_total -= 1
			add_log("Один из крестьян в страхе сбежал из владений ночью! Осталось жителей: %d." % peasants_total, "bad")
			return
	if int(r["discontent"]) >= 55 and peasants_total > 3:
		if _rng.randf() < float(r["discontent"]) * 0.0020:
			peasants_total -= 1
			add_log("Озлобленный крестьянин ушёл в лес к разбойникам! Осталось жителей: %d." % peasants_total, "bad")
			return
	if get_dominant_status("peasants") == "respect" and int(r["respect"]) >= 50 and _rng.randf() < 0.25:
		wood += 25
		add_log("В знак уважения крестьяне принесли в поместье 25 древесины из бурелома.", "good")

func _roll_discontent_grumble(who: String, action_name: String) -> void:
	var disc := int(relations.get(who, {"discontent": 0})["discontent"])
	if disc >= 35 and _rng.randf() < float(disc) * 0.005:
		add_log("Жители ворчат и спорят из-за приказа «%s», но всё же берутся за дело." % action_name, "info")

# --- Подсказки дворецкого (ПРАВКИ 1) ---
func ask_butler(topic: String) -> String:
	match topic:
		"hunter":
			butler_hint_hunter = true
			_change_relation("butler", 4, 0, -2)
			add_log("Дворецкий раскрыл характер охотника: его можно перепить или обмануть «магией»!", "story")
			state_changed.emit()
			return "Охотник, сударь, человек простой и упрямый. Уважает лишь тех, кто способен выпить с ним наравне — хотя пить он от этого не бросит, просто станет вас слушаться. К тому же он суеверен и верит в колдовство: его несложно напугать «порчей». А без моего совета вам бы оставалось лишь грозить выселением."
		"water":
			butler_hint_water = true
			add_log("Дворецкий подсказал, где набрать мутной речной воды.", "story")
			state_changed.emit()
			return "Если замыслите проучить охотника «магией», сходите лично к грязной речке или северной речной пойме (разведка ГГ, 1 день). Тамошняя вода мутная и вызывает... весьма убедительные муки желудка."
		"valuables":
			butler_hint_valuables = true
			add_log("Дворецкий рассказал о старых схронах и оружии в северном и юго-западном лесу.", "story")
			state_changed.emit()
			return "Прежние управляющие и охотники оставили в лесах — особенно на северо-западе и у северных полей — старое оружие и забытые украшения. Ценности можно сбыть через торгового агента, а сломанное оружие отдайте кузнецу на перековку: металл для этого не потребуется, лишь плата за труд."
	return ""

# --- Действия игрока ---
func select_tile(coord: Vector2i) -> void:
	if tiles.has(coord):
		selected_coord = coord
		selection_changed.emit(coord)

func organize_field_with_crop(crop_id: String) -> void:
	if field_organized or not StoryData.CROPS.has(crop_id):
		return
	selected_crop = crop_id
	field_organized = true
	peasants_on_field = 2
	trader_arrived = true
	var cdef: Dictionary = StoryData.CROPS[crop_id]
	var tile: Dictionary = tiles[Vector2i(2, -1)]
	tile["title"] = "Поле: %s" % cdef["name"]
	tile["desc"] = "Засеяно культурой «%s». Приносит %d ед./день (базовая цена %d зол.)." % [cdef["name"], cdef["daily_yield"], cdef["sell_price"]]
	# После примирения крестьян поднимается уважение!
	_change_relation("peasants", 28, -5, -24)
	_change_relation("butler", 10, 0, -5)
	add_log("Крестьяне примирились и засеяли поле: %s. Уважение выросло! Приехал торговый агент." % cdef["name"], "good")
	AudioManager.play_sfx("victory")
	fx_event.emit("good", Vector2i(2, -1), "Поле засеяно!")
	_check_quests()
	state_changed.emit()

func sober_hunter(method: String) -> void:
	if hunter_sobered:
		return
	hunter_sobered = true
	hunter_method = method
	hunter_knows_blacksmith = true
	match method:
		"drink":
			hunter_calls_count = true
			_change_relation("hunter", 38, 0, -24)
			_change_relation("butler", -4, 0, 5)
			# СТРОГО ПО ПРАВКАМ 1: не бросает пить, лишь соглашается слушаться!
			add_log("Вы перепили охотника! Пить он не бросил, но зовёт вас «граф Бухчанский» и слушается ваших просьб. Он вспомнил, что пил с кузнецом в своей хижине перед его исчезновением.", "good")
		"magic":
			has_dirty_water = false
			_change_relation("hunter", -5, 42, 6)
			add_log("Вы подлили грязную речную воду в самогон охотника и убедили его в проклятии! В страхе он обещает слушаться. Вспоминает, что выпивал с кузнецом у себя в хижине.", "story")
		"threat":
			_change_relation("hunter", -10, 14, 34)
			add_log("Вы пригрозили охотнику выселением. Нехотя он подчиняется, но таит злобу. Бросает, что кузнец в последний раз пил с ним в его хижине.", "bad")
	# СТРОГО ПО ПРАВКАМ 1: НЕ даёт прямых указаний на старое поместье — только намёк!
	quests["find_blacksmith"]["progress"] = "Пил с охотником в хижине — далеко уйти не мог"
	AudioManager.play_sfx("chime")
	fx_event.emit("story", Vector2i(0, 1), "Охотник слушается")
	_check_quests()
	state_changed.emit()

func use_alcohol_for_peasants() -> bool:
	if alcohol_stock < 1:
		add_log("Нет алкоголя! Купите его у торговца за 200 зол.", "bad")
		return false
	alcohol_stock -= 1
	_change_relation("peasants", 16, -2, -10)
	add_log("Вы угостили крестьян бочонком вина — уважение к вам выросло (+16)!", "good")
	AudioManager.play_sfx("chime")
	fx_event.emit("good", Vector2i(1, 1), "+Уважение!")
	state_changed.emit()
	return true

# --- Сектора песочницы: выкуп территорий за условия + золото ---
func get_sector_for_tile(coord: Vector2i) -> String:
	var t: Dictionary = tiles.get(coord, {})
	return str(t.get("sector_id", ""))

func is_sector_unlocked(sector_id: String) -> bool:
	return bool(unlocked_sectors.get(sector_id, false))

func get_unlocked_sector_count() -> int:
	var cnt := 0
	for sid in unlocked_sectors.keys():
		if unlocked_sectors[sid]:
			cnt += 1
	return cnt

func get_current_tax_amount() -> int:
	return 250 + get_unlocked_sector_count() * 100

func is_sector_req_met(sector_id: String) -> bool:
	if not sandbox_mode:
		return false
	var pr_respect := int(relations["peasants"]["respect"])
	match sector_id:
		"east_valley":
			return field_organized and pr_respect >= 20
		"nw_grove":
			return weapons_count >= 1
		"north_ridge":
			return stable_built
		"ne_river":
			return day >= 6 or taxes_paid >= 1
		"se_road":
			return trader_arrived
		"sw_wilds":
			return weapons_count >= 2 and pr_respect >= 35
	return false

func buy_sector(sector_id: String) -> bool:
	if not sandbox_mode:
		add_log("В сюжетных главах расширение территории недоступно — оно открыто только в режиме «Песочница».", "bad")
		return false
	if is_sector_unlocked(sector_id) or not StoryData.SANDBOX_SECTORS.has(sector_id):
		return false
	if not is_sector_req_met(sector_id):
		add_log("Сначала выполните условие для выкупа сектора!", "bad")
		return false
	var sec: Dictionary = StoryData.SANDBOX_SECTORS[sector_id]
	var cost: int = sec["cost_gold"]
	if gold < cost:
		add_log("Недостаточно золота для выкупа (нужно %d зол.)." % cost, "bad")
		return false
	gold -= cost
	unlocked_sectors[sector_id] = true

	# Превращаем клетки выкупленного сектора в реальные играбельные биомы!
	for sc in sec["tiles"]:
		var c: Vector2i = sc
		var t: Dictionary = tiles[c]
		match sector_id:
			"east_valley":
				t["kind"] = "field_wild_north"
				t["title"] = "Долинное поле"
				t["desc"] = "Плодородное поле Богатой долины (+3 к ежедневному урожаю!). Можно разведать."
			"nw_grove":
				t["kind"] = "forest"
				t["title"] = "Старая роща"
				t["desc"] = "Богатый лес: 3 вырубки (+150 дер.), ценности и старое оружие."
				t["chops_left"] = 3
				t["stumps"] = false
				t["cleared"] = false
			"north_ridge":
				t["kind"] = "ridge"
				t["title"] = "Каменный кряж"
				t["desc"] = "Скалы с камнем и железной рудой! Добыча даёт +80 камня и +2 металла."
			"ne_river":
				t["kind"] = "river_field"
				t["title"] = "Верховье реки"
				t["desc"] = "Пассивная рыбалка (+4 еды/день). Можно разведать в поисках кладов."
			"se_road":
				t["kind"] = "meadow"
				t["title"] = "Большой тракт"
				t["desc"] = "Открыт торговый маршрут «Уездный город» (+85% к ценам)!"
			"sw_wilds":
				t["kind"] = "wilds"
				t["title"] = "Волчье урочище"
				t["desc"] = "Дикие земли разбойников! Разведка найдёт «Арабского скакуна» и богатый клад."

	_change_relation("peasants", 8, 0, -5)
	add_log("Вы выкупили владение «%s» за %d зол.! %s" % [sec["name"], cost, sec["biome_desc"]], "good")
	AudioManager.play_sfx("victory")
	fx_event.emit("good", sec["anchor"], "Сектор выкуплен!")
	state_changed.emit()
	return true

func start_mine_metal(coord: Vector2i) -> bool:
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or t["kind"] != "ridge" or t["busy"]:
		return false
	if get_free_peasants() < 2:
		add_log("Для добычи металла нужно 2 свободных крестьянина!", "bad")
		return false
	peasants_assigned += 2
	t["busy"] = true
	active_tasks.append({
		"id": _take_task_id(),
		"kind": "mine_metal",
		"coord": coord,
		"workers": 2,
		"duration": 2.0,
		"progress": 0.0,
		"uses_hunter": false,
		"label": "Добыча камня и металла",
	})
	AudioManager.play_sfx("chop")
	add_log("Двое крестьян отправились в Каменный кряж за камнем и металлом (2 дня).", "info")
	state_changed.emit()
	return true

func forge_new_weapon() -> bool:
	if not blacksmith_found:
		add_log("Кузнец ещё не вернулся!", "bad")
		return false
	var need_m: int = StoryData.PRICES["forge_new_metal"]
	var need_g: int = StoryData.PRICES["forge_new_gold"]
	if metal < need_m or gold < need_g:
		add_log("Для ковки нового оружия нужно %d металла и %d зол. (Выкупите «Каменный кряж»!)" % [need_m, need_g], "bad")
		return false
	metal -= need_m
	gold -= need_g
	weapons_count += 1
	_change_relation("blacksmith", 10, 0, -5)
	add_log("Кузнец выковал новое оружие из добытого металла (+1 рабочее оружие)!", "good")
	AudioManager.play_sfx("hammer")
	fx_event.emit("good", Vector2i(1, 1), "+1 оружие!")
	state_changed.emit()
	return true

func build_house() -> bool:
	var nw: int = StoryData.PRICES["house_wood"]
	var ns: int = StoryData.PRICES["house_stone"]
	if wood < nw or stone < ns:
		add_log("Для новой избы нужно %d дер. и %d камня." % [nw, ns], "bad")
		return false
	wood -= nw
	stone -= ns
	extra_houses += 1
	peasants_total += 1
	_change_relation("peasants", 8, 0, -5)
	add_log("Построена новая изба! В деревню переехала новая семья (+1 рабочий).", "good")
	AudioManager.play_sfx("build")
	fx_event.emit("good", Vector2i(1, 1), "+1 житель!")
	state_changed.emit()
	return true

func build_workshop() -> bool:
	if workshop_built or not is_sector_unlocked("east_valley") or selected_crop == "":
		return false
	var nw: int = StoryData.PRICES["workshop_wood"]
	var ns: int = StoryData.PRICES["workshop_stone"]
	var ng: int = StoryData.PRICES["workshop_gold"]
	if wood < nw or stone < ns or gold < ng:
		add_log("Для мастерской нужно %d дер., %d камня и %d зол." % [nw, ns, ng], "bad")
		return false
	wood -= nw
	stone -= ns
	gold -= ng
	workshop_built = true
	_change_relation("peasants", 14, 0, -10)
	add_log("Построена мастерская: %s!" % StoryData.CROP_WORKSHOPS[selected_crop], "good")
	AudioManager.play_sfx("victory")
	fx_event.emit("good", Vector2i(1, 1), "+200 зол./дн.!")
	state_changed.emit()
	return true

# --- Личная разведка ГГ (1 день, уникальные ценности и сюжетные предметы!) ---
func start_gg_scout(coord: Vector2i) -> bool:
	if gg_away:
		add_log("Вы уже отправились на разведку!", "bad")
		return false
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or t["busy"]:
		add_log("Этот участок сейчас занят.", "bad")
		return false
	gg_away = true
	gg_away_reason = t["title"]
	t["busy"] = true
	active_tasks.append({
		"id": _take_task_id(),
		"kind": "gg_scout",
		"coord": coord,
		"workers": 0,
		"duration": 1.0, # СТРОГО ПО ПРАВКАМ 1: 1 день!
		"progress": 0.0,
		"uses_hunter": false,
		"uses_gg": true,
		"label": "Личная разведка ГГ",
	})
	AudioManager.play_sfx("paper")
	add_log("Вы лично отправились осматривать «%s» (1 день)." % t["title"], "story")
	state_changed.emit()
	return true

func start_chop_forest(coord: Vector2i) -> bool:
	if not field_organized:
		add_log("Сначала примирите крестьян на поле, чтобы освободились рабочие!", "bad")
		return false
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or t["kind"] != "forest" or t["busy"] or int(t["chops_left"]) <= 0:
		return false
	if get_free_peasants() < 1:
		add_log("Нет свободных крестьян для рубки леса!", "bad")
		return false
	_roll_discontent_grumble("peasants", "вырубка леса")
	peasants_assigned += 1
	t["busy"] = true
	active_tasks.append({
		"id": _take_task_id(),
		"kind": "chop",
		"coord": coord,
		"workers": 1,
		"duration": 0.75,
		"progress": 0.0,
		"uses_hunter": false,
		"label": "Вырубка леса",
	})
	AudioManager.play_sfx("chop")
	add_log("Крестьянин отправился рубить лес (%d/%d)." % [4 - int(t["chops_left"]), 3], "info")
	state_changed.emit()
	return true

func start_clear_stumps(coord: Vector2i) -> bool:
	if not field_organized:
		add_log("Сначала наладьте работу в поле!", "bad")
		return false
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or t["kind"] != "forest" or t["busy"] or not t["stumps"]:
		return false
	if get_free_peasants() < 1:
		add_log("Нет свободных крестьян для корчёвки пней!", "bad")
		return false
	peasants_assigned += 1
	t["busy"] = true
	active_tasks.append({
		"id": _take_task_id(),
		"kind": "stumps",
		"coord": coord,
		"workers": 1,
		"duration": 0.65,
		"progress": 0.0,
		"uses_hunter": false,
		"label": "Корчёвка пней",
	})
	AudioManager.play_sfx("chop")
	add_log("Крестьянин начал корчевать пни под будущее поле.", "info")
	state_changed.emit()
	return true

func start_explore_biome(coord: Vector2i, use_hunter: bool) -> bool:
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or t["busy"] or t["explored"]:
		return false
	if use_hunter:
		if hunter_away:
			add_log("Охотник уже на задании!", "bad")
			return false
		hunter_away = true
		hunter_away_reason = "разведка"
		t["busy"] = true
		active_tasks.append({
			"id": _take_task_id(),
			"kind": "explore_biome",
			"coord": coord,
			"workers": 0,
			"duration": 0.7,
			"progress": 0.0,
			"uses_hunter": true,
			"label": "Разведка (охотник)",
		})
	else:
		if not field_organized:
			add_log("Сначала примирите крестьян, чтобы освободился рабочий!", "bad")
			return false
		if get_free_peasants() < 1:
			add_log("Нет свободных крестьян!", "bad")
			return false
		if food < 2.0:
			add_log("Нужно хотя бы 2 еды на припасы в дорогу!", "bad")
			return false
		food -= 2.0
		peasants_assigned += 1
		t["busy"] = true
		active_tasks.append({
			"id": _take_task_id(),
			"kind": "explore_biome",
			"coord": coord,
			"workers": 1,
			"duration": 1.3,
			"progress": 0.0,
			"uses_hunter": false,
			"label": "Разведка (крестьянин)",
		})
	AudioManager.play_sfx("paper")
	add_log("Отправлена разведка в «%s»." % t["title"], "info")
	state_changed.emit()
	return true

func start_explore_old_manor(use_hunter: bool) -> bool:
	var coord := Vector2i(-2, 3)
	var t: Dictionary = tiles[coord]
	if t["busy"]:
		add_log("В старом поместье уже идёт разведка!", "bad")
		return false
	if old_manor_explored and blacksmith_found:
		add_log("Старое поместье уже полностью осмотрено.", "info")
		return false
	if use_hunter:
		if hunter_away:
			add_log("Охотник уже занят!", "bad")
			return false
		hunter_away = true
		hunter_away_reason = "осмотр старого поместья"
		t["busy"] = true
		active_tasks.append({
			"id": _take_task_id(),
			"kind": "explore_old_manor",
			"coord": coord,
			"workers": 0,
			"duration": 1.0,
			"progress": 0.0,
			"uses_hunter": true,
			"label": "Осмотр руин (охотник)",
		})
		add_log("Охотник ушёл осматривать старое поместье (1 день).", "story")
	else:
		if not field_organized:
			add_log("Сначала примирите крестьян (или отправьте охотника / идите сами)!", "bad")
			return false
		if get_free_peasants() < 1:
			add_log("Нет свободных крестьян!", "bad")
			return false
		var ration := 3.0 if food >= 3.0 else food
		food -= ration
		peasants_assigned += 1
		t["busy"] = true
		active_tasks.append({
			"id": _take_task_id(),
			"kind": "explore_old_manor",
			"coord": coord,
			"workers": 1,
			"duration": 2.0,
			"progress": 0.0,
			"uses_hunter": false,
			"label": "Осмотр руин (крестьянин)",
			"has_rations": ration >= 3.0,
		})
		_roll_discontent_grumble("peasants", "разведка старого поместья")
		add_log("Крестьянин отправлен к руинам старого поместья (2 дня, повышенный риск).", "story")
	AudioManager.play_sfx("paper")
	state_changed.emit()
	return true

func start_mine_stone(coord: Vector2i) -> bool:
	var t: Dictionary = tiles.get(coord, {})
	if t.is_empty() or not t["has_stone"] or t["stone_mined"] or t["busy"]:
		return false
	if get_free_peasants() < 3:
		add_log("Для добычи камня нужно 3 свободных крестьянина!", "bad")
		return false
	peasants_assigned += 3
	t["busy"] = true
	active_tasks.append({
		"id": _take_task_id(),
		"kind": "mine_stone",
		"coord": coord,
		"workers": 3,
		"duration": 3.0,
		"progress": 0.0,
		"uses_hunter": false,
		"label": "Добыча камня",
	})
	AudioManager.play_sfx("chop")
	add_log("Трое крестьян отправились добывать камень (3 дня).", "info")
	state_changed.emit()
	return true

func build_stable() -> bool:
	if stable_built: return false
	var need_wood: int = StoryData.PRICES["stable_wood"]
	if wood < need_wood:
		add_log("Недостаточно древесины для конюшни (нужно %d)." % need_wood, "bad")
		return false
	wood -= need_wood
	stable_built = true
	_change_relation("groom", 15, 0, -10)
	_change_relation("butler", 12, 0, -5)
	add_log("Конюшня восстановлена! Теперь гнедая лошадь не сбежит по возвращении.", "good")
	AudioManager.play_sfx("build")
	fx_event.emit("good", Vector2i(0, 0), "Конюшня готова!")
	_check_quests()
	state_changed.emit()
	return true

func build_study() -> bool:
	if study_built: return false
	var need_stone: int = StoryData.PRICES["study_stone"]
	var need_gold: int = StoryData.PRICES["study_gold"]
	if stone < need_stone or gold < need_gold:
		add_log("Для кабинета и камина нужно %d камня и %d золота." % [need_stone, need_gold], "bad")
		return false
	stone -= need_stone
	gold -= need_gold
	study_built = true
	_change_relation("butler", 22, 0, -12)
	_change_relation("peasants", 10, 0, -6)
	add_log("Кабинет и камин восстановлены! В поместье снова тепло и сухо.", "good")
	AudioManager.play_sfx("victory")
	fx_event.emit("good", Vector2i(0, 0), "Кабинет готов!")
	_check_quests()
	state_changed.emit()
	return true

func heal_groom_with_medicine() -> bool:
	if groom_healed or groom_healing or not has_medicine:
		return false
	has_medicine = false
	groom_healing = true
	groom_heal_progress = 0.0
	groom_heal_duration = 1.5 if medicine_source == "trader" else 3.0
	add_log("Вы передали лекарство конюху. Он поправится через %.1f дн." % groom_heal_duration, "good")
	AudioManager.play_sfx("chime")
	_update_quest_texts()
	state_changed.emit()
	return true

func start_horse_search() -> bool:
	if not groom_healed or horse_found or groom_searching_horse:
		return false
	groom_searching_horse = true
	groom_search_progress = 0.0
	groom_search_duration = 1.0 if horse_spotted else 3.0
	add_log("Конюх отправился искать гнедую лошадь (%d дн.)." % int(groom_search_duration), "story")
	if not stable_built:
		add_log("Осторожно: конюшня ещё не восстановлена! Без неё лошадь снова сбежит.", "alert")
	AudioManager.play_sfx("paper")
	state_changed.emit()
	return true

# Перековка старого оружия кузнецом (ТОЛЬКО деньги, БЕЗ металла!)
func reforge_old_weapon() -> bool:
	if not blacksmith_found:
		add_log("Кузнец ещё не вернулся в деревню!", "bad")
		return false
	if old_weapons < 1:
		add_log("Нет старого оружия для перековки! Найдите его при разведке.", "bad")
		return false
	var cost: int = StoryData.PRICES["reforge_gold"]
	if gold < cost:
		add_log("Нужно %d золота для перековки!" % cost, "bad")
		return false
	old_weapons -= 1
	gold -= cost
	weapons_count += 1
	_change_relation("blacksmith", 12, 0, -6)
	add_log("Кузнец перековал старое оружие! Металл не понадобился (+1 рабочее оружие).", "good")
	AudioManager.play_sfx("hammer")
	fx_event.emit("good", Vector2i(1, 1), "+1 оружие!")
	state_changed.emit()
	return true

# --- Торговый агент: маршруты и особые заказы (ПРАВКИ 1) ---
func get_route_multiplier(route_id: String, item_id: String) -> float:
	var m: float = float(route_conditions.get(route_id, {}).get("mult", 1.0))
	if special_order["active"] and special_order["route_id"] == route_id and special_order["item_id"] == item_id:
		m *= 1.5 # +50% за выполнение особого запроса!
	return m

func send_trade_shipment(route_id: String, item_id: String) -> bool:
	if not trader_arrived or not StoryData.TRADE_ROUTES.has(route_id):
		return false
	var route: Dictionary = StoryData.TRADE_ROUTES[route_id]
	var mult := get_route_multiplier(route_id, item_id)
	var base_gold := 0
	var item_label := ""

	match item_id:
		"fur_squirrel":
			if fur_squirrel < 1: return false
			base_gold = fur_squirrel * int(StoryData.PRICES["fur_squirrel"])
			item_label = "Мех белки (%d)" % fur_squirrel
			fur_squirrel = 0
		"fur_muskrat":
			if fur_muskrat < 1: return false
			base_gold = fur_muskrat * int(StoryData.PRICES["fur_muskrat"])
			item_label = "Мех ондатры (%d)" % fur_muskrat
			fur_muskrat = 0
		"crop":
			if crop_stock < 1 or selected_crop == "": return false
			var cdef: Dictionary = StoryData.CROPS[selected_crop]
			base_gold = crop_stock * int(cdef["sell_price"])
			item_label = "%s (%d)" % [cdef["name"], crop_stock]
			crop_stock = 0
		"valuables":
			if valuables_gold < 1: return false
			base_gold = valuables_gold
			item_label = "Ценности (%d шт.)" % valuables_count
			valuables_count = 0
			valuables_gold = 0
		"wood":
			var pack: int = StoryData.PRICES["wood_sell_pack"]
			if wood < pack: return false
			base_gold = int(StoryData.PRICES["wood_sell_price"])
			item_label = "Дерево (%d)" % pack
			wood -= pack
		"stone":
			var spack: int = StoryData.PRICES["stone_sell_pack"]
			if stone < spack: return false
			base_gold = int(StoryData.PRICES["stone_sell_price"])
			item_label = "Камень (%d)" % spack
			stone -= spack
		_:
			return false

	var reward := int(round(float(base_gold) * mult))
	var is_special: bool = (special_order["active"] and special_order["route_id"] == route_id and special_order["item_id"] == item_id)
	if is_special:
		special_order["active"] = false
		_special_order_cooldown = 1.2

	active_deliveries.append({
		"id": _take_task_id(),
		"route_name": route["name"],
		"item_label": item_label,
		"gold_reward": reward,
		"duration": float(route["delivery_days"]),
		"progress": 0.0,
	})
	add_log("Отправлен обоз в «%s»: %s → ожидается +%d зол. через %.1f дн.%s" % [
		route["name"], item_label, reward, float(route["delivery_days"]),
		" (ОСОБЫЙ ЗАКАЗ!)" if is_special else ""
	], "info")
	AudioManager.play_sfx("coin")
	state_changed.emit()
	return true

func trade_buy(item: String) -> bool:
	if not trader_arrived:
		return false
	match item:
		"medicine":
			if groom_healed or groom_healing or has_medicine:
				add_log("Лекарство для конюха уже не требуется.", "info")
				return false
			var price: int = StoryData.PRICES["medicine_buy"]
			if gold < price:
				add_log("Недостаточно золота (нужно %d)." % price, "bad")
				return false
			gold -= price
			has_medicine = true
			medicine_source = "trader"
			add_log("Куплено качественное лекарство (1.5 дня лечения)!", "good")
		"weapon":
			var wprice: int = StoryData.PRICES["weapon_buy"]
			if gold < wprice:
				add_log("Недостаточно золота для оружия (нужно %d)." % wprice, "bad")
				return false
			gold -= wprice
			weapons_count += 1
			add_log("Куплено готовое оружие у торговца (+1 оружие)!", "good")
		"alcohol":
			var aprice: int = StoryData.PRICES["alcohol_buy"]
			if gold < aprice:
				add_log("Недостаточно золота для алкоголя (нужно %d)." % aprice, "bad")
				return false
			gold -= aprice
			alcohol_stock += 1
			add_log("Куплен бочонок алкоголя! Можете угостить крестьян в деревне (+уважение).", "good")
		"stone":
			var cost: int = StoryData.PRICES["stone_buy_cost"]
			var amt: int = StoryData.PRICES["stone_buy_pack"]
			if gold < cost:
				add_log("Недостаточно золота (нужно %d)." % cost, "bad")
				return false
			gold -= cost
			stone += amt
			add_log("Куплено %d камня у торговца." % amt, "good")
		"food":
			var cost: int = StoryData.PRICES["food_buy_cost"]
			var amt: int = StoryData.PRICES["food_buy_pack"]
			if gold < cost:
				add_log("Недостаточно золота (нужно %d)." % cost, "bad")
				return false
			gold -= cost
			food += amt
			add_log("Куплено %d провизии у торговца." % amt, "good")
		_:
			return false
	_change_relation("trader", 4, 0, -2)
	AudioManager.play_sfx("coin")
	state_changed.emit()
	return true

# --- Завершение задач ---
func _complete_task(task: Dictionary) -> void:
	var coord: Vector2i = task["coord"]
	var t: Dictionary = tiles[coord]
	t["busy"] = false
	peasants_assigned = max(0, peasants_assigned - int(task["workers"]))
	if task.get("uses_hunter", false):
		hunter_away = false
		hunter_away_reason = ""
	if task.get("uses_gg", false):
		gg_away = false
		gg_away_reason = ""

	match task["kind"]:
		"chop":
			wood += 150
			t["chops_left"] = max(0, int(t["chops_left"]) - 1)
			fx_event.emit("loot", coord, "+150 древесины")
			if int(t["chops_left"]) <= 0:
				t["stumps"] = true
				t["title"] = "Вырубка (пни)"
				t["desc"] = "Лес срублен. Выкорчуйте пни (+50 древесины), чтобы получить чистое поле."
				add_log("Участок леса вырублен! Остались пни (+150 древесины).", "good")
			else:
				add_log("Вырубка завершена: +150 древесины. Осталось рубок: %d." % int(t["chops_left"]), "good")
			AudioManager.play_sfx("chop")

		"stumps":
			wood += 50
			t["stumps"] = false
			t["cleared"] = true
			t["title"] = "Чистое поле (под плуг)"
			t["desc"] = "Пни выкорчеваны. В следующих главах, когда появится плуг, эту землю можно вспахать."
			fx_event.emit("loot", coord, "+50 дер. / поле!")
			add_log("Пни выкорчеваны: +50 древесины. Появилось чистое поле!", "good")
			AudioManager.play_sfx("build")

		"gg_scout":
			t["explored"] = true
			var kind: String = t["kind"]
			if kind in ["river", "river_bridge", "river_field"] and not has_dirty_water and not hunter_sobered:
				has_dirty_water = true
				var vg := _rng.randi_range(90, 180)
				valuables_count += 1
				valuables_gold += vg
				add_log("Вы набрали флягу мутной речной воды (для обмана охотника!) и нашли старое украшение (оценка %d зол.)." % vg, "good")
				fx_event.emit("good", coord, "Грязная вода + клад!")
			elif kind == "old_manor":
				_resolve_old_manor_success(coord, false, true)
			else:
				var roll := _rng.randf()
				if roll < 0.42:
					old_weapons += 1
					var vg2 := _rng.randi_range(120, 260)
					valuables_count += 1
					valuables_gold += vg2
					add_log("Вы лично нашли старое оружие (перековка у кузнеца!) и ценности на %d зол.!" % vg2, "good")
					fx_event.emit("loot", coord, "Оружие + ценности!")
				elif roll < 0.78:
					var vg3 := _rng.randi_range(220, 420)
					valuables_count += 1
					valuables_gold += vg3
					add_log("Удачная личная разведка: вы нашли редкие украшения (оценка %d зол.)!" % vg3, "good")
					fx_event.emit("loot", coord, "Ценности %d зол.!" % vg3)
				elif not stone_deposit_discovered and kind == "forest":
					stone_deposit_discovered = true
					t["has_stone"] = true
					add_log("Вы нашли залежь строительного камня (+120 камня за 3 дня, нужно 3 раб.)!", "good")
					fx_event.emit("good", coord, "Найден камень!")
				else:
					var g := _rng.randi_range(180, 320)
					gold += g
					add_log("В заросшем схроне вы нашли кошель с %d золотыми!" % g, "good")
					fx_event.emit("loot", coord, "+%d зол." % g)
			AudioManager.play_sfx("chime")

		"explore_biome":
			t["explored"] = true
			if t["kind"] == "wilds" and not arabian_horse_found:
				arabian_horse_found = true
				valuables_count += 1
				valuables_gold += 450
				fx_event.emit("good", coord, "Арабский скакун!")
				add_log("В Волчьем урочище найден редкий «Арабский скакун» и разбойничий клад на 450 зол.!", "good")
				AudioManager.play_sfx("victory")
				_update_quest_texts()
				state_changed.emit()
				return
			var roll := _rng.randf()
			if not stone_deposit_discovered and t["kind"] == "forest" and roll < 0.45:
				stone_deposit_discovered = true
				t["has_stone"] = true
				t["title"] = "Лес (залежь камня)"
				t["desc"] = "Найдены выходы строительного камня! Для добычи нужно 3 крестьянина и 3 дня."
				fx_event.emit("good", coord, "Найден камень!")
				add_log("Разведка нашла залежь камня! Можно добыть (+120 камня за 3 дня, 3 раб.).", "good")
			elif not horse_spotted and not horse_found and roll < 0.65:
				horse_spotted = true
				t["has_horse_clue"] = true
				fx_event.emit("good", coord, "Следы гнедой!")
				add_log("Замечена гнедая лошадь! Теперь конюх найдёт её за 1 день вместо 3!", "good")
			elif roll < 0.78:
				old_weapons += 1
				fx_event.emit("loot", coord, "Старое оружие!")
				add_log("Разведчики нашли старое оружие — кузнец может перековать его без металла!", "good")
			else:
				var vg := _rng.randi_range(140, 300)
				valuables_count += 1
				valuables_gold += vg
				fx_event.emit("loot", coord, "Ценности (%d зол.)" % vg)
				add_log("Разведчики принесли старые украшения (оценка %d зол., можно продать торговцу)!" % vg, "good")
			AudioManager.play_sfx("chime")

		"explore_old_manor":
			var is_hunter: bool = task["uses_hunter"]
			var has_rations: bool = task.get("has_rations", true)
			var fail_chance := 0.08 if is_hunter else 0.42
			if not is_hunter:
				if weapons_count > 0: fail_chance -= 0.22
				if has_rations: fail_chance -= 0.10
				fail_chance = max(0.08, fail_chance)

			if not is_hunter and _rng.randf() < fail_chance:
				peasants_total = max(2, peasants_total - 1)
				_change_relation("peasants", -10, 8, 18)
				add_log("Беда! Крестьянин не вернулся из леса — сгинул по пути к старому поместью.", "bad")
				fx_event.emit("bad", coord, "Пропал крестьянин!")
				AudioManager.play_sfx("alert")
			else:
				_resolve_old_manor_success(coord, is_hunter, false)

		"mine_stone":
			stone += 120
			t["stone_mined"] = true
			t["has_stone"] = false
			fx_event.emit("loot", coord, "+120 камня")
			add_log("Добыча камня завершена: +120 камня доставлено в поместье!", "good")
			AudioManager.play_sfx("build")

		"mine_metal":
			stone += 80
			metal += 2
			fx_event.emit("loot", coord, "+80 кам. / +2 мет.")
			add_log("Из Каменного кряжа доставлено 80 камня и 2 металла! Кузнец может ковать новое оружие.", "good")
			AudioManager.play_sfx("hammer")

	_update_quest_texts()
	state_changed.emit()

func _resolve_old_manor_success(coord: Vector2i, is_hunter: bool, is_gg: bool) -> void:
	var t: Dictionary = tiles[coord]
	old_manor_explored = true
	quests["old_manor_light"]["done"] = true
	quests["old_manor_light"]["progress"] = "Огонёк разгадан — это был костерок кузнеца!"
	var found_gold := 280
	gold += found_gold
	var msg := "В развалинах старого поместья найден пропавший кузнец! Перепив с охотником, он заблудился, вышел на руины и питался мхом да дождевой водой. Также найдено %d золота." % found_gold
	if not blacksmith_found:
		blacksmith_found = true
		old_weapons += 1
		msg += " Рядом лежало старое оружие — кузнец сможет перековать его за %d зол. без металла." % int(StoryData.PRICES["reforge_gold"])
		t["desc"] = "Осмотренные руины. Здесь скрывался заблудившийся кузнец."
	if is_hunter and not groom_healed and not groom_healing and not has_medicine:
		has_medicine = true
		medicine_source = "ruins"
		msg += " Кроме того, охотник отыскал старые лекарства для конюха (бесплатно, 3 дня лечения)!"
	if is_gg:
		valuables_count += 1
		valuables_gold += 240
		msg += " А вы прихватили старинную брошь (ценность на 240 зол.)!"
	if not horse_spotted and not horse_found:
		horse_spotted = true
		msg += " По дороге замечены следы гнедой лошади — поиск займёт 1 день!"
	add_log(msg, "good")
	dialogue_requested.emit({
		"type": "event",
		"speaker": "Кузнец",
		"portrait": "blacksmith",
		"title": "Находка в старом поместье",
		"text": msg
	})
	AudioManager.play_sfx("victory")
	fx_event.emit("good", coord, "Кузнец найден!")
	_check_quests()

func _take_task_id() -> int:
	var id := next_task_id
	next_task_id += 1
	return id

func _check_quests() -> void:
	if sandbox_mode:
		_update_quest_texts()
		return
	if field_organized: quests["organize_field"]["done"] = true
	if hunter_sobered: quests["sober_hunter"]["done"] = true
	if blacksmith_found: quests["find_blacksmith"]["done"] = true
	if old_manor_explored: quests["old_manor_light"]["done"] = true
	if groom_healed and horse_found: quests["groom_horse"]["done"] = true
	if stable_built and study_built: quests["restore_manor"]["done"] = true
	_update_quest_texts()

	var all_done := true
	for qid in StoryData.QUEST_ORDER:
		if not quests[qid]["done"]:
			all_done = false
			break
	if all_done and not chapter_finished:
		chapter_finished = true
		speed = 0
		AudioManager.play_sfx("victory")
		add_log("Все дела Главы I завершены! Но вы понимаете, что поместье только начало оживать...", "story")
		chapter_completed.emit(1)

func _update_quest_texts() -> void:
	if quests["organize_field"]["done"]:
		quests["organize_field"]["progress"] = "Выбрана культура: %s" % StoryData.CROPS.get(selected_crop, {}).get("name", "-")
	if quests["sober_hunter"]["done"]:
		match hunter_method:
			"drink": quests["sober_hunter"]["progress"] = "Перепит («граф Бухчанский», пьёт, но слушается)"
			"magic": quests["sober_hunter"]["progress"] = "Обманут «магией» (Страх)"
			"threat": quests["sober_hunter"]["progress"] = "Пригрозили выселением (Недоверие)"
	if quests["find_blacksmith"]["done"]:
		quests["find_blacksmith"]["progress"] = "Кузнец в деревне (перековка оружия)"
	if groom_healed and horse_found:
		quests["groom_horse"]["progress"] = "Конюх здоров, гнедая в конюшне!"
	elif groom_searching_horse:
		quests["groom_horse"]["progress"] = "Поиск гнедой: %.1f/%.1f дн." % [groom_search_progress, groom_search_duration]
	elif groom_healed:
		quests["groom_horse"]["progress"] = "Конюх здоров — можно искать гнедую!"
	elif groom_healing:
		quests["groom_horse"]["progress"] = "Лечение: %.1f/%.1f дн." % [groom_heal_progress, groom_heal_duration]
	elif has_medicine:
		quests["groom_horse"]["progress"] = "Лекарство есть — передайте его конюху!"

	var st_txt := "Готово" if stable_built else "%d/500 дер." % min(wood, 500)
	var study_txt := "Готово" if study_built else "%d/200 кам., %d/3000 зол." % [min(stone, 200), min(gold, 3000)]
	quests["restore_manor"]["progress"] = "Конюшня: %s | Кабинет: %s" % [st_txt, study_txt]

func add_log(text: String, kind: String = "info") -> void:
	logs.push_front({"day": day, "hour": int(hour) % 24, "text": text, "kind": kind})
	if logs.size() > 30:
		logs.resize(30)
	log_added.emit(logs[0])

func get_time_string() -> String:
	var h := int(hour) % 24
	var m := int((hour - floor(hour)) * 60.0)
	return "%02d:%02d" % [h, m]

func is_night() -> bool:
	return hour >= 20.5 or hour < 5.5

# --- Сохранение / Загрузка ---
func save_game() -> bool:
	var data := {
		"chapter_id": chapter_id, "day": day, "hour": hour,
		"wood": wood, "stone": stone, "gold": gold, "food": food,
		"fur_squirrel": fur_squirrel, "fur_muskrat": fur_muskrat,
		"crop_stock": crop_stock, "selected_crop": selected_crop,
		"old_weapons": old_weapons, "metal": metal, "valuables_count": valuables_count, "valuables_gold": valuables_gold,
		"alcohol_stock": alcohol_stock, "has_dirty_water": has_dirty_water,
		"sandbox_mode": sandbox_mode, "unlocked_sectors": unlocked_sectors,
		"workshop_built": workshop_built, "extra_houses": extra_houses,
		"arabian_horse_found": arabian_horse_found, "taxes_paid": taxes_paid, "next_tax_day": next_tax_day,
		"butler_hint_hunter": butler_hint_hunter, "butler_hint_water": butler_hint_water,
		"butler_hint_valuables": butler_hint_valuables,
		"weapons_count": weapons_count, "has_medicine": has_medicine, "medicine_source": medicine_source,
		"stable_built": stable_built, "study_built": study_built,
		"horse_found": horse_found, "horse_spotted": horse_spotted,
		"stone_deposit_discovered": stone_deposit_discovered,
		"intro_shown": intro_shown, "field_organized": field_organized,
		"trader_arrived": trader_arrived, "hunter_sobered": hunter_sobered,
		"hunter_method": hunter_method, "hunter_calls_count": hunter_calls_count,
		"hunter_knows_blacksmith": hunter_knows_blacksmith,
		"night_light_seen": night_light_seen, "old_manor_explored": old_manor_explored,
		"blacksmith_found": blacksmith_found, "groom_healed": groom_healed,
		"groom_healing": groom_healing, "groom_heal_progress": groom_heal_progress,
		"groom_heal_duration": groom_heal_duration,
		"groom_searching_horse": groom_searching_horse,
		"groom_search_progress": groom_search_progress,
		"groom_search_duration": groom_search_duration,
		"peasants_total": peasants_total, "peasants_on_field": peasants_on_field,
		"route_conditions": route_conditions, "next_route_refresh_day": next_route_refresh_day,
		"special_order": special_order,
		"relations": relations, "quests": quests,
		"tiles": _serialize_tiles(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	f.close()
	has_save_file = true
	add_log("Игра сохранена.", "info")
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH): return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null: return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY: return false
	var d: Dictionary = parsed
	reset_new_game(false)
	for key in [
		"chapter_id", "day", "hour", "wood", "stone", "gold", "food", "fur_squirrel", "fur_muskrat",
		"crop_stock", "selected_crop", "old_weapons", "metal", "valuables_count", "valuables_gold",
		"alcohol_stock", "has_dirty_water", "sandbox_mode", "workshop_built", "extra_houses",
		"arabian_horse_found", "taxes_paid", "next_tax_day",
		"butler_hint_hunter", "butler_hint_water",
		"butler_hint_valuables", "weapons_count", "has_medicine", "medicine_source",
		"stable_built", "study_built", "horse_found", "horse_spotted", "stone_deposit_discovered",
		"intro_shown", "field_organized", "trader_arrived", "hunter_sobered", "hunter_method",
		"hunter_calls_count", "hunter_knows_blacksmith", "night_light_seen", "old_manor_explored",
		"blacksmith_found", "groom_healed", "groom_healing", "groom_heal_progress", "groom_heal_duration",
		"groom_searching_horse", "groom_search_progress", "groom_search_duration",
		"peasants_total", "peasants_on_field", "next_route_refresh_day",
	]:
		if d.has(key): set(key, d[key])
	if d.has("route_conditions"): route_conditions = d["route_conditions"]
	if d.has("special_order"): special_order = d["special_order"]
	if d.has("relations"): relations = d["relations"]
	if d.has("unlocked_sectors"): unlocked_sectors = d["unlocked_sectors"]
	if d.has("quests"): quests = d["quests"]
	if d.has("tiles"): _deserialize_tiles(d["tiles"])
	if sandbox_mode:
		_enable_sandbox_sector_tiles()
	hour = fposmod(float(hour), 24.0)
	paused_by_ui = false
	speed = 1
	add_log("Сохранение загружено (День %d)." % day, "info")
	state_changed.emit()
	return true

func _serialize_tiles() -> Dictionary:
	var out := {}
	for k in tiles.keys():
		var t: Dictionary = tiles[k]
		out["%d,%d" % [k.x, k.y]] = {
			"title": t["title"], "desc": t["desc"],
			"chops_left": t["chops_left"], "stumps": t["stumps"],
			"cleared": t["cleared"], "explored": t["explored"],
			"has_stone": t["has_stone"], "stone_mined": t["stone_mined"],
			"has_horse_clue": t["has_horse_clue"],
			"kind": t["kind"],
		}
	return out

func _deserialize_tiles(data: Dictionary) -> void:
	for key_str in data.keys():
		var parts: PackedStringArray = key_str.split(",")
		if parts.size() == 2:
			var c := Vector2i(int(parts[0]), int(parts[1]))
			if tiles.has(c):
				var src: Dictionary = data[key_str]
				for f in src.keys():
					tiles[c][f] = src[f]
