shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform vec4 squall;
uniform float strength;
uniform float night;
uniform vec4 hearth;
uniform int side;
uniform vec2 land_size;
uniform sampler2D crowns : filter_linear, repeat_disable;
varying flat vec4 mark;
varying flat vec3 pigment;

vec3 grain(vec2 p) {
	vec3 r = fract(p.xyx*vec3(.1031,.1030,.0973));
	r += dot(r,r.yzx+33.33);
	return fract((r.xxy+r.yzz)*r.zyx);
}

void vertex() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = INV_VIEW_MATRIX[2].xyz;
	vec2 center = eye.xz - ray.xz * (eye.y - 2.2)/max(.25,ray.y);
	float pitch = .40 * max(1.,abs(INV_PROJECTION_MATRIX[1].y)/4.);
	vec2 tile = vec2(float(INSTANCE_ID%side),float(INSTANCE_ID/side));
	vec2 cell = floor(center/pitch) + tile - float(side/2);
	vec3 key = grain(cell);
	float period = squall.w * (1.36 + .57*key.x) + key.y;
	vec3 pen = grain(cell+floor(period)*vec2(2.,17.));
	vec2 point = (cell + pen.xy) * pitch;
	float shelter = textureLod(crowns,point/land_size,0.).r;
	float amount = smoothstep(key.z-.13,key.z+.07,strength*(1.-.40*shelter));
	float fall = fract(period);
	float y = 6.1 * (1. - fall/.78);
	vec2 v = squall.xy * (.42+.15*pen.x);
	vec3 wp = vec3(point.x, .033, point.y);
	vec2 tip = UV - .5;
	float near_fire = exp2(-.38*dot(point-hearth.xz,point-hearth.xz))*min(hearth.w,1.);
	pigment = mix(mix(vec3(.62,.71,.76),vec3(.33,.45,.58),night),vec3(.98,.58,.23),near_fire);
	float fade = .25 + .58*pen.z;
	if (fall < .78) {
		// Короткий, сужающийся к хвосту штрих. Капля летит к месту удара.
		wp.xz -= v*y;
		wp.y += y;
		vec3 down = vec3(v.x,-1.,v.y);
		vec3 edge = normalize(cross(down,ray));
		wp += edge*tip.x*.021*pitch/.40 + down*tip.y*(.168+.26*key.y);
		fade *= smoothstep(.0,.15,fall)*(.49+.30*key.x);
	} else {
		float age = (fall-.78)/.22;
		wp.xz += tip*(.06+.20*age);
		fade *= .43*(1.-age)*smoothstep(.34,.82,key.y)*squall.z;
	}
	mark = vec4(fall,pen.xy,fade*amount*strength);
	VERTEX = (VIEW_MATRIX*vec4(wp,1.)).xyz;
}

void fragment() {
	vec2 p = UV-.5;
	float coverage;
	if (mark.x < .78) {
		float w = .06 + .18*UV.y;
		coverage = (1.-smoothstep(w*.24,w+.18,abs(p.x))) * smoothstep(.0,.78,UV.y) * (1.-smoothstep(.84,1.,UV.y));
	} else {
		// Неполное кольцо с разрывами и одиночный блик.
		float radius = length(p);
		float broken = abs(dot(p,normalize(mark.yz-.5+vec2(.001))));
		coverage = (1.-smoothstep(.012,.095,abs(radius-.37))) * smoothstep(.08,.28,broken);
	}
	ALBEDO = pigment;
	ALPHA = coverage * mark.w;
}
