---
tags: [noblepunk, dev, architecture]
---

# Архитектура проекта

## Структура файлов
```text
d:\NoblePunk\
├── project.godot                  # Настройки движка, автозагрузки, Android ETC2/ASTC
├── export_presets.cfg             # Пресет экспорта Android (версия, пакет, ABI)
├── icon.svg                       # Иконка приложения
├── scenes/
│   └── main.tscn                  # Единственная игровая сцена: World + HUD
├── scripts/
│   ├── autoload/
│   │   ├── game_state.gd          # Singleton: вся логика симуляции и сохранений
│   │   └── audio_manager.gd       # Singleton: процедурный синтез звуков
│   ├── data/
│   │   └── story_data.gd          # class_name StoryData — статические таблицы и тексты
│   ├── world/
│   │   └── iso_map.gd             # 360° изометрическая карта, сплайн реки, частицы, свет
│   └── ui/
│       ├── hud_controller.gd      # Весь UI, панели, диалоги, торговец, песочница
│       ├── ui_icon.gd             # class_name UIIcon — векторные иконки
│       └── portrait_view.gd       # class_name PortraitView — портреты-медальоны
├── build/                         # Игнорируется Git; сюда собирается NoblePunk.apk
└── docs/                          # Obsidian Vault (эта документация)
```

## Поток данных и сигналы
```mermaid
flowchart LR
    SD["StoryData (константы)"] --> GS["GameState (autoload)"]
    SD --> MAP["iso_map.gd (World)"]
    SD --> HUD["hud_controller.gd (HUD)"]

    HUD -->|"действия игрока (рубка, торговля, диалоги, выкуп)"| GS
    MAP -->|"select_tile(coord)"| GS

    GS -->|"state_changed / selection_changed / time_ticked"| HUD
    GS -->|"log_added / dialogue_requested / chapter_completed"| HUD
    GS -->|"state_changed / fx_event / night_light_triggered"| MAP
    GS -->|"play_sfx(...)"| AUD["AudioManager (autoload)"]
    HUD -->|"play_sfx(...)"| AUD
    MAP -->|"play_sfx(...)"| AUD
```

**Главный принцип**: `GameState` не знает о UI-нодах, а `iso_map.gd` и `hud_controller.gd` не хранят игровую логику — только подписываются на сигналы `GameState` и вызывают его публичные методы.

## Порядок отрисовки в `iso_map.gd`
1. **Тёмно-лесной фон** с мягкими кронами (боке).
2. **Концентрические окружности** вокруг поместья `(0, 0)` в духе Frostpunk.
3. **Плитки земли** (`_sorted_coords`, отсортированные по повёрнутой глубине `rx + ry`).
4. **Единый сплайн реки** (`_draw_continuous_river()` — Catmull-Rom, пляж, мелководье, глубокое русло, блики течения, камыши).
5. **Дороги** между ключевыми точками.
6. **Здания, лес, поля, кряж, руины** (`_draw_tile_content()`).
7. **Анимированные жители** (`_draw_walkers()`).
8. **Дым и осенние листья**.
9. **Прогресс-бары активных работ**, **пилюли-подписи локаций**, **пилюли выкупа секторов** (только при `sandbox_mode == true`).
10. **Всплывающие уведомления** (`_draw_popups()`).
11. **Слой свечений `_GlowDrawer`** (`z_index = 20`, `BLEND_MODE_ADD`, `LIGHT_MODE_UNSHADED`) — окна, камин, горно кузницы, фонарики жителей и огонёк в старом поместье поверх `CanvasModulate` ночи.

## Как работает 360° вращение камеры
- Позиция камеры `cam_pos` хранится в **координатах неповёрнутой сетки**.
- `_iso_to_world(c)` сначала поворачивает точку на `cam_angle` вокруг `(0, 0)`, затем проецирует в изометрию (`TILE_W = 148`, `TILE_H = 74`).
- `_world_to_iso(wp)` выполняет точное обратное преобразование — поэтому клик/тап и перетаскивание работают точно на любом угле.
- При изменении `cam_angle > 0.01 рад` вызывается `_resort_by_angle()` для корректного перекрытия объектов.
- Вся геометрия зданий и деревьев рисуется вертикально вверх от повёрнутого основания, а боковинки плиток (`_draw_tile_base`) выбираются динамически (только 2 передние грани, у которых `mid.y >= c.y`).

## Как устроен HUD (`hud_controller.gd`)
- **Z-порядок в `CanvasLayer`**: верхние островки → левая панель → правая панель → панель камеры → нижняя хроника + сетка 3×2 → `_main_menu` → `_modal_layer` *(всегда создаётся последним, чтобы диалоги всегда были поверх главного меню!)*.
- **Возврат из меню**: при открытии `В меню` из активной сессии (`_has_active_session = true`) в правом верхнем углу карточки появляется крестик `✕` для мгновенного возврата в игру.
- **Аудио (`AudioManager`)**: 2 зацикленных трека (дневной вальс + ночной ноктюрн), плавный равномощный кроссфейд (~2.6 сек) по `GameState.is_night()` и регулировка громкости `music_volume` (`0.0..1.0`, шаг `10%`).
- **Адаптация под экран**: `_relayout()` пересчитывает позиции всех панелей при изменении размера окна; `_fs(px)` и `_sc(px)` умножают размеры на `_ui_scale` (`1.12` на мобильных, `1.0` на ПК; настраивается в меню шестерёнки).
- **Режим Песочницы vs Сюжет**:
  - В сюжетных главах `sandbox_mode == false`: сектора неинтерактивны, пилюли выкупа скрыты, `buy_sector()` заблокирован, `_check_quests()` завершает Главу I.
  - В песочнице `sandbox_mode == true`: сектора кликабельны, слева отображается живой список 6 секторов, `_check_quests()` не показывает финал Главы I, работают периодические налоги раз в 7 дней.

## Система сохранений
- Путь: `user://noblepunk_save.json` (на Windows: `%APPDATA%\Godot\app_userdata\NoblePunk\noblepunk_save.json`).
- Формат: JSON со скалярными полями `GameState`, словарями `relations`, `quests`, `route_conditions`, `special_order`, `unlocked_sectors` и сериализованной картой `tiles` (`"x,y" -> {kind, title, desc, chops_left, stumps, cleared, explored, has_stone, stone_mined, has_horse_clue}`).
- При загрузке `hour` нормализуется через `fposmod(hour, 24.0)`.

## Как расширять проект
- **Новая культура**: добавить запись в `StoryData.CROPS` и `StoryData.CROP_WORKSHOPS`.
- **Новый сектор Песочницы**: добавить запись в `StoryData.SANDBOX_SECTORS`, условие в `GameState.is_sector_req_met()`, награду в `GameState.buy_sector()`, отображение биома в `iso_map.gd` и кнопки в `hud_controller.gd._refresh_inspector()`.
- **Новая иконка**: добавить `match`-ветку в `UIIcon._draw()`.
- **Новый звук**: добавить генератор в `AudioManager._build_sounds()` и вызывать `AudioManager.play_sfx("key")`.
- **Новая глава (II–V)**: расширить `StoryData.CHAPTERS`, добавить стартовую функцию `start_chapter(n)` и свои `QUEST_ORDER` / `_build_map()`.

См. также: [[dev/api_reference|Справочник методов]], [[dev/build_and_export|Сборка и экспорт]].
