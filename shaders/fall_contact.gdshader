shader_type spatial;

// После скиннинга прижимаем к опоре только вышедшие за неё вершины.
uniform vec4 edges = vec4(-10000.0, -10000.0, 10000.0, 10000.0);
uniform sampler2D fabric_uv : filter_nearest, repeat_disable;
uniform vec3 fabric_delta[72];
uniform vec3 contacts[96];
uniform int contact_count = 0;
uniform ivec2 fabric_size = ivec2(0);
uniform bool closed_hem = false;
uniform bool fallen = true;
varying float fabric_weight;
uniform sampler2D diffuse : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_map : hint_default_white;
uniform sampler2D metal_map : hint_default_white;
uniform vec4 tint : source_color;
uniform float metal;
uniform float rough;
uniform float strength;

void vertex() {
	vec4 p = MODEL_MATRIX * vec4(VERTEX, 1.0);
	fabric_weight = 0.0;
	if (fabric_size.x > 0) {
		vec3 map = texelFetch(fabric_uv, ivec2(VERTEX_ID % 512, VERTEX_ID / 512), 0).xyz;
		if (map.z > 0.0) {
			int w = fabric_size.x;
			vec2 uv = map.xy * vec2(float(closed_hem ? w : w - 1), float(fabric_size.y - 1));
			ivec2 cell = min(ivec2(uv), fabric_size - ivec2(1, 2));
			vec2 f = uv - vec2(cell);
			int a = cell.y * w + cell.x;
			int b = cell.x + 1 < w ? a + 1 : (closed_hem ? a - w + 1 : a);
			vec3 top = mix(fabric_delta[a], fabric_delta[b], f.x);
			vec3 bottom = mix(fabric_delta[a + w], fabric_delta[b + w], f.x);
			p.xyz += map.z * mix(top, bottom, f.y);
			// Между узлами симуляции проверяем и сами вершины. В тесном
			// сгибе ограничиваем сдвиг, чтобы не вытянуть одиночный треугольник.
			vec3 start = p.xyz;
			for (int i = 0; i < contact_count; i++) {
				vec3 offset = p.xyz - contacts[i * 3];
				vec3 axis = contacts[i * 3 + 1];
				vec2 shape = contacts[i * 3 + 2].xy;
				vec3 radial = offset - axis * clamp(dot(offset, axis) * shape.y, 0.0, 1.0);
				float r2 = dot(radial, radial);
				if (r2 < shape.x * shape.x) {
					// Вблизи оси ослабляем раздвигание вершин по разные стороны
					// клинка. Иначе узкое ребро растягивается до диаметра капсулы.
					float r = sqrt(r2);
					p.xyz += radial * min(0.82, (shape.x - r) / max(r, 0.00001));
				}
			}
			vec3 shift = p.xyz - start;
			p.xyz = start + shift * min(1.0, 0.030 / max(length(shift), 0.00001)) * smoothstep(0.0, 0.86, map.z);
			fabric_weight = map.z;
		}
	}
	if (fallen || fabric_weight > 0.0) {
		p.xz = clamp(p.xz, edges.xy, edges.zw);
		p.y = max(p.y, 0.004);
		VERTEX = (inverse(MODEL_MATRIX) * p).xyz;
	}
}

void fragment() {
	// Подмешиваем нормаль деформированной поверхности к мелким деталям ткани.
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (fabric_weight > 0.0 && dot(face, face) > 1e-14) {
		vec3 n = normalize(face);
		NORMAL = normalize(mix(NORMAL, n * sign(dot(n, NORMAL)), 0.36 * fabric_weight));
	}
	ALBEDO = tint.rgb * texture(diffuse, UV).rgb;
	METALLIC = metal * texture(metal_map, UV).b;
	ROUGHNESS = rough * texture(rough_map, UV).g;
	NORMAL_MAP = texture(normals, UV).rgb;
	NORMAL_MAP_DEPTH = strength;
}
