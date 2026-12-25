# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-540, NO-626, NO-633 · Слияние и проверка main — свободно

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
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | На ревью | agent-94490bd96fd0673a | [PR #549](https://github.com/kamalefendie-boop/noah/pull/549) · Не сливать, пока автор не посмотрит видео. combat_motion.gd на время у NO-574 · scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/cast_pose.gd, scenes/noah_draw.gd, duel, tests/test_combat_motion.gd, tests/test_sweep79.gd |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | Свободно | — |  |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-626](https://github.com/kamalefendie-boop/noah/issues/626) | Кровь под упавшим Ноем: лужа от клинка и стрелы | На ревью | agent-94490bd96fd0673a | [PR #627](https://github.com/kamalefendie-boop/noah/pull/627) · Готово: лужа, обычная скорость смерти и воспоминания. Не сливать до «да» автора — ждёт видео с ноутбука. После слияния вид лужи доводит Codex · wash/effects.gd, wash/wash.json, shaders/death_ink.gdshader, scenes/death_show.gd, scenes/world_view.gd, scenes/noah_figure.gd, scenes/own_body.gd, scenes/last_sight.gd, scenes/death_memory.gd, scenes/death_gaze.gd, scenes/arena/arena.gd, data/death_show.json, tests/test_death_show.gd, tests/test_own_body.gd, tests/test_noah_model.gd, tests/test_last_sight.gd, docs/code-notes.md |
| [NO-630](https://github.com/kamalefendie-boop/noah/issues/630) | Обучение: в «Срок», урок про взгляд, предмет в первом бою | Пауза | agent-864c8a764cfd3b92 | Передано Codex по слову автора 25.12: recover NO-630 --approved. Ветка claude/srok-tutorial, что осталось — в Issue #630 · data/grey, data/srok, core/prologue.gd, core/combat_lessons.gd, scenes/tutorial_focus.gd, scenes/combat_hud.gd, tests/test_grey_prologue.gd, tests/test_prologue_fight.gd, tests/test_tutorial_focus.gd, tests/test_srok.gd, tests/test_srok_tutorial.gd, tests/test_srok_tutorial.gd.uid, docs/world-system.md |
| [NO-633](https://github.com/kamalefendie-boop/noah/issues/633) | Передача работы чата Godot Кодексу | На ревью | agent-864c8a764cfd3b92 | [PR #634](https://github.com/kamalefendie-boop/noah/pull/634) · Только docs/PLAN.md, проверка GitHub не нужна · docs/plan.md |
