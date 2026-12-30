shader_type spatial;
render_mode cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
uniform sampler2D impression : filter_linear_mipmap,repeat_disable;
uniform vec3 deep : source_color = vec3(.1294,.0588,.071);
uniform vec3 red : source_color = vec3(.53,.054,.072);
uniform vec3 glint : source_color = vec3(.785,.144,.103);
uniform float fan=1.;
uniform float size=.77;
uniform vec3 dir_world=vec3(1.,0.,0.);
uniform vec3 stroke=vec3(0.);
uniform vec4 tint=vec4(1.);
uniform float frame=0.;
uniform float near_limit=1.5;
void vertex(){
	vec2 v=VERTEX.xy+vec2(.5-110./512.,232./512.-.5);
	vec3 p=MODELVIEW_MATRIX[3].xyz;
	vec2 d=(VIEW_MATRIX*vec4(dir_world,0.)).xy;
	d=length(d)>.01 ? normalize(d) : vec2(1.,0.);
	vec2 s=(VIEW_MATRIX*vec4(stroke,0.)).xy;
	// Чем ближе к краю взмаха, тем меньше влияние бокового хода лезвия.
	d=normalize(d+.37*s);
	if (fan < .7) d = -d;
	vec2 up=vec2(-d.y,d.x)*(d.x<0.?-1.:1.);
	float t=min(1.,frame/7.);
	v.y *= fan;
	v.x *= mix(1.09,.94,clamp(fan-.45,0.,1.));
	vec2 local=mat2(d,up)*v;
	// Гравитация остаётся вертикальной при любом повороте камеры.
	local+=(up-vec2(0.,1.))*.28*t*t;
	local*=size*(1.37/.77)*clamp(-p.z/near_limit,.2,1.);
	p.z+=min(.29,max(0.,-p.z-.28));
	VERTEX=p+vec3(local,0.);
	NORMAL=vec3(0.,0.,1.);
}
void fragment(){
	vec4 print_color=texture(impression,vec2((clamp(UV.x,.013,.987)+floor(frame))/8.,UV.y));
	float k=print_color.r;
	ALBEDO=mix(mix(deep,red,smoothstep(.04,.51,k)),glint,smoothstep(.56,.975,k));
	ROUGHNESS=.79;
	SPECULAR=0.;
	ALPHA=print_color.a*tint.a;
}
void light(){
	float soft=.54+.46*max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT+=ALBEDO*ATTENUATION*soft*LIGHT_COLOR/PI;
}
