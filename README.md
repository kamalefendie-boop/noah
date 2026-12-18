# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-364, NO-371, NO-373 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-345](https://github.com/kamalefendie-boop/noah/issues/345) | Лог сессии: события меню | В работе | agent-733f1fce8ed5b04f | docs/world-system.md |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-364](https://github.com/kamalefendie-boop/noah/issues/364) | Йон: новые кисти вместо оплавленных | В работе | agent-94490bd96fd0673a | assets/characters/yon/yon_rigged.glb, assets/characters/models.json |
| [NO-371](https://github.com/kamalefendie-boop/noah/issues/371) | Общий слой: палитра и бумажное зерно | На ревью | agent-94490bd96fd0673a | [PR #372](https://github.com/kamalefendie-boop/noah/pull/372) · Общий слой: автозагрузка Grade, данные, настройка, тест · assets/grade, scenes/grade_layer.gd, scenes/grade_layer.gd.uid, data/grade.json, core/settings.gd, scenes/pause_page.gd, project.godot, tests/test_grade.gd, tests/test_grade.gd.uid |
| [NO-373](https://github.com/kamalefendie-boop/noah/issues/373) | Лог: время на выбор карты и глубины срыва | На ревью | agent-864c8a764cfd3b92 | [PR #374](https://github.com/kamalefendie-boop/noah/pull/374) · Время на выбор карты и глубины срыва · core/session_log.gd, scenes/hud.gd, tests/test_choice_time.gd, tests/test_choice_time.gd.uid |
