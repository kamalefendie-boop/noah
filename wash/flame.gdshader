shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fire_ink : source_color, filter_linear_mipmap, repeat_disable;
uniform float frame;
uniform float frames;
uniform float size;
uniform bool mirror;
uniform vec4 flow;
uniform vec4 squall;
uniform bool smoke;
uniform float burn = 1.;
uniform vec4 tint : source_color = vec4(1.);
uniform float seed;
varying float lift;
varying float variation;
varying vec3 local_pos;


vec2 wind(float age){
	float amount = .139+.056*sin(age*1.83)+.039*sin(age*3.48);
	return mix(vec2(-amount,amount*.79),squall.xy*(.33+amount),smoothstep(.0,.2,length(squall.xy)));
}

void vertex(){
	if(smoke){
		float h = .849-UV.y;
		float x = (UV.x-.5)*.81;
		vec2 drift = wind(flow.y-1.6*h)*h*(.41+1.23*h);
		vec3 offset = transpose(mat3(MODEL_MATRIX))*vec3(drift.x,0.,drift.y);
		VERTEX = (vec3(x+.034*h*sin(h*5.-flow.y),h*mix(.76,.99,burn),-.19*x*x)+offset)*size;
	} else {
		// Вершины окружностей поднимаются вдоль изогнутой оси в мировых координатах.
		float k = COLOR.r*16.;
		float h = UV.y;
		float t = flow.x*(.97+.16*sin(k*2.7))+k*12.23;
		float a = UV.x*6.2831853;
		float u = t*1.87-7.9*h;
		float puff = .5+.26*sin(t*1.48-1.92*h)+.24*sin(t*.71+.56*k);
		float height = mix(.14,1.,burn)*UV2.y*(.53+.45*puff+.27*flow.z);
		float r = UV2.x*(.52+.28*puff);
		float tongue = .82+.231*sin(u)+.102*sin(2.17*u+k);
		float core = smoothstep(.0,.24,h);
		float profile = (1.-pow(h,1.42))*(.76+.36*core)*tongue;
		vec2 center = VERTEX.xz;
		float angle = a+.47*sin(u*.58)+.63*h;
		vec2 normal = vec2(cos(angle),sin(angle));
		float groove = 1.+.22*sin(3.*a+u*.44)+.14*sin(5.*a-u*.52);
		vec2 section = r*profile*groove*normal;
		section.y *= .83;
		vec2 move = vec2(sin(u),cos(u*.83+2.*k))*.115+vec2(.047*sin(u*1.68),.049*cos(u*1.39));
		vec2 axis = center*(1.-.27*h*h)+height*h*(move*.78+wind(flow.y-.52*h)*h);
		VERTEX = vec3(axis.x+section.x,VERTEX.y+h*height,axis.y+section.y);
		lift = puff;
		variation = k;
		local_pos = VERTEX;
	}
}

float stamp(vec2 uv, float f){
	vec2 q = clamp(uv,vec2(.012),vec2(.988));
	return texture(atlas,vec2((f+q.x)/frames,q.y)).a;
}

// Маленький оторвавшийся мазок из первого кадра огня.
// Два редких уголька уносит тем же потоком, что дым.
float ember(vec2 at, float index){
	float tick = flow.y*(.63+.154*index)+index*.54+seed;
	float f = fract(tick);
	float hash = fract(sin(floor(tick)*39.17+seed)*431.24);
	float x = (hash-.5)*.255+.021*sin(f*9.+index*3.)+.04*f;
	float y = .816-f*(.58+.21*hash);
	vec2 p = at-vec2(.5+x,y);
	p.x += p.y*(.14+.26*cos(f*9.+index*3.));
	p *= vec2(2.14,1.37+f);
	float shape = texture(fire_ink,(vec2(.46,.29)+clamp(p,vec2(-.03),vec2(.03)))/vec2(float(textureSize(fire_ink,0).x)/float(textureSize(fire_ink,0).y),1.)).a;
	return (.63+.37*shape)*(1.-smoothstep(.005,.022,length(p)))*smoothstep(.05,.19,f)*(1.-smoothstep(.44,.8,f));
}

void fragment(){
	if(smoke){
		vec2 uv = vec2(mirror ? 1.-UV.x : UV.x,UV.y);
		float a = floor(frame);
		float b = mod(a+1.,frames);
		float haze = mix(stamp(uv,a),stamp(uv,b),smoothstep(.12,.95,fract(frame)));
		float ash = haze*tint.a*smoothstep(.10,.39,uv.y)*(1.-smoothstep(.66,.87,uv.y));
		ash *= 1.38*smoothstep(.0,.13,min(uv.x,1.-uv.x));
		float coal = burn*max(ember(UV,0.),ember(UV,1.));
		ash *= 1.+.59*(1.-burn);
		ALBEDO = mix(mix(vec3(.34,.38,.39),tint.rgb,burn),vec3(1.46,.47,.049)*flow.w,smoothstep(.012,.29,coal));
		ALPHA = max(ash,coal*.94);
	} else {
		// Интенсивность зависит от толщины языка и высоты, мазки взяты из исходной туши.
		vec3 n = normalize(cross(dFdx(local_pos),dFdy(local_pos)));
		float face = abs(dot(n,INV_VIEW_MATRIX[2].xyz));
		float h = UV.y;
		float a = UV.x*6.2831853;
		float wave = variation*1.71+flow.x*1.64-h*8.;
		float strokes = sin(3.*a+1.34*sin(wave)+.67*sin(wave*1.76));
		float scratch = sin(12.*a+.9*sin(wave*1.2)+2.*sin(h*8.));
		float frames_ink = float(textureSize(fire_ink,0).x)/float(textureSize(fire_ink,0).y);
		vec2 p = vec2(.5+.214*sin(a+sin(wave)*.36),.823-.6*h);
		p.x = (p.x+mod(floor(flow.y*9.+variation),frames_ink))/frames_ink;
		float grain = texture(fire_ink,p).a;
		// Светлая сердцевина и расходящиеся тёмные кончики читаются сверху.
		float hot = clamp(.66-h*.95+.28*face+.134*strokes+.079*grain+.032*scratch,0.,1.);
		vec3 color = mix(vec3(.39,.026,.002),vec3(.992,.143,.009),smoothstep(.06,.385,hot));
		color = mix(color,vec3(1.,.472,.064),smoothstep(.4,.55,hot));
		color = mix(color,vec3(1.,.831,.349),smoothstep(.61,.832,hot));
		color.gb *= mix(vec2(1.),vec2(1.03,.78),smoothstep(1.,1.62,flow.w));
		float fringe = smoothstep(.015,.42,face+.08*strokes);
		float fade = (1.-smoothstep(.76,1.,h+.046*strokes))*(.51+.50*lift);
		float split = smoothstep(.005,.285,.06+grain*.29+strokes*.18+.24*face-.23*h);
		float blend = smoothstep(.018,.19,h)*(.33+.67*fringe)*(.23+.77*split);
		ALBEDO = color*flow.w*(.68+.32*fringe);
		ALPHA = smoothstep(.0,.4,burn)*fade*blend*(FRONT_FACING ? .96 : .32);
	}
}
