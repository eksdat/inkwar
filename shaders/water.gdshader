shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Mar em volta da arena, com ondas simples.

uniform vec3 deep : source_color = vec3(0.03, 0.24, 0.32);
uniform vec3 shallow : source_color = vec3(0.08, 0.42, 0.48);
uniform vec3 foam : source_color = vec3(0.86, 0.95, 0.97);
varying float h;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = w.x * 0.16 + TIME * 1.1;
	float b = w.z * 0.19 + TIME * 0.85;
	h = sin(a) * 0.22 + cos(b) * 0.18;
	VERTEX.y += h;
	NORMAL = normalize(vec3(-cos(a) * 0.22 * 0.16, 1.0, sin(b) * 0.18 * 0.19));
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 c = mix(deep, shallow, clamp(h * 1.6 + 0.5, 0.0, 1.0));
	c = mix(c, foam, smoothstep(0.32, 0.4, h) * 0.5);
	ALBEDO = mix(c, vec3(0.55, 0.72, 0.8), fres * 0.25);
	ROUGHNESS = 0.06;
	SPECULAR = 0.75;
}
