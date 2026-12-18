# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-340 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-340](https://github.com/kamalefendie-boop/noah/issues/340) | Меню: стоп-кадр на месте портрета | На ревью | agent-864c8a764cfd3b92 | [PR #357](https://github.com/kamalefendie-boop/noah/pull/357) · стоп-кадр на месте портрета · scenes/start_menu.gd, tests/test_menu_shot.gd, tests/test_menu_shot.gd.uid |
| [NO-341](https://github.com/kamalefendie-boop/noah/issues/341) | Меню: строка о сохранении на экране «Загрузка…» новой игры | Свободно | — |  |
| [NO-342](https://github.com/kamalefendie-boop/noah/issues/342) | Меню: мелочи одним заходом | Свободно | — |  |
| [NO-343](https://github.com/kamalefendie-boop/noah/issues/343) | Настройки: по умолчанию полный экран без рамки, «Сбросить настройки» | Свободно | — |  |
| [NO-344](https://github.com/kamalefendie-boop/noah/issues/344) | Меню: места под звуки кнопок | Свободно | — |  |
| [NO-345](https://github.com/kamalefendie-boop/noah/issues/345) | Лог сессии: события меню | Свободно | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-357](https://github.com/kamalefendie-boop/noah/issues/357) | Бросок камня прицелом, двойной клик бег | В работе | agent-733f1fce8ed5b04f | core/actions.gd, scenes/main.gd, scenes/hud.gd, scenes/exploration/exploration.gd, scenes/exploration/bar.gd, scenes/world_view.gd, scenes/noah_figure.gd, scenes/stone_aim.gd, scenes/stone_aim.gd.uid, scenes/wayfinding.gd, tests/test_stone_aim.gd, tests/test_stone_aim.gd.uid, tests/test_scene.gd, tests/test_camp_signs.gd, docs/code-notes.md, docs/world-system.md, docs/index.md |
