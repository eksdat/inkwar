shader_type spatial;
// Tecido das roupas: cor escolhida, trama discreta e faixa na cor do time
// (máscara vermelha em COLOR, gravada no Blender na pose de repouso: 0.5 é a borda da faixa,
// e o corte usa fwidth para sair reto e sem serrilhado).
uniform vec3 base_color : source_color = vec3(0.2, 0.2, 0.25);
uniform vec3 team : source_color = vec3(0.2, 0.47, 0.96);
uniform float weave = 1.0;
uniform float rough = 0.88;
uniform float flash = 0.0;

void fragment() {
	float m = COLOR.r;
	float stripe = clamp((m - 0.5) / max(fwidth(m), 0.0005) + 0.5, 0.0, 1.0);
	vec2 w = UV * vec2(900.0, 900.0);
	float tr = (sin(w.x) * sin(w.y)) * 0.5 + 0.5;
	vec3 c = mix(base_color, team, stripe);
	c *= 1.0 - weave * 0.06 * tr;
	ALBEDO = mix(c, vec3(1.0), flash * 0.45);
	ROUGHNESS = mix(rough, 0.6, stripe);
	SPECULAR = 0.3;
	// leve borda iluminada para separar a silhueta do chão
	RIM = 0.25;
	RIM_TINT = 0.4;
}
