# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-649 · Claude 4/5: NO-639, NO-647, NO-648, NO-650 · Слияние и проверка main — свободно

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
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | В работе | codex-acec9c4146206888 | intaglio/noah_skin.gdshaderinc, intaglio/noah_skin.gdshaderinc.uid, intaglio/hero.gdshader, assets/characters/noah/pose.json |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-630](https://github.com/kamalefendie-boop/noah/issues/630) | Обучение: в «Срок», урок про взгляд, предмет в первом бою | Пауза | agent-864c8a764cfd3b92 | Передано Codex по слову автора 25.12: recover NO-630 --approved. Ветка claude/srok-tutorial, что осталось — в Issue #630 · data/grey, data/srok, core/prologue.gd, core/combat_lessons.gd, scenes/tutorial_focus.gd, scenes/combat_hud.gd, tests/test_grey_prologue.gd, tests/test_prologue_fight.gd, tests/test_tutorial_focus.gd, tests/test_srok.gd, tests/test_srok_tutorial.gd, tests/test_srok_tutorial.gd.uid, docs/world-system.md |
| [NO-635](https://github.com/kamalefendie-boop/noah/issues/635) | Лужа крови под Ноем: рисунок, кромка, скорость (Codex) | Свободно | — |  |
| [NO-637](https://github.com/kamalefendie-boop/noah/issues/637) | Дымокур: горшок с дымом стоит в лагере, и обучение показывает, зачем он | Свободно · ждёт NO-630 | — |  |
| [NO-639](https://github.com/kamalefendie-boop/noah/issues/639) | Бой: «Открыт» — одно состояние и новая таблица ран | На ревью | agent-733f1fce8ed5b04f | [PR #654](https://github.com/kamalefendie-boop/noah/pull/654) · Ждём CI и пересборку путей · core/combat_open.gd, core/combat_open.gd.uid, core/combat.gd, core/combat_ai.gd, core/combat_fatigue.gd, core/combat_schema.gd, core/combat_strikes.gd, core/combat_holds.gd, data/combat.json, data/living_sounds.json, data/sounds.json, scenes/battle_forecast.gd, scenes/battle_impact.gd, scenes/battle_reach.gd, scenes/battle_marks.gd, scenes/signs.gd, scenes/sound_mood.gd, tests/test_battle_forecast.gd, tests/test_combat_12_13.gd, tests/test_combat_actions.gd, tests/test_combat_fatigue.gd, tests/test_combat_open.gd, tests/test_combat_open.gd.uid, tests/test_combat_tell.gd, tests/test_living_sounds.gd, tests/test_sound_mood.gd |
| [NO-640](https://github.com/kamalefendie-boop/noah/issues/640) | Бой: силы Ноя: 6 точек вместо усталости и обмена | Свободно · ждёт NO-639 | — |  |
| [NO-641](https://github.com/kamalefendie-boop/noah/issues/641) | Бой: уворот: ответ в момент удара | Свободно · ждёт NO-640 | — |  |
| [NO-642](https://github.com/kamalefendie-boop/noah/issues/642) | Бой: толчок: важно, что у врага за спиной | Свободно · ждёт NO-639 | — |  |
| [NO-643](https://github.com/kamalefendie-boop/noah/issues/643) | Бой: нож, камень, масло: у каждой вещи своё дело | Свободно · ждёт NO-639 | — |  |
| [NO-644](https://github.com/kamalefendie-boop/noah/issues/644) | Бой: дым как обман: удар из дыма, ложный след | Свободно · ждёт NO-643, NO-641 | — |  |
| [NO-645](https://github.com/kamalefendie-boop/noah/issues/645) | Бой: враги: у каждого своя привычка, тяжёлые замахи видно всегда | Свободно · ждёт NO-641 | — |  |
| [NO-646](https://github.com/kamalefendie-boop/noah/issues/646) | Бой: экран боя: всё видно до щелчка | Свободно · ждёт NO-640, NO-642 | — |  |
| [NO-647](https://github.com/kamalefendie-boop/noah/issues/647) | Бой: чужой ход: по одному и только то, что касается Ноя | На ревью | agent-864c8a764cfd3b92 | [PR #656](https://github.com/kamalefendie-boop/noah/pull/656) · 0e77379f. Не сливать до «да» автора по видео. Чужой ход короче на 31 %, мир не тронут · scenes/world_view.gd, scenes/combat_motion.gd, scenes/main.gd, scenes/combat_intent.gd, scenes/combat_order.gd, scenes/combat_order.gd.uid, tests/test_combat_order.gd, tests/test_combat_order.gd.uid, data/combat_show.json, tests/test_combat_intent.gd, tests/test_combat_motion.gd, tests/test_combat_show.gd |
| [NO-648](https://github.com/kamalefendie-boop/noah/issues/648) | Бой: отмена шага | На ревью | agent-16dded6b81f75252 | [PR #657](https://github.com/kamalefendie-boop/noah/pull/657) · 12db0eaa. test_combat_undo 36/36 и соседние тесты зелёные, CI идёт. Не сливать до проверки. Осталась строка в scenes/main.gd (занят NO-647) · core/combat_undo.gd, core/combat_undo.gd.uid, core/combat_noah.gd, core/recorder.gd, scenes/hud.gd, scenes/fight_panel.gd, tests/test_combat_undo.gd, tests/test_combat_undo.gd.uid |
| [NO-649](https://github.com/kamalefendie-boop/noah/issues/649) | Бой: вид: камера вздрагивает, открытый враг, толчок и уворот (Codex) | На ревью | codex-b8aeec422a390123 | [PR #658](https://github.com/kamalefendie-boop/noah/pull/658) · Камера 6718af9f, GUT 2176/2176, ролик автору. До оценки не сливать. Дальше после #639, #640, #641, #642. · core/settings.gd, data/camera.json, scenes/camera_follow.gd, scenes/pause_page.gd, tests/test_wound_camera.gd, tests/test_wound_camera.gd.uid, scenes/action_preview.gd |
| [NO-650](https://github.com/kamalefendie-boop/noah/issues/650) | Бой: симуляция ботом: проверить числа новых правил | На ревью | agent-7db7c2377308a5e6 | [PR #655](https://github.com/kamalefendie-boop/noah/pull/655) · b9d59a80cc, test_fight_sim 7/7, жду CI; слияние - за чатом, который выдал задачу · tools/fight_sim.gd, tools/fight_sim.gd.uid, tools/fight_sim_styles.gd, tools/fight_sim_styles.gd.uid, tools/readme.md, tests/test_fight_sim.gd, tests/test_fight_sim.gd.uid |
| [NO-651](https://github.com/kamalefendie-boop/noah/issues/651) | Бой: обучение и документы под новые правила | Свободно · ждёт NO-630, NO-643, NO-644, NO-645, NO-646 | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
