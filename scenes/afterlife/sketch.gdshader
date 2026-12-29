shader_type canvas_item;
uniform float detail = 0.0;
uniform float practice = 0.0;
uniform float strain = 0.0;
uniform float smear_seed = 0.0;
uniform float threat = 0.;
uniform bool warm = false;
uniform bool erased = false;
uniform vec4 cell = vec4(0.);

void fragment(){
	if (cell.z>0.) {
		// Уголь на бумаге. Берём только свой фрагмент, оставляя узкий сухой край.
		vec2 point = UV;
		float grit = fract(sin(dot(floor(point*vec2(253.,171.)),vec2(12.41,36.74)))*1331.8);
		float novice = 1.-smoothstep(0.,1.,practice);
		float rough = .0007 + .0014*novice + .002*strain;
		point.x += rough*sin(point.y*102.+sin(point.y*73.));
		point.y += rough*.62*cos(point.x*137.);
		vec2 edge = min(point,1.-point);
		float dry = smoothstep(.004,.041,min(edge.x,edge.y)+.013*(grit-.5));
		vec2 pos = cell.xy + cell.zw*clamp(point,vec2(.009),vec2(.991));
		float soot = 1.-texture(TEXTURE,pos).r;
		// Первые наброски сделаны плоской стороной угля. С опытом остаются тонкие штрихи.
		vec2 offset = cell.zw*vec2(.006,.009);
		float broad = .5-.25*(texture(TEXTURE,pos+offset).r + texture(TEXTURE,pos-offset).r);
		float stroke = sin(127.*(point.x*.71+point.y)+sin(point.x*36.)*2.+grit*2.9);
		float lump = smoothstep(.25,.73,.5*soot+broad+stroke*.053);
		float depth = smoothstep(.045,.83,soot+(.5-grit)*.059);
		depth = mix(depth,lump,.88*novice);
		float alpha = mix(depth,soot*1.22,.16+.64*practice);
		alpha *= 1.-novice*(.2*grit+.32*smoothstep(.65,.92,stroke));
		vec3 pigment = warm ? vec3(.26,.116,.036) : vec3(.12,.075,.051);
		COLOR = vec4(pigment,clamp(alpha*(1.+strain*.14),0.,1.)*dry);
	} else {
		// Контур по ранним наброскам грубее, дрожь остаётся в самом рисунке.
		vec2 uv = UV;
		uv.x += (.003*(1.-practice)+.004*strain)*sin(uv.y*107.+sin(uv.y*44.));
		uv.y += .003*(1.-practice)*cos(uv.x*87.);
		vec4 pixel = texture(TEXTURE,uv);
		float shade = dot(pixel.rgb, vec3(.30,.59,.11));
		float edge = length(vec2(dFdx(shade),dFdy(shade)));
		// Почти чёрные пигменты исходной гравюры остаются разборчивыми на тёплой бумаге.
		shade = smoothstep(.13,.71,shade);
		float scratch = sin((UV.x*.8+UV.y)*176.+sin(UV.y*37.)*.74);
		float grain = fract(sin(dot(floor(UV*vec2(191.,223.)),vec2(47.63,94.12)))*4327.3);
		float ink = smoothstep(.01,.42,edge)*.39 + (1.-shade)*(.58+.36*detail+scratch*.085);
		vec2 q = (UV-vec2(.5,.46))*vec2(1.94,1.83);
		float fade = 1.-smoothstep(.72,1.08,length(q)+.085*grain+.035*scratch);
		ink *= .84+.16*practice+.32*strain;
		float charcoal = smoothstep(.11,.9,ink + .135*scratch + (grain-.5)*.14);
		ink = mix(ink,charcoal,.39-.21*practice);
		// Чем чаще Ной погибал от знакомой руки, тем чаще он перечёркивает тени на лице.
		float hatch = sin((uv.x-uv.y*.61)*168.+sin(uv.y*49.)+grain*.8);
		// На общем портрете при двух впечатлениях штрихи пересекают лицо по косой.
		float slash = uv.x+.37*uv.y + .045*scratch + .05*grain;
		float side = warm ? smoothstep(.54,.79,slash) : 1.;
		float soot = threat*side;
		// Даже под сажей оставляем край щеки и прерывистые следы угля.
		float drag = uv.y+.32*uv.x + .021*sin(uv.x*15.+smear_seed*6.);
		float cuts = sin(drag*154.+grain*2.)*.11 + sin(drag*54.)*.07;
		float veil = 1.-smoothstep(.23,.68,length((uv-vec2(.52,.42))*vec2(1.48,2.27))+cuts+.06*hatch);
		ink = mix(ink,1.,soot*veil*(.72+.19*scratch));
		ink += soot*smoothstep(.47,.94,hatch)*(.2+.58*(1.-shade));
		if (warm) {
			ink = mix(ink*.71+smoothstep(.09,.39,edge)*.26,ink,side*step(.001,threat));
		}
		if (erased) {
			float a = smear_seed*6.28;
			vec2 center = vec2(.5+.19*cos(a),.49+.18*sin(a));
			vec2 offset = uv-center;
			offset.y += offset.x*sin(a+.5)*.67+.021*sin(uv.x*17.+a);
			float wear = length(offset*vec2(1.9,3.2))+.19*grain+.06*sin(offset.y*89.);
			float rubbed = 1.-smoothstep(.32,.95,wear);
			ink *= .93-rubbed*(.63+.19*grain);
		}
		vec3 pigment = warm ? mix(vec3(.29,.114,.043),vec3(.095,.061,.042),side*step(.001,threat)) : vec3(.13,.078,.046);
		COLOR = vec4(pigment,clamp(ink,0.,1.)*pixel.a*fade);
	}
}
