# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-522, NO-540, NO-554 · Слияние и проверка main — NO-554

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Пауза | agent-94490bd96fd0673a | Текст готов, ждёт утверждения автора: claude/tester-memo.md в проекте · docs/tester-memo.md |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Пауза. Карту лагеря временно правит NO-506 (разрешение автора 23.12), потом бронь ваша. · docs/tasks/no-422.md |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — |  |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-522](https://github.com/kamalefendie-boop/noah/issues/522) | Видео возвращения Ноя к жизни: поставить после смерти, со звуком | На ревью | agent-94490bd96fd0673a | [PR #550](https://github.com/kamalefendie-boop/noah/pull/550) · Ждём, пока автор послушает звук · scenes/death_show.gd, assets/video, assets/audio/return, data/death_show.json, tests/test_death_show.gd, docs/art/return |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | На ревью | agent-94490bd96fd0673a | [PR #549](https://github.com/kamalefendie-boop/noah/pull/549) · Не сливать, пока автор не посмотрит видео · scenes/combat_motion.gd, scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/cast_pose.gd, scenes/noah_draw.gd, duel, tests/test_combat_motion.gd, tests/test_sweep79.gd |
| [NO-554](https://github.com/kamalefendie-boop/noah/issues/554) | После ужина не ругают; слова о смерти — голосом Ноя | На ревью | agent-864c8a764cfd3b92 | [PR #568](https://github.com/kamalefendie-boop/noah/pull/568) · Вечером не ругают; строка после смерти словами Ноя · scenes/main.gd, core/errands.gd, scenes/life_words.gd, data/grey/errands.json, data/arc1/errands.json, tests/test_idler.gd, tests/test_return_words.gd, tests/test_novelty_replay.gd, docs/code-notes.md, docs/world-system.md, tests/test_scene.gd |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-561](https://github.com/kamalefendie-boop/noah/issues/561) | Первые 20 минут: пять правок в коде | В работе | agent-94490bd96fd0673a | core/foresight.gd, core/foresight.gd.uid, core/orders.gd, core/orders.gd.uid, core/systems.gd, core/thoughts.gd, core/timeline.gd, data/grey/actions.json, data/grey/dialogues/laska.dialogue, data/grey/events.json, data/grey/facts.json, data/grey/passive.json, data/grey/paths/agnes_spill_rp0.json, data/grey/paths/alone_ford_rp0.json, data/grey/paths/prologue.json, data/grey/paths/quiet_drown_rp0.json, data/grey/prologue.json, data/grey/return_points.json, data/grey/schedules.json, data/grey/snapshots/rp0.json, data/grey/snapshots/rp1.json, data/grey/snapshots/rp2.json, data/grey/snapshots/rp3.json, data/grey/snapshots/rp4.json, data/grey/snapshots/rp5.json, data/grey/start.json, data/thoughts.json, docs/decisions/2026-12-14-karkas.md, scenes/day_tasks.gd, tests/test_grey_fill.gd, tests/test_grey_prologue.gd, tests/test_playtest_1223_world.gd, tests/test_prologue_orders.gd, tests/test_prologue_orders.gd.uid |
| [NO-562](https://github.com/kamalefendie-boop/noah/issues/562) | Рост мирного Ноя — ждёт решения автора | По согласованию | — |  |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-566](https://github.com/kamalefendie-boop/noah/issues/566) | Арка «Срок»: проба на два дня (вторник и среда), деревенские — заглушки | В работе | agent-864c8a764cfd3b92 | data/srok, tests/test_srok.gd, tests/test_srok.gd.uid, data/arcs.json, tools/each_arc.gd, scenes/draft.gd, scenes/draft.gd.uid, scenes/draft.tscn, data/figures.json, play_srok.bat |
