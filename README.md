# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR Codex 1/3 · NO-037 · Слияние и проверка main — свободно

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
| [NO-074](https://github.com/kamalefendie-boop/noah/issues/74) | Папка логов и версия сборки | Готово | — | [PR #133](https://github.com/kamalefendie-boop/noah/pull/133) · PR 133, main 0f42f85, GUT 925/925. Снимки, пути и запуск OK. |
| [NO-075](https://github.com/kamalefendie-boop/noah/issues/75) | Стартовый экран и карточка управления | Свободно | — |  |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-077](https://github.com/kamalefendie-boop/noah/issues/77) | Проверять пути Ноя и NPC до загрузки сохранения и использовать исправную .bak | Готово | — | [PR #91](https://github.com/kamalefendie-boop/noah/pull/91) · PR #91 слит в 1a17e1d. Main зелёный, GUT 873/873, запуск, снимки и пути прошли. Issue закрыта. |
| [NO-078](https://github.com/kamalefendie-boop/noah/issues/78) | Остановить Shift+R при зависании перемотки в диалоге | Готово | — | [PR #102](https://github.com/kamalefendie-boop/noah/pull/102) · PR #102 слит в f21e9dc. На main GUT 886/886, снимки, пути и запуск прошли. Issue закрыта. |
| [NO-079](https://github.com/kamalefendie-boop/noah/issues/79) | Останавливать ускоренное ожидание при открытом журнале | Готово | — | [PR #103](https://github.com/kamalefendie-boop/noah/pull/103) · PR #103 слит в 167cd00. На main GUT 887/887, снимки, пути и запуск прошли. Issue закрыта. |
| [NO-081](https://github.com/kamalefendie-boop/noah/issues/81) | Не пересоздавать неизменившиеся предметы на земле при каждом обновлении | Готово | — | [PR #106](https://github.com/kamalefendie-boop/noah/pull/106) · PR #106 слит в ab29ca9. Полный GUT 895/895, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-080](https://github.com/kamalefendie-boop/noah/issues/80) | Не исполнять остаток команд шага после остановки Shift+R | Готово | — | [PR #105](https://github.com/kamalefendie-boop/noah/pull/105) · PR #105 слит в 2b9562b, Issue закрыта. После правок документации main a6272dd прошёл GUT 892/892, снимки, пути и запуск. Прогон 49255716675. |
| [NO-088](https://github.com/kamalefendie-boop/noah/issues/88) | Бой — портреты в очереди ходов и оставшиеся раны | Готово | — | [PR #101](https://github.com/kamalefendie-boop/noah/pull/101) · PR #101 слит, 6494a14. GUT 884/884 в PR и main, снимки, пути, запуск в порядке. |
| [NO-082](https://github.com/kamalefendie-boop/noah/issues/82) | Журнал «Память» — сдержанный разворот летописи и пометки о новом | Свободно | — |  |
| [NO-083](https://github.com/kamalefendie-boop/noah/issues/83) | Лагерь — уточнить значки поручения, времени и вещей Ноя | Готово | — | [PR #132](https://github.com/kamalefendie-boop/noah/pull/132) · PR 132, main abbe99d, GUT 920/920. Снимки, пути и запуск OK. |
| [NO-084](https://github.com/kamalefendie-boop/noah/issues/84) | Развести подписи мест, статус персонажа, мысли и меню действий | Готово | — | [PR #104](https://github.com/kamalefendie-boop/noah/pull/104) · PR #104 слит в 4e64383. Полный GUT 890/890, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — | Решение автора 14.12: сводку хода оставить как в #36; остаток #85 — проверка глазами на отыгрыше |
| [NO-086](https://github.com/kamalefendie-boop/noah/issues/86) | Управление — сгруппировать клавиши и сделать состояния переключателей заметнее | Свободно | — |  |
| [NO-087](https://github.com/kamalefendie-boop/noah/issues/87) | Разговор — выделить текущую реплику и сохранить акценты риска | Готово | — | [PR #110](https://github.com/kamalefendie-boop/noah/pull/110) · PR #110 слит в eb62c88. Полный GUT 903/903, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-092](https://github.com/kamalefendie-boop/noah/issues/92) | Согласовать слова Ноя после возврата с запомненными обрывками фразы | Готово | — | [PR #131](https://github.com/kamalefendie-boop/noah/pull/131) · PR 131, main a37f35d, GUT 916/916. Снимки, пути и запуск OK. |
| [NO-093](https://github.com/kamalefendie-boop/noah/issues/93) | Предупредить об ограничении повтора пути до первой команды и объяснять отказ | Готово | — | [PR #108](https://github.com/kamalefendie-boop/noah/pull/108) · PR #108 слит в c94ec91. Полный GUT 900/900, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-095](https://github.com/kamalefendie-boop/noah/issues/95) | Дать отклик на щелчок без доступных действий и потерю цели в меню | Готово | — | [PR #114](https://github.com/kamalefendie-boop/noah/pull/114) · PR #114 слит в f1168ca. Полный GUT 908/908, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-096](https://github.com/kamalefendie-boop/noah/issues/96) | Проверить, понимает ли застрявший игрок цену повторной смерти и способы восстановиться | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-109](https://github.com/kamalefendie-boop/noah/issues/109) | Значки состояний и иконки предметов (ждёт картинки) | Свободно | — |  |
| [NO-107](https://github.com/kamalefendie-boop/noah/issues/107) | Пролог: настоящий начальный бой (ждёт автора) | По согласованию | — |  |
| [NO-111](https://github.com/kamalefendie-boop/noah/issues/111) | Бой: очередь хода после загрузки (аудит К1) | Готово | — | [PR #142](https://github.com/kamalefendie-boop/noah/pull/142) · PR 142 слит, CI зелёный |
| [NO-112](https://github.com/kamalefendie-boop/noah/issues/112) | Повтор пути расходится (аудит В1, В2) | Готово | — | [PR #115](https://github.com/kamalefendie-boop/noah/pull/115) · PR #115 слит в 4041c18. Полный GUT 912/912, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | Свободно | — |  |
| [NO-116](https://github.com/kamalefendie-boop/noah/issues/116) | Петля: причина смерти = способ + исполнитель | Готово | — | [PR #145](https://github.com/kamalefendie-boop/noah/pull/145) · PR 145 слит, CI зелёный |
| [NO-117](https://github.com/kamalefendie-boop/noah/issues/117) | Петля: возврат в снимок этой жизни, предпоследнее пробуждение | Готово | — | [PR #146](https://github.com/kamalefendie-boop/noah/pull/146) · PR 146 слит, CI зелёный; main впереди только на документ аудита |
| [NO-118](https://github.com/kamalefendie-boop/noah/issues/118) | Петля: срыв — предохранитель с выбором глубины | Готово | — | [PR #155](https://github.com/kamalefendie-boop/noah/pull/155) · PR 155 слит: gut-1, gut-2, project зелёные; сводная job не стартовала — лимит Actions |
| [NO-119](https://github.com/kamalefendie-boop/noah/issues/119) | Петля: второй предел кончает арку; перезапуск арки; «прощающий режим» | Свободно | — |  |
| [NO-120](https://github.com/kamalefendie-boop/noah/issues/120) | Петля: копилка роста и карты по способу смерти | Свободно | — |  |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-122](https://github.com/kamalefendie-boop/noah/issues/122) | Отклик: журнал изменений мира и движок совпадений | Готово | — | [PR #134](https://github.com/kamalefendie-boop/noah/pull/134) · PR #134 слит в a53a37a. Полный GUT 933/933, запуск, снимки и пути на main прошли. Issue закрыта. |
| [NO-123](https://github.com/kamalefendie-boop/noah/issues/123) | Отклик: следы, отложенные последствия и особые реакции | Свободно | — |  |
| [NO-124](https://github.com/kamalefendie-boop/noah/issues/124) | Лица: черты по граням, страница человека, безымянные по зерну | Свободно | — |  |
| [NO-125](https://github.com/kamalefendie-boop/noah/issues/125) | Лица: отношения, знание о Ное, Молва, прозвища | Свободно · ждёт NO-124 | — |  |
| [NO-126](https://github.com/kamalefendie-boop/noah/issues/126) | Лица: роли и смута, порядок от черт главного | Свободно · ждёт NO-125 | — |  |
| [NO-127](https://github.com/kamalefendie-boop/noah/issues/127) | Лица: замыслы и итоги именных | Свободно · ждёт NO-125 | — |  |
| [NO-128](https://github.com/kamalefendie-boop/noah/issues/128) | Драматург: темп и план цикла | Свободно · ждёт NO-125 | — |  |
| [NO-129](https://github.com/kamalefendie-boop/noah/issues/129) | Серая арка под каркас (чат «Идеи») | По согласованию | — |  |
| [NO-130](https://github.com/kamalefendie-boop/noah/issues/130) | Проверка: где системы смотрят на сюжет (Fable) | По согласованию | — | ГОТОВО прямым коммитом 6beae5f (только документы, PR нет), Issue закрыт — не брать |
| [NO-135](https://github.com/kamalefendie-boop/noah/issues/135) | Каркас: кризис арки убрать из систем | По согласованию | — |  |
| [NO-136](https://github.com/kamalefendie-boop/noah/issues/136) | Каркас: невозможное знание без пассивного Ноя | По согласованию | — |  |
| [NO-137](https://github.com/kamalefendie-boop/noah/issues/137) | Каркас: тесты и правила наполнения | Свободно · ждёт NO-119, NO-135 | — |  |
| [NO-138](https://github.com/kamalefendie-boop/noah/issues/138) | Каркас: убрать лагерь и сеттинг из системных имён | Свободно | — |  |
| [NO-139](https://github.com/kamalefendie-boop/noah/issues/139) | Каркас: сторож при загрузке данных | Свободно | — |  |
| [NO-140](https://github.com/kamalefendie-boop/noah/issues/140) | Каркас: разделы Летописи без владельца | Свободно · ждёт NO-135, NO-136, NO-137 | — |  |
| [NO-141](https://github.com/kamalefendie-boop/noah/issues/141) | Петля: спасение по миру | Свободно | — |  |
| [NO-143](https://github.com/kamalefendie-boop/noah/issues/143) | Бой: полоса очереди на 5 портретов | Готово | — | [PR #144](https://github.com/kamalefendie-boop/noah/pull/144) · PR 144 слит, CI зелёный |
| [NO-147](https://github.com/kamalefendie-boop/noah/issues/147) | Слои, шаг 1: нижний слой не зовёт верхний | Готово | — | [PR #149](https://github.com/kamalefendie-boop/noah/pull/149) · PR 149 слит, CI зелёный |
| [NO-148](https://github.com/kamalefendie-boop/noah/issues/148) | Слои, шаг 2: системы не зовут петлю | Готово | — | [PR #150](https://github.com/kamalefendie-boop/noah/pull/150) · PR 150 и 151 слиты, CI зелёный |
| [NO-152](https://github.com/kamalefendie-boop/noah/issues/152) | Слои, шаг 3: регистрация слов языка условий | Готово | — | [PR #153](https://github.com/kamalefendie-boop/noah/pull/153) · PR 153 и 154 слиты, CI зелёный |
