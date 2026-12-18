# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-085, NO-317, NO-321 · Слияние и проверка main — NO-317

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | На ревью | agent-733f1fce8ed5b04f | [PR #322](https://github.com/kamalefendie-boop/noah/pull/322) · кадры до и после проверены · scenes/exploration/bar.gd, scenes/exploration/exploration.gd, scenes/hud.gd, scenes/combat_hud.gd, scenes/noah_face.gd, scenes/inventory_line.gd, scenes/memory_page.gd, tests/test_combat_hud_layout.gd, tests/test_exploration.gd, tests/test_noah_panel.gd, tests/test_noah_panel.gd.uid |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-317](https://github.com/kamalefendie-boop/noah/issues/317) | Серая арка: Драматург с шаблонами включён | На ревью | agent-94490bd96fd0673a | [PR #320](https://github.com/kamalefendie-boop/noah/pull/320) · Драматург в серой, ждёт CI · data/grey/drama.json, data/grey/snapshots, data/grey/paths |
| [NO-321](https://github.com/kamalefendie-boop/noah/issues/321) | Сохранение: выход в меню с пробуждения, настройки в меню | На ревью | agent-864c8a764cfd3b92 | [PR #323](https://github.com/kamalefendie-boop/noah/pull/323) · выход в меню с пробуждения, настройки · core/loop_manager.gd, scenes/pause_page.gd, scenes/start_menu.gd, tests/test_exit_buttons.gd, tests/test_menu_checkpoint.gd, tests/test_menu_checkpoint.gd.uid, tests/test_start_menu.gd |
