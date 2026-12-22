---
tags: [noblepunk, dev, api, reference]
---

# Справочник скриптов и методов (API Reference)

> Актуально для **`v1.5.0`** (`versionCode 13`).

---

## 1. `scripts/autoload/game_state.gd` (Singleton `GameState`, `extends Node`)

Главный контроллер симуляции: время, ресурсы, карта, задачи, торговля, отношения, сектора песочницы, сохранения.

### Сигналы
| Сигнал | Когда срабатывает |
| --- | --- |
| `state_changed` | Любое изменение ресурсов, флагов, построек, отношений или задач |
| `log_added(entry: Dictionary)` | Новая запись в хронике `{day, hour, text, kind}` |
| `dialogue_requested(payload: Dictionary)` | Запрос открыть диалог (`type: "intro"` или `"event"`) |
| `selection_changed(coord: Vector2i)` | Игрок выбрал другую клетку на карте |
| `time_ticked(day: int, hour: float)` | Каждый кадр продвижения игрового времени |
| `chapter_completed(chapter_id: int)` | Все 6 задач Главы I выполнены (только вне песочницы) |
| `night_light_triggered` | Наступила первая ночь (`hour >= 21.0`) — загорелся огонёк в руинах |
| `fx_event(event_type, coord, text)` | Запрос всплывающей подписи на карте (`good`, `bad`, `alert`, `loot`, `story`) |

### Инициализация, режимы и карта
| Метод | Описание |
| --- | --- |
| `reset_new_game(stay_in_menu = false)` | Полный сброс всех ресурсов, отношений (`0/15/50` для крестьян), задач и карты |
| `start_new_game()` | Запуск сюжетной Главы I с открытием пролога (`intro`) |
| `start_sandbox_game(crop_id = "apples")` | Запуск Песочницы со стартовой культурой, конюшней, кузнецом, торговым агентом и налогами |
| `enter_sandbox_from_chapter1()` | Переход в Песочницу после финала Главы I с сохранением прогресса |
| `_enable_sandbox_sector_tiles()` | Делает клетки внешних 6 секторов кликабельными (`interactive = true`) |
| `_build_map()` | Генерирует сетку карты: центр, деревня, хижина, река/мост, поля, леса Ю/СЗ/С, СВ пойма, старое поместье и сектора |
| `_add_forest_tile(c, title, desc)` | Создаёт лесную клетку с `chops_left = 3` |
| `_set_tile(x, y, kind, title, interactive, desc)` | Регистрирует клетку в словаре `tiles` |
| `_spawn_ambient_walkers()` | Создаёт фоновых жителей (дворецкий, охотник, 3 крестьянина) |
| `select_tile(coord)` | Меняет `selected_coord` и шлёт `selection_changed` |

### Время и пассивная симуляция
| Метод | Описание |
| --- | --- |
| `_process(delta)` | Конвертирует реальный `delta * speed` в игровые дни (`SECONDS_PER_DAY_AT_1X = 28.0`) |
| `_advance_time(day_delta)` | Двигает часы/дни, ночной огонёк, силки, урожай, еду, особые заказы, обозы, лечение, поиск лошади и `active_tasks` |
| `_on_new_day()` | Пассивная рыбалка (`ne_river`), доход мастерской (`+200 зол.`), налоги в песочнице, смена торговых условий раз в 3 дня |
| `_refresh_route_conditions()` | Пересчитывает множители спроса для Окольной, Подхребтового и Уездного города |
| `_spawn_special_order()` | Создаёт особый запрос на `1 день` (`+50%` к цене) |
| `_hunter_collect_traps()` | Добывает мясо и мех белки/ондатры (быстрее после вразумления охотника) |
| `_harvest_field()` | Начисляет урожай (бонусы от уважения и выкупа «Богатой долины») |
| `_consume_food()` | Списывает провизию раз в полдня; при нехватке растит Недоверие |
| `_update_walkers(day_delta)` | Перемещает визуальных жителей между точками карты |
| `get_time_string() -> String` | Форматирует время `HH:MM` |
| `is_night() -> bool` | Возвращает `true`, если `hour >= 20.5` или `hour < 5.5` |

