// Точки контакта в мировых координатах XZ. Один и тот же след лежащего
// тела виден в траве, папоротниках и на нижних ветвях.
uniform float fall_pressure = 0.;
uniform vec2 fall_base;
uniform vec2 fall_hips;
uniform vec2 fall_head;
uniform int body_count = 0;
uniform vec4 body_axes[16];
uniform vec4 body_tips[16];
uniform int impact_count = 0;
uniform vec4 impact_points[4]; // центр, радиус, амплитуда
uniform vec2 impact_dirs[4];

vec2 segment_offset(vec2 pos, vec2 a, vec2 b) {
	vec2 axis = b-a;
	float along = clamp(dot(pos-a,axis)/max(.0001,dot(axis,axis)),0.,1.);
	return pos-a-along*axis;
}

vec3 body_bend(vec2 pos, vec2 base, vec2 hips, vec2 head, float weight, vec2 radii) {
	vec2 lower = segment_offset(pos,base,hips);
	vec2 upper = segment_offset(pos,hips,head);
	vec2 v = dot(lower,lower)<dot(upper,upper) ? lower : upper;
	return vec3(v,weight*(1.-smoothstep(radii.x,radii.y,length(v))));
}

vec3 fallen_bend(vec2 pos, vec2 radii) {
	vec3 best = vec3(0.);
	if (fall_pressure>0.) {
		best = body_bend(pos,fall_base,fall_hips,fall_head,fall_pressure,radii);
	}
	for (int i=0; i<body_count; i++) {
		vec4 axis = body_axes[i];
		vec4 tip = body_tips[i];
		if (any(greaterThan(abs(pos-axis.zw),vec2(2.+radii.y)))) { continue; }
		vec3 contact = body_bend(pos,axis.xy,axis.zw,tip.xy,tip.z,radii);
		if (contact.z>best.z) { best = contact; }
	}
	return best;
}

vec2 impact_bend(vec2 pos) {
	vec2 push = vec2(0.);
	for (int i=0; i<impact_count; i++) {
		vec4 hit = impact_points[i];
		vec2 d = pos-hit.xy;
		float r = length(d);
		float strength = hit.w*(1.-smoothstep(.08,hit.z,r));
		push += strength*(d/max(.16,r)+impact_dirs[i]*.75);
	}
	return push/max(1.,length(push));
}
