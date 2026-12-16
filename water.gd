class_name Water
extends RefCounted
## Волны: одна и та же формула считается в физике (GDScript) и в шейдере (GPU).

static var time: float = 0.0
static var level: float = 0.0
static var simple: bool = true

const SIMPLE_CODE := """
shader_type spatial;
render_mode cull_back, unshaded;
uniform float time = 0.0;
uniform float level = 0.0;
uniform vec4 deep_color : source_color = vec4(0.0, 0.32, 0.62, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.1, 0.68, 0.78, 1.0);
varying float hgt;
float wave(vec2 p) {
	return 0.22 * sin(p.x * 0.35 + time * 1.1) * cos(p.y * 0.27 + time * 0.9)
		+ 0.10 * sin((p.x + p.y) * 0.8 + time * 1.9);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = wave(w.xz);
	VERTEX.y += level + hgt;
}
void fragment() {
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, clamp(hgt * 2.5 + 0.5, 0.0, 1.0));
	ALPHA = 0.999;
}
"""

const SHADER_CODE := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform float time = 0.0;
uniform float level = 0.0;
uniform vec4 deep_color : source_color = vec4(0.0, 0.32, 0.62, 0.9);
uniform vec4 shallow_color : source_color = vec4(0.1, 0.68, 0.78, 0.8);
uniform vec4 foam_color : source_color = vec4(0.9, 0.97, 1.0, 1.0);

varying vec3 wpos;

float wave(vec2 p) {
	return 0.22 * sin(p.x * 0.35 + time * 1.1) * cos(p.y * 0.27 + time * 0.9)
		+ 0.10 * sin((p.x + p.y) * 0.8 + time * 1.9);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	VERTEX.y += level + wave(w.xz);
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.15;
	float hx = wave(p + vec2(e, 0.0)) - wave(p - vec2(e, 0.0));
	float hz = wave(p + vec2(0.0, e)) - wave(p - vec2(0.0, e));
	vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 3.0);
	float crest = smoothstep(0.22, 0.38, wave(p) + 0.08 * sin(p.x * 2.1 + p.y * 1.7 + time * 3.0));
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, fres);
	col = mix(col, foam_color.rgb, crest * 0.55);
	ALBEDO = col;
	ALPHA = mix(deep_color.a, shallow_color.a, fres);
	ROUGHNESS = 0.18;
	METALLIC = 0.1;
	SPECULAR = 0.7;
}
"""


static func height(x: float, z: float) -> float:
	var t: float = time
	return level + 0.22 * sin(x * 0.35 + t * 1.1) * cos(z * 0.27 + t * 0.9) + 0.10 * sin((x + z) * 0.8 + t * 1.9)


static func make_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	mi.mesh = pm
	mi.name = "Water"
	set_quality(mi, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 5.0
	return mi


static func set_quality(mi: MeshInstance3D, q: int) -> void:
	simple = q == 0
	var pm: PlaneMesh = mi.mesh as PlaneMesh
	var size: float = 200.0 if q == 0 else 280.0
	var sub: int = 60 if q == 0 else 110
	pm.size = Vector2(size, size)
	pm.subdivide_width = sub
	pm.subdivide_depth = sub
	mi.set_meta("cell", size / float(sub))
	var sh := Shader.new()
	sh.code = SIMPLE_CODE if simple else SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m


static func update_mesh(mi: MeshInstance3D, focus: Vector3) -> void:
	# Плоскость едет за камерой с шагом, кратным размеру клетки (280/110)
	var cell: float = mi.get_meta("cell", 2.5)
	mi.position = Vector3(snappedf(focus.x, cell), 0.0, snappedf(focus.z, cell))
	var m: ShaderMaterial = mi.material_override as ShaderMaterial
	m.set_shader_parameter("time", time)
	m.set_shader_parameter("level", level)
