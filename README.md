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
