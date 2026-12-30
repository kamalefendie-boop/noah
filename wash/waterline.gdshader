shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://wash/spill.gdshaderinc"
uniform vec2 source;
uniform vec4 contact; // Опора, материал, секунды, ночь.
uniform vec2 foot;
uniform sampler2D basin : filter_linear, repeat_disable;
uniform vec2 land_size = vec2(1.);
uniform float margin;
uniform mat4 local_spill;
uniform float width = 1.;
uniform float front;
uniform sampler2D stamp : filter_linear_mipmap, repeat_disable;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 world;
varying vec2 delta;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	delta=world.xz-MODEL_MATRIX[3].xz;
}

float extent(int kind){
	if(kind==0) return smoothstep(-.019,.046,texture(basin,world.xz/land_size).r-margin);
	if(kind==1){
		vec2 edge=oil_shape(world.xz,(world.xz-source)/spacing);
		return smoothstep(-.01,.045,edge.x);
	}
	vec2 loc=(local_spill*vec4(world,1.)).xz;
	if(kind==2) return 1.-smoothstep(.72,.99,length(loc/vec2(.46,.36)));
	vec2 q=loc/width;
	float mask=texture(stamp,q+.5).a;
	if(kind==3) mask*=1.-smoothstep(front-.036,front,length(q));
	return mask;
}

void fragment(){
	int kind=int(contact.y+.5);
	float clip=extent(kind);
	// Отражение в сторону нижнего края экрана, вдоль реальной оси камеры.
	vec2 screen=vec2(dot(delta,INV_VIEW_MATRIX[0].xz),dot(delta,normalize(INV_VIEW_MATRIX[2].xz)));
	float t=contact.z + 1.4*world.x - world.z;
	float row=screen.y*114.+1.7*sin(screen.x*29.+t);
	float ripple=sin(row-1.55*t)+.36*sin(1.48*row+.49*t);
	float fall=1.-smoothstep(.13,.57,screen.y);
	float glint=smoothstep(.59,1.32,ripple)*(.5+.5*cos(screen.y*45.-t));
	vec2 pivot=vec2(dot(delta,vec2(foot.y,-foot.x)),dot(delta,foot));
	float r=length(pivot/vec2(.087,.151))+.055*ripple;
	float shadow=1.-smoothstep(.77,1.64,r);
	float aa=max(.044,.68*fwidth(r));
	float lip=(1.-smoothstep(.037,.113+aa,abs(r-1.08)))*smoothstep(-.26,.79,ripple+.66*sin(screen.x*32.+.37*t));
	float leading=smoothstep(-.065,.105,screen.y+.046*sin(screen.x*37.+.53*t));
	lip*=.24+.76*leading;
	float wave=(1.-smoothstep(.08,.16+aa,abs(r-1.39-.07*sin(t))))*glint;
	vec3 tint=mix(vec3(.60,.68,.67),vec3(.18,.265,.35),contact.w);
	if(kind==1) tint=mix(vec3(.67,.46,.26),vec3(.33,.35,.395),contact.w);
	if(kind==2) tint=vec3(.96,.59,.225)*(1.-.64*contact.w);
	if(kind==3) tint=vec3(.45,.091,.037)*(1.-.66*contact.w);
	vec3 ink=vec3(.006,.006,.009);
	float shade=(kind==2 ? .83 : .63)*shadow;
	vec3 color=ink;
	// В ортографической проекции высота отражённого фрагмента берётся из буфера глубины.
	// Игнорируем землю за персонажем и близкие к камере декорации.
	if(kind<=1 && screen.y>.004 && screen.y<.57 && abs(screen.x)<.22){
		vec2 uv=SCREEN_UV+vec2(.008*ripple*PROJECTION_MATRIX[0][0],
			-screen.y*length(INV_VIEW_MATRIX[1].xz)*abs(PROJECTION_MATRIX[1][1]));
		float z=textureLod(depth_map,uv,0.).r;
		float h=(z-FRAGCOORD.z)*abs(INV_PROJECTION_MATRIX[2].z)*INV_VIEW_MATRIX[2].y
			+2.*screen.y*length(INV_VIEW_MATRIX[1].xz)*INV_VIEW_MATRIX[1].y;
		float leg=smoothstep(.018,.092,h)*(1.-smoothstep(.86,1.21,h));
		vec3 reflection=textureLod(scene,uv,0.).rgb;
		float mirror=leg*fall*(1.-smoothstep(.115,.22,abs(screen.x)));
		color=mix(ink,reflection*.51+tint*(.016+.119*glint),mirror);
		shade=max(shade,mirror*.89);
	}
	// Короткие каустики у края подошвы, с пропусками как в штрихах гравюры.
	float broken=smoothstep(.07,.93,sin(42.*screen.x+t*.74)+.56*sin(38.*screen.y-1.29*t));
	float wake=(1.-smoothstep(.011,.031,abs(length(screen*vec2(.87,1.))-.153-.013*ripple)))*broken;
	float edge=max(.80*lip,.51*wave);
	if(kind>=1) edge=max(.97*lip,.67*wave);
	if(kind!=3) edge=max(edge,wake*(kind==1 ? .67 : .49));
	ALBEDO=mix(color,tint,edge);
	ALPHA=clip*contact.x*max(shade,edge);
}
