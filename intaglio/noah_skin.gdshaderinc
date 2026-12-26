// Общая опора для обеих поверхностей и их контуров. Только у упавшего Ноя.
instance uniform vec2 noah_floor : instance_index(7) = vec2(0.);
vec3 rest_on_ground(vec3 vertex, mat4 model) {
	if (noah_floor.y < .5) return vertex;
	vec3 p = (model * vec4(vertex, 1.)).xyz;
	float gap = p.y - noah_floor.x;
	if (gap >= .032) return vertex;
	// Мягкий переход к касанию, наклон 1 на верхней границе.
	float d = max(0., gap + .028);
	p.y = noah_floor.x + .002 + d*d/.12;
	return (inverse(model)*vec4(p, 1.)).xyz;
}
