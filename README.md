# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR Codex 2/3 · NO-037, NO-079 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-005](https://github.com/kamalefendie-boop/noah/issues/5) + [#1](https://github.com/kamalefendie-boop/noah/issues/1) | Стелс и свет вне конуса | На ревью | Codex-PR28 | [PR #28](https://github.com/kamalefendie-boop/noah/pull/28) · Одна задача с NO-001, не дублировать |
| [NO-021](https://github.com/kamalefendie-boop/noah/issues/21) | Сон без отрисовки | Свободно | — | Пункт 3 плана |
| [NO-008](https://github.com/kamalefendie-boop/noah/issues/8) | Ход дня и поручения | Свободно | — | Пункт 4 плана |
| [NO-022](https://github.com/kamalefendie-boop/noah/issues/22) | Тихие мысли и вещи Ноя | Готово | — | [PR #46](https://github.com/kamalefendie-boop/noah/pull/46) · PR #46, b88ef47, GUT 757/757. GitHub Actions зелёные на PR и main, снимки, пути и запуск проверены. Общие файлы свободны. |
| [NO-023](https://github.com/kamalefendie-boop/noah/issues/23) | Подсказки и цели поручений | Готово | — | [PR #54](https://github.com/kamalefendie-boop/noah/pull/54) · PR #54, 3814017. GUT 773/773, запуск, PR и main зелёные. Issue закрыта. |
| [NO-017](https://github.com/kamalefendie-boop/noah/issues/17) | Сопровождение камерой | Готово | — | [PR #59](https://github.com/kamalefendie-boop/noah/pull/59) · PR #59, 56df1c7. Проверки PR и main зелёные, GUT 806/806, снимки, пути, запуск в порядке. |
| [NO-024](https://github.com/kamalefendie-boop/noah/issues/24) | Повтор пути | Готово | — | [PR #60](https://github.com/kamalefendie-boop/noah/pull/60) · PR #60 слит в 8b81993, Issue закрыт. GUT 819/819, снимки, пути, запуск, CI PR и main зелёные. |
| [NO-025](https://github.com/kamalefendie-boop/noah/issues/25) | Доработки после ревью | Готово | — | [PR #69](https://github.com/kamalefendie-boop/noah/pull/69) · PR #69, e9de09e. В PR и main прошли 869/869 тестов и 23 511 проверок. Снимки и пути актуальны, запуск ОК. Меню и пауза проверены в игре. |
| [NO-026](https://github.com/kamalefendie-boop/noah/issues/26) | Тестовая сборка и сохранение | Готово | — | [PR #49](https://github.com/kamalefendie-boop/noah/pull/49) · PR #49, 6cf063b. GUT 760/760, PR и main зелёные, снимки и пути без изменений. |
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-029](https://github.com/kamalefendie-boop/noah/issues/29) | Общий протокол выдачи задач | Готово | — | [PR #30](https://github.com/kamalefendie-boop/noah/pull/30) · PR 30 слит в main, 29ad800, проверка main прошла. Issue закрыт. |
| [NO-034](https://github.com/kamalefendie-boop/noah/issues/34) | Пролог и обучение на тестовой арке | Готово | — | [PR #45](https://github.com/kamalefendie-boop/noah/pull/45) · PR #45, ea9c28f. GUT 749/749, CI PR и main прошли, снимки и пути проверены. |
| [NO-040](https://github.com/kamalefendie-boop/noah/issues/40) | Диалоги: сблизить реплику с ответами и выделить риск | Готово | — | [PR #57](https://github.com/kamalefendie-boop/noah/pull/57) · PR 57, e4e4ab1. Полный GUT 790/790, запуск, снимки и пути ОК. PR и main зелёные, задача закрыта. |
| [NO-039](https://github.com/kamalefendie-boop/noah/issues/39) | Скрытность: граница поля зрения, центр и край без опоры на цвет | Готово | — | [PR #55](https://github.com/kamalefendie-boop/noah/pull/55) · PR 55, dbce6c6. GUT 779/779, снимки, пути и запуск ОК. PR и main зелёные, кадры сверены. |
| [NO-035](https://github.com/kamalefendie-boop/noah/issues/35) | Единый выбор видимой фигуры при наведении и щелчке | Готово | — | [PR #62](https://github.com/kamalefendie-boop/noah/pull/62) · PR #62 слит в 90f2b1e, Issue закрыт. GUT 825/825, снимки, пути, запуск, CI PR и main зелёные. |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-042](https://github.com/kamalefendie-boop/noah/issues/42) | Выбор навыка: связать цифры, гравюры и кнопки | Готово | — | [PR #67](https://github.com/kamalefendie-boop/noah/pull/67) · PR #67, 73bb801. GUT 850/850, запуск, PR и main зелёные. Issue закрыта. |
| [NO-038](https://github.com/kamalefendie-boop/noah/issues/38) | Имена только при наведении и читаемые подписи соседних фигур | Готово | — | [PR #65](https://github.com/kamalefendie-boop/noah/pull/65) · PR #65, 790483b. GUT 840/840, снимки и пути без изменений, запуск ОК. PR и main зелёные. |
| [NO-048](https://github.com/kamalefendie-boop/noah/issues/48) | Параллельные PR и очередь слияний | Готово | — | [PR #52](https://github.com/kamalefendie-boop/noah/pull/52) · PR 52, 22f4a4d. GUT 760/760, очередь 14/14, PR и main зелёные. Версия 2 активна. До трёх PR через reserve, слияния по одному через merge. |
| [NO-036](https://github.com/kamalefendie-boop/noah/issues/36) | Развести очередь, сводку и подсказки боя на экране | Готово | — | [PR #56](https://github.com/kamalefendie-boop/noah/pull/56) · PR #56 слит в a92291a, Issue закрыт. GUT 785/785, снимки, пути, запуск, CI PR и main зелёные. |
| [NO-050](https://github.com/kamalefendie-boop/noah/issues/50) | Восстановление из резервной копии | Готово | — | [PR #58](https://github.com/kamalefendie-boop/noah/pull/58) · PR #58, 54c3687. GUT 796/796, запуск, PR и main зелёные. Issue закрыта. |
| [NO-051](https://github.com/kamalefendie-boop/noah/issues/51) | Стоимость скрытой подсказки повтора | Готово | — | [PR #63](https://github.com/kamalefendie-boop/noah/pull/63) · PR #63, 906edb3. GUT 829/829, запуск, PR и main зелёные. Issue закрыта. |
| [NO-053](https://github.com/kamalefendie-boop/noah/issues/53) | Срок предупреждения после загрузки | Готово | — | [PR #68](https://github.com/kamalefendie-boop/noah/pull/68) · PR #68, d67fba4. GUT 853/853, запуск, PR и main зелёные. Issue закрыта. |
| [NO-041](https://github.com/kamalefendie-boop/noah/issues/41) | Читаемость журнала и паузы | Готово | — | [PR #66](https://github.com/kamalefendie-boop/noah/pull/66) · PR #66, f43b7b2. GUT 843/843, запуск, PR и main зелёные. Issue закрыта. |
| [NO-061](https://github.com/kamalefendie-boop/noah/issues/61) | Параллельный прогон GitHub Actions | Готово | — | [PR #64](https://github.com/kamalefendie-boop/noah/pull/64) · PR #64 слит в a6489c5. Main зелёный за 3:18, GUT 840/840, 22927 проверок. Снимки, пути и запуск ОК. Список тестов совпал с исходным прогоном. |
| [NO-033](https://github.com/kamalefendie-boop/noah/issues/33) | Перехват смертельного удара по Ною в прологе | Готово | — | [PR #98](https://github.com/kamalefendie-boop/noah/pull/98) · PR #98 слит в 0e86db4, задача закрыта. GUT 882/882, снимки, пути, запуск и CI PR и main прошли. |
| [NO-072](https://github.com/kamalefendie-boop/noah/issues/72) | Тестовая сборка Windows x86_64 | Готово | — | [PR #90](https://github.com/kamalefendie-boop/noah/pull/90) · PR 90, main 07c56a4, GUT 872/872. Windows x64, 10 путей и D3D12 проверены. |
| [NO-071](https://github.com/kamalefendie-boop/noah/issues/71) | Развести следы скрытности и подпись освещения у портрета Ноя | Готово | — | [PR #89](https://github.com/kamalefendie-boop/noah/pull/89) · PR #89, 0c93270. В ветке, PR и main 870/870, 23 635 проверок. Снимки, пути и запуск в порядке. Сверены 16 пар кадров. |
| [NO-073](https://github.com/kamalefendie-boop/noah/issues/73) | Ограничить отладочные клавиши | Свободно | — |  |
| [NO-074](https://github.com/kamalefendie-boop/noah/issues/74) | Папка логов и версия сборки | В работе | codex-6c4e68921ff008d2 | core/session_log.gd, scenes/pause_page.gd, tools/windows/build.py, tools/windows/readme.md, tests/test_log_folder.gd, tests/test_log_folder.gd.uid |
| [NO-075](https://github.com/kamalefendie-boop/noah/issues/75) | Стартовый экран и карточка управления | Свободно | — |  |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-077](https://github.com/kamalefendie-boop/noah/issues/77) | Проверять пути Ноя и NPC до загрузки сохранения и использовать исправную .bak | Готово | — | [PR #91](https://github.com/kamalefendie-boop/noah/pull/91) · PR #91 слит в 1a17e1d. Main зелёный, GUT 873/873, запуск, снимки и пути прошли. Issue закрыта. |
| [NO-078](https://github.com/kamalefendie-boop/noah/issues/78) | Остановить Shift+R при зависании перемотки в диалоге | Готово | — | [PR #102](https://github.com/kamalefendie-boop/noah/pull/102) · PR #102 слит в f21e9dc. На main GUT 886/886, снимки, пути и запуск прошли. Issue закрыта. |
| [NO-079](https://github.com/kamalefendie-boop/noah/issues/79) | Останавливать ускоренное ожидание при открытом журнале | В работе | codex-119fc85e69523df2 | [PR #103](https://github.com/kamalefendie-boop/noah/pull/103) · a08a79e GUT 871/871 до переноса. Ждём повторный CI. · tests/test_scene.gd |
| [NO-081](https://github.com/kamalefendie-boop/noah/issues/81) | Не пересоздавать неизменившиеся предметы на земле при каждом обновлении | В работе | codex-5a7157f718dc22d8 | tests/test_loose_items.gd, tests/test_loose_items.gd.uid |
| [NO-080](https://github.com/kamalefendie-boop/noah/issues/80) | Не исполнять остаток команд шага после остановки Shift+R | В работе | codex-119fc85e69523df2 | core/world.gd |
| [NO-088](https://github.com/kamalefendie-boop/noah/issues/88) | Бой — портреты в очереди ходов и оставшиеся раны | Готово | — | [PR #101](https://github.com/kamalefendie-boop/noah/pull/101) · PR #101 слит, 6494a14. GUT 884/884 в PR и main, снимки, пути, запуск в порядке. |
| [NO-082](https://github.com/kamalefendie-boop/noah/issues/82) | Журнал «Память» — сдержанный разворот летописи и пометки о новом | Свободно | — |  |
| [NO-083](https://github.com/kamalefendie-boop/noah/issues/83) | Лагерь — уточнить значки поручения, времени и вещей Ноя | В работе | codex-6c4e68921ff008d2 | scenes/exploration/bar.gd, tests/test_camp_signs.gd, tests/test_camp_signs.gd.uid, scenes/exploration/exploration.gd |
| [NO-084](https://github.com/kamalefendie-boop/noah/issues/84) | Развести подписи мест, статус персонажа, мысли и меню действий | В работе | codex-5a7157f718dc22d8 | tests/test_field_layout.gd, tests/test_field_layout.gd.uid, scenes/field_layout.gd, scenes/field_layout.gd.uid |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — |  |
| [NO-086](https://github.com/kamalefendie-boop/noah/issues/86) | Управление — сгруппировать клавиши и сделать состояния переключателей заметнее | Свободно | — |  |
| [NO-087](https://github.com/kamalefendie-boop/noah/issues/87) | Разговор — выделить текущую реплику и сохранить акценты риска | Свободно | — |  |
| [NO-092](https://github.com/kamalefendie-boop/noah/issues/92) | Согласовать слова Ноя после возврата с запомненными обрывками фразы | В работе | codex-6c4e68921ff008d2 | scenes/camp.gd, scenes/hud.gd, tests/test_return_words.gd, tests/test_return_words.gd.uid |
| [NO-093](https://github.com/kamalefendie-boop/noah/issues/93) | Предупредить об ограничении повтора пути до первой команды и объяснять отказ | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-095](https://github.com/kamalefendie-boop/noah/issues/95) | Дать отклик на щелчок без доступных действий и потерю цели в меню | Свободно | — |  |
| [NO-096](https://github.com/kamalefendie-boop/noah/issues/96) | Проверить, понимает ли застрявший игрок цену повторной смерти и способы восстановиться | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
