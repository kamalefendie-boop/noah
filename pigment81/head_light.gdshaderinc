// Вершина головы в позе привязки. Кожа и ткань сохраняют цвет,
// у стали остаётся узкий подвижный отблеск. Дополнительных карт нет.
varying vec2 head_light;
vec3 head_tone(vec3 dye,vec3 p,float skull_y,vec3 tone,vec3 broad,
		float hair,float steel,float scalp,out vec2 reflectance){
	float top=smoothstep(.058,.148,p.y-skull_y)*(1.-smoothstep(.128,.225,abs(p.x)));
	float crest=smoothstep(.80,1.30,(paper_value(tone)+.003)/(paper_value(broad)+.003));
	float rim=mix(.50,.14+.26*crest,hair);
	rim=mix(rim,.84,steel);
	reflectance=mix(vec2(1.),vec2(rim,1.-.52*steel),top);
	// Плавное сжатие только светлых тонов на верхней части головы.
	float peak=max(dye.r,max(dye.g,dye.b));
	float excess=max(0.,peak-.088);
	float compression=mix(1.95,3.8,scalp)*(1.-.51*steel);
	float pigment_loss=.20*hair*smoothstep(.014,.064,paper_value(broad));
	float rain = weather_drape.z;
	dye *= 1.-rain*(.065+.11*hair)*(1.-.80*steel);
	reflectance.y *= 1.+rain*(.24+.41*steel);
	return dye*(1.-top*pigment_loss)/(1.+top*compression*excess);
}
