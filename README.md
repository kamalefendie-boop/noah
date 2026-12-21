# Ной · Обзор кода объединённой версии

Ветка `codex/noah-code-review` подготовлена для чтения и доработки кода в Godot 4.7.2. Здесь собраны логика игры, бой, управление анимациями, визуальные эффекты, лагерь, вода и лес. Точка входа — [project.godot](project.godot) и [главная сцена](scenes/main.tscn).

**Границы проверки.** Код взят из общей рабочей сборки. Двоичные ресурсы и данные основной сюжетной арки остались на уровне публичного `main` при создании ветки. Новые клипы, модели, фоновые изображения и аудио в этот снимок кода не добавлены. В проекте возможны ссылки на отсутствующие ресурсы. Для проверки запуска, графики и полного прогона GUT нужна полная локальная сборка.

## С чего начать ревью

| Задача | Где смотреть |
|---|---|
| Проследить ввод игрока и один шаг мира | [main.gd](scenes/main.gd), [world.gd](core/world.gd), [systems.gd](core/systems.gd) |
| Проверить, какие данные меняются при возврате | [world_state.gd](core/world_state.gd), [head.gd](core/head.gd), [loop_manager.gd](core/loop_manager.gd), [save_file.gd](core/save_file.gd) |
| Проверить повторяемость симуляции | [rng.gd](core/rng.gd), [recorder.gd](core/recorder.gd), [replay.gd](core/replay.gd), [snapshots.gd](core/snapshots.gd) |
| Разобрать бой и решения противников | [combat.gd](core/combat.gd), [combat_ai.gd](core/combat_ai.gd), [combat_strikes.gd](core/combat_strikes.gd) |
| Проверить движение, препятствия и обзор | [grid.gd](core/grid.gd), [perception.gd](core/perception.gd), [senses.gd](core/senses.gd), [уровни](scenes/levels/) |
| Сопоставить события боя и их отображение | [combat_motion.gd](scenes/combat_motion.gd), [cast_equipment.gd](scenes/cast_equipment.gd), [проверки движений](tests/test_combat_motion.gd) |
| Найти существующие тесты и описание систем | [tests](tests/), [оглавление](docs/INDEX.md), [заметки по коду](docs/code-notes.md), [правила мира](docs/world-system.md) |

Для каждого замечания полезны путь и строка, последовательность действий, ожидаемый результат и тест, который воспроизводит проблему. Перед правками сверьте [план](docs/PLAN.md) и текущую ветку. Изменения удобнее сохранять в отдельной ветке от этого снимка, чтобы затем перенести проверенные коммиты в общую сборку.
