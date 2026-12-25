# Лес вокруг лагеря · #409

## Набор

Четыре старые ели, по два варианта остальных видов. В центре каждого кадра манекен высотой 1,75 м. Ортографическая камера −50°/45°. На ближнем плане у взрослых деревьев видны комель и нижние ветви. Для старых елей на size 13 совмещены два кадра по вертикали с тем же масштабом.

| Варианты слева и справа | size 7 | size 13 |
|---|---|---|
| Ели 17,6 и 20,6 м, стволы 56 и 66 см | [комли](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit0-7.jpg) | [целиком](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit0-13.jpg) |
| Сухостой 18,8 м и наклонная ель 19,1 м | [комли](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit4-7.jpg) | [целиком](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit4-13.jpg) |
| Берёзы 9 и 11,1 м | [комли](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit1-7.jpg) | [целиком](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit1-13.jpg) |
| Молодые ели 4,1 и 5,5 м, кусты 1,28 и 1,73 м | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit2-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit2-13.jpg) |
| Папоротники по краям, пни в середине, ниже валежник и валуны | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit3-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/kit3-13.jpg) |

Архив первого показа · [ветер на молодых елях и кустах](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/wind.mp4) · 5 с, 1920×1080, 30 кадр/с, камера неподвижна.

## Как собран слой

Добавить экземпляр `res://scenes/levels/forest/forest.tscn` рядом с Noah, без сдвига. Другие фигуры можно включить в группу `forest_figures`. Стволы и корни остаются на месте. Ветер отклоняет ветки максимум на 3,6 см. Уход занимает 0,3 с. В радиусе 1,2 м от проекции фигуры крона исчезает полностью, к двум метрам плавно возвращается сетка. За пределами круга остаётся четверть пикселей и тёмный контур, выше 2,4 м ствол уходит вместе с ветвями. В круге радиусом 1,5 м вокруг фигуры отбрасывается половина выборок карты теней леса, с плавным переходом до 3,16 м. Для осветления учитываются первые восемь фигур, для ухода крон — все.

В Godot из корня проекта, через `-s res://scenes/levels/forest/<скрипт>`:

- `capture.gd` снимает каркасы в `user://forest/` при 160 px/м. [Запросы к ImageGen](prompts.md) и [листы росписи](../../../../assets/trees/).
- `bake.gd` запекает проекцию на сетку по глубине ветвей и добавляет отдельные стволы. Ракурс фиксированный, допустимы малые повороты вокруг вертикали.
- `generate.gd` строит `forest_layout.json` по зонам земли с зерном 409. Координата клетки задаёт её центр со сдвигом на полметра по X и Z. Генератор и запекание работают с `--headless`.

## Лес на месте

Проба `scenes/levels/forest/forest_test.tscn`. Клавиши 1–3 переносят в чащу, к северной опушке и к поляне. WASD для ходьбы, колесо для масштаба. В раскладке 222 старые ели, 78 молодых, 58 берёз, 99 кустов, 271 папоротник, 81 пень, 24 поваленных ствола и 22 валуна. В пределах 25 м от границы лагеря или 7 м от края тропы заменено 27 из 81 старой ели. Позиции оставшихся деревьев сохранены. Зеркало, поворот и тон меняются между экземплярами. Масштаб до ±15% ограничен высотой 16–22 м и диаметром 50–70 см. Граница луга допускает кусты и папоротники на две клетки наружу. Поляна и дорожки свободны.

| Точка X, Z | size 7 | size 13 |
|---|---|---|
| Ельник (96, 12) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/deep-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/deep-13.jpg) |
| У лагеря (48, 52) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/path-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/path-13.jpg) |
| Восточный луг (129, 89) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/edge-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/edge-13.jpg) |
| Северная опушка (42, 64) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-13.jpg) |
| У частокола (58, 70) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/gate-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/gate-13.jpg) |
| Стык с поляной (81, 70) | [близко](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/camp-7.jpg) | [общий](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/camp-13.jpg) |

На последних двух точках экземпляр леса добавлен в пробу лагеря только в памяти, камера выставлена на −50°/45°. Серые макеты и подписи принадлежат пробе лагеря.

**Ной за кроной.** Без движения камеры, актёра и ветвей. Слева по ссылкам исходное перекрытие с силуэтом из пробы, справа результат ухода.

- Три кроны (96,8 м по X и 11,3 м по Z) · size 7 [до](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/pine-7-before.jpg) → [после](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/pine-7.jpg), size 13 [до](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/pine-13-before.jpg) → [после](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/pine-13.jpg).
- Одна крона на границе луга · size 7 [до](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-7-before.jpg) → [после](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-7.jpg), size 13 [до](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-13-before.jpg) → [после](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/409/fringe-13.jpg).

## Скорость

Godot 4.7.2, Forward+ D3D12, GeForce RTX 5070 Ti Laptop GPU. Одно окно 1920×1080, VSync отключён, size 13, неподвижная камера, обычная обработка сцены. По очереди загрузил пробы с их штатными углами. Для каждой пропустил 420 кадров, затем измерил время пяти серий по 900 кадров через `Time.get_ticks_usec()`. Без съёмки экрана.

| Проба | FPS по сериям | Медиана |
|---|---|---:|
| camp_test (68.1, 87.55), −40° | 442.1 · 452.4 · 429.4 · 439.9 · 441.8 | 441.8 |
| forest_test (96, 12), −50° | 441.3 · 459.2 · 467.0 · 465.9 · 490.4 | 465.9 |

Лес даёт 105,5% от медианы лагеря при требуемых 85%. Это сравнение двух отдельных проб. Совместную сцену использовал только для кадров стыка.
