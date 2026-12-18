class_name StateParts
## Список частей мира систем (реестр систем, шаг 2; #233). Нижний слой. Новая система со своей частью
## мира — свой файл части (StatePart) и строка здесь; world_state.gd не трогается.


static func make() -> Array[StatePart]:
	return [
		FacesState.new(),  # Лица: отношения, Молва, доносы, роли и смута, замыслы
		ResponsesState.new(),  # Отклик: журнал изменений и ответы
		DramaState.new(),  # Драматург: план цикла
		GossipState.new(),  # Сплетни: дела людей и слухи о них (#279)
		ForgettingState.new(),  # Молва: что из поступков Ноя забывается (#300)
		SearchesState.new(),  # Обыск без поимки: кто идёт и кто отдыхает (#297)
	]
