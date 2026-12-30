shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform float wet;
uniform float phase;
varying vec2 offset;
varying float warmth;
void vertex(){
	// Мягкое рассеяние от каждого горячего скола. Источник находится внутри угля.
	float heat=INSTANCE_CUSTOM.x+.072*sin(3.8*phase+51.*INSTANCE_CUSTOM.y);
	warmth=smoothstep(.34,1.05,heat)*pow(1.-wet*INSTANCE_CUSTOM.w*.77,2.);
	float r=length(MODELVIEW_MATRIX[0].xyz)*1.52;
	vec3 p=(mat3(MODELVIEW_MATRIX)*VERTEX)/max(.00001,length(mat3(MODELVIEW_MATRIX)*VERTEX));
	offset=p.xy;
	POSITION=PROJECTION_MATRIX*(MODELVIEW_MATRIX[3]+vec4(p*vec3(r,r,r*.36),0.));
}
void fragment(){
	float d=dot(offset,offset);
	ALBEDO=vec3(1.13,.145,.014);
	ALPHA=(.096*exp(-5.7*d)+.21*exp(-26.*d))*warmth*(1.-smoothstep(.36,.72,d));
}
