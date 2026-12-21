shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 left_foot;
uniform vec4 right_foot;
uniform vec2 pressure;
uniform float span=1.;
uniform bool down=false;
uniform vec3 pelvis;
uniform vec3 chest;
uniform vec3 head;
uniform vec3 knee_l;
uniform vec3 knee_r;
uniform vec3 heel_l;
uniform vec3 heel_r;
uniform vec3 palm_l;
uniform vec3 palm_r;
uniform vec4 weapon=vec4(0.);
uniform vec4 shield=vec4(0.);
uniform vec3 weapon_load;
uniform vec3 shield_load;
varying vec2 world_xz;
void vertex(){world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}

// xy — проекция на пол, z — доля контакта в этой точке.
float imprint(vec3 a,vec3 b,float radius){
	vec2 axis=b.xy-a.xy;
	float u=clamp(dot(world_xz-a.xy,axis)/max(.00001,dot(axis,axis)),0.,1.);
	vec3 p=mix(a,b,u);
	float d=length(world_xz-p.xy)/radius;
	return p.z*(.52*(1.-smoothstep(.17,1.05,d))+.37*(1.-smoothstep(.20,2.14,d)));
}
float sole(vec4 foot){
	return imprint(vec3(foot.xy,1.),vec3(foot.zw,1.),.118*span);
}
float item_mark(vec4 axis,vec3 loads){
	if(all(equal(axis,vec4(0.)))) return 0.;
	return imprint(vec3(axis.xy,loads.x),vec3(axis.zw,loads.y),loads.z+.033);
}
void fragment(){
	float a=max(sole(left_foot)*pressure.x,sole(right_foot)*pressure.y);
	if(down){
		float body=imprint(pelvis,chest,.29*span);
		body=max(body,imprint(chest,head,.176*span));
		body=max(body,imprint(pelvis,knee_l,.147*span));
		body=max(body,imprint(pelvis,knee_r,.147*span));
		body=max(body,imprint(knee_l,heel_l,.127*span));
		body=max(body,imprint(knee_r,heel_r,.127*span));
		body=max(body,imprint(palm_l,palm_l,.116*span));
		body=max(body,imprint(palm_r,palm_r,.116*span));
		a=max(a,.86*body);
	}
	a=max(a,.88*max(item_mark(weapon,weapon_load),item_mark(shield,shield_load)));
	ALBEDO=vec3(.002,.001,.0006);
	ALPHA=a;
}
