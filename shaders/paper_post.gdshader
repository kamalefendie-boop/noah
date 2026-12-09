// Весь кадр — один лист: чернильный контур по краям геометрии, общая палитра и зерно бумаги.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.09, 0.07, 0.06);
uniform float edge_strength = 0.85;
uniform float grain = 0.07;
uniform float sepia = 0.22;
uniform bool enabled = true;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (enabled) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		// Линия чуть дрожит, чтобы не выглядела компьютерной.
		vec2 wob = (vec2(noise(SCREEN_UV * 90.0), noise(SCREEN_UV * 90.0 + 7.0)) - 0.5) * px * 1.6;
		vec2 uv = SCREEN_UV + wob;
		float d = texture(depth_tex, uv).r;
		vec3 n = texture(nr_tex, uv).xyz * 2.0 - 1.0;
		float edge = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(i == 0 ? 1.0 : (i == 1 ? -1.0 : 0.0), i == 2 ? 1.0 : (i == 3 ? -1.0 : 0.0)) * px * 1.3;
			float dn = texture(depth_tex, uv + o).r;
			vec3 nn = texture(nr_tex, uv + o).xyz * 2.0 - 1.0;
			edge = max(edge, smoothstep(0.0012, 0.003, abs(d - dn)));
			edge = max(edge, smoothstep(0.82, 0.6, dot(n, nn)));
		}
		c = mix(c, ink, edge * edge_strength);
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, lum * vec3(1.06, 0.96, 0.8), sepia);
		float g = noise(FRAGCOORD.xy * 0.9) * 0.6 + noise(FRAGCOORD.xy * 0.13) * 0.4;
		c *= 1.0 - grain * g;
	}
	ALBEDO = c;
}
