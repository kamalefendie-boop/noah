# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-390 · Claude 1/5: NO-364 · Слияние и проверка main — свободно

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
| [NO-390](https://github.com/kamalefendie-boop/noah/issues/390) | Лагерь — мельница, водяное колесо и кухня под навесом | На ревью | codex-a00a11e5ffbad4bd | [PR #394](https://github.com/kamalefendie-boop/noah/pull/394) · b4aa790, 46 кадров. GUT 1385/1387, два ожидают. Запуск чистый, ждём CI. · docs/art/mill, assets/mill, scenes/levels/mill, scenes/levels/camp_test.gd, scenes/levels/camp/camp_layout.json, shaders/mill, tests/test_mill.gd, tests/test_mill.gd.uid |
