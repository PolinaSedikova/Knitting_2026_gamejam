# Персонаж (top-down)

2D-персонаж для Godot 4, который ходит по 8 направлениям, с готовым
`AnimatedSprite2D` + `SpriteFrames`. Скрипт не зависит от конкретного арта:
свои спрайты и анимации ходьбы подключаются в инспекторе.

## Что где лежит

| Путь | Что это |
| --- | --- |
| `player/player.tscn` | Сцена персонажа: `CharacterBody2D` + `Sprite` + коллизии + `Camera2D` |
| `player/player.gd` | Скрипт движения и выбора анимации (`TopDownPlayer`) |
| `player/player_frames.tres` | `SpriteFrames` с анимациями `idle_*` и `walk_*` |
| `assets/player/*.png` | Спрайты-плейсхолдеры 32×32 (их надо заменить) |
| `scenes/level.tscn` | Тестовая сцена — главная сцена проекта |
| `tools/*.py` | Генератор плейсхолдеров и сборщик `SpriteFrames` |
| `tools/check_player.gd` | Headless-тест движения и анимаций |

## Управление

`WASD` / стрелки — ходьба, `Shift` — бег (если есть анимации `run_*`),
геймпад: левый стик и `RT`. Действия ввода объявлены в `project.godot`
(`move_left`, `move_right`, `move_up`, `move_down`, `run`).

Запуск: открыть проект в Godot 4.7 и нажать F5 (`scenes/level.tscn` уже
назначена главной сценой).

## Как подключить свои спрайты и анимации ходьбы

1. Положите кадры в проект, например в `assets/player/`.
2. Откройте `player/player.tscn`, выберите узел **Sprite** (`AnimatedSprite2D`).
3. В инспекторе → **Sprite Frames** → выпадающий список анимаций:
   - создайте анимации с именами `idle_down`, `walk_down`, `idle_up`, `walk_up`,
     `idle_left`, `walk_left`, `idle_right`, `walk_right`
     (по 2 кадра для idle и 3–6 для walk — сколько нужно);
   - если рисуете диагонали, добавьте `walk_down_right`, `walk_up_left` и т. д.;
   - можно завести `run_down`, `run_up`, ... — они будут использоваться при Shift.
4. Перетащите кадры в дорожку «Animation Speed» каждой анимации, выставите FPS
   (8–12 для пиксель-арта) и включите **Loop** у `walk_*`/`run_*`.

Скрипт сам найдёт подходящую анимацию: сначала точное направление, потом
диагональ, потом отражённая противоположная анимация, потом `idle`/`walk`
без суффикса. Если чего-то нет — не падает, а берёт ближайшее доступное.
Поэтому достаточно даже одной анимации, чтобы проверить движение.

### Быстрый способ без ручной работы

Если кадры названы `idle_<dir>_<i>.png` / `walk_<dir>_<i>.png`
(`dir` = down/up/left/right), соберите `SpriteFrames` скриптом:

```sh
python3 tools/build_sprite_frames.py assets/player player/player_frames.tres
```

### Замена плейсхолдеров

`assets/player/*.png` сгенерированы `tools/generate_placeholder_sprites.py`
(чистый Python, без зависимостей). Просто положите свои PNG с теми же
именами и пересоберите `SpriteFrames`, либо настройте анимации в редакторе
и удалите генератор.

## Настройки в инспекторе `Player`

- **Движение**: `walk_speed`, `run_speed`, `acceleration`, `friction`, `allow_run`.
- **Анимация**: `sprite_path`, префиксы `idle_`/`walk_`/`run_`,
  `speed_scales_animation` (скорость проигрывания зависит от скорости ходьбы).
- **Ввод**: `input_enabled` и имена действий.

## Код

```gdscript
var player: TopDownPlayer  # class_name из player/player.gd

func _ready() -> void:
    player.direction_changed.connect(func(dir): print("смотрит: ", dir))
    player.movement_state_changed.connect(func(state): print("состояние: ", state))

# Остановить управление на время диалога
player.set_input_enabled(false)

# Развернуть персонажа
player.set_facing(&"left")
```

Сигналы: `direction_changed(direction)` и `movement_state_changed(state)`,
где `state` — `idle` / `walk` / `run`.

## Звук

Все звуки — заглушки в `assets/audio/`, сгенерированные скриптом
`tools/generate_placeholder_sounds.py` (без сторонних зависимостей).
Замените WAV-файлы своими, сохранив имена, или перегенерируйте:

```sh
python3 tools/generate_placeholder_sounds.py
```

Узел **Audio** (`scenes/audio.gd`, группа `audio`) лежит в `level.tscn`
и содержит все проигрыватели. Другие скрипты обращаются к нему через
`get_tree().get_first_node_in_group(&"audio")`.

| Файл | Когда играет |
| --- | --- |
| `footstep_snow_1..4.wav` | шаги игрока (`walk_stride` / `run_stride` пикселей пути) |
| `ambient_wind.wav` | фоновый ветер, тихо, зациклен, слышен и в меню |
| `leaf_rustle.wav` | в конце анимации побега кролика (`rabbit.gd`) |
| `log_pickup.wav` | при подборе полена (`Interactable.sound = "log"`) |
| `thread_pull.wav` | пока игрок ведёт иглу в прялке (`spinning_board.gd`) |
| `layer_complete.wav` | когда слой ковра готов (`spinning_board.gd`) |
| `birds_singing.mp3` | пение птиц после завершения всех слоёв ковра |
| `snow_step.wav` | дополнительный вариант шага (старый файл) |
| `layer_complete.aup` | исходник Audacity для `layer_complete.wav` (не играет) |

Громкость, шаг и разброс высоты тона настраиваются в инспекторе узла
**Audio**. Для нового подбираемого предмета достаточно поставить
`kind = "disappear"` и `sound = "log"` в инспекторе.

### Пение птиц

Птицы начинают петь только после того, как готовы **все слои ковра**:
в этот момент `spinning_board.gd` вызывает `unlock_birds()`. До этого звук
молчит, даже если вызвать `play_birds()` вручную.

Свои записи положите в `assets/audio/` под именем `birds_singing.mp3`
(поддерживаются mp3/ogg/wav) или `bird_1.wav`, `bird_2.wav`, `bird_3.wav`
(можно любое подмножество — отсутствующие файлы просто пропускаются).
Файл выбирается случайно и играет раз в
`bird_min_interval`–`bird_max_interval` секунд (по умолчанию 8–22 с; первая
песня — через `bird_first_delay_min`–`bird_first_delay_max` после готовности),
громкость — `bird_volume_db`.

## Проверка
```sh
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path . --script tools/check_player.gd
```

Тест проверяет ввод, четыре направления + диагональ, смену `idle → walk → idle`,
сдвиг персонажа и наличие кадров/текстур в `SpriteFrames`.

Скриншоты для визуальной проверки:

```sh
"$GODOT" --path . --script tools/screenshot.gd -- /tmp/level.png
"$GODOT" --path . --script tools/screenshot_walk.gd -- /tmp/walk
```
