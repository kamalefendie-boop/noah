# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-364 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-364](https://github.com/kamalefendie-boop/noah/issues/364) | Йон: новые кисти вместо оплавленных | В работе | agent-94490bd96fd0673a | assets/characters/yon/yon_rigged.glb, assets/characters/models.json |
| [NO-383](https://github.com/kamalefendie-boop/noah/issues/383) | Звук возвращения Ноя — найти живые записи дыхания и подобрать звуки для сцены смерти | Свободно | — |  |
| [NO-384](https://github.com/kamalefendie-boop/noah/issues/384) | Пять моделей с ригом из needs_rig в git | В работе | agent-80f9f5ca582f92c0 | assets/characters/goblin_scavenger |
| [NO-385](https://github.com/kamalefendie-boop/noah/issues/385) | Лагерь целиком, шаг 1 — расстановка по camp_layout.json | В работе | codex-a00a11e5ffbad4bd | scenes/levels/camp, scenes/levels/camp_test.gd, scenes/levels/camp_test.gd.uid, scenes/levels/camp_test.tscn, scenes/levels/tent/shell.gd, scenes/levels/tent/items.gd, scenes/levels/tent_test.gd, shaders/tent/canvas.gdshader, tests/test_camp_layout.gd, tests/test_camp_layout.gd.uid, tools/art/camp, docs/art/camp |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью, шаг 3: пыль бега и падения | В работе | agent-733f1fce8ed5b04f | scenes/world_view.gd, scenes/death_show.gd, tests/test_ink_fx.gd, docs/code-notes.md |
| [NO-386](https://github.com/kamalefendie-boop/noah/issues/386) | След смерти: тень и миг смерти | В работе | agent-864c8a764cfd3b92 | core/loop_manager.gd, core/head.gd, scenes/death_trace.gd, scenes/death_trace.gd.uid, data/death_trace.json, data/sounds.json, assets/sound/effects/death_echo_01.ogg, assets/sound/effects/death_echo_02.ogg, assets/sound/effects/death_echo_01.ogg.import, assets/sound/effects/death_echo_02.ogg.import, assets/sound/licenses.csv, tests/test_death_trace.gd, tests/test_death_trace.gd.uid |
