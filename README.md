# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 1/5: NO-324 · Слияние и проверка main — NO-324

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-324](https://github.com/kamalefendie-boop/noah/issues/324) | Пауза по Esc: меню с кнопками | На ревью | agent-864c8a764cfd3b92 | [PR #327](https://github.com/kamalefendie-boop/noah/pull/327) · меню паузы по Esc · scenes/pause_menu.gd, scenes/pause_menu.gd.uid, scenes/main.gd, core/loop_manager.gd, tests/test_pause_menu.gd, tests/test_pause_menu.gd.uid, tests/test_start_menu.gd, tests/test_controls_page.gd, tests/test_log_folder.gd, tests/test_scene.gd |
| [NO-328](https://github.com/kamalefendie-boop/noah/issues/328) | Настройки по разделам и монитор производительности | В работе | agent-733f1fce8ed5b04f | scenes/pause_page.gd, scenes/start_menu.gd, core/settings.gd, core/display.gd, core/display.gd.uid, project.godot, default_bus_layout.tres, tests/test_settings_page.gd, tests/test_settings_page.gd.uid, tests/test_journal_layout.gd, tests/test_exit_buttons.gd, tests/test_figure_labels.gd, docs/code-notes.md |