### Население и отношения
| Метод | Описание |
| --- | --- |
| `get_free_peasants() -> int` | `peasants_total - peasants_on_field - peasants_assigned` |
| `get_dominant_status(who) -> String` | Возвращает статус с максимальным значением (`respect` / `fear` / `discontent`) |
| `get_status_label(status) -> String` | Русское название (`Уважение`, `Страх`, `Недоверие`) |
| `get_status_color(status) -> Color` | Цвет индикатора статуса |
| `_change_relation(who, d_respect, d_fear, d_discontent)` | Изменяет все 3 шкалы с зажимом `0..100` |
| `_check_relation_events()` | Ежедневная проверка побега (от страха), ухода к разбойникам (от недоверия) и бонуса дерева (от уважения) |
| `_roll_discontent_grumble(who, action_name)` | Пишет в хронику ворчание жителей при высоком недоверии |

### Сюжет, дворецкий, охотник, конюх, кузница
| Метод | Описание |
| --- | --- |
| `ask_butler(topic) -> String` | Темы `"hunter"`, `"water"`, `"valuables"`: открывает подсказки (`butler_hint_*`) и возвращает текст ответа |
| `organize_field_with_crop(crop_id)` | Выбирает культуру, назначает 2 крестьян на поле, поднимает уважение и призывает торгового агента |
| `sober_hunter(method)` | `"drink"` (пьёт, но слушается, «граф Бухчанский»), `"magic"` (тратит грязную воду, `+Страх`), `"threat"` (`+Недоверие`). Даёт намёк о кузнеце без прямого спойлера |
| `use_alcohol_for_peasants() -> bool` | Тратит 1 алкоголь → `+16` уважения крестьян |
| `build_stable() -> bool` | Строит конюшню (`500 дер.`) |
| `build_study() -> bool` | Восстанавливает кабинет и камин (`200 кам., 3000 зол.`) |
| `heal_groom_with_medicine() -> bool` | Запускает лечение конюха (`3 дн.` из руин или `1.5 дн.` от торговца) |
| `start_horse_search() -> bool` | Отправляет конюха за гнедой (`1 дн.` по следам или `3 дн.`). Без конюшни лошадь сбежит! |
| `reforge_old_weapon() -> bool` | Перековывает 1 старое оружие за `180 зол.` (без металла) |
| `forge_new_weapon() -> bool` | Куёт новое оружие из `1 металла` и `150 зол.` |
| `build_house() -> bool` | Строит избу (`180 дер., 40 кам.`) → `+1 житель` |
| `build_workshop() -> bool` | Строит мастерскую переработки культуры (`220 дер., 80 кам., 600 зол.`) → `+200 зол./дн.` |

### Задачи, разведка и добыча
| Метод | Описание |
| --- | --- |
| `start_gg_scout(coord) -> bool` | Личная разведка ГГ (`1 дн.`): грязная вода на речке, старое оружие, ценности или руины |
| `start_chop_forest(coord) -> bool` | Вырубка (`+150 дер.`, 3 раза → пни) |
| `start_clear_stumps(coord) -> bool` | Корчёвка пней (`+50 дер.` → чистое поле) |
| `start_explore_biome(coord, use_hunter) -> bool` | Разведка леса/полей/урочища (крестьянин или охотник) |
| `start_explore_old_manor(use_hunter) -> bool` | Осмотр руин: охотник (`1 дн.`, низкий риск + лекарство) или крестьянин (`2 дн.`, риск зависит от оружия и припасов) |
| `start_mine_stone(coord) -> bool` | Добыча камня (`+120`, `3 дн.`, `3 раб.`) |
| `start_mine_metal(coord) -> bool` | Добыча в Каменном кряже (`+80 кам., +2 мет.`, `2 дн.`, `2 раб.`) |
| `_complete_task(task)` | Обрабатывает завершение всех типов задач, освобождает рабочих/охотника/ГГ и начисляет награды |
| `_resolve_old_manor_success(coord, is_hunter, is_gg)` | Находит кузнеца, старое оружие, золото, опционально лекарство/брошь/следы лошади |
| `_check_quests()` | Обновляет выполнение задач; в `sandbox_mode` выходит сразу без вызова `chapter_completed` |
| `_update_quest_texts()` | Пересчитывает тексты прогресса всех задач |

### Сектора Песочницы
| Метод | Описание |
| --- | --- |
| `get_sector_for_tile(coord) -> String` | Возвращает `sector_id` клетки или `""` |
| `is_sector_unlocked(sector_id) -> bool` | Проверка, выкуплен ли сектор |
| `get_unlocked_sector_count() -> int` | Число выкупленных секторов |
| `get_current_tax_amount() -> int` | `250 + 100 * get_unlocked_sector_count()` |
| `is_sector_req_met(sector_id) -> bool` | Проверяет условие открытия сектора (всегда `false` вне песочницы!) |
| `buy_sector(sector_id) -> bool` | Выкупает сектор в песочнице, превращая его клетки в играбельные биомы |

