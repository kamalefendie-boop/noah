# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 2/3: NO-455, NO-456 · Claude 0/5 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Синхронизировано с main. Сохранена бронь карты, проверки наполнения в NO-452. · data/grey/map.json, data/grey/painted_terrain.json |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-451](https://github.com/kamalefendie-boop/noah/issues/451) | Сгладить переходы броска Ноя, шага в бег и входа в бой | Пауза | codex-acec9c4146206888 | Локально 9341d92c, 80 тестов и запуск прошли. Ждёт решения о публикации. · tests/test_motion_transitions.gd, tests/test_motion_transitions.gd.uid |
| [NO-453](https://github.com/kamalefendie-boop/noah/issues/453) | Убрать двойную рукоять и проверить роспись лагеря | Пауза | codex-acec9c4146206888 | Локально 338e8515. 81 тест, 36 объектов и ролик проверены. Ожидает решения о публикации. · tests/test_camp_hearth.gd |
| [NO-455](https://github.com/kamalefendie-boop/noah/issues/455) | Проба встроенной IK Godot (TwoBoneIK3D): Хорст | На ревью | codex-b8aeec422a390123 | [PR #458](https://github.com/kamalefendie-boop/noah/pull/458) · 0dba5c90, штатно 1745/1745, принудительно 52/55. Отрицательная проба, не сливать. В #455 опубликованы видео и замеры. · scenes/horst_ik, tests/test_horst_ik.gd, tests/test_horst_ik.gd.uid |
| [NO-456](https://github.com/kamalefendie-boop/noah/issues/456) | Отладочные дополнения: Debug Draw 3D и Debug Menu | На ревью | codex-b8aeec422a390123 | [PR #457](https://github.com/kamalefendie-boop/noah/pull/457) · ac9c51db, GUT 1744/1744, MCP, Windows и Linux CI зелёные. Готово к просмотру автором. · addons/debug_draw_3d, addons/debug_menu, tools/debug, tests/test_debug_addons.gd, tests/test_debug_addons.gd.uid, scenes/dev_tools.gd, scenes/dev_tools.gd.uid |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | По согласованию | — |  |
| [NO-460](https://github.com/kamalefendie-boop/noah/issues/460) | Уменьшить боевую клетку до 0,5 м и пересчитать движение бойцов | В работе | codex-acec9c4146206888 | core/combat_grid.gd, core/combat_grid.gd.uid, core/combat.gd, core/combat_noah.gd, core/combat_ai.gd, core/combat_schema.gd, core/combat_strikes.gd, core/combat_memory.gd, core/combat_goals.gd, core/combat_holds.gd, core/combat_fatigue.gd, core/combat_lessons.gd, scenes/combat_cells.gd, scenes/combat_hud.gd, scenes/battle_forecast.gd, scenes/battle_marks.gd, scenes/walk_ghost.gd, scenes/combat_motion.gd, scenes/world_view.gd, scenes/main.gd, scenes/fallen_view.gd, tests/test_combat_grid.gd, tests/test_combat_grid.gd.uid |
