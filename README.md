# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-448 · Claude 0/5 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Синхронизировано: main c6b9bb5f (#446), снимки и пути актуальны; работать от main · data/grey |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-442](https://github.com/kamalefendie-boop/noah/issues/442) | Показ: выделить предметы с действием | Свободно | — | Итог принят у визуала, перенос через общий PR #448. Не брать повторно. |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-445](https://github.com/kamalefendie-boop/noah/issues/445) | Исправить боевые переходы и контакт оружия после аудита анимаций | Свободно | — | Коммит e2e531e7 принят, перенос проверенных правок в единый PR #448. Не брать повторно. |
| [NO-447](https://github.com/kamalefendie-boop/noah/issues/447) | Вернуть объёмный огонь в лагерь и убрать тёмный вырез на поленнице | Свободно | — | Коммит e2e531e7 принят вместе с NO-445 для общего PR #448. Не брать повторно. |
| [NO-448](https://github.com/kamalefendie-boop/noah/issues/448) | Собрать и проверить бой, тушь, огонь и взаимодействия после #446 | На ревью | codex-b8aeec422a390123 | [PR #450](https://github.com/kamalefendie-boop/noah/pull/450) · 9cdc4fda, GUT 1740 прошли, 2 отложены, запуск и обе арки проверены, ждём CI · assets/anim/clearance.json, docs/reviews/integration-448.md, impact, scenes/action_preview.gd, scenes/cast_equipment.gd, scenes/cast_style.gd, scenes/combat_footwork.gd, scenes/combat_motion.gd, scenes/embedded_knife.gd, scenes/ink_fx.gd, scenes/interactions, scenes/levels/camp/prop.gd, scenes/levels/camp_backdrop.gd, scenes/levels/camp_utensils.gd, scenes/levels/paint_probe/plaza.gd, scenes/levels/utensil_ink.gdshader, scenes/levels/utensil_ink.gdshader.uid, scenes/main.gd, scenes/noah_draw.gd, scenes/stealth_overlay.gd, scenes/world_view.gd, scenes/wound_trail.gd, shaders/death_ink.gdshader, shaders/noah_xray.gdshader, shaders/noah_xray_mark.gdshader, shaders/paint_probe/plaza.gdshader, tests/test_camp_hearth.gd, tests/test_camp_hearth.gd.uid, tests/test_clarity.gd, tests/test_clarity.gd.uid, tests/test_combat_motion.gd, tests/test_edge_trace.gd, tests/test_edge_trace.gd.uid, tests/test_integrated_game.gd, tests/test_integrated_game.gd.uid, tests/test_patina.gd, tests/test_patina.gd.uid, tests/test_strokes.gd, tests/test_strokes.gd.uid, tests/test_wash.gd, tests/test_wash.gd.uid, trace, wash, scenes/levels/story_camp.gd, scenes/levels/ground_test.gd, scenes/proto/tent_layout.gd, scenes/cast_preview.gd, docs/art/characters-40.md, docs/art/art-pipeline.md, tests/test_camera_follow.gd, tests/test_combined_camp.gd, tests/test_live_camp.gd, tests/test_noah_locator.gd, tests/test_person_figure.gd, tests/test_story_camp.gd, tests/test_tent.gd, tests/test_wayfinding.gd, scenes/levels/combined_camp.gd, tests/test_paint_probe.gd, tests/test_combat_hud_layout.gd, tests/test_figure_pick.gd |
| [NO-449](https://github.com/kamalefendie-boop/noah/issues/449) | Установить игровой ракурс 50°/45° и начальное приближение 7 | Свободно | — | Камера 50/45, размер 7. Локальный коммит 96e4a859 от a8ada696 для общего #448, передано Аудиту. Не брать повторно. |
