shader_type spatial;
render_mode cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
uniform sampler2D impression : filter_linear_mipmap,repeat_disable;
uniform int kind=0;
uniform float size=1.;
uniform vec3 dir_world=vec3(1.,0.,0.);
uniform vec4 tint=vec4(1.);
uniform float frame=0.;
uniform float near_limit=1.5;
void vertex(){
	vec3 p=MODELVIEW_MATRIX[3].xyz;
	vec2 d=(VIEW_MATRIX*vec4(dir_world,0.)).xy;
	vec2 v=VERTEX.xy;
	// Скол отлетает к атакующему. При смене стороны сохраняем вертикаль.
	v.x*=d.x<0.?-1.:1.;
	v*=size*clamp(-p.z/near_limit,.2,1.);
	p.z+=min(kind==0?.55:.345,max(0.,-p.z-.28));
	VERTEX=p+vec3(v,0.);
	NORMAL=vec3(0.,0.,1.);
}
void fragment(){
	vec4 ink=texture(impression,vec2((clamp(UV.x,.002,.998)+floor(frame))/8.,UV.y));
	vec3 base=vec3(.014,.007,.004);
	vec3 mid=kind==0?vec3(1.,.49,.061):kind==1?vec3(.56,.231,.061):vec3(.51,.32,.161);
	vec3 high=kind==0?vec3(1.,.91,.54):vec3(1.,.76,.39);
	vec3 pigment=mix(mix(base,mid,smoothstep(.04,.51,ink.r)),high,smoothstep(.55,.95,ink.r));
	float self_light=kind==0?.93:kind==1?.09:.38;
	ALBEDO=pigment*(1.-self_light);
	EMISSION=pigment*self_light;
	ROUGHNESS=1.;
	SPECULAR=0.;
	// Не дублируем блик на контакте симметричной звездой из атласа.
	float distance_from_hit = length(UV - vec2(.5));
	float chip = smoothstep(.042,.138,distance_from_hit);
	ALPHA=ink.a*tint.a*chip*(kind==0?.51:.78);
}
void light(){
	DIFFUSE_LIGHT+=ALBEDO*ATTENUATION*(.54+.46*max(dot(NORMAL,LIGHT),0.))*LIGHT_COLOR/PI;
}