### Торговля и сохранения
| Метод | Описание |
| --- | --- |
| `get_route_multiplier(route_id, item_id) -> float` | Итоговый множитель цены маршрута с учётом `+50%` особого заказа |
| `send_trade_shipment(route_id, item_id) -> bool` | Отправляет обоз (`valuables`, `fur_squirrel`, `fur_muskrat`, `crop`, `wood`, `stone`) с отложенным приходом денег |
| `trade_buy(item) -> bool` | Покупка `medicine`, `weapon` (`900`), `alcohol` (`200`), `stone`, `food` |
| `add_log(text, kind = "info")` | Добавляет запись в хронику (час всегда `% 24`) |
| `save_game() -> bool` / `load_game() -> bool` | Сохраняет и загружает JSON в `user://noblepunk_save.json` |
| `_serialize_tiles()` / `_deserialize_tiles(data)` | Сохраняет/восстанавливает состояние всех клеток карты |

---

## 2. `scripts/data/story_data.gd` (`class_name StoryData`, `extends RefCounted`)

Только статические константы и справочные тексты:
- `CHAPTERS` — заголовки Глав `1..5`.
- `CROPS` — параметры культур (`name`, `sell_price`, `daily_yield`, `food_value`, `desc`, `future_hint`, `color`, `accent`).
- `PRICES` — все цены и затраты ресурсов.
- `CROP_WORKSHOPS` — названия мастерских переработки под каждую культуру.
- `TRADE_ROUTES` — `okolnaya` (`0.5 дн.`), `podkhrebtovoe` (`1.5 дн.`, `+50%`), `county_town` (`2.0 дн.`, `+85%`).
- `SANDBOX_SECTORS` — 6 секторов (`east_valley`, `nw_grove`, `north_ridge`, `ne_river`, `se_road`, `sw_wilds`).
- `SPECIAL_ORDER_ITEMS`, `NPC_INFO`, `INTRO_SLIDES`, `QUEST_ORDER`.
- `static func get_quest_def(qid: String) -> Dictionary` — возвращает `{title, short, desc}` для задачи.

---

## 3. `scripts/autoload/audio_manager.gd` (Singleton `AudioManager`, `extends Node`)

Процедурный генератор WAV-звуков (6 плееров в пуле) и **фоновой дворянской музыки (фортепиано + скрипка)** без внешних аудиофайлов:
- `toggle_mute() -> bool` — включает/выключает весь звук (SFX + музыка).
- `toggle_music() -> bool` — отдельно включает/выключает фоновую музыку (кнопка в настройках `⚙`).
- `change_music_volume(delta_vol: float) -> float` — меняет громкость музыки (`0.0..1.0`, шаг `±10%`).
- `play_sfx(sfx_name: String)` — проигрывает звук (`click`, `paper`, `coin`, `chop`, `hammer`, `build`, `chime`, `day`, `alert`, `victory`).
- `_process(delta)` — плавный равномощный кроссфейд (`cos`/`sin`, ~2.6 сек) между дневной и ночной темами по `GameState.is_night()`.
- `_setup_music_players()` — запускает 2 зацикленных `AudioStreamPlayer` (`_music_day` и `_music_night`).
- `_compose_day_waltz()` — дневной дворянский вальс (3/4, `G major`, арпеджио фортепиано + певучая скрипка, ~18.7 сек цикл).
- `_compose_night_nocturne()` — ночной ноктюрн (4/4, `E minor`, глубокое фортепиано + приглушённая скрипка, ~30.7 сек цикл).
- `_add_piano_note(...)`, `_add_violin_note(...)`, `_midi_hz(m)`, `_finalize_loop(buf, lp_alpha)` — синтез тембров с вибрато, камерным эхо (завёрнутым в цикл) и low-pass фильтром.
- `_build_sounds()`, `_make_wav()`, `_pack_sample()`, `_tone()`, `_dual_tone()`, `_chord()`, `_noise_burst()`, `_impact_wood()` — синтез SFX `16-bit PCM` `22050 Гц`.

---

## 4. `scripts/world/iso_map.gd` (`extends Node2D`)

