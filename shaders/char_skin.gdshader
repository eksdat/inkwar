shader_type spatial;
// Pele dos personagens: textura original recolorida para o tom escolhido
// A máscara verde em COLOR marca as bochechas para uma pintura de time; fica desligada
// (face_paint = 0) porque, na cor vermelha, parecia machucado.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 skin : source_color = vec3(0.93, 0.76, 0.64);
uniform vec3 tex_mean : source_color = vec3(0.66, 0.47, 0.34);
uniform vec3 team : source_color = vec3(0.2, 0.47, 0.96);
uniform float flash = 0.0;
uniform float face_paint = 0.0;

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	vec3 base = clamp(skin * t / max(tex_mean, vec3(0.02)), 0.0, 1.0);
	float mark = smoothstep(0.4, 0.6, COLOR.g) * face_paint;
	ALBEDO = mix(base, team, mark);
	ALBEDO = mix(ALBEDO, vec3(1.0), flash * 0.5);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = mix(clamp(texture(rough_tex, UV).r * 1.1, 0.45, 0.95), 0.5, mark);
	SPECULAR = 0.35;
}
