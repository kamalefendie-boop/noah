# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 0/5 · Слияние и проверка main — свободно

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
| [NO-442](https://github.com/kamalefendie-boop/noah/issues/442) | Показ: выделить предметы с действием | Пауза | codex-b8aeec422a390123 | Передано Аудиту для единого #448. Готово в integration-check/restore442, см. HANDOFF.md. ccd07ff7 уже в #446. · scenes/interactions, tests/test_interaction_marks.gd, tests/test_interaction_marks.gd.uid |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-445](https://github.com/kamalefendie-boop/noah/issues/445) | Исправить боевые переходы и контакт оружия после аудита анимаций | В работе | codex-acec9c4146206888 | Локальные правки проверены. Публикация полной локальной сборки запрещена. Бронь до переноса при локальном объединении. · scenes/cast_equipment.gd, assets/anim/clearance.json, scenes/combat_motion.gd, tests/test_cast_equipment.gd, tests/test_combat_motion.gd, scenes/combat_footwork.gd, scenes/world_view.gd, scenes/noah_draw.gd, scenes/cast_style.gd, impact/shield.gd, impact/strokes.json, impact/blood0.res, impact/blood1.res, impact/blood2.res, impact/hard0.res, impact/hard1.res, impact/blood.gdshader, impact/blood.gdshader.uid, impact/contact.gdshader, impact/contact.gdshader.uid, impact/strike.gd, impact/strike.gd.uid, impact/burst.gd, impact/burst.gd.uid, wash/mark.gd, wash/mark.gd.uid, trace/ribbon.gdshader, trace/ribbon.gdshader.uid, trace/trail.gd, trace/trail.gd.uid, impact/patina.gd, impact/patina.gd.uid, impact/patina.gdshader, impact/patina.gdshader.uid, tests/test_edge_trace.gd, tests/test_edge_trace.gd.uid, tests/test_patina.gd, tests/test_patina.gd.uid, wash/surface.gdshader, wash/surface.gdshader.uid, impact/hold.gd, impact/hold.gd.uid, scenes/embedded_knife.gd, scenes/ink_fx.gd, scenes/wound_trail.gd, tests/test_strokes.gd, tests/test_strokes.gd.uid, shaders/death_ink.gdshader, scenes/action_preview.gd |
| [NO-447](https://github.com/kamalefendie-boop/noah/issues/447) | Вернуть объёмный огонь в лагерь и убрать тёмный вырез на поленнице | В работе | codex-acec9c4146206888 | scenes/levels/camp_backdrop.gd, scenes/levels/paint_probe/plaza.gd, shaders/paint_probe/plaza.gdshader, tests/test_camp_hearth.gd, tests/test_camp_hearth.gd.uid, wash/hearth.gd, wash/hearth.gd.uid, wash/flame.gdshader, wash/flame.gdshader.uid, wash/kiln.gdshader, wash/kiln.gdshader.uid, wash/wash.json, scenes/levels/camp/prop.gd, wash/effects.gd, wash/effects.gd.uid, wash/embers.gdshader, wash/embers.gdshader.uid, wash/stride.gd, wash/stride.gd.uid, tests/test_wash.gd, tests/test_wash.gd.uid |
| [NO-448](https://github.com/kamalefendie-boop/noah/issues/448) | Собрать и проверить бой, тушь, огонь и взаимодействия после #446 | В работе | codex-b8aeec422a390123 | tests/test_integrated_game.gd, tests/test_integrated_game.gd.uid, docs/reviews/integration-448.md |
