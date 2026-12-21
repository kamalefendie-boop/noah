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
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | В работе | codex-b8aeec422a390123 | scenes/main.gd, scenes/levels/live_camp.gd, scenes/levels/story_camp.gd, scenes/levels/story_camp.gd.uid, scenes/levels/camp/story_layout.json, tests/test_story_camp.gd, tests/test_story_camp.gd.uid, tests/test_grey_prologue.gd, tests/test_prologue_path.gd, data/arc1/paths/prologue.json, data/grey, scenes/levels/story_view.gd, scenes/levels/story_view.gd.uid, core/arc_data.gd, scenes/levels/camp_camera.gd, scenes/levels/camp_camera.gd.uid, core/prologue.gd, data/arc1/prologue.json, core/grid.gd, scenes/exploration/exploration.gd, tests/test_prologue_focus.gd, tests/test_grey_ravine.gd |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-435](https://github.com/kamalefendie-boop/noah/issues/435) | Влить codex/noah-code-review в main | В работе | codex-b8aeec422a390123 | assets/anim, intaglio, four, foundry, engraving, lean80, pace/shadows, art/portraits/goblin, art/portraits/goblin_archer, scenes/cast_style.gd, scenes/combat_motion.gd, scenes/levels/camp_clips.gd, docs/reviews/code-review-branch-2026-12-21.md |
| [NO-436](https://github.com/kamalefendie-boop/noah/issues/436) | Стелс без текста: цвет конуса, реакция, слух | Свободно · ждёт NO-435 | — |  |
| [NO-438](https://github.com/kamalefendie-boop/noah/issues/438) | Места лагеря: время, ноша, тревога, хозяин | Пауза | agent-864c8a764cfd3b92 | PR #439; правила мест переносятся в новую арку · data/arc1/zones.json, data/arc1/errands.json, data/arc1/paths/ford_barrel_rp2.json, tests/test_zone_rules.gd |
| [NO-440](https://github.com/kamalefendie-boop/noah/issues/440) | Предметы окружения: свет и укрытия | Пауза | agent-864c8a764cfd3b92 | PR #441: окружение, пять действий, черты; показ — NO-442 (Codex) · core/senses.gd, data/arc1/objects.json, data/arc1/senses.json, data/arc1/actions.json, data/arc1/map.json, tests/test_environment.gd, scenes/world_view.gd, core/actions.gd, tests/test_levers.gd, tests/test_peace_actions.gd, docs/code-notes.md, core/perception.gd, core/faces.gd, core/drama.gd, core/gossip.gd, data/traits.json, data/traces.json, data/arc1/snapshots, tests/test_trait_levers.gd, core/relations.gd, tests/test_faces.gd |
| [NO-442](https://github.com/kamalefendie-boop/noah/issues/442) | Показ: выделить предметы с действием | В работе | codex-b8aeec422a390123 | scenes/people_page.gd, scenes/environment_signs.gd, scenes/environment_signs.gd.uid, tests/test_environment_signs.gd, tests/test_environment_signs.gd.uid, scenes/noah_figure.gd |
