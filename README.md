# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 2/3: NO-037, NO-253 · Claude 0/5 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — | Решение автора 14.12: сводку хода оставить как в #36; остаток #85 — проверка глазами на отыгрыше |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-109](https://github.com/kamalefendie-boop/noah/issues/109) | Значки состояний и иконки предметов (ждёт картинки) | Свободно | — |  |
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | Пауза | agent-864c8a764cfd3b92 | Автор 17.12 18:56 разрешил забрать остаток: В12, В5 прочее, В9 · core/settings.gd |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-138](https://github.com/kamalefendie-boop/noah/issues/138) | Каркас: убрать лагерь и сеттинг из системных имён | В работе | agent-864c8a764cfd3b92 | Автор 17.12 18:56 разрешил забрать: остаток в camp.gd после NO-198 · agent_workflow.md, core/replay.gd, docs/index.md, docs/plan.md, docs/code-notes.md, project.godot, scenes/camera_follow.gd, scenes/camp.gd, scenes/camp.gd.uid, scenes/camp.tscn, scenes/day_tasks.gd, scenes/edge_marks.gd, scenes/edge_tone.gd, scenes/exploration/bar.gd, scenes/exploration/exploration.gd, scenes/exploration/exploration.tscn, scenes/exploration/preview.gd, scenes/main.gd, scenes/main.gd.uid, scenes/main.tscn, scenes/message_line.gd, scenes/noah_face.gd, scenes/vis_eye.gd, tests/test_audit_fable_12_11.gd, tests/test_camera_follow.gd, tests/test_camp_signs.gd, tests/test_combat_hud_layout.gd, tests/test_controls_page.gd, tests/test_death_show.gd, tests/test_debug_keys.gd, tests/test_dialogue_panel.gd, tests/test_exploration.gd, tests/test_field_layout.gd, tests/test_figure_labels.gd, tests/test_figure_pick.gd, tests/test_journal_layout.gd, tests/test_log_folder.gd, tests/test_prologue_view.gd, tests/test_replay_hint.gd, tests/test_replay_skip.gd, tests/test_return_words.gd, tests/test_scene.gd, tests/test_session_log.gd, tests/test_skill_cards.gd, tests/test_thoughts.gd, tests/test_wayfinding.gd, tests/test_windows_export.gd |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-246](https://github.com/kamalefendie-boop/noah/issues/246) | Почистить старые логи тестов на компьютере автора | По согласованию | — | Почищено на компьютере автора |
| [NO-253](https://github.com/kamalefendie-boop/noah/issues/253) | Пол первой арки — тёмная вода, камни брода, границы покрытий и проба печати | На ревью | codex-a00a11e5ffbad4bd | [PR #254](https://github.com/kamalefendie-boop/noah/pull/254) · 11f2c9e. Полный локальный GUT 1151/1153, два ожидают, пол 6/6, проверка GitHub запущена. · docs/art/ground, assets/ground, tools/art/ground, shaders/ground.gdshader, shaders/ground_water.gdshader, shaders/ground_print.gdshader, shaders/ground_print.gdshader.uid, scenes/levels/ground_test.gd, scenes/levels/ground_test.tscn, tests/test_ground_layout.gd |
