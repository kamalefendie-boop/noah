# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-397 · Claude 1/5: NO-405 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-383](https://github.com/kamalefendie-boop/noah/issues/383) | Звук возвращения Ноя — найти живые записи дыхания и подобрать звуки для сцены смерти | Свободно | — |  |
| [NO-397](https://github.com/kamalefendie-boop/noah/issues/397) | Остаток лагеря — заменить все болванки, кроме скрытого дерева | На ревью | codex-bf67085b3ca62275 | [PR #401](https://github.com/kamalefendie-boop/noah/pull/401) · 6cf9423b на 83e85c34. GUT 1397 прошли, 2 ожидают. Запуск и CI успешны. · docs/art/camp, scenes/levels/camp, scenes/levels/camp_test.gd, scenes/levels/mill/kit.gd, shaders/mill/cut.gdshader, shaders/tent/canvas.gdshader, assets/camp, tests/test_camp_layout.gd, tests/test_mill.gd |
| [NO-399](https://github.com/kamalefendie-boop/noah/issues/399) | Рисованный лагерь — проба на восточном углу | В работе | codex-bf67085b3ca62275 | Локально 925da825. Видео 26,2 с, срез и сравнения. GUT 1391 прошли, 2 ожидают. Ждём решения по пробе и публикации NO-397. · docs/art/paint-probe, docs/art/review/399, scenes/levels/paint_probe, assets/paint_probe, shaders/paint_probe, tests/test_paint_probe.gd, tests/test_paint_probe.gd.uid |
| [NO-405](https://github.com/kamalefendie-boop/noah/issues/405) | Слить ветку codex/visual-transfer | На ревью | agent-864c8a764cfd3b92 | [PR #407](https://github.com/kamalefendie-boop/noah/pull/407) · Ветка codex/visual-transfer, полный прогон 1424/1426 · assets/characters, assets/weapons, assets/audio, assets/anim, assets/video, core/combat.gd, core/combat_strikes.gd, data/death_show.json, data/figures.json, docs/art/art-pipeline.md, docs/art/art-status.md, docs/art/characters-40.md, docs/art/ground/readme.md, docs/art/ground/ground-task.md, scenes/cast_cloth.gd, scenes/cast_cloth.gd.uid, scenes/cast_equipment.gd, scenes/cast_equipment.gd.uid, scenes/cast_knives.gd, scenes/cast_knives.gd.uid, scenes/cast_pose.gd, scenes/cast_pose.gd.uid, scenes/cast_preview.gd, scenes/cast_preview.gd.uid, scenes/cast_preview.tscn, scenes/cast_scavenger.gd, scenes/cast_scavenger.gd.uid, scenes/combat_hud.gd, scenes/death_memory.gd, scenes/death_memory.gd.uid, scenes/death_show.gd, scenes/death_sound.gd, scenes/death_sound.gd.uid, scenes/levels/ground_test.gd, scenes/main.gd, scenes/noah_draw.gd, scenes/noah_draw.gd.uid, scenes/noah_figure.gd, scenes/noah_locator.gd, scenes/person_figure.gd, scenes/proto/tent_layout.gd, scenes/return_pose.gd, scenes/return_pose.gd.uid, scenes/world_view.gd, shaders/death_ink.gdshader, shaders/flashback.gdshader, tests/test_camera_follow.gd, tests/test_cast_equipment.gd, tests/test_cast_equipment.gd.uid, tests/test_cast_pose.gd, tests/test_cast_pose.gd.uid, tests/test_character_catalog.gd, tests/test_combat_actions.gd, tests/test_death_show.gd, tests/test_noah_hands.gd, tests/test_noah_hands.gd.uid, tests/test_noah_locator.gd, tests/test_noah_model.gd, tests/test_person_figure.gd, tests/test_tent.gd, tests/test_wayfinding.gd |
