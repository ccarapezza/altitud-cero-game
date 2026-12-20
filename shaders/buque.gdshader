shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
uniform vec4 scar[3];

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec4 n = fract(sin(dot(i, vec2(17.1, 61.7)) + vec4(0.,17.1,61.7,78.8))*4312.);
	return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = vec2(local.x + .41*local.z, local.y + .67*local.z);
	float dirt = grain(p*vec2(2.5,.31));
	float fleck = grain(p*7.);
	float hull = 1.-smoothstep(6.,8.,local.y);
	float rust = smoothstep(.68,1.,dirt*.72+fleck*.28)*hull;
	float seam = abs(fract(local.y*.52)-.5);
	float plate = (1.-smoothstep(.003,.012+fwidth(local.y),seam))*hull*.13;
	vec3 paint = mix(COLOR.rgb,vec3(.19,.062,.022),rust);
	float burn = 0.;
	for(int i=0;i<3;i++){
		float radius = scar[i].w;
		if(radius>0.) {
			float d = distance(local,scar[i].xyz)/radius + .25*(fleck-.5);
			burn = max(burn,1.-smoothstep(.24,1.,d));
		}
	}
	ALBEDO = paint*(.86+.18*dirt+.09*fleck-plate)*(1.-.95*burn);
	METALLIC = .22*(1.-burn);
	ROUGHNESS = clamp(.59+.22*fleck+rust+burn,0.,1.);
}
