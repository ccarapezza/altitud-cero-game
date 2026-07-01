class_name Ocean
extends MeshInstance3D
## Mar estilizado: plano grande con shader de olas por normal procedural + glints del sol.
## Sin geometría de olas (barato); las normales hacen que el sol genere brillos en movimiento.

const SIZE := 8000.0

const SHADER := """
shader_type spatial;
varying vec3 wpos;
uniform vec3 deep : source_color = vec3(0.015,0.05,0.10);
uniform vec3 shallow : source_color = vec3(0.07,0.21,0.29);
uniform vec3 foam_col : source_color = vec3(0.75,0.88,0.96);
float wave(vec2 p){
	float v = 0.0;
	v += sin(p.x*0.060 + TIME*0.9)*0.50;
	v += sin(p.y*0.050 - TIME*0.7)*0.50;
	v += sin((p.x+p.y)*0.035 + TIME*1.3)*0.35;
	v += sin((p.x-p.y)*0.085 - TIME*1.6)*0.22;
	return v;
}
void vertex(){ wpos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
	vec2 p = wpos.xz;
	float e = 1.6;
	float hC = wave(p);
	float hX = wave(p + vec2(e,0.0));
	float hZ = wave(p + vec2(0.0,e));
	vec3 n = normalize(vec3((hC-hX)*1.5, e, (hC-hZ)*1.5));
	NORMAL = (VIEW_MATRIX * vec4(n,0.0)).xyz;
	float crest = smoothstep(-0.3, 1.3, hC);
	vec3 col = mix(deep, shallow, crest);
	float foam = smoothstep(0.90, 1.0, crest);
	col = mix(col, foam_col, foam*0.5);
	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.5, crest);
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
"""


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	mesh = plane
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material_override = mat
