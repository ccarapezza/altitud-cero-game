shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
varying vec3 normal;

float grain(vec3 p) {
	vec3 a = fract(p*.1031);
	a += dot(a,a.zyx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex() {
	point = VERTEX;
	normal = NORMAL;
}

void fragment() {
	vec3 p = point;
	vec3 q = p + .53*sin(p.zxy*1.4+p.yzx*.76)+.12*sin(p*3.3);
	float a = sin(q.x*.86+q.y*.53-q.z*.93)+.66*cos(q.z*1.35+q.y*.45);
	float b = cos(.69*q.x+.42*q.z+q.y)+.48*sin(1.45*q.z-q.x*.53);
	vec3 paint = mix(vec3(.061,.082,.058),vec3(.111,.144,.087),smoothstep(-.22,-.08,b));
	paint = mix(paint,vec3(.314,.243,.154),smoothstep(.48,.59,a));
	float belly = 1.-smoothstep(-1.44,-1.36,p.y+.095*sin(2.*p.x));
	float bottom = (1.-smoothstep(-.54,-.4,normal.y))*step(2.6,abs(p.z));
	paint = mix(paint,vec3(.38,.39,.36),max(belly,bottom)*.84);
	// Franja de identificación y escarapelas en las alas.
	if (abs(p.z)>15. && p.y>1.4) {
		float r = length(vec2(p.x-.4,abs(p.z)-16.14));
		if (r<.71) {paint = r>.24 && r<.48 ? vec3(.87) : vec3(.13,.4,.61);}
		if (abs(abs(p.z)-18.74)<.73) {paint=vec3(.78,.48,.053);}
	}
	// Juntas en las chapas y manchas de escape en el intradós.
	vec3 uv = vec3(p.x/.91, p.y/.96, p.z/.88);
	vec3 width = max(fwidth(uv),vec3(.001));
	vec3 seam = 1.-smoothstep(vec3(0.),width*.8+.006,abs(fract(uv)-.5));
	vec3 panel = seam*(1.-abs(normal))*(1.-smoothstep(vec3(.01),vec3(.08),width));
	float exhaust = min(abs(abs(p.z)-4.46),abs(abs(p.z)-10.08));
	float soot = (1.-smoothstep(.04,.79,exhaust))*step(p.x,-.42)*bottom;
	float detail = (grain(floor(p*24.))-.5)*(1.-smoothstep(.01,.13,length(width)));
	ALBEDO = paint*(1.-dot(panel,vec3(.19))-.7*soot+.104*detail);
	ROUGHNESS = .57+.1*detail;
	METALLIC = .18;
}
