# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-488, NO-490, NO-495 · Слияние и проверка main — свободно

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
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-488](https://github.com/kamalefendie-boop/noah/issues/488) | Клетка боя 0,75 м | На ревью | agent-b35492f5faa93813 | [PR #494](https://github.com/kamalefendie-boop/noah/pull/494) · 22422f942, GUT 1824/1824, CI зелёный · claude.md, core/combat.gd, core/combat_ai.gd, core/combat_fatigue.gd, core/combat_grid.gd, core/combat_lessons.gd, core/combat_memory.gd, core/combat_schema.gd, core/combat_strikes.gd, core/fallen_state.gd, core/head.gd, data/grey/combats/prologue_edge.json, docs/cast-styles.md, docs/world-system.md, scenes/action_preview.gd, scenes/battle_forecast.gd, scenes/combat_cells.gd, scenes/combat_motion.gd, scenes/fallen_view.gd, scenes/hud.gd, scenes/levels/forest/forest.gd, scenes/world_view.gd, tests/test_audit_fable_12_11.gd, tests/test_audit_fixes.gd, tests/test_battle_forecast.gd, tests/test_combat.gd, tests/test_combat_cells.gd, tests/test_combat_fatigue.gd, tests/test_combat_grid.gd, tests/test_combat_hud_layout.gd, tests/test_combat_motion.gd, tests/test_combat_tell.gd, tests/test_forest.gd, tests/test_grid_fixes_468.gd, tests/test_jumpy.gd, tests/test_murder.gd, tests/test_peace_actions.gd |
| [NO-490](https://github.com/kamalefendie-boop/noah/issues/490) | Бочка с водой: вода от брода хранится в лагере | На ревью | agent-733f1fce8ed5b04f | [PR #493](https://github.com/kamalefendie-boop/noah/pull/493) · Правила, показ, снимки и пути; чиню тесты по CI · core/errands.gd, scenes/main.gd, scenes/day_tasks.gd, scenes/environment_signs.gd, scenes/levels/camp_objects.gd, data/arc1, data/grey/errands.json, data/grey/items.json, data/grey/objects.json, data/grey/snapshots, data/grey/paths, data/ui_icons.json, tests/test_water_barrel.gd, tests/test_environment.gd, tests/test_noah_model.gd |
| [NO-495](https://github.com/kamalefendie-boop/noah/issues/495) | Человек отодвигает Ноя, который загородил проход | В работе | agent-864c8a764cfd3b92 | tests/test_systems.gd |
| [NO-496](https://github.com/kamalefendie-boop/noah/issues/496) | Новая модель вожака гоблинов | В работе | agent-94490bd96fd0673a | assets/characters/goblin_chief, assets/characters/models.json, auto84/approved.json, intaglio/goblin_chief.res, pace/shadows/goblin_chief.res, engraving/woodcut/goblin_chief.res, tools/fabric_weights.py, wrists/fit.json, scenes/fabric_map.gd, tests/test_fabric.gd |
| [NO-498](https://github.com/kamalefendie-boop/noah/issues/498) | Музыка и звуки CC0 для молчащих событий | Свободно | — |  |
