shader_type spatial;
// Cabelo e sobrancelhas: textura cinza do pacote recolorida para a cor escolhida.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.3, 0.2, 0.15);
uniform float tex_mean = 0.56;
uniform float flash = 0.0;

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	ALBEDO = clamp(color * t / tex_mean, 0.0, 1.0);
	ALBEDO = mix(ALBEDO, vec3(1.0), flash * 0.4);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
}