Вся отрисовка мира, управление камерой, река, частицы и ночной свет:
- **Управление камерой**: `focus_tile(coord)`, `rotate_by_degrees(deg)`, `zoom_by(delta_z)`, `reset_camera()`, `_unhandled_input(event)` (клик/тап, drag, wheel, pinch-zoom, twist-rotate, `R` сброс), `_process(delta)` (`WASD`, `Q/E`, плавный `lerpf` зума и угла, облёт в меню).
- **Проекция и выбор**: `_rotate_iso(c)`, `_unrotate_iso(rc)`, `_iso_to_world(c)`, `_screen_to_world(sp)`, `_world_to_iso(wp)`, `_world_delta_to_iso(delta)`, `_pick_tile(screen_pos)`, `_resort_by_angle()`.
- **День/ночь и частицы**: `_get_night_factor()`, `_update_day_night_tint()`, `_update_particles(delta)`, `_emit_smoke(...)`.
- **Непрерывная река**: `_catmull_rom(...)`, `_build_river_samples()`, `_build_ribbon_poly(samples, half_w)`, `_draw_continuous_river()`.
- **Отрисовка объектов**: `_tile_quad(...)`, `_draw_tile_base(...)`, `_draw_roads()`, `_draw_tile_content(...)`, `_draw_manor()`, `_draw_village()`, `_draw_hunter_hut()`, `_draw_old_manor()`, `_draw_bridge()`, `_draw_usable_field()`, `_draw_wild_field()`, `_draw_forest_tile()`, `_draw_stone_deposit()`, `_draw_pine()`, `_draw_grass_tufts()`, `_draw_walkers()`, `_draw_task_bars()`, `_draw_labels_and_selection()`, `_draw_marker()`, `_draw_popups()`.
- **Вложенный класс `_GlowDrawer`**: рисует мягкие аддитивные свечения окон, камина, горна, фонариков жителей и ночного огонька поверх затемнения `CanvasModulate`.

---

## 5. `scripts/ui/hud_controller.gd` (`extends CanvasLayer`)

Построение всего интерфейса, обновление данных и модальные окна:
- **Адаптация и стили**: `_fs(base)`, `_sc(val)`, `_relayout()`, `_panel_style(...)`, `_btn_style(...)`, `_apply_btn_theme(...)`, `_make_button(...)`, `_make_icon_action_btn(...)`, `_make_icon_only_btn(...)`, `_make_label(...)`, `_sep()`.
- **Сборка зон экрана**: `_build_top_islands()`, `_build_quest_panel()`, `_build_inspector_panel()`, `_build_camera_bar()`, `_build_bottom_area()`, `_make_big_tile_btn(...)`, `_make_sound_tile_btn()`, `_build_main_menu()`, `_build_modal_layer()`, `_rebuild_all_ui()`.
- **Обновление UI по сигналам**: `_refresh_all()`, `_on_time_ticked(d, h)`, `_refresh_speed_buttons()`, `_refresh_quests()` *(в песочнице рисует живой список 6 секторов)*, `_refresh_logs()`, `_refresh_inspector()`.
- **Модальные окна**: `_show_modal(content)`, `_close_modal()`, `_open_settings_modal()` *(масштаб UI, громкость `−/+`, `Вкл/Выкл` музыки, крестик `✕`)*, `_show_intro_slide()`, `_show_event_modal(...)`, `_open_butler_briefing()`, `_open_hunter_dialogue()`, `_open_crop_modal()`, `_open_trader_modal(selected_route)`, `_open_relations_modal()`, `_on_chapter_completed(cid)`, `_open_sandbox_picker()`.
- **Главное меню**: при активной игре (`_has_active_session == true`) показывает `_main_menu_close_btn` (`✕`) для возврата в текущую сессию.

---

## 6. `scripts/ui/ui_icon.gd` (`class_name UIIcon`, `extends Control`)
- `_init(p_name, p_size, p_color)` + `_draw()` — векторные иконки: `gear`, `wood`, `stone`, `gold`, `food`, `fur`, `fur_squirrel`, `fur_muskrat`, `crop`, `workers`, `people`, `weapon`, `sun`, `moon`, `pause`, `home`, `quest_diamond`, `quest_check`, `chat`, `rot_left`, `rot_right`, `center_shield`, `minus`, `plus`, `grid`, `scales`, `save`, `sound_on`, `sound_off`, `menu`, `close`, `chev_up`, `chev_down`, `hammer`, `scroll`, `butler`.

## 7. `scripts/ui/portrait_view.gd` (`class_name PortraitView`, `extends Control`)
- `_draw()`, `_draw_ellipse(...)`, `_draw_ellipse_outline(...)` — овальные портреты-медальоны XVIII–XIX века для `protagonist`, `butler`, `hunter`, `blacksmith`, `groom`, `trader`.
