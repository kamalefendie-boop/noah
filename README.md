# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-440 · Слияние и проверка main — свободно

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
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | agent-864c8a764cfd3b92 | Автор 21.12 22:20: полная синхронизация локальной сборки 202cce43 и main ведёт Claude; снимки и пути серой арки пересобираются в одном PR · data/grey |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-436](https://github.com/kamalefendie-boop/noah/issues/436) | Стелс без текста: цвет конуса, реакция, слух | Пауза | agent-864c8a764cfd3b92 | Автор 21.12 22:20: показ #436/#438 из локальной сборки 202cce43 (938841bf) переносит Claude в общий PR синхронизации · scenes/stealth_overlay.gd, shaders/watch_field.gdshader, tests/test_danger_display.gd, tests/test_danger_display.gd.uid |
| [NO-438](https://github.com/kamalefendie-boop/noah/issues/438) | Места лагеря: время, ноша, тревога, хозяин | В работе | agent-864c8a764cfd3b92 | PR #439; правила мест переносятся в новую арку · data/arc1/zones.json, data/arc1/errands.json, data/arc1/paths/ford_barrel_rp2.json, tests/test_zone_rules.gd |
| [NO-440](https://github.com/kamalefendie-boop/noah/issues/440) | Предметы окружения: свет и укрытия | На ревью | agent-864c8a764cfd3b92 | [PR #446](https://github.com/kamalefendie-boop/noah/pull/446) · PR #446 синхронизации: #437/#439/#441 + сборка Codex 202cce43 + NO-442 ccd07ff7; 8c705c47; GUT идёт · core/senses.gd, data/arc1/objects.json, data/arc1/senses.json, data/arc1/actions.json, data/arc1/map.json, tests/test_environment.gd, scenes/world_view.gd, core/actions.gd, tests/test_levers.gd, tests/test_peace_actions.gd, docs/code-notes.md, core/perception.gd, core/faces.gd, core/drama.gd, core/gossip.gd, data/traits.json, data/traces.json, data/arc1/snapshots, tests/test_trait_levers.gd, core/relations.gd, tests/test_faces.gd |
| [NO-442](https://github.com/kamalefendie-boop/noah/issues/442) | Показ: выделить предметы с действием | Пауза | agent-864c8a764cfd3b92 | Автор 21.12 22:20: готовый локальный показ ccd07ff7 (119/119) переносит Claude в общий PR синхронизации, без локальной истории · scenes/interactions, tests/test_interaction_marks.gd, tests/test_interaction_marks.gd.uid |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-445](https://github.com/kamalefendie-boop/noah/issues/445) | Исправить боевые переходы и контакт оружия после аудита анимаций | Пауза | codex-acec9c4146206888 | Локальные правки проверены. Публикация полной локальной сборки запрещена. Бронь до переноса при локальном объединении. · scenes/cast_equipment.gd, assets/anim/clearance.json, scenes/combat_motion.gd, tests/test_cast_equipment.gd, tests/test_combat_motion.gd, scenes/combat_footwork.gd |
