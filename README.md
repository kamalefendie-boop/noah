# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-676 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Пауза | agent-94490bd96fd0673a | Текст готов, ждёт утверждения автора: claude/tester-memo.md в проекте · docs/tester-memo.md |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | В работе | codex-acec9c4146206888 | assets/characters/grips.json, assets/anim/styles.json, assets/anim/clearance.json, field/belts.json, company/profiles.json, company/print.gdshader, company/style.gd, intaglio/form.json, intaglio/goblin_chief.res, scenes/cast_style.gd, scenes/cast_preview.gd, scenes/cast_equipment.gd, tests/test_chief_look.gd, tests/test_chief_look.gd.uid, tools/chief_print.gd, tools/chief_print.gd.uid |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-635](https://github.com/kamalefendie-boop/noah/issues/635) | Лужа крови под Ноем: рисунок, кромка, скорость (Codex) | Свободно | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-673](https://github.com/kamalefendie-boop/noah/issues/673) | Красивый дым: разбитый дымокур, дым в бою, струйка над горшком (Codex) | В работе | codex-b2c7d5e605c46149 | 5be66624 локально. GUT 2378/2378. Видео ждёт одобрения автора до слияния. · scenes/pot_smoke.gd, wash/ink_cloud.gd, wash/ink_cloud.gd.uid, wash/ink_cloud.gdshader, wash/ink_cloud.gdshader.uid, art/ui/items/item_smoke_pot_out.png, art/ui/items/item_smoke_pot_out.png.import, tests/test_ink_cloud.gd, tests/test_ink_cloud.gd.uid, assets/fx/fx_billows_a.png, assets/fx/fx_billows_a.png.import, assets/fx/fx_billows_b.png, assets/fx/fx_billows_b.png.import, assets/fx/fx_billows_c.png, assets/fx/fx_billows_c.png.import, assets/fx/fx_billows_wisp.png, assets/fx/fx_billows_wisp.png.import, scenes/exploration/exploration.gd, scenes/exploration/quill_cursor.gd, scenes/exploration/quill_cursor.gd.uid, art/ui/cursors, tests/test_quill_cursor.gd, tests/test_quill_cursor.gd.uid |
| [NO-676](https://github.com/kamalefendie-boop/noah/issues/676) | Бой: удар вслед не открывает врага, знакомый удар — из прошлой жизни или после раны | На ревью | agent-733f1fce8ed5b04f | [PR #692](https://github.com/kamalefendie-boop/noah/pull/692) · 3d10ea0c7; тесты боя зелёные, снимки и пути свежие; ждём CI · core/combat_dodge.gd, core/combat_schema.gd, core/combat_strikes.gd, data/arena.json, scenes/dodge_prompt.gd, scenes/battle_reach.gd, tests/test_combat_blows.gd, tests/test_combat_dodge.gd, tests/test_combat_smoke.gd, tests/test_battle_reach.gd, tools/fight_sim_styles.gd, docs/world-system.md |
| [NO-679](https://github.com/kamalefendie-boop/noah/issues/679) | Бой: толкнутый не бьёт, уворот от двоих и восемь багов из аудита | Свободно | — |  |
| [NO-686](https://github.com/kamalefendie-boop/noah/issues/686) | Включить беды в «Сроке»: места, засада, тесты | В работе | agent-864c8a764cfd3b92 | data/srok, tests/test_srok.gd, tests/test_srok_tutorial.gd, tests/test_srok_troubles.gd, docs/code-notes.md, docs/index.md, claude.md |
| [NO-687](https://github.com/kamalefendie-boop/noah/issues/687) | Память, дневник и следы событий лагеря | В работе | codex-bf67085b3ca62275 | scenes/afterlife, core/life_memory.gd, core/life_memory.gd.uid, core/head.gd, core/loop_manager.gd, core/dialogues.gd, scenes/main.gd, scenes/hud.gd, scenes/levels/story_camp.gd, data/life_memory.json, tests/test_life_memory.gd, tests/test_life_memory.gd.uid, docs/art/no-687.md, core/systems.gd, core/recorder.gd, scenes/levels/camp_world.gd, shaders/tent/canvas.gdshader, shaders/paint_probe/ink.gdshader, shaders/paint_probe/plaza.gdshader, scenes/sfx.gd, scenes/levels/camp_test.gd, tools/camp_session.gd, core/gossip.gd |
| [NO-395](https://github.com/kamalefendie-boop/noah/issues/395) | Производительность и размер сборки. Первый этап — повторные вычисления и загрузка ресурсов | В работе | codex-b8aeec422a390123 | core/perception.gd, core/senses.gd, scenes/stealth_overlay.gd, tests/test_stealth.gd, tests/test_stealth_readability.gd, tests/test_grid_half.gd, core/arc_data.gd, tests/test_arcs.gd |
| [NO-689](https://github.com/kamalefendie-boop/noah/issues/689) | Опрокинутая бочка: лежит на боку, лужа видна (Codex) | Свободно | — |  |
