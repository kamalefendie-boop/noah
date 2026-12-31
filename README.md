# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 2/3: NO-738, NO-739 · Claude 1/5: NO-713 · Слияние и проверка main — свободно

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
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | В работе | codex-acec9c4146206888 | Согласованные анимации вошли в #731 main 8ba50a56, GUT 2718/2718. Дальше по сигналу автора. · duel/two_hand.gd, tests/test_two_hand.gd, scenes/noah_draw.gd, scenes/noah_figure.gd, scenes/cast_style.gd, scenes/fall_pose.gd, scenes/fall_space.gd, scenes/fall_ragdoll.gd, tests/test_fall_space.gd, tests/test_combat_motion.gd, tests/test_person_figure.gd, scenes/fallen_view.gd, scenes/fall_limb.gd |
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
| [NO-738](https://github.com/kamalefendie-boop/noah/issues/738) | Устранить визуальные дефекты лагеря, леса и персонажей по итогам проверки (Codex) | На ревью | codex-b2c7d5e605c46149 | [PR #741](https://github.com/kamalefendie-boop/noah/pull/741) · 4cc03b88, полный GUT 2756/2756, запуск 0, день и ночь, три направления. Ожидаю CI. · scenes/levels/camp/prop.gd, scenes/levels/paint_probe/wagon_ink.gd, scenes/levels/paint_probe/horst_ink.gd, shaders/paint_probe/ink.gdshader, shaders/paint_probe/horst.gdshader, shaders/paint_probe/mill_ink.gdshader, shaders/paint_probe/ford.gdshader, shaders/paint_probe/wagon_contact.gdshader, shaders/paint_probe/wagon_contact.gdshader.uid, tests/test_paint_probe.gd, scenes/levels/ground_test.gd, shaders/ground_water.gdshader, shaders/ground.gdshader, shaders/paint_probe/plaza.gdshader, shaders/forest_paint.gdshaderinc, scenes/levels/grass/layout.gd, shaders/grass.gdshader, tests/test_river.gd, tests/test_forest.gd, tests/test_grass.gd, scenes/levels/camp_world.gd, scenes/levels/map_air.gd, shaders/map_air.gdshader, weather/front.gd, weather/rain.gdshader, weather/basins.gd, scenes/interactions/marks.gd, scenes/interactions/silhouettes.gd, scenes/interactions/edge.gdshader, scenes/interactions/hearth_mask.gdshader, scenes/figure_labels.gd, burin/gear.gd, scenes/cast_equipment.gd, tests/test_figure_labels.gd, tests/test_interaction_marks.gd, tests/test_weather50.gd, tests/test_map_air.gd, tests/test_live_camp.gd, tests/test_cast_equipment.gd, tests/test_puddles.gd |
| [NO-739](https://github.com/kamalefendie-boop/noah/issues/739) | Голос гоблинов в бою | На ревью | codex-776436b799290929 | [PR #742](https://github.com/kamalefendie-boop/noah/pull/742) · 874fb64b, GUT 2746/2746, звук 49/49, WAV 24, запуск 0, жду CI. · tests/test_goblin_voice.gd, tests/test_goblin_voice.gd.uid |
| [NO-740](https://github.com/kamalefendie-boop/noah/issues/740) | Плавность движений: таз, старт и стоп, инерция (Codex) | В работе | codex-acec9c4146206888 | scenes/combat_footwork.gd, scenes/combat_motion.gd, scenes/world_view.gd, scenes/ground_step.gd, tests/test_motion_transitions.gd, scenes/person_figure.gd |
