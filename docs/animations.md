# Ной · Анимации

265 записей в библиотеках Godot, включая повторы и пробы. Статус «В игре» означает, что клип подключён в коде. Ещё 17 строк описывают задачи на будущее.

Индивидуальные сочетания шага, стойки, атаки и реакции заданы в assets/anim/styles.json. Для рукопашного боя подключены два удара падальщика и три реакции. Ещё семь ударов оставлены в запасе, женщины в лагере не вступают в боевую стойку. Сивый держит тяжёлый топор обеими руками, движения взяты из Great Sword Pack. Dead Bodies Sitting & Lying Poses даёт 21 ориентир для рук и ног при падении. Данные в fall_targets.json не входят в число клипов. Сидячие позы оставлены в запасе. В Fab сохранены 40 файлов рукопашного боя, 30 движений раненых и 116 файлов профессий. Это исходники, в счётчик Godot они отдельно не входят. Для копейщика подключены CombatIdlePolearm01 и AttackPolearm01 из Human Melee Animations FREE. Обе кисти следуют точкам handProp исходного движения. Контакт на 0,50 с. Отдельная статическая поза WeaponHoldPolearm01 оставлена в запасе. Mega Spear перенесён из Unreal. Короткий A_2H_03_Jab_Mid задаёт второй вариант замаха и движения древка, стойка A_2H_Idle_03 осталась в запасе. Сивый использует Boss_Idle, рубящий удар Mixamo, одноручный взмах из Boss_Attack_HandAndSwordSwing_InP и четыре Boss_ReactionHit. Взмах вырезан из серии и адаптирован под топор, остальная часть комбинации не играет. Время указано для исходного клипа в библиотеке. Скорость, повторы и смешивание в сцене могут менять длительность. Умывание и составной порез ножом учтены в задачах, поскольку отдельных клипов для них нет.

