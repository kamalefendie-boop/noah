# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/aa544048a6cae5aaff777ae47ac86560fc836f62/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-005](https://github.com/kamalefendie-boop/noah/issues/5) + [#1](https://github.com/kamalefendie-boop/noah/issues/1) | Стелс и свет вне конуса | На ревью | Codex-PR28 | [PR #28](https://github.com/kamalefendie-boop/noah/pull/28) · Одна задача с NO-001, не дублировать |
| [NO-021](https://github.com/kamalefendie-boop/noah/issues/21) | Сон без отрисовки | Свободно | — | Пункт 3 плана |
| [NO-008](https://github.com/kamalefendie-boop/noah/issues/8) | Ход дня и поручения | Свободно | — | Пункт 4 плана |
| [NO-022](https://github.com/kamalefendie-boop/noah/issues/22) | Тихие мысли и вещи Ноя | Пауза | codex-f43df29cce146861 | b826651 локально, 68/68, запуск ОК. Общие файлы свободны. После приоритетной #34 сверить main, полный GUT и PR. · core/thoughts.gd, data/thoughts.json, tests/test_thoughts.gd, scenes/quiet_thoughts.gd, scenes/quiet_thoughts.gd.uid, scenes/inventory_line.gd, scenes/inventory_line.gd.uid |
| [NO-023](https://github.com/kamalefendie-boop/noah/issues/23) | Подсказки и цели поручений | Пауза | codex-5a7157f718dc22d8 | 1ba2adb, расчёты и GUT 8/8. Для подключения нужны camp.gd и hud.gd (NO-022), world_view.gd (NO-034). Затем полный прогон и PR. · scenes/wayfinding.gd, scenes/wayfinding.gd.uid, tests/test_wayfinding.gd, tests/test_wayfinding.gd.uid |
| [NO-017](https://github.com/kamalefendie-boop/noah/issues/17) | Сопровождение камерой | В работе | codex-5a7157f718dc22d8 | scenes/camera_follow.gd, scenes/camera_follow.gd.uid, data/camera.json, tests/test_camera_follow.gd, tests/test_camera_follow.gd.uid, core/settings.gd, scenes/camp.tscn |
| [NO-024](https://github.com/kamalefendie-boop/noah/issues/24) | Повтор пути | В работе | codex-f43df29cce146861 | core/replay.gd, tests/test_replay_skip.gd, tests/test_replay_skip.gd.uid, scenes/replay_menu.gd, scenes/replay_menu.gd.uid, scenes/camp.gd |
| [NO-025](https://github.com/kamalefendie-boop/noah/issues/25) | Доработки после ревью | Пауза | codex-c8e1fe954b4ecdfb | 26065d5, сцена готова, GUT 12/12. Интеграция ждёт общих файлов NO-022 и NO-034. · scenes/exploration, scenes/pause_page.gd, tests/test_exploration.gd, tests/test_exploration.gd.uid |
| [NO-026](https://github.com/kamalefendie-boop/noah/issues/26) | Тестовая сборка и сохранение | Свободно | — | Пункт 10 плана |
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-029](https://github.com/kamalefendie-boop/noah/issues/29) | Общий протокол выдачи задач | На ревью | codex-ed94ad93e91cbf0f | [PR #30](https://github.com/kamalefendie-boop/noah/pull/30) · Очередь 7/7 · aa54404 · .github, agent_workflow.md, agents.md, claude.md |
| [NO-034](https://github.com/kamalefendie-boop/noah/issues/34) | Пролог и обучение на тестовой арке | В работе | codex-65d09ab1e5764718 | core/loop_manager.gd, core/recorder.gd, core/world.gd, core/head.gd, core/prologue.gd, core/arc_data.gd, core/paths.gd, scenes/world_view.gd, scenes/prologue_view.gd, data/arc1, tests/test_passive.gd, tests/test_audit_fable_12_11.gd, tests/test_scene.gd, tests/test_death_show.gd, tests/test_save.gd, tests/test_dialogues.gd, tests/test_prologue_focus.gd, tests/test_prologue_focus.gd.uid, tests/test_prologue_life.gd, tests/test_prologue_life.gd.uid, tests/test_prologue_view.gd, tests/test_prologue_view.gd.uid, tests/test_prologue_path.gd, tests/test_prologue_path.gd.uid, core/prologue.gd.uid, scenes/prologue_view.gd.uid |
| [NO-040](https://github.com/kamalefendie-boop/noah/issues/40) | Диалоги: сблизить реплику с ответами и выделить риск | В работе | codex-c8e1fe954b4ecdfb | scenes/hud.gd, scenes/dialogue_panel.gd, scenes/dialogue_panel.gd.uid, tests/test_dialogue_panel.gd, tests/test_dialogue_panel.gd.uid |
