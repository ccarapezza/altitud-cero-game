shader_type spatial;
render_mode cull_disabled;
instance uniform vec3 end_point;
instance uniform float sway;
varying float along;

void vertex() {
	// La malla cilíndrica arranca en la barquilla. La punta queda
	// tangente al eje de la válvula aun durante el enganche.
	float t = .5-VERTEX.y;
	along = t;
	float wave = sin(3.14159*t);
	vec3 path = end_point*t + vec3(0.,-.93*wave+sway*wave*wave,.26*wave*cos(4.*t+sway));
	vec3 tangent = normalize(end_point+vec3(0.,(-.93+2.*sway*wave)*3.14159*cos(t*3.14159),0.));
	vec3 right = normalize(cross(tangent,vec3(0.,1.,0.)));
	vec3 up = cross(right,tangent);
	VERTEX = path+up*VERTEX.x+right*VERTEX.z;
	NORMAL = up*NORMAL.x+right*NORMAL.z;
}

void fragment() {
	float marker = step(.92,fract(along*9.))*step(.54,along);
	ALBEDO = mix(vec3(.024,.029,.034),vec3(.64,.48,.19),marker);
	ROUGHNESS = .56;
}
