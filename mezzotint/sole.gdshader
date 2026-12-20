shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 left_foot;
uniform vec4 right_foot;
uniform vec2 pressure;
uniform float span=1.;
varying vec2 world_xz;
void vertex(){world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
float sole(vec4 foot){
	vec2 along=foot.zw-foot.xy;
	float u=clamp(dot(world_xz-foot.xy,along)/max(.00001,dot(along,along)),0.,1.);
	float d=length(world_xz-mix(foot.xy,foot.zw,u))/span;
	return .50*(1.-smoothstep(.007,.091,d))+.36*(1.-smoothstep(.01,.197,d));
}
void fragment(){
	float a=sole(left_foot)*pressure.x;
	float b=sole(right_foot)*pressure.y;
	ALBEDO=vec3(.006,.003,.002);
	ALPHA=1.-(1.-a)*(1.-b);
}
