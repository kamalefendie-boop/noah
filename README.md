# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 2/5: NO-328, NO-329 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-328](https://github.com/kamalefendie-boop/noah/issues/328) | Настройки по разделам и монитор производительности | В работе | agent-733f1fce8ed5b04f | [PR #331](https://github.com/kamalefendie-boop/noah/pull/331) · кадры разделов проверены · scenes/pause_page.gd, scenes/start_menu.gd, core/settings.gd, core/display.gd, core/display.gd.uid, project.godot, default_bus_layout.tres, tests/test_settings_page.gd, tests/test_settings_page.gd.uid, tests/test_journal_layout.gd, tests/test_exit_buttons.gd, tests/test_figure_labels.gd, tests/test_controls_page.gd, tests/test_menu_checkpoint.gd, docs/code-notes.md |
| [NO-329](https://github.com/kamalefendie-boop/noah/issues/329) | Встревание: кто видел, не собеседник Ноя, перерыв у группы | На ревью | agent-94490bd96fd0673a | [PR #332](https://github.com/kamalefendie-boop/noah/pull/332) · видел/собеседник/перерыв группы; снимки и пути без изменений · docs/world-system.md |
| [NO-330](https://github.com/kamalefendie-boop/noah/issues/330) | Настройки по вкладкам и счётчик FPS | Свободно | — |  |
| [NO-333](https://github.com/kamalefendie-boop/noah/issues/333) | Главное меню: сохранение подробнее, сборка, пролог, загрузка | В работе | agent-864c8a764cfd3b92 | core/loop_manager.gd, core/head.gd, scenes/main.gd, tests/test_main_menu_info.gd, tests/test_main_menu_info.gd.uid, scenes/screen_fade.gd, scenes/screen_fade.gd.uid, scenes/menu_backdrop.gd, scenes/menu_backdrop.gd.uid, data/menu.json, audio/menu, scenes/menu |
