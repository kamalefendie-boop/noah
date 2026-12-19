# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-396 · Claude 1/5: NO-364 · Слияние и проверка main — свободно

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
| [NO-396](https://github.com/kamalefendie-boop/noah/issues/396) | Окружение, фон и текстуры — памятка для нового чата | На ревью | codex-a00a11e5ffbad4bd | [PR #398](https://github.com/kamalefendie-boop/noah/pull/398) · d8202b1, GUT 1385/1387, два ожидают. Запуск игры и лагеря прошёл. Только документация, Actions пропускаются. · docs/art/environment.md |
| [NO-397](https://github.com/kamalefendie-boop/noah/issues/397) | Остаток лагеря — заменить все болванки, кроме скрытого дерева | В работе | codex-bf67085b3ca62275 | docs/art/camp, scenes/levels/camp, scenes/levels/camp_test.gd, scenes/levels/mill/kit.gd, shaders/mill/cut.gdshader, assets/camp, tests/test_camp_layout.gd, tests/test_mill.gd |
