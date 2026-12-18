shader_type spatial;
uniform sampler2D surface : repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec3 grain = texture(surface,p*.35).rgb;
	vec3 wear = texture(surface,p/17.).rgb;
	vec2 tile = abs(fract((p-1.5)/4.5)-.5);
	float line = 1.-smoothstep(.493,.499,max(tile.x,tile.y));
	float tone = .62+.46*wear.g+.27*grain.b;
	vec3 base = vec3(.196,.206,.196)*tone;
	vec2 strip = abs(vec2(abs(p.y+4.5)-4.5,abs(p.y+4.5)-9.));
	float marks = 1.-smoothstep(.083,.095,min(strip.x,strip.y));
	marks = max(marks,(1.-smoothstep(.06,.074,abs(p.x-5.88)))*step(abs(p.y+4.5),9.));
	base = mix(base,vec3(.85,.448,.052),marks*smoothstep(.1,.65,grain.r+.11*wear.b));
	float shadow = length(p/vec2(5.,1.68));
	shadow = min(shadow,length((p+vec2(4.,9.))/vec2(5.,1.68)));
	base *= .49+.51*smoothstep(.09,1.26,shadow);
	ALBEDO = base * (.42+.58*line);
	ROUGHNESS = .38+.18*wear.b+.107*grain.r+.21*smoothstep(11.,34.,p.x);
	SPECULAR = .35;
	NORMAL_MAP = vec3(.5+(grain.rg-.5)*.16,1.);
}
