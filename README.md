# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-713 · Слияние и проверка main — свободно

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
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | В работе | codex-acec9c4146206888 | Согласованные анимации вошли в #731 main 8ba50a56, GUT 2718/2718. Дальше по сигналу автора. · scenes/combat_footwork.gd, duel/two_hand.gd, tests/test_two_hand.gd, scenes/noah_draw.gd, scenes/noah_figure.gd, scenes/cast_style.gd, scenes/combat_motion.gd, scenes/fall_pose.gd, scenes/fall_space.gd, scenes/fall_ragdoll.gd, scenes/person_figure.gd, tests/test_fall_space.gd, tests/test_combat_motion.gd, tests/test_person_figure.gd, scenes/fallen_view.gd |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-395](https://github.com/kamalefendie-boop/noah/issues/395) | Производительность и размер сборки. Первый этап — повторные вычисления и загрузка ресурсов | Пауза | codex-b8aeec422a390123 | Первый этап вошёл в #708, main 3c34cc15. Остался профиль релизной сборки и проверка размера поставки. · tests/test_grid_half.gd |
| [NO-689](https://github.com/kamalefendie-boop/noah/issues/689) | Опрокинутая бочка: лежит на боку, лужа видна (Codex) | В работе | codex-1ce235fa7466f328 | Масло и огонь в #731 main 8ba50a56, GUT 2718/2718. Остался выбор падения с автором. · scenes/oil_slip.gd |
| [NO-695](https://github.com/kamalefendie-boop/noah/issues/695) | Карты навыков и на пробуждении, которое закрепляет точку | Свободно | — |  |
| [NO-696](https://github.com/kamalefendie-boop/noah/issues/696) | Срыв не стирает узнанное в трёх жизнях | Свободно | — |  |
| [NO-713](https://github.com/kamalefendie-boop/noah/issues/713) | Голоса: своя манера речи у каждого именного персонажа | На ревью | agent-94490bd96fd0673a | [PR #717](https://github.com/kamalefendie-boop/noah/pull/717) · ce0f61616f, только docs; ждёт решения автора, до него не сливать · docs/voices.md, docs/reviews/voices-fable-2026-12-28.md |
| [NO-732](https://github.com/kamalefendie-boop/noah/issues/732) | Баланс боя: враг поворачивается за Ноем, раны и двойной урон Сивого | В работе | agent-733f1fce8ed5b04f | core/combat_watch.gd, core/combat_watch.gd.uid, core/combat.gd, core/combat_noah.gd, core/combat_open.gd, core/combat_strikes.gd, core/combat_undo.gd, core/combat_schema.gd, core/combat_ai.gd, core/combat_memory.gd, core/arc_data.gd, core/actions.gd, data/srok/npcs.json, data/srok/fatigue.json, data/srok/combats, data/srok/snapshots, data/srok/paths, data/grey/npcs.json, data/grey/fatigue.json, data/grey/snapshots, data/grey/paths, data/arc1/fatigue.json, data/arc1/snapshots, data/arc1/paths, data/arena.json, scenes/battle_reach.gd, scenes/battle_forecast.gd, scenes/combat_cells.gd, scenes/dodge_prompt.gd, scenes/sign_tips.gd, tests/test_combat_watch.gd, tests/test_combat_watch.gd.uid, tests/test_combat_open.gd, tests/test_combat_undo.gd, tests/test_battle_reach.gd, tests/test_battle_forecast.gd, tests/test_combat_dodge.gd, tests/test_combat_ai.gd, tests/test_combat_strikes.gd, tests/test_srok_goals.gd, tests/test_srok_chase.gd, tests/test_srok_troubles.gd, tests/test_fight_sim.gd, tests/test_fatigue.gd, tools/fight_sim_styles.gd, tools/readme.md, docs/world-system.md, docs/code-notes.md, core/combat_dodge.gd, scenes/hud.gd, tests/test_dodge_signs.gd, tests/test_dodge_signs.gd.uid |
| [NO-733](https://github.com/kamalefendie-boop/noah/issues/733) | Согласовать горящее масло, жаровню и котёл с эффектами окружения (Codex) | В работе | codex-b2c7d5e605c46149 | wash/licks.gdshader, wash/spill.gdshader, wash/oil_fire.gd, wash/cinders.gd, scenes/field_motion.gd, scenes/field_prop.gd, scenes/field_tip.gd, scenes/field_kettle.gd, scenes/field_serving.gd, scenes/field_pour.gdshader, scenes/levels/camp_world.gd, scenes/environment_signs.gd, tests/test_field_motion.gd, tests/test_oil_fire.gd |
