	vec4 p = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// Одежда и ноги используют одну сетку. Граница клетки сдерживает
	// только дополнительное движение ткани, не срезает исходную позу.
	vec2 anchor_xz = p.xz;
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
			// Свободный край отклоняем до проверки контактов с телом и снаряжением.
			if (!fallen) {
				float tuck = map.z*map.z*(.031+.011*sin(weather_drape.w*4.6+map.x*9.));
				p.xz += weather_drape.xy*tuck;
			}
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
	if (weather_locks && !fallen && CUSTOM1.y > 1.1) {
		float hair_tip = smoothstep(.52,.94,textureLod(weather_hair,UV,0.).r);
		float flutter = .010+.004*sin(weather_drape.w*5.1+CUSTOM1.x*24.);
		p.xz += hair_tip * weather_drape.xy * flutter * (1.-.33*weather_drape.z);
		VERTEX = (inverse(MODEL_MATRIX)*p).xyz;
	}
	if (fallen || fabric_weight > 0.0) {
		if (fallen) {
			p.xz = clamp(p.xz, edges.xy, edges.zw);
		} else {
			p.xz = clamp(p.xz, min(edges.xy, anchor_xz), max(edges.zw, anchor_xz));
		}
		p.y = max(p.y, 0.004);
		VERTEX = (inverse(MODEL_MATRIX) * p).xyz;
	}
