# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-397 · Claude 2/5: NO-424, NO-428 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-397](https://github.com/kamalefendie-boop/noah/issues/397) | Остаток лагеря — заменить все болванки, кроме скрытого дерева | На ревью | codex-bf67085b3ca62275 | [PR #401](https://github.com/kamalefendie-boop/noah/pull/401) · 6cf9423b. GUT 1397 прошли, 2 ожидают. Запуск и CI успешны. Раскладка, camp_test.gd и тест раскладки переходят NO-399 по решению о дереве. · docs/art/camp, scenes/levels/mill/kit.gd, shaders/mill/cut.gdshader, shaders/tent/canvas.gdshader, assets/camp, tests/test_mill.gd, scenes/levels/camp/blocks.gd, scenes/levels/camp/blocks.gd.uid, scenes/levels/camp/labels.gd, scenes/levels/camp/labels.gd.uid, scenes/levels/camp/print.gdshader, scenes/levels/camp/print.gdshader.uid, scenes/levels/camp/profile.gd, scenes/levels/camp/profile.gd.uid, scenes/levels/camp/prop.gd, scenes/levels/camp/prop.gd.uid, scenes/levels/camp/tent_styles.json |
| [NO-399](https://github.com/kamalefendie-boop/noah/issues/399) | Рисованный лагерь — проба на восточном углу | В работе | codex-bf67085b3ca62275 | Пауза автора. c6b0e9e0. Далее ревью обоза, проверка брода и стыка с лесом. См. STATE.md. · docs/art/paint-probe, docs/art/review/399, scenes/levels/paint_probe, assets/paint_probe, shaders/paint_probe, tests/test_paint_probe.gd, tests/test_paint_probe.gd.uid |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-421](https://github.com/kamalefendie-boop/noah/issues/421) | Общая сборка лагеря, боя, анимаций и визуала | В работе | codex-b8aeec422a390123 | scenes/levels/camp_grid.gd, scenes/levels/camp_world.gd, tools/camp_roster.gd, scenes/levels/camp_motion.gd, scenes/levels/camp_motion.gd.uid, scenes/levels/camp_places.gd, scenes/levels/camp_places.gd.uid, scenes/levels/camp_utensils.gd, scenes/levels/camp_utensils.gd.uid, tests/test_live_camp.gd, scenes/levels/live_camp.md, scenes/levels/combined_camp.gd, tests/test_combined_camp.gd, tests/kit.gd, tests/test_test_runs.gd, core/combat_strikes.gd, tests/test_audit_fixes.gd, scenes/exploration/bar.gd |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | В работе | codex-b8aeec422a390123 | scenes/main.gd, scenes/levels/live_camp.gd, scenes/levels/story_camp.gd, scenes/levels/story_camp.gd.uid, scenes/levels/camp/story_layout.json, tests/test_story_camp.gd, tests/test_story_camp.gd.uid, tests/test_grey_prologue.gd, tests/test_prologue_path.gd, data/arc1/paths/prologue.json, data/grey, scenes/levels/story_view.gd, scenes/levels/story_view.gd.uid, core/arc_data.gd, scenes/levels/camp_camera.gd, scenes/levels/camp_camera.gd.uid, core/prologue.gd, data/arc1/prologue.json, core/grid.gd, scenes/exploration/exploration.gd, tests/test_prologue_focus.gd, tests/test_grey_ravine.gd |
| [NO-424](https://github.com/kamalefendie-boop/noah/issues/424) | Звуковой фон лагеря (amb_*) | На ревью | agent-864c8a764cfd3b92 | [PR #425](https://github.com/kamalefendie-boop/noah/pull/425) · ждёт прослушивания автором, не сливать · assets/sound/ambience, assets/sound/licenses.csv |
| [NO-428](https://github.com/kamalefendie-boop/noah/issues/428) | Путь к Godot в CLAUDE.md и AGENTS.md | В работе | agent-864c8a764cfd3b92 | claude.md, agents.md |
