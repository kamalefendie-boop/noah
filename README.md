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
| [NO-451](https://github.com/kamalefendie-boop/noah/issues/451) | Сгладить переходы броска Ноя, шага в бег и входа в бой | Свободно | — | Согласовано включение кода и тестов в общую интеграцию NO-460. Собственного PR нет. |
| [NO-453](https://github.com/kamalefendie-boop/noah/issues/453) | Убрать двойную рукоять и проверить роспись лагеря | Свободно | — | Согласовано включение кода и тестов в общую интеграцию NO-460. Собственного PR нет. |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-460](https://github.com/kamalefendie-boop/noah/issues/460) | Уменьшить боевую клетку до 0,5 м и пересчитать движение бойцов | В работе | codex-b8aeec422a390123 | codex/460-grid-final 894d7259 и 6abc266b поверх 44d42ee5. GUT 472/472. В main после NO-461. · core/combat.gd, core/combat_ai.gd, core/combat_fatigue.gd, core/combat_grid.gd, core/combat_grid.gd.uid, core/combat_holds.gd, core/combat_lessons.gd, core/combat_memory.gd, core/combat_noah.gd, core/combat_schema.gd, core/combat_strikes.gd, core/grid.gd, core/occupancy.gd, data/combat.json, data/grey/combats/prologue_edge.json, scenes/action_preview.gd, scenes/battle_forecast.gd, scenes/battle_marks.gd, scenes/combat_cells.gd, scenes/combat_hud.gd, scenes/combat_motion.gd, scenes/exploration/person_menu.gd, scenes/fallen_view.gd, scenes/figure_pick.gd, scenes/hud.gd, scenes/levels/forest/forest.gd, scenes/main.gd, scenes/noah_locator.gd, scenes/walk_ghost.gd, scenes/world_view.gd, tests/test_audit_fable_12_11.gd, tests/test_audit_fixes.gd, tests/test_battle_forecast.gd, tests/test_combat.gd, tests/test_combat_12_13.gd, tests/test_combat_abduction.gd, tests/test_combat_actions.gd, tests/test_combat_ai.gd, tests/test_combat_audit_v3_v4.gd, tests/test_combat_cells.gd, tests/test_combat_fatigue.gd, tests/test_combat_grid.gd, tests/test_combat_grid.gd.uid, tests/test_combat_hud_layout.gd, tests/test_combat_memory.gd, tests/test_combat_motion.gd, tests/test_combat_reactions.gd, tests/test_combat_review_12_11.gd, tests/test_combat_tell.gd, tests/test_forest.gd, tests/test_jumpy.gd, tests/test_live_camp.gd, tests/test_murder.gd, tests/test_noah_guard.gd, tests/test_session_log.gd, wash/effects.gd, scenes/cast_equipment.gd, scenes/combat_footwork.gd, scenes/ground_step.gd, scenes/levels/camp_motion.gd, scenes/noah_draw.gd, tests/test_motion_transitions.gd, tests/test_motion_transitions.gd.uid, scenes/levels/camp/prop.gd, scenes/levels/paint_probe/plaza.gd, shaders/paint_probe/plaza.gdshader, tests/test_camp_hearth.gd, tests/test_paint_probe.gd, scenes/cast_style.gd |
| [NO-463](https://github.com/kamalefendie-boop/noah/issues/463) | Проба: мирная сетка 0,5 м, как в бою | Свободно · ждёт NO-460 | — |  |
| [NO-464](https://github.com/kamalefendie-boop/noah/issues/464) | Убрать мёртвый код логики, описать fuzz и отчёт стелса | Свободно · ждёт NO-460 | — |  |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно · ждёт NO-460 | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
