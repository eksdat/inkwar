shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Laterais dos blocos do mapa (contêineres, concreto, madeira, grade da base, metal).
// UV = metros ao longo da parede (x) e altura (y); UV2 = posição no atlas de tinta das paredes
// (negativo = lateral que não pinta). A tinta usa o mesmo código de um byte por ponto do chão.

uniform sampler2D paint_tex : filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 atlas_px = vec2(2048.0, 1024.0);
uniform vec3 team_a : source_color = vec3(0.2, 0.47, 0.96);
uniform vec3 team_b : source_color = vec3(0.85, 0.18, 0.23);
uniform vec3 team_c : source_color = vec3(0.59, 0.87, 0.24);
uniform int kind = 0;
uniform vec3 base_color : source_color = vec3(0.6, 0.55, 0.5);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 tcol(int t) {
	return t == 1 ? team_a : (t == 2 ? team_b : team_c);
}

vec4 fetch_ink(ivec2 c) {
	c = clamp(c, ivec2(0), ivec2(atlas_px) - 1);
	int t = int(texelFetch(paint_tex, c, 0).r * 255.0 + 0.5);
	if (t == 0) {
		return vec4(0.0);
	}
	return vec4(tcol(t), 1.0);
}

vec4 ink_at(vec2 uv) {
	vec2 f = uv * atlas_px - 0.5;
	ivec2 i = ivec2(floor(f));
	vec2 w = fract(f);
	return mix(mix(fetch_ink(i), fetch_ink(i + ivec2(1, 0)), w.x), mix(fetch_ink(i + ivec2(0, 1)), fetch_ink(i + ivec2(1, 1)), w.x), w.y);
}

void fragment() {
	vec2 st = UV;
	float nz = texture(noise_tex, st * vec2(0.35, 0.6)).r;
	vec3 base = base_color * COLOR.rgb;
	float rough = 0.85;
	float metal = 0.0;
	if (kind == 0) {
		// contêiner: chapa ondulada vertical, frisos em cima e embaixo, ferrugem nas bordas
		float rib = sin(st.x * 6.2831 / 0.28);
		base *= 0.82 + 0.18 * (rib * 0.5 + 0.5);
		float rail = step(st.y, 0.12) + step(UV.y, 0.0);
		base = mix(base, base * 0.55, clamp(rail, 0.0, 1.0));
		base = mix(base, vec3(0.36, 0.22, 0.14), smoothstep(0.62, 0.9, nz) * 0.35);
		rough = 0.72;
		metal = 0.15;
	} else if (kind == 1) {
		// concreto com manchas de água escorrida
		float streak = texture(noise_tex, vec2(st.x * 0.9, st.y * 0.08)).r;
		base *= 0.86 + 0.18 * nz - 0.1 * smoothstep(0.55, 0.85, streak);
	} else if (kind == 2) {
		// madeira: tábuas horizontais de 0,25 m
		float row = floor(st.y / 0.25);
		float seam = 1.0 - smoothstep(0.0, 0.03, fract(st.y / 0.25));
		float grain = texture(noise_tex, vec2(st.x * 0.12, (st.y + row * 3.1) * 1.5)).r;
		base *= (0.82 + 0.3 * grain) * (0.94 + 0.12 * fract(sin(row * 12.9898) * 43758.5453));
		base = mix(base, base * 0.45, seam);
	} else if (kind == 3) {
		// grade da base: não pinta e não dá para escalar
		vec2 g = fract(st / 0.12);
		float bar = max(step(g.x, 0.18), step(g.y, 0.18));
		base = mix(vec3(0.14, 0.15, 0.17), vec3(0.42, 0.44, 0.48), bar);
		rough = 0.5;
		metal = 0.6;
	} else if (kind == 5) {
		// cerca viva: folhagem em tufos, mais escura embaixo
		float leaf = texture(noise_tex, st * vec2(2.3, 2.3)).r * 0.55 + texture(noise_tex, st * 6.1).r * 0.45;
		base *= (0.62 + 0.62 * leaf) * mix(0.75, 1.05, smoothstep(0.0, 1.2, st.y));
		rough = 0.95;
	} else if (kind == 6) {
		// pedra: blocos de granito de 0,6 x 0,3 m em fiadas desencontradas
		float row = floor(st.y / 0.3);
		float col2 = floor(st.x / 0.6 + row * 0.5);
		vec2 f = vec2(fract(st.x / 0.6 + row * 0.5), fract(st.y / 0.3));
		float h = fract(sin(dot(vec2(row, col2), vec2(12.9898, 78.233))) * 43758.5453);
		float joint = max(1.0 - smoothstep(0.0, 0.03, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.06, min(f.y, 1.0 - f.y)));
		base *= (0.84 + 0.22 * h) * (0.9 + 0.2 * nz);
		base = mix(base, base * 0.55, joint);
		rough = 0.9;
	} else {
		base *= 0.85 + 0.2 * nz;
		rough = 0.55;
		metal = 0.5;
	}
	// sombra de contato junto ao chão
	base *= mix(0.62, 1.0, smoothstep(0.0, 0.45, st.y));
	float a = 0.0;
	vec3 ink = vec3(0.0);
	if (UV2.x >= 0.0) {
		// borda orgânica: desloca a leitura em menos de um ponto do atlas, com ruído,
		// para a borda da tinta não mostrar os degraus da grade
		vec2 wj = vec2(texture(noise_tex, st * 2.7).r, texture(noise_tex, st * 2.7 + vec2(0.37, 0.71)).r) - 0.5;
		vec4 pc = ink_at(UV2 + wj * (1.7 / atlas_px));
		a = smoothstep(0.32, 0.58, pc.a);
		ink = (pc.rgb / max(pc.a, 0.001)) * (0.94 + 0.08 * nz);
	}
	ALBEDO = mix(base, ink, a);
	ROUGHNESS = mix(rough, 0.42, a);
	METALLIC = mix(metal, 0.0, a);
	SPECULAR = mix(0.3, 0.36, a);
}
