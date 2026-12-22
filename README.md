# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 0/5 · Слияние и проверка main — свободно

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
| [NO-451](https://github.com/kamalefendie-boop/noah/issues/451) | Сгладить переходы броска Ноя, шага в бег и входа в бой | Пауза | codex-b8aeec422a390123 | Для единого PR. Перенести только код и тесты cecb9c47..b7f58493. Патч NO-451-453-code.patch. · tests/test_motion_transitions.gd, tests/test_motion_transitions.gd.uid |
| [NO-453](https://github.com/kamalefendie-boop/noah/issues/453) | Убрать двойную рукоять и проверить роспись лагеря | Пауза | codex-b8aeec422a390123 | Для единого PR. Перенести только код и тесты cecb9c47..b7f58493. Патч NO-451-453-code.patch. · tests/test_camp_hearth.gd |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | По согласованию | — |  |
| [NO-460](https://github.com/kamalefendie-boop/noah/issues/460) | Уменьшить боевую клетку до 0,5 м и пересчитать движение бойцов | В работе | codex-b8aeec422a390123 | codex/460-grid-final 894d7259 и 6abc266b поверх 44d42ee5. GUT 472/472. В main после NO-461. · core/combat_ai.gd, core/combat_fatigue.gd, core/combat_grid.gd, core/combat_grid.gd.uid, core/combat_holds.gd, core/combat_lessons.gd, core/combat_memory.gd, core/combat_schema.gd, core/combat_strikes.gd, data/combat.json, data/grey/combats/prologue_edge.json, scenes/action_preview.gd, scenes/battle_forecast.gd, scenes/battle_marks.gd, scenes/combat_cells.gd, scenes/combat_hud.gd, scenes/combat_motion.gd, scenes/fallen_view.gd, scenes/figure_pick.gd, scenes/hud.gd, scenes/main.gd, scenes/noah_locator.gd, scenes/walk_ghost.gd, tests/test_audit_fable_12_11.gd, tests/test_audit_fixes.gd, tests/test_battle_forecast.gd, tests/test_combat.gd, tests/test_combat_12_13.gd, tests/test_combat_abduction.gd, tests/test_combat_actions.gd, tests/test_combat_ai.gd, tests/test_combat_audit_v3_v4.gd, tests/test_combat_cells.gd, tests/test_combat_fatigue.gd, tests/test_combat_grid.gd, tests/test_combat_grid.gd.uid, tests/test_combat_hud_layout.gd, tests/test_combat_memory.gd, tests/test_combat_motion.gd, tests/test_combat_review_12_11.gd, tests/test_combat_tell.gd, tests/test_jumpy.gd, tests/test_live_camp.gd, tests/test_murder.gd, tests/test_noah_guard.gd, tests/test_session_log.gd, wash/effects.gd |
| [NO-461](https://github.com/kamalefendie-boop/noah/issues/461) | Объединить суточный свет, обзор лагеря, кусты и исправления столкновений | В работе | codex-b8aeec422a390123 | Пауза автора. Локально 44d42ee5, 25 маршрутов прошли. Повторить GUT, затем PR, CI и обновление игры. · scenes/exploration/camp_sight.gd, scenes/exploration/camp_sight.gd.uid, scenes/levels/map_air.gd, scenes/levels/map_air.gd.uid, scenes/levels/sky_cycle.gd, scenes/levels/sky_cycle.gd.uid, shaders/map_air.gdshader, shaders/map_air.gdshader.uid, tests/test_camp_circle.gd, tests/test_camp_circle.gd.uid, tests/test_map_air.gd, tests/test_map_air.gd.uid |
