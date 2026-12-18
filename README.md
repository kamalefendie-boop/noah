# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-037 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | agent-94490bd96fd0673a | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Автор 18.12: Claude доделывает сам — PR #70 на старой базе, модели людей уже в игре · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-337](https://github.com/kamalefendie-boop/noah/issues/337) | UX: остаток ревью 17.12 | В работе | agent-733f1fce8ed5b04f | scenes/hover_line.gd, scenes/hover_line.gd.uid, core/knowledge.gd, docs/world-system.md, scenes/noah_face.gd, scenes/camera_follow.gd, tests/test_scene.gd, tests/test_camp_signs.gd, tests/test_exploration.gd, tests/test_replay_hint.gd, tests/test_session_log.gd, tests/test_wayfinding.gd, tests/test_person_menu_cost.gd, tests/test_camera_follow.gd, tests/test_settings_page.gd, tests/test_controls_page.gd, tests/test_figure_labels.gd, tests/test_memory_page.gd, tests/test_journal_layout.gd, tests/test_log_folder.gd, tests/test_dialogue_panel.gd, tests/test_people_page.gd, docs/index.md |
