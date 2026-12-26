# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-649 · Claude 3/5: NO-651, NO-678, NO-680 · Слияние и проверка main — свободно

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
| [NO-635](https://github.com/kamalefendie-boop/noah/issues/635) | Лужа крови под Ноем: рисунок, кромка, скорость (Codex) | Свободно | — |  |
| [NO-649](https://github.com/kamalefendie-boop/noah/issues/649) | Бой: вид: камера вздрагивает, открытый враг, толчок и уворот (Codex) | На ревью | codex-b8aeec422a390123 | [PR #658](https://github.com/kamalefendie-boop/noah/pull/658) · 0d2ce4bc, visual-hades. GUT 2306/2306, CI зелёный, 19 моделей. До просмотра не сливать. · core/settings.gd, data/camera.json, scenes/camera_follow.gd, scenes/pause_page.gd, tests/test_wound_camera.gd, tests/test_wound_camera.gd.uid, scenes/action_preview.gd, impact/burst.gd, impact/strokes.json, impact/strike.gd, tests/test_strokes.gd, scenes/signs.gd, tests/test_signs.gd, sable/needle.gd, strike/mark.gd, strike/mark.gd.uid, quill/contact.gd, quill/contact.gd.uid, tests/test_contact_ink.gd, tests/test_contact_ink.gd.uid, wash/effects.gd, watch/formation.gd, watch/formation.gd.uid, trace/trail.gd |
| [NO-651](https://github.com/kamalefendie-boop/noah/issues/651) | Бой: обучение и документы под новые правила | На ревью | agent-864c8a764cfd3b92 | [PR #682](https://github.com/kamalefendie-boop/noah/pull/682) · Обучение новому бою и документы; вид — автору до слияния · core/combat_lessons.gd, core/prologue.gd, core/combat_dodge.gd, core/combat_strikes.gd, core/combat_push.gd, scenes/tutorial_focus.gd, scenes/combat_hud.gd, scenes/world_view.gd, data/grey, data/srok, tests/test_prologue_fight.gd, tests/test_tutorial_focus.gd, tests/test_srok_tutorial.gd, tests/test_grey_prologue.gd, docs/world-system.md, docs/code-notes.md, docs/index.md |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-673](https://github.com/kamalefendie-boop/noah/issues/673) | Красивый дым: разбитый дымокур, дым в бою, струйка над горшком (Codex) | Свободно | — |  |
| [NO-676](https://github.com/kamalefendie-boop/noah/issues/676) | Бой: удар вслед не открывает врага, знакомый удар — из прошлой жизни или после раны | Свободно | — |  |
| [NO-678](https://github.com/kamalefendie-boop/noah/issues/678) | Бой: Ной сам лицом к врагам, победа сразу и четыре бага из аудита | В работе | agent-733f1fce8ed5b04f | [PR #683](https://github.com/kamalefendie-boop/noah/pull/683) · Ной в конце хода сам лицом к врагам, победа без кнопки, четыре бага из аудита; снимки и пути не изменились, полный прогон в CI · core/combat.gd, core/combat_noah.gd, core/combat_ai.gd, core/combat_memory.gd, scenes/battle_reach.gd, scenes/main.gd, tests/test_combat_stance.gd, tests/test_combat_stance.gd.uid, tests/test_combat_force.gd, tests/test_battle_reach.gd, tests/test_combat_intent.gd, tests/test_noah_guard.gd |
| [NO-679](https://github.com/kamalefendie-boop/noah/issues/679) | Бой: толкнутый не бьёт, уворот от двоих и восемь багов из аудита | Свободно · ждёт NO-651, NO-678 | — |  |
| [NO-680](https://github.com/kamalefendie-boop/noah/issues/680) | Беда сама приходит к Ною: механизм и события «Сорвать злость», «Яблоко», «Лишние уши» | На ревью | agent-94490bd96fd0673a | [PR #684](https://github.com/kamalefendie-boop/noah/pull/684) · Механизм и три события; выключено до data/srok. Ждёт CI · core/troubles.gd, core/troubles.gd.uid, core/troubles_state.gd, core/troubles_state.gd.uid, data/troubles.json, core/systems.gd, core/state_parts.gd, core/actions.gd, core/arc_data.gd, scenes/hunt_mark.gd, scenes/sign_tips.gd, core/perception.gd, tests/test_troubles.gd, tests/test_troubles.gd.uid, tests/test_systems.gd |
| [NO-681](https://github.com/kamalefendie-boop/noah/issues/681) | Беда сама приходит к Ною: «Крайний», «Попробуй первым», «Чужой пост», «Иди вперёд» | Свободно · ждёт NO-680 | — |  |
