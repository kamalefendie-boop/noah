# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-421 · Claude 0/5 · Слияние и проверка main — свободно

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
| [NO-421](https://github.com/kamalefendie-boop/noah/issues/421) | Общая сборка лагеря, боя, анимаций и визуала | На ревью | codex-b2c7d5e605c46149 | [PR #434](https://github.com/kamalefendie-boop/noah/pull/434) · 6a4f512b, публичная часть. GUT 1468, 2 в ожидании, 0 падений, запуск прошёл · assets/characters/agnes_2/agnes_2_rigged.glb.import, assets/characters/archer/archer_rigged.glb.import, assets/characters/beggar/beggar_rigged.glb.import, assets/characters/goblin/goblin_rigged.glb.import, assets/characters/goblin_archer/goblin_archer_rigged.glb.import, assets/characters/goblin_chief/goblin_chief_rigged.glb.import, assets/characters/goblin_scavenger/goblin_scavenger_rigged.glb.import, assets/characters/hilda/hilda_rigged.glb.import, assets/characters/horst/horst_rigged.glb.import, assets/characters/knight/knight_rigged.glb.import, assets/characters/laska/laska_rigged.glb.import, assets/characters/matilda/matilda_rigged.glb.import, assets/characters/noah/noah_rigged.glb.import, assets/characters/pia/pia_rigged.glb.import, assets/characters/shchuka/shchuka_rigged.glb.import, assets/characters/sivy/sivy_rigged.glb.import, assets/characters/spearman/spearman_rigged.glb.import, assets/characters/veronika/veronika_rigged.glb.import, assets/characters/yon/yon_rigged.glb.import, auto84, scenes/levels/grass/grass.gd, scenes/levels/grass/layout.gd, scenes/noah_figure.gd, scenes/person_figure.gd, shaders/grass.gdshader, tests/test_auto84.gd, tests/test_auto84.gd.uid, tests/test_grass.gd |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | В работе | codex-b8aeec422a390123 | scenes/main.gd, scenes/levels/live_camp.gd, scenes/levels/story_camp.gd, scenes/levels/story_camp.gd.uid, scenes/levels/camp/story_layout.json, tests/test_story_camp.gd, tests/test_story_camp.gd.uid, tests/test_grey_prologue.gd, tests/test_prologue_path.gd, data/arc1/paths/prologue.json, data/grey, scenes/levels/story_view.gd, scenes/levels/story_view.gd.uid, core/arc_data.gd, scenes/levels/camp_camera.gd, scenes/levels/camp_camera.gd.uid, core/prologue.gd, data/arc1/prologue.json, core/grid.gd, scenes/exploration/exploration.gd, tests/test_prologue_focus.gd, tests/test_grey_ravine.gd |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-435](https://github.com/kamalefendie-boop/noah/issues/435) | Влить codex/noah-code-review в main | Свободно | — |  |
