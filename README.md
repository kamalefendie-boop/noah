# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-342, NO-364, NO-266 · Слияние и проверка main — NO-342

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-342](https://github.com/kamalefendie-boop/noah/issues/342) | Меню: мелочи одним заходом | На ревью | agent-864c8a764cfd3b92 | [PR #366](https://github.com/kamalefendie-boop/noah/pull/366) · Мелочи меню, кроме входа в паузу в main.gd · scenes/start_menu.gd, scenes/pause_menu.gd, tests/test_menu_polish.gd, tests/test_menu_polish.gd.uid |
| [NO-344](https://github.com/kamalefendie-boop/noah/issues/344) | Меню: места под звуки кнопок | Свободно | — |  |
| [NO-345](https://github.com/kamalefendie-boop/noah/issues/345) | Лог сессии: события меню | Свободно | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-364](https://github.com/kamalefendie-boop/noah/issues/364) | Йон: новые кисти вместо оплавленных | В работе | agent-94490bd96fd0673a | assets/characters/yon/yon_rigged.glb, assets/characters/models.json |
| [NO-367](https://github.com/kamalefendie-boop/noah/issues/367) | Стоящий Ной поворачивается телом | В работе | agent-733f1fce8ed5b04f | scenes/world_view.gd, tests/test_body_turn.gd, tests/test_body_turn.gd.uid, docs/code-notes.md |
| [NO-266](https://github.com/kamalefendie-boop/noah/issues/266) | Документы: CLAUDE.md, PLAN, AGENT_TASKS | На ревью | agent-94490bd96fd0673a | [PR #368](https://github.com/kamalefendie-boop/noah/pull/368) · PLAN сверен; CLAUDE.md и AGENT_TASKS уже были исправлены · docs/plan.md |
