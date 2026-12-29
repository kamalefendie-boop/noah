// Два края одного оттиска. Рисунок не зависит от времени и не «кипит» при паузе.
float fibre_hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float fibre_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(fibre_hash(i),fibre_hash(i+vec2(1.,0.)),f.x),
		mix(fibre_hash(i+vec2(0.,1.)),fibre_hash(i+vec2(1.)),f.x),f.y);
}

float ink_edge(vec2 uv, float dark) {
	if (dark <= .0 || dark >= 1.) { return dark; }
	vec2 p = (uv-.5)*vec2(1.18,1.42);
	float radius = length(p);
	float stain = fibre_noise(6.*p) + .45*fibre_noise(17.*p) + .19*fibre_noise(52.*p)
		+ .10*fibre_noise(p*vec2(115.,310.));
	float line = radius + (stain-.87)*.185 + dark*1.29 - 1.09;
	float veil = smoothstep(-.19,.14,line);
	float lip = smoothstep(-.047,.012,line);
	float core = smoothstep(.014,.043,line);
	return mix(dark, .35*veil+.45*lip+.20*core, .87);
}
