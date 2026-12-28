# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-700, NO-713, NO-714 · Слияние и проверка main — свободно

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
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | В работе | codex-acec9c4146206888 | Локальный main 25b2da55, GUT 2498/2498, 7 ударов совпали. Общие пути свободны. Без публикации. · intaglio/goblin_chief.res, tests/test_chief_look.gd, tests/test_chief_look.gd.uid, tools/chief_print.gd, tools/chief_print.gd.uid, scenes/strike_assist.gd, scenes/strike_assist.gd.uid, tests/test_strike_assist.gd, tests/test_strike_assist.gd.uid, scenes/cast_style.gd, scenes/combat_motion.gd, tests/test_motion_transitions.gd, scenes/noah_figure.gd |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-687](https://github.com/kamalefendie-boop/noah/issues/687) | Память, дневник и следы событий лагеря | Пауза | codex-bf67085b3ca62275 | Локально dbcc49ea. По просьбе автора пауза до сигнала. Код не публиковать. · scenes/afterlife, core/life_memory.gd, core/life_memory.gd.uid, core/head.gd, core/loop_manager.gd, core/dialogues.gd, scenes/levels/story_camp.gd, data/life_memory.json, tests/test_life_memory.gd, tests/test_life_memory.gd.uid, docs/art/no-687.md, core/systems.gd, core/recorder.gd, scenes/levels/camp_world.gd, shaders/tent/canvas.gdshader, shaders/paint_probe/ink.gdshader, shaders/paint_probe/plaza.gdshader, scenes/sfx.gd, scenes/levels/camp_test.gd, tools/camp_session.gd, core/gossip.gd, core/development.gd, scenes/last_sight.gd, scenes/own_body.gd, tests/test_loop.gd, scenes/main.gd, scenes/hud.gd, core/rescues.gd, core/perception.gd, core/growth.gd, core/world_state.gd, core/combat_push.gd |
| [NO-395](https://github.com/kamalefendie-boop/noah/issues/395) | Производительность и размер сборки. Первый этап — повторные вычисления и загрузка ресурсов | Пауза | codex-b8aeec422a390123 | Первый этап вошёл в #708, main 3c34cc15. Остался профиль релизной сборки и проверка размера поставки. · tests/test_grid_half.gd |
| [NO-689](https://github.com/kamalefendie-boop/noah/issues/689) | Опрокинутая бочка: лежит на боку, лужа видна (Codex) | Свободно | — |  |
| [NO-695](https://github.com/kamalefendie-boop/noah/issues/695) | Карты навыков и на пробуждении, которое закрепляет точку | Свободно · ждёт NO-687 | — |  |
| [NO-696](https://github.com/kamalefendie-boop/noah/issues/696) | Срыв не стирает узнанное в трёх жизнях | Свободно · ждёт NO-687 | — |  |
| [NO-700](https://github.com/kamalefendie-boop/noah/issues/700) | Обучение: тёмный экран и нажатия только туда, куда надо | На ревью | agent-864c8a764cfd3b92 | [PR #705](https://github.com/kamalefendie-boop/noah/pull/705) · Замок обучения; вид — автору до слияния · scenes/tutorial_focus.gd, scenes/tutorial_focus.gdshader, core/prologue.gd, tests/test_tutorial_lock.gd, tests/test_tutorial_lock.gd.uid, tests/test_exploration.gd, docs/code-notes.md |
| [NO-712](https://github.com/kamalefendie-boop/noah/issues/712) | Индивидуальные лица и имена рядовых | Пауза | codex-bf67085b3ca62275 | Пауза по просьбе владельца. Локальный da281031, 32/32, контроль 1080. Осталось просмотреть последние листы после правок. Код не опубликован. · art/portraits/parts, scenes/portraits.gd, scenes/portrait_parts, data/portrait_parts.json, tests/test_portrait_parts.gd, tests/test_portrait_parts.gd.uid, docs/art/no-712.md, core/arc_data.gd, core/portrait_identity.gd, core/portrait_identity.gd.uid, scenes/turn_portraits.gd |
| [NO-713](https://github.com/kamalefendie-boop/noah/issues/713) | Голоса: своя манера речи у каждого именного персонажа | В работе | agent-94490bd96fd0673a | docs/voices.md, docs/reviews/voices-fable-2026-12-28.md |
| [NO-714](https://github.com/kamalefendie-boop/noah/issues/714) | Сюжет: личные арки людей лагеря и аудит Fable | В работе | agent-ada03fdd764a1012 | docs/plot, docs/reviews/personal-threads-fable-2026-12-28.md, docs/reviews/readme.md |
| [NO-715](https://github.com/kamalefendie-boop/noah/issues/715) | Еда в лагере: корзины, связки и нарезка на кухне | В работе | agent-a69b70d604d43196 | assets/props/food_kit.glb, assets/props/food_kit.glb.import, assets/props/food_kit.png, assets/props/food_kit.png.import, assets/props/camp_kit.glb, assets/props/camp_kit.png, tools/art/props, scenes/levels/prop_kit.gd, scenes/levels/camp_utensils.gd, scenes/levels/larder.gd, scenes/levels/larder.gd.uid, scenes/levels/paint_probe/mill_ink.gd, tests/test_prop_kit.gd |
