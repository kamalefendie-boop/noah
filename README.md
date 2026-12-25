# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-649 · Claude 1/5: NO-643 · Слияние и проверка main — свободно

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
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | Пауза | codex-acec9c4146206888 | Локально 3d677cd9 на 42782ae9. GUT 2171/2171. Видео и 10 сравнений в look579. Ждём просмотра автора перед публикацией. · intaglio/noah_skin.gdshaderinc, intaglio/noah_skin.gdshaderinc.uid, intaglio/hero.gdshader, assets/characters/noah/pose.json |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-630](https://github.com/kamalefendie-boop/noah/issues/630) | Обучение: в «Срок», урок про взгляд, предмет в первом бою | В работе | agent-864c8a764cfd3b92 | Передано Codex по слову автора 25.12: recover NO-630 --approved. Ветка claude/srok-tutorial, что осталось — в Issue #630 · data/grey, data/srok, core/prologue.gd, core/combat_lessons.gd, scenes/tutorial_focus.gd, scenes/combat_hud.gd, tests/test_grey_prologue.gd, tests/test_prologue_fight.gd, tests/test_tutorial_focus.gd, tests/test_srok.gd, tests/test_srok_tutorial.gd, tests/test_srok_tutorial.gd.uid, docs/world-system.md |
| [NO-635](https://github.com/kamalefendie-boop/noah/issues/635) | Лужа крови под Ноем: рисунок, кромка, скорость (Codex) | Свободно | — |  |
| [NO-637](https://github.com/kamalefendie-boop/noah/issues/637) | Дымокур: горшок с дымом стоит в лагере, и обучение показывает, зачем он | Свободно · ждёт NO-630 | — |  |
| [NO-643](https://github.com/kamalefendie-boop/noah/issues/643) | Бой: нож, камень, масло: у каждой вещи своё дело | На ревью | agent-733f1fce8ed5b04f | [PR #665](https://github.com/kamalefendie-boop/noah/pull/665) · PR #665. Ждёт «да» автора: бросок не добивает готового, раненный броском не бьёт, ступень 2 «Метания». Не сливать без него. · core/combat.gd, core/combat_ai.gd, core/combat_fire.gd, core/combat_fire.gd.uid, core/combat_noah.gd, core/combat_open.gd, core/combat_strikes.gd, data/combat.json, data/sounds.json, scenes/battle_forecast.gd, scenes/hud.gd, scenes/main.gd, scenes/signs.gd, scenes/world_view.gd, tests/test_arena.gd, tests/test_battle_forecast.gd, tests/test_combat.gd, tests/test_combat_actions.gd, tests/test_combat_ai.gd, tests/test_combat_hud_layout.gd, tests/test_combat_motion.gd, tests/test_combat_open.gd, tests/test_grey_ravine.gd, tests/test_signs.gd, tests/test_stealth.gd, tools/fight_sim_styles.gd, tools/fuzz_combat_impl.gd, tools/fuzz_loop_impl.gd, tools/bot_server_body.gd, tools/bot/noah_bot.py |
| [NO-644](https://github.com/kamalefendie-boop/noah/issues/644) | Бой: дым как обман: удар из дыма, ложный след | Свободно · ждёт NO-643 | — |  |
| [NO-645](https://github.com/kamalefendie-boop/noah/issues/645) | Бой: враги: у каждого своя привычка, тяжёлые замахи видно всегда | Свободно | — |  |
| [NO-646](https://github.com/kamalefendie-boop/noah/issues/646) | Бой: экран боя: всё видно до щелчка | Свободно | — |  |
| [NO-649](https://github.com/kamalefendie-boop/noah/issues/649) | Бой: вид: камера вздрагивает, открытый враг, толчок и уворот (Codex) | На ревью | codex-b8aeec422a390123 | [PR #658](https://github.com/kamalefendie-boop/noah/pull/658) · Камера 6718af9f, 2176/2176 и CI зелёные на 42782ae9. Видео ждёт оценки. #639 слита. Дальше #640–642, бот #650, свежая main. · core/settings.gd, data/camera.json, scenes/camera_follow.gd, scenes/pause_page.gd, tests/test_wound_camera.gd, tests/test_wound_camera.gd.uid, scenes/action_preview.gd |
| [NO-651](https://github.com/kamalefendie-boop/noah/issues/651) | Бой: обучение и документы под новые правила | Свободно · ждёт NO-630, NO-643, NO-644, NO-645, NO-646 | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-661](https://github.com/kamalefendie-boop/noah/issues/661) | Сивый: двуручный топор — обе руки на древке | В работе | agent-94490bd96fd0673a | scenes/cast_equipment.gd, scenes/cast_style.gd, scenes/cast_preview.gd, scenes/combat_motion.gd, duel, assets/anim/styles.json, assets/anim/clearance.json, assets/anim/great_sword.res, assets/characters/grips.json, tests/test_two_hand.gd, tests/test_two_hand.gd.uid, tests/test_cast_equipment.gd, docs/cast-styles.md, docs/animations.md |
| [NO-662](https://github.com/kamalefendie-boop/noah/issues/662) | Сивый: риг Mixamo на полной модели | В работе | agent-94490bd96fd0673a | assets/characters/sivy/sivy_rigged.glb, assets/characters/sivy/fabric.res, lean80/sivy0.res, lean80/sivy1.res, pace/shadows/sivy.res, auto84/approved.json, .gitattributes, tools/fabric_weights.py |
| [NO-663](https://github.com/kamalefendie-boop/noah/issues/663) | Пьяный Сивый: стойка и шаткий шаг | В работе | agent-94490bd96fd0673a | assets/anim/drunk.res, scenes/tipsy.gd, scenes/tipsy.gd.uid, scenes/person_figure.gd, tests/test_tipsy.gd, tests/test_tipsy.gd.uid |