[Движения по персонажам](cast-styles.md) · [Бытовые сцены и источники Fab](../scenes/levels/LIVE_CAMP.md) · [Mixamo · сон](https://www.mixamo.com/#/?page=1&query=sleep&type=Motion%2CMotionPack) · [Mixamo · питьё сидя](https://www.mixamo.com/#/?page=1&query=sitting%20drinking) · [Quaternius · Universal Animation Library 2 · CC0](https://quaternius.com/packs/universalanimationlibrary2.html)

## В игре

| Раздел | Движение | Источник или задача | Клип | Секунды |
|---|---|---|---|---:|
| Бой | Меч и фальшион с пояса | Mixamo · Draw Sword 1 + 2 | [`sword`](../assets/anim/draw_weapons.res) | 1,25 |
| Бой | Достать лук | Mixamo · Standing Equip Bow | [`bow`](../assets/anim/draw_weapons.res) | 0,90 |
| Бой | Взять топор снизу | Mixamo · Unarmed Equip Underarm | [`under`](../assets/anim/draw_weapons.res) | 1,23 |
| Бой | Взять тяжёлый топор из-за плеча | Mixamo · Unarmed Equip Over Shoulder | [`over`](../assets/anim/draw_weapons.res) | 1,67 |
| Бой | Стойка с двуручным топором | Mixamo · Great Sword Pack · Great Sword Idle · Сивый | [`great_idle`](../assets/anim/great_sword.res) | 2,00 |
| Бой | Удар двуручным топором сверху | Great Sword Pack · Great Sword Slash (Downward) · Сивый | [`great_chop`](../assets/anim/great_sword.res) | 1,27 |
| Бой | Удар двуручным топором наискось | Great Sword Pack · первый удар Great Sword Combo Slash · Сивый | [`great_heave`](../assets/anim/great_sword.res) | 1,54 |
| Бой | Реакция с двуручным топором, сзади и слева | Great Sword Pack · Great Sword Impact · Сивый | [`great_hit_a`](../assets/anim/great_sword.res) | 1,18 |
| Бой | Реакция с двуручным топором, спереди и справа | Great Sword Pack · Great Sword Impact · Сивый | [`great_hit_b`](../assets/anim/great_sword.res) | 1,25 |
| Лагерь | Стойка захмелевшего | Mixamo · Drunk Idle · Сивый | [`drunk_idle`](../assets/anim/drunk.res) | 7,40 |
| Лагерь | Стойка пьяного | Mixamo · Drunk Idle Variation · Сивый | [`stumble_idle`](../assets/anim/drunk.res) | 5,40 |
| Лагерь | Качка корпуса на ходу | Mixamo · Drunk Walk · Сивый, только выше пояса | [`drunk_walk`](../assets/anim/drunk.res) | 3,00 |
| Бой | Короткий укол копьём | Fab · Mega Spear · Pose 03 | [`polearm_thrust`](../assets/anim/reserve/mega_spear.res) | 0,70 |
| Mixamo | standing draw arrow | Pro Longbow Pack | [`pro_longbow_pack_standing_draw_arrow`](../assets/anim/reserve/mixamo.res) | 1,03 |
| Mixamo | sword and shield attack (2) | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_attack_2`](../assets/anim/reserve/mixamo.res) | 1,30 |
| Бой | Прямой справа | Fab · рукопашный бой | [`cross_right`](../assets/anim/unarmed.res) | 1,80 |
| Бой | Ближний бросок | Ной · нож | [`noah_throw_close`](../assets/anim/noah_throw_close.res) | 1,00 |
| Бой | Блок | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_block_react_large`](../assets/anim/reserve/mixamo.res) | 1,33 |
| Бой | Блок щитом | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_block_2`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Бой | Боевая стойка с копьём | Fab · Human Melee Animations FREE | [`polearm_idle`](../assets/anim/polearm.res) | 1,33 |
| Бой | Боковой удар | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_horizontal`](../assets/anim/reserve/mixamo.res) | 2,40 |
| Бой | Стойка ножевиков | Mixamo Knife Idle | [knife_idle](../assets/anim/mixamo_weapons.res) | 4,45 |
| Бой | Укол с задней руки | Stabbing · Ной, Йон, Щука | [rear_forward](../assets/anim/mixamo_weapons.res) | 2,12 |
| Бой | Укол с передней руки | Stabbing · Mirror для правой руки · Ной, Щука, резчик | [lead_forward](../assets/anim/mixamo_weapons.res) | 2,35 |
| Бой | Обратный хват | Stabbing · Ной, Йон, резчик | [rear_reverse](../assets/anim/mixamo_weapons.res) | 2,63 |
| Бой | Выпуск стрелы после Standing Draw Arrow | Mixamo Standing Aim Recoil | [aim_recoil](../assets/anim/mixamo_weapons.res) | 0,68 |
| Бой | Стойка гоблина-лучника между ходами | Pro Longbow Pack | [`pro_longbow_pack_standing_idle_02_looking`](../assets/anim/reserve/mixamo.res) | 3,20 |
| Бой | Стойка лучника между ходами | Pro Longbow Pack | [`pro_longbow_pack_standing_idle_01`](../assets/anim/reserve/mixamo.res) | 5,10 |
| Бой | Прицеливание и выпуск из Shooting Arrow | Mixamo | [`shooting_arrow`](../assets/anim/reserve/mixamo.res) | 5,00 |
| Бой | Захват | Mixamo | [`bayonet_stab`](../assets/anim/reserve/mixamo.res) | 3,27 |
| Бой | Защита лучника | Pro Longbow Pack | [`pro_longbow_pack_standing_block`](../assets/anim/reserve/mixamo.res) | 2,00 |
| Бой | Обычный бросок | Ной · нож | [`noah_throw`](../assets/anim/noah_throw.res) | 1,18 |
| Бой | Падение после попадания стрелы | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_death`](../assets/anim/reserve/mixamo.res) | 2,30 |
| Бой | Реакция на удар в грудь | Fab · рукопашный бой | [`hit_react_chest`](../assets/anim/unarmed.res) | 2,10 |
| Бой | Реакция на удар в лицо | Fab · рукопашный бой | [`hit_react_face`](../assets/anim/unarmed.res) | 2,10 |
| Бой | Реакция на удар спереди | Pro Longbow Pack | [`pro_longbow_pack_standing_react_small_from_front`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Бой | Слой движения · crouch idle | Pro Melee Axe Pack | [`pro_melee_axe_pack_crouch_idle`](../assets/anim/reserve/mixamo.res) | 1,67 |
| Бой | Стойка резчика | Mutant Breathing Idle | [mutant_idle](../assets/anim/mixamo_weapons.res) | 4,02 |
| Бой | Слой движения · standing aim overdraw | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_overdraw`](../assets/anim/reserve/mixamo.res) | 3,77 |
| Бой | Слой движения · standing block idle | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_block_idle`](../assets/anim/reserve/mixamo.res) | 1,83 |
| Бой | Слой движения · standing idle looking ver. 1 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_idle_looking_ver_1`](../assets/anim/reserve/mixamo.res) | 11,27 |
| Бой | Слой движения · standing idle looking ver. 2 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_idle_looking_ver_2`](../assets/anim/reserve/mixamo.res) | 7,83 |
| Бой | Удар топором наотмашь | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_backhand`](../assets/anim/reserve/mixamo.res) | 3,17 |
| Бой | Слой движения · sword and shield attack (3) | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_attack_3`](../assets/anim/reserve/mixamo.res) | 1,73 |
| Бой | Слой движения · sword and shield block idle | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_block_idle`](../assets/anim/reserve/mixamo.res) | 1,40 |
| Бой | Снизу слева | Fab · рукопашный бой | [`uppercut_left`](../assets/anim/unarmed.res) | 1,97 |
| Бой | Согнуться от удара | Fab · рукопашный бой | [`hit_react_body`](../assets/anim/unarmed.res) | 2,10 |
| Бой | Стойка с мечом или фальшионом | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_idle`](../assets/anim/reserve/mixamo.res) | 2,53 |
| Бой | Стойка Нищего с топором | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_idle`](../assets/anim/reserve/mixamo.res) | 1,83 |
| Бой | Точный бросок | Ной · нож | [`noah_throw_precise`](../assets/anim/noah_throw_precise.res) | 1,48 |
| Бой | Тяжёлое падение | Pro Longbow Pack | [`pro_longbow_pack_standing_death_backward_01`](../assets/anim/reserve/mixamo.res) | 3,10 |
| Бой | Удар в живот | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_react_large_gut`](../assets/anim/reserve/mixamo.res) | 1,60 |
| Бой | Удар кулаком | Pro Longbow Pack | [`pro_longbow_pack_standing_melee_punch`](../assets/anim/reserve/mixamo.res) | 1,00 |
| Бой | Удар мечом латника | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_attack_4`](../assets/anim/reserve/mixamo.res) | 1,00 |
| Бой | Удар слева | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_react_large_from_left`](../assets/anim/reserve/mixamo.res) | 1,03 |
| Бой | Удар справа | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_react_large_from_right`](../assets/anim/reserve/mixamo.res) | 1,77 |
| Бой | Уклон влево | Pro Longbow Pack | [`pro_longbow_pack_standing_dodge_left`](../assets/anim/reserve/mixamo.res) | 0,97 |
| Бой | Уклон вправо | Pro Longbow Pack | [`pro_longbow_pack_standing_dodge_right`](../assets/anim/reserve/mixamo.res) | 0,97 |
| Бой | Уклон назад | Pro Longbow Pack | [`pro_longbow_pack_standing_dodge_backward`](../assets/anim/reserve/mixamo.res) | 1,63 |
| Бой | Укол копьём с шагом | Fab · Human Melee Animations FREE | [`polearm_thrust`](../assets/anim/polearm.res) | 1,37 |
| Движение | Бежать | Mixamo | [`run`](../assets/anim/humanoid/humanoid.tres) | 0,80 |
| Движение | Идти | Mixamo | [`walk`](../assets/anim/humanoid/humanoid.tres) | 1,37 |
| Движение | Красться | Mixamo | [`sneak`](../assets/anim/humanoid/humanoid.tres) | 1,03 |
| Движение | Нести груз | Mixamo | [`carry`](../assets/anim/humanoid/humanoid.tres) | 1,37 |
| Движение | Слой движения · idle | Female Locomotion Pack | [`female_locomotion_pack_idle`](../assets/anim/reserve/mixamo.res) | 8,33 |
| Движение | Слой движения · injured run | Male Injured Pack | [`male_injured_pack_injured_run`](../assets/anim/reserve/mixamo.res) | 0,63 |
| Движение | Слой движения · injured walk | Male Injured Pack | [`male_injured_pack_injured_walk`](../assets/anim/reserve/mixamo.res) | 1,63 |
| Движение | Слой движения · mutant breathing idle | Creature NPC Pack | [`creature_npc_pack_mutant_breathing_idle`](../assets/anim/reserve/mixamo.res) | 4,03 |
| Движение | Слой движения · mutant idle | Creature NPC Pack | [`creature_npc_pack_mutant_idle`](../assets/anim/reserve/mixamo.res) | 5,30 |
| Движение | Слой движения · mutant run | Creature NPC Pack | [`creature_npc_pack_mutant_run`](../assets/anim/reserve/mixamo.res) | 0,87 |
| Движение | Слой движения · mutant walking | Creature NPC Pack | [`creature_npc_pack_mutant_walking`](../assets/anim/reserve/mixamo.res) | 1,43 |
| Движение | Слой движения · running | Action Adventure Pack | [`action_adventure_pack_running`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Движение | Слой движения · running | Female Locomotion Pack | [`female_locomotion_pack_running`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Движение | Слой движения · unarmed idle | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_idle`](../assets/anim/reserve/mixamo.res) | 1,90 |
| Движение | Слой движения · unarmed idle 01 | Pro Longbow Pack | [`pro_longbow_pack_unarmed_idle_01`](../assets/anim/reserve/mixamo.res) | 5,10 |
| Движение | Слой движения · unarmed idle looking ver. 1 | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_idle_looking_ver_1`](../assets/anim/reserve/mixamo.res) | 11,27 |
| Движение | Слой движения · unarmed idle looking ver. 2 | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_idle_looking_ver_2`](../assets/anim/reserve/mixamo.res) | 7,83 |
| Движение | Слой движения · unarmed run forward | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_run_forward`](../assets/anim/reserve/mixamo.res) | 0,80 |
| Движение | Слой движения · unarmed walk forward | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_walk_forward`](../assets/anim/reserve/mixamo.res) | 1,37 |
| Движение | Слой движения · walking | Action Adventure Pack | [`action_adventure_pack_walking`](../assets/anim/reserve/mixamo.res) | 1,03 |
| Движение | Слой движения · walking | Female Locomotion Pack | [`female_locomotion_pack_walking`](../assets/anim/reserve/mixamo.res) | 0,97 |
| Движение | Стоять | Mixamo | [`idle`](../assets/anim/humanoid/humanoid.tres) | 9,93 |
| Движение | Упасть вперёд | Mixamo | [`death_forward`](../assets/anim/humanoid/humanoid.tres) | 2,57 |
| Движение | Упасть назад | Mixamo | [`death_back`](../assets/anim/humanoid/humanoid.tres) | 2,60 |
| Еда | Есть из миски | Mixamo Sitting Drinking + Quaternius Consume, поправки кистей и ложки | [`eat`](../assets/anim/camp.res) | 4,40 |
| Еда | Замешивать тесто | Fab · Fantasy Professions · A_Bake_Knead_Loop | [`knead`](../assets/anim/professions.res) | 6,17 |
| Еда | Мешать похлёбку | Fab · Cook Stir Pot | [`stir`](../assets/anim/camp.res) | 9,63 |
| Еда | Нарезать продукты | Fab · Cook Chop | [`chop`](../assets/anim/camp.res) | 6,48 |
| Еда | Пить сидя | Mixamo Sitting Drinking, сидячий фрагмент | [`sip`](../assets/anim/camp.res) | 6,37 |
| Еда | Пить стоя | Fab · drink_potion | [`drink`](../assets/anim/camp.res) | 5,97 |
| Еда | Подавать блюдо | Fab · Serv Carry Tray, верх тела | [`tray`](../assets/anim/camp.res) | 8,68 |
| Лагерь | Готовить снадобье | Fab · Heal Mix Remedy | [`mix`](../assets/anim/camp.res) | 11,62 |
| Лагерь | Писать | Fab · Scribe Write | [`write`](../assets/anim/camp.res) | 5,05 |
| Лагерь | Протирать стол | Fab · Fantasy Professions · A_Maid_Scrub, фрагмент | [`scrub`](../assets/anim/professions.res) | 2,98 |
| Лагерь | Растирать травы | Fab · Fantasy Professions · A_Alch_Grind_Loop | [`grind`](../assets/anim/professions.res) | 6,12 |
| Лагерь | Читать сидя | Fab · Lib Read Seated | [`read`](../assets/anim/camp.res) | 14,20 |
| Общение | Жестикулировать при докладе | Fab · Fantasy Professions · A_Merch_Haggle_Gesture, верх тела | [`explain`](../assets/anim/professions.res) | 16,25 |
| Общение | Кивок | Gestures Pack Basic | [`gestures_pack_basic_head_nod_yes`](../assets/anim/reserve/mixamo.res) | 2,60 |
| Общение | Оживлённый жест | Gestures Pack Basic | [`gestures_pack_basic_happy_hand_gesture`](../assets/anim/reserve/mixamo.res) | 2,93 |
| Общение | Перенести вес | Gestures Pack Basic | [`gestures_pack_basic_weight_shift`](../assets/anim/reserve/mixamo.res) | 9,43 |
| Общение | Согласие | Gestures Pack Basic | [`gestures_pack_basic_acknowledging`](../assets/anim/reserve/mixamo.res) | 1,93 |
| Сон | Перевернуться во сне | Mixamo Sleeping Idle · Restless Sleeping | [`sleep_turn`](../assets/anim/camp.res) | 17,60 |
| Сон | Спать на боку | Mixamo Sleeping Idle · Sleeping Deeply | [`sleep`](../assets/anim/camp.res) | 6,87 |
| Сон | Спать на спине | Mixamo Laying Sleeping | [`sleep_back`](../assets/anim/camp.res) | 1,70 |

## Нужно · 8

| Раздел | Движение | Источник или задача |
|---|---|---|
| Бой | Короткий порез ножом | В трёх вариантах Stabbing преобладают уколы. Ищем самостоятельный короткий рез. |
| Бой | Подготовить оружие | Связать мирную стойку, появление оружия и первый боевой ход без задержки управления. |
| Движение | Остановка и поворот | Проверить run to stop и повороты из Action Adventure Pack, сохранить контакт ступней. |
| Еда | Есть ложкой сидя | Нужен цельный дубль с миской в левой руке и паузой на жевание. Пока совмещены два клипа. |
| Лагерь | Подобрать предмет с земли | Проверить pick_up_object из запаса, синхронизировать со взятием предмета. |
| Лагерь | Сесть на колоду и подняться | Взять Sitting_Enter и Sitting_Exit из UAL 1 и проверить высоту и ступни. |
| Лагерь | Умыться у воды | Сейчас руки двигает код. Нужен наклон и набор воды ладонями. |
| Сон | Лечь и встать с лежанки | Вход и выход из сна сейчас смешиваются со стойкой. Нужна опора на руку. |

## Желательно · 9

| Раздел | Движение | Источник или задача |
|---|---|---|
| Еда | Есть хлеб руками | Вариант для короткого перекуса на ходу. |
| Лагерь | Латать одежду и чинить снаряжение | Разнообразить работу у палаток. |
| Лагерь | Нести ведро или связку дров | Проверить Walk_Carry_Loop из UAL 2. |
| Лагерь | Передать чашку другому человеку | Два синхронных участника, одна точка передачи. |
| Лагерь | Раздувать огонь и подкладывать дрова | Привязать к свободному месту у очага. |
| Общение | Спорить, отмахиваться, слушать | Проверить остальные Gestures Pack Basic в диалогах. |
| Ранения | Хромать и беречь раненую руку | Отобрать подходящие дубли Male Injured Pack из запаса. |
| Скрытность | Вздрогнуть и повернуться к звуку | Показать реакцию позой без лишнего текста. |
| Сон | Потянуться и проснуться | Для утреннего подъёма и реакции на шум. |

## Проба · 7

| Раздел | Движение | Источник или задача | Клип | Секунды |
|---|---|---|---|---:|
| Бой | Ближний бросок | Репетиция без снаряда | [`noah_throw_close`](../assets/anim/noah_rehearsal.res) | 0,83 |
| Бой | Двуручная стойка с копьём | Fab · Mega Spear · Pose 03 | [`polearm_idle`](../assets/anim/reserve/mega_spear.res) | 2,03 |
| Бой | Метнуть камень | Примерка падальщика | [`throw`](../assets/anim/scavenger.res) | 2,27 |
| Бой | Обычный бросок | Репетиция без снаряда | [`noah_throw`](../assets/anim/noah_rehearsal.res) | 1,02 |
| Бой | Ползти | Примерка падальщика | [`crawl`](../assets/anim/scavenger.res) | 2,60 |
| Бой | Рывок | Примерка падальщика | [`rush`](../assets/anim/scavenger.res) | 2,67 |
| Бой | Точный бросок | Репетиция без снаряда | [`noah_throw_precise`](../assets/anim/noah_rehearsal.res) | 1,32 |

## Запас

В `mixamo_weapons.res` лежат пробные Great Sword Slash (Downward и Low). Для тяжёлого топора они взяты заново из Great Sword Pack целиком, см. `great_sword.res`. Исходный `stabbing.res` и левый взмах из Creature NPC остаются в запасе. Для Draw Sword 1 и 2 в бою используется объединённый клип. Два Draw A Great Sword оставлены в FBX до появления подходящего двуручного меча.

| Раздел | Движение | Источник или задача | Клип | Секунды |
|---|---|---|---|---:|
| Бой | Взмах правой рукой | Mutant Swiping · Mirror | [mutant_swipe](../assets/anim/mixamo_weapons.res) | 2,67 |
| Бой | Ожидание с натянутой тетивой | Mixamo · Standing Aim Idle 01 | [`aim_idle`](../assets/anim/mixamo_weapons.res) | 3,75 |
| Бой | Тяжёлая стойка с топором | Fab · Bossy Enemy · Сивый | [`boss_idle`](../assets/anim/bossy.res) | 5,40 |
| Бой | Боковой удар топором | Fab · Bossy Enemy | [`boss_swing`](../assets/anim/bossy.res) | 1,47 |
| Бой | Реакция на удар сзади | Fab · Bossy Enemy | [`boss_back`](../assets/anim/bossy.res) | 1,52 |
| Бой | Реакция на удар слева | Fab · Bossy Enemy | [`boss_left`](../assets/anim/bossy.res) | 1,60 |
| Бой | Реакция на удар спереди | Fab · Bossy Enemy | [`boss_front`](../assets/anim/bossy.res) | 1,32 |
| Бой | Реакция на удар справа | Fab · Bossy Enemy | [`boss_right`](../assets/anim/bossy.res) | 1,80 |
| Бой | Рубящий удар топором | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_downward`](../assets/anim/reserve/mixamo.res) | 2,27 |
| Mixamo | standing idle 03 examine | Pro Longbow Pack | [`pro_longbow_pack_standing_idle_03_examine`](../assets/anim/reserve/mixamo.res) | 5,10 |
| Mixamo | Getting Up | Mixamo | [`get_up_back`](../assets/anim/reserve/mixamo.res) | 8,33 |
| Mixamo | Picking Up Object | Mixamo | [`pick_up_object`](../assets/anim/reserve/mixamo.res) | 3,43 |
| Mixamo | cover to stand | Action Adventure Pack | [`action_adventure_pack_cover_to_stand`](../assets/anim/reserve/mixamo.res) | 1,50 |
| Mixamo | cover to stand (2) | Action Adventure Pack | [`action_adventure_pack_cover_to_stand_2`](../assets/anim/reserve/mixamo.res) | 1,40 |
| Mixamo | crouch to standing idle | Pro Melee Axe Pack | [`pro_melee_axe_pack_crouch_to_standing_idle`](../assets/anim/reserve/mixamo.res) | 0,63 |
| Mixamo | crouched sneaking left | Action Adventure Pack | [`action_adventure_pack_crouched_sneaking_left`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Mixamo | crouched sneaking right | Action Adventure Pack | [`action_adventure_pack_crouched_sneaking_right`](../assets/anim/reserve/mixamo.res) | 1,10 |
| Mixamo | draw sword 1 | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_draw_sword_1`](../assets/anim/reserve/mixamo.res) | 0,50 |
| Mixamo | fall a land to run forward | Pro Longbow Pack | [`pro_longbow_pack_fall_a_land_to_run_forward`](../assets/anim/reserve/mixamo.res) | 0,93 |
| Mixamo | fall a land to standing idle 01 | Pro Longbow Pack | [`pro_longbow_pack_fall_a_land_to_standing_idle_01`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | fall a loop | Pro Longbow Pack | [`pro_longbow_pack_fall_a_loop`](../assets/anim/reserve/mixamo.res) | 1,07 |
| Mixamo | falling idle | Action Adventure Pack | [`action_adventure_pack_falling_idle`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | falling to roll | Action Adventure Pack | [`action_adventure_pack_falling_to_roll`](../assets/anim/reserve/mixamo.res) | 1,80 |
| Mixamo | hard landing | Action Adventure Pack | [`action_adventure_pack_hard_landing`](../assets/anim/reserve/mixamo.res) | 2,00 |
| Mixamo | idle | Action Adventure Pack | [`action_adventure_pack_idle`](../assets/anim/reserve/mixamo.res) | 4,00 |
| Mixamo | idle (2) | Action Adventure Pack | [`action_adventure_pack_idle_2`](../assets/anim/reserve/mixamo.res) | 10,00 |
| Mixamo | idle (3) | Action Adventure Pack | [`action_adventure_pack_idle_3`](../assets/anim/reserve/mixamo.res) | 3,27 |
| Mixamo | idle (4) | Action Adventure Pack | [`action_adventure_pack_idle_4`](../assets/anim/reserve/mixamo.res) | 2,57 |
| Mixamo | idle (5) | Action Adventure Pack | [`action_adventure_pack_idle_5`](../assets/anim/reserve/mixamo.res) | 2,27 |
| Mixamo | injured backwards turn left | Male Injured Pack | [`male_injured_pack_injured_backwards_turn_left`](../assets/anim/reserve/mixamo.res) | 0,73 |
| Mixamo | injured backwards turn right | Male Injured Pack | [`male_injured_pack_injured_backwards_turn_right`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | injured hurting idle | Male Injured Pack | [`male_injured_pack_injured_hurting_idle`](../assets/anim/reserve/mixamo.res) | 6,03 |
| Mixamo | injured idle | Male Injured Pack | [`male_injured_pack_injured_idle`](../assets/anim/reserve/mixamo.res) | 9,33 |
| Mixamo | injured run backwards | Male Injured Pack | [`male_injured_pack_injured_run_backwards`](../assets/anim/reserve/mixamo.res) | 0,60 |
| Mixamo | injured run backwards left turn | Male Injured Pack | [`male_injured_pack_injured_run_backwards_left_turn`](../assets/anim/reserve/mixamo.res) | 0,50 |
| Mixamo | injured run backwards right turn | Male Injured Pack | [`male_injured_pack_injured_run_backwards_right_turn`](../assets/anim/reserve/mixamo.res) | 0,53 |
| Mixamo | injured run jump | Male Injured Pack | [`male_injured_pack_injured_run_jump`](../assets/anim/reserve/mixamo.res) | 0,73 |
| Mixamo | injured run left turn | Male Injured Pack | [`male_injured_pack_injured_run_left_turn`](../assets/anim/reserve/mixamo.res) | 0,60 |
| Mixamo | injured run right turn | Male Injured Pack | [`male_injured_pack_injured_run_right_turn`](../assets/anim/reserve/mixamo.res) | 0,63 |
| Mixamo | injured standing jump | Male Injured Pack | [`male_injured_pack_injured_standing_jump`](../assets/anim/reserve/mixamo.res) | 1,90 |
| Mixamo | injured stumble idle | Male Injured Pack | [`male_injured_pack_injured_stumble_idle`](../assets/anim/reserve/mixamo.res) | 5,07 |
| Mixamo | injured turn left | Male Injured Pack | [`male_injured_pack_injured_turn_left`](../assets/anim/reserve/mixamo.res) | 0,90 |
| Mixamo | injured turn right | Male Injured Pack | [`male_injured_pack_injured_turn_right`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | injured walk backwards | Male Injured Pack | [`male_injured_pack_injured_walk_backwards`](../assets/anim/reserve/mixamo.res) | 1,67 |
| Mixamo | injured walk left turn | Male Injured Pack | [`male_injured_pack_injured_walk_left_turn`](../assets/anim/reserve/mixamo.res) | 2,00 |
| Mixamo | injured walk right turn | Male Injured Pack | [`male_injured_pack_injured_walk_right_turn`](../assets/anim/reserve/mixamo.res) | 1,83 |
| Mixamo | injured wave idle | Male Injured Pack | [`male_injured_pack_injured_wave_idle`](../assets/anim/reserve/mixamo.res) | 5,07 |
| Mixamo | jump | Female Locomotion Pack | [`female_locomotion_pack_jump`](../assets/anim/reserve/mixamo.res) | 1,67 |
| Mixamo | jumping up | Action Adventure Pack | [`action_adventure_pack_jumping_up`](../assets/anim/reserve/mixamo.res) | 0,23 |
| Mixamo | left cover sneak | Action Adventure Pack | [`action_adventure_pack_left_cover_sneak`](../assets/anim/reserve/mixamo.res) | 1,13 |
| Mixamo | left strafe | Female Locomotion Pack | [`female_locomotion_pack_left_strafe`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Mixamo | left strafe walk | Female Locomotion Pack | [`female_locomotion_pack_left_strafe_walk`](../assets/anim/reserve/mixamo.res) | 0,93 |
| Mixamo | left turn | Action Adventure Pack | [`action_adventure_pack_left_turn`](../assets/anim/reserve/mixamo.res) | 1,03 |
| Mixamo | left turn | Female Locomotion Pack | [`female_locomotion_pack_left_turn`](../assets/anim/reserve/mixamo.res) | 1,17 |
| Mixamo | left turn 45 | Creature NPC Pack | [`creature_npc_pack_left_turn_45`](../assets/anim/reserve/mixamo.res) | 1,33 |
| Mixamo | mutant dying | Creature NPC Pack | [`creature_npc_pack_mutant_dying`](../assets/anim/reserve/mixamo.res) | 4,60 |
| Mixamo | mutant flexing muscles | Creature NPC Pack | [`creature_npc_pack_mutant_flexing_muscles`](../assets/anim/reserve/mixamo.res) | 4,67 |
| Mixamo | mutant jumping | Creature NPC Pack | [`creature_npc_pack_mutant_jumping`](../assets/anim/reserve/mixamo.res) | 3,17 |
| Mixamo | mutant left turn 45 | Creature NPC Pack | [`creature_npc_pack_mutant_left_turn_45`](../assets/anim/reserve/mixamo.res) | 1,33 |
| Mixamo | mutant right turn 45 | Creature NPC Pack | [`creature_npc_pack_mutant_right_turn_45`](../assets/anim/reserve/mixamo.res) | 1,97 |
| Mixamo | mutant right turn 45 (2) | Creature NPC Pack | [`creature_npc_pack_mutant_right_turn_45_2`](../assets/anim/reserve/mixamo.res) | 1,33 |
| Mixamo | right cover sneak | Action Adventure Pack | [`action_adventure_pack_right_cover_sneak`](../assets/anim/reserve/mixamo.res) | 1,13 |
| Mixamo | right strafe | Female Locomotion Pack | [`female_locomotion_pack_right_strafe`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Mixamo | right strafe walk | Female Locomotion Pack | [`female_locomotion_pack_right_strafe_walk`](../assets/anim/reserve/mixamo.res) | 0,93 |
| Mixamo | right turn | Action Adventure Pack | [`action_adventure_pack_right_turn`](../assets/anim/reserve/mixamo.res) | 1,03 |
| Mixamo | right turn | Female Locomotion Pack | [`female_locomotion_pack_right_turn`](../assets/anim/reserve/mixamo.res) | 1,17 |
| Mixamo | run to stop | Action Adventure Pack | [`action_adventure_pack_run_to_stop`](../assets/anim/reserve/mixamo.res) | 0,90 |
| Mixamo | sheath sword 1 | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sheath_sword_1`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Mixamo | stand to cover | Action Adventure Pack | [`action_adventure_pack_stand_to_cover`](../assets/anim/reserve/mixamo.res) | 1,13 |
| Mixamo | stand to cover (2) | Action Adventure Pack | [`action_adventure_pack_stand_to_cover_2`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Mixamo | standing aim recoil | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_recoil`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | standing aim walk back | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_walk_back`](../assets/anim/reserve/mixamo.res) | 1,47 |
| Mixamo | standing aim walk forward | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_walk_forward`](../assets/anim/reserve/mixamo.res) | 1,20 |
| Mixamo | standing aim walk left | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_walk_left`](../assets/anim/reserve/mixamo.res) | 1,20 |
| Mixamo | standing aim walk right | Pro Longbow Pack | [`pro_longbow_pack_standing_aim_walk_right`](../assets/anim/reserve/mixamo.res) | 1,30 |
| Mixamo | standing death forward 01 | Pro Longbow Pack | [`pro_longbow_pack_standing_death_forward_01`](../assets/anim/reserve/mixamo.res) | 3,17 |
| Mixamo | standing disarm bow | Pro Longbow Pack | [`pro_longbow_pack_standing_disarm_bow`](../assets/anim/reserve/mixamo.res) | 1,10 |
| Mixamo | standing disarm over shoulder | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_disarm_over_shoulder`](../assets/anim/reserve/mixamo.res) | 1,67 |
| Mixamo | standing disarm underarm | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_disarm_underarm`](../assets/anim/reserve/mixamo.res) | 1,70 |
| Mixamo | standing dive forward | Pro Longbow Pack | [`pro_longbow_pack_standing_dive_forward`](../assets/anim/reserve/mixamo.res) | 1,63 |
| Mixamo | standing dodge forward | Pro Longbow Pack | [`pro_longbow_pack_standing_dodge_forward`](../assets/anim/reserve/mixamo.res) | 1,00 |
| Mixamo | standing equip bow | Pro Longbow Pack | [`pro_longbow_pack_standing_equip_bow`](../assets/anim/reserve/mixamo.res) | 0,90 |
| Mixamo | standing jump | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_jump`](../assets/anim/reserve/mixamo.res) | 1,90 |
| Mixamo | standing melee attack 360 high | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_360_high`](../assets/anim/reserve/mixamo.res) | 3,17 |
| Mixamo | standing melee attack 360 low | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_360_low`](../assets/anim/reserve/mixamo.res) | 2,50 |
| Mixamo | standing melee attack kick ver. 1 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_kick_ver_1`](../assets/anim/reserve/mixamo.res) | 1,87 |
| Mixamo | standing melee attack kick ver. 2 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_attack_kick_ver_2`](../assets/anim/reserve/mixamo.res) | 1,40 |
| Mixamo | standing melee combo attack ver. 1 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_combo_attack_ver_1`](../assets/anim/reserve/mixamo.res) | 4,67 |
| Mixamo | standing melee combo attack ver. 2 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_combo_attack_ver_2`](../assets/anim/reserve/mixamo.res) | 4,20 |
| Mixamo | standing melee combo attack ver. 3 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_combo_attack_ver_3`](../assets/anim/reserve/mixamo.res) | 2,73 |
| Mixamo | standing melee kick | Pro Longbow Pack | [`pro_longbow_pack_standing_melee_kick`](../assets/anim/reserve/mixamo.res) | 1,43 |
| Mixamo | standing melee run jump attack | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_melee_run_jump_attack`](../assets/anim/reserve/mixamo.res) | 3,67 |
| Mixamo | standing react small from headshot | Pro Longbow Pack | [`pro_longbow_pack_standing_react_small_from_headshot`](../assets/anim/reserve/mixamo.res) | 0,97 |
| Mixamo | standing run back | Pro Longbow Pack | [`pro_longbow_pack_standing_run_back`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Mixamo | standing run back | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_run_back`](../assets/anim/reserve/mixamo.res) | 0,80 |
| Mixamo | standing run forward | Pro Longbow Pack | [`pro_longbow_pack_standing_run_forward`](../assets/anim/reserve/mixamo.res) | 0,87 |
| Mixamo | standing run forward | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_run_forward`](../assets/anim/reserve/mixamo.res) | 0,73 |
| Mixamo | standing run forward stop | Pro Longbow Pack | [`pro_longbow_pack_standing_run_forward_stop`](../assets/anim/reserve/mixamo.res) | 0,90 |
| Mixamo | standing run left | Pro Longbow Pack | [`pro_longbow_pack_standing_run_left`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Mixamo | standing run right | Pro Longbow Pack | [`pro_longbow_pack_standing_run_right`](../assets/anim/reserve/mixamo.res) | 0,77 |
| Mixamo | standing taunt battlecry | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_taunt_battlecry`](../assets/anim/reserve/mixamo.res) | 2,83 |
| Mixamo | standing taunt chest thump | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_taunt_chest_thump`](../assets/anim/reserve/mixamo.res) | 2,83 |
| Mixamo | standing turn 90 left | Pro Longbow Pack | [`pro_longbow_pack_standing_turn_90_left`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Mixamo | standing turn 90 right | Pro Longbow Pack | [`pro_longbow_pack_standing_turn_90_right`](../assets/anim/reserve/mixamo.res) | 1,10 |
| Mixamo | standing turn left 90 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_turn_left_90`](../assets/anim/reserve/mixamo.res) | 1,77 |
| Mixamo | standing turn right 90 | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_turn_right_90`](../assets/anim/reserve/mixamo.res) | 1,63 |
| Mixamo | standing walk back | Pro Longbow Pack | [`pro_longbow_pack_standing_walk_back`](../assets/anim/reserve/mixamo.res) | 1,47 |
| Mixamo | standing walk back | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_walk_back`](../assets/anim/reserve/mixamo.res) | 1,37 |
| Mixamo | standing walk forward | Pro Longbow Pack | [`pro_longbow_pack_standing_walk_forward`](../assets/anim/reserve/mixamo.res) | 1,20 |
| Mixamo | standing walk forward | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_walk_forward`](../assets/anim/reserve/mixamo.res) | 1,33 |
| Mixamo | standing walk left | Pro Longbow Pack | [`pro_longbow_pack_standing_walk_left`](../assets/anim/reserve/mixamo.res) | 1,20 |
| Mixamo | standing walk left | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_walk_left`](../assets/anim/reserve/mixamo.res) | 1,23 |
| Mixamo | standing walk right | Pro Longbow Pack | [`pro_longbow_pack_standing_walk_right`](../assets/anim/reserve/mixamo.res) | 1,20 |
| Mixamo | standing walk right | Pro Melee Axe Pack | [`pro_melee_axe_pack_standing_walk_right`](../assets/anim/reserve/mixamo.res) | 1,27 |
| Mixamo | sword and shield attack | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_attack`](../assets/anim/reserve/mixamo.res) | 2,33 |
| Mixamo | sword and shield block | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_block`](../assets/anim/reserve/mixamo.res) | 0,57 |
| Mixamo | sword and shield run | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_run`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | sword and shield run (2) | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_run_2`](../assets/anim/reserve/mixamo.res) | 0,53 |
| Mixamo | sword and shield strafe | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_strafe`](../assets/anim/reserve/mixamo.res) | 0,67 |
| Mixamo | sword and shield strafe (2) | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_strafe_2`](../assets/anim/reserve/mixamo.res) | 0,70 |
| Mixamo | sword and shield turn | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_turn`](../assets/anim/reserve/mixamo.res) | 0,93 |
| Mixamo | sword and shield turn (2) | Lite Sword and Shield Pack | [`lite_sword_and_shield_pack_sword_and_shield_turn_2`](../assets/anim/reserve/mixamo.res) | 0,93 |
| Mixamo | unarmed equip over shoulder | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_equip_over_shoulder`](../assets/anim/reserve/mixamo.res) | 1,67 |
| Mixamo | unarmed equip underarm | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_equip_underarm`](../assets/anim/reserve/mixamo.res) | 1,23 |
| Mixamo | unarmed jump | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_jump`](../assets/anim/reserve/mixamo.res) | 2,33 |
| Mixamo | unarmed jump running | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_jump_running`](../assets/anim/reserve/mixamo.res) | 1,40 |
| Mixamo | unarmed run back | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_run_back`](../assets/anim/reserve/mixamo.res) | 0,77 |
| Mixamo | unarmed turn left 90 | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_turn_left_90`](../assets/anim/reserve/mixamo.res) | 1,50 |
| Mixamo | unarmed turn right 90 | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_turn_right_90`](../assets/anim/reserve/mixamo.res) | 1,50 |
| Mixamo | unarmed walk back | Pro Melee Axe Pack | [`pro_melee_axe_pack_unarmed_walk_back`](../assets/anim/reserve/mixamo.res) | 1,30 |
| Бой | Боковой слева | Fab · рукопашный бой | [`hook_left`](../assets/anim/unarmed.res) | 1,97 |
| Бой | Боковой справа | Fab · рукопашный бой | [`hook_right`](../assets/anim/unarmed.res) | 2,33 |
| Бой | В корпус справа | Fab · рукопашный бой | [`body_punch_right`](../assets/anim/unarmed.res) | 1,93 |
| Бой | Джеб слева | Fab · рукопашный бой | [`jab_left`](../assets/anim/unarmed.res) | 1,43 |
| Бой | Джеб справа | Fab · рукопашный бой | [`jab_right`](../assets/anim/unarmed.res) | 1,47 |
| Бой | Прямой слева | Fab · рукопашный бой | [`cross_left`](../assets/anim/unarmed.res) | 1,77 |
| Бой | Снизу справа | Fab · рукопашный бой | [`uppercut_right`](../assets/anim/unarmed.res) | 2,00 |
| Общение | angry gesture | Gestures Pack Basic | [`gestures_pack_basic_angry_gesture`](../assets/anim/reserve/mixamo.res) | 2,20 |
| Общение | annoyed head shake | Gestures Pack Basic | [`gestures_pack_basic_annoyed_head_shake`](../assets/anim/reserve/mixamo.res) | 2,57 |
| Общение | being cocky | Gestures Pack Basic | [`gestures_pack_basic_being_cocky`](../assets/anim/reserve/mixamo.res) | 2,90 |
| Общение | dismissing gesture | Gestures Pack Basic | [`gestures_pack_basic_dismissing_gesture`](../assets/anim/reserve/mixamo.res) | 3,27 |
| Общение | hard head nod | Gestures Pack Basic | [`gestures_pack_basic_hard_head_nod`](../assets/anim/reserve/mixamo.res) | 1,63 |
| Общение | lengthy head nod | Gestures Pack Basic | [`gestures_pack_basic_lengthy_head_nod`](../assets/anim/reserve/mixamo.res) | 1,73 |
| Общение | look away gesture | Gestures Pack Basic | [`gestures_pack_basic_look_away_gesture`](../assets/anim/reserve/mixamo.res) | 2,33 |
| Общение | relieved sigh | Gestures Pack Basic | [`gestures_pack_basic_relieved_sigh`](../assets/anim/reserve/mixamo.res) | 3,00 |
| Общение | sarcastic head nod | Gestures Pack Basic | [`gestures_pack_basic_sarcastic_head_nod`](../assets/anim/reserve/mixamo.res) | 2,33 |
| Общение | shaking head no | Gestures Pack Basic | [`gestures_pack_basic_shaking_head_no`](../assets/anim/reserve/mixamo.res) | 1,80 |
| Общение | thoughtful head shake | Gestures Pack Basic | [`gestures_pack_basic_thoughtful_head_shake`](../assets/anim/reserve/mixamo.res) | 3,07 |
