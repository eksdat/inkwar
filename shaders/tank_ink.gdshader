shader_type spatial;
// Tinta dentro do tanque das costas: a altura (UV.y de 0 a 1) acima do nível não é desenhada.
uniform vec3 team : source_color = vec3(0.2, 0.47, 0.96);
uniform float level = 1.0;
uniform float wobble = 0.0;
uniform float glow = 0.25;

void fragment() {
	float wave = sin(UV.x * 40.0 + TIME * 6.0) * 0.015 * wobble;
	if (UV.y > level + wave) {
		discard;
	}
	float top = smoothstep(level - 0.06, level, UV.y);
	ALBEDO = team * (0.85 + 0.25 * top);
	EMISSION = team * glow;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
}
