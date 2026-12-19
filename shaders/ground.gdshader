shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Chão da arena: piso fosco do estilo do mapa + tinta molhada (textura atualizada pelo PaintLayer).
// Regra da direção de arte: o mundo é fosco e poroso; a tinta é a única coisa molhada e saturada.

// tinta: um byte por ponto (0 = sem tinta, 1 a 3 = time); a filtragem é feita aqui, cor por cor
uniform sampler2D paint_tex : filter_nearest, repeat_disable;
uniform vec3 team_a : source_color = vec3(0.2, 0.47, 0.96);
uniform vec3 team_b : source_color = vec3(0.85, 0.18, 0.23);
uniform vec3 team_c : source_color = vec3(0.59, 0.87, 0.24);
uniform float edge_fade = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float half_size = 20.0;
uniform float paint_px = 2048.0;  // resolução da textura de tinta
uniform int shape = 0;
uniform float radius = 17.0;
uniform float apothem = 16.0;
uniform vec2 lobe0;
uniform vec2 lobe1;
uniform vec2 lobe2;
uniform float lobe_r = 7.5;
uniform vec3 floor_a : source_color = vec3(0.64, 0.62, 0.58);
uniform vec3 floor_b : source_color = vec3(0.58, 0.56, 0.53);
uniform vec3 grout : source_color = vec3(0.42, 0.40, 0.38);
uniform vec3 accent_a : source_color = vec3(0.85, 0.80, 0.70);  // calçadão: pedra clara
uniform vec3 accent_b : source_color = vec3(0.36, 0.35, 0.34);  // calçadão: pedra escura
uniform int style = 0;
uniform bool ring_on = true;  // calçadão em ondas em volta do centro (só no chão da praça)
uniform float ring_r0 = 3.8;  // raio de dentro e de fora da faixa do calçadão
uniform float ring_r1 = 8.6;
uniform bool pattern_on = false;
uniform float ink_relief = 1.8;   // quanto a borda da tinta inclina a normal (sensação de espessura)

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Distância até a borda da arena (negativa fora).
float edge_dist(vec2 p) {
	if (shape == 3) {
		return 10.0;
	}
	if (shape == 0) {
		return radius - length(p);
	}
	if (shape == 1) {
		float m = max(abs(p.x), max(abs(dot(p, vec2(0.5, 0.8660254))), abs(dot(p, vec2(-0.5, 0.8660254)))));
		return apothem - m;
	}
	float d = radius - length(p);
	d = max(d, lobe_r - length(p - lobe0));
	d = max(d, lobe_r - length(p - lobe1));
	d = max(d, lobe_r - length(p - lobe2));
	return d;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Pedrinhas do calçadão português: células irregulares com rejunte.
float cobble(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	float m = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + vec2(hash(c + o), hash(c + o + 17.3)) * 0.8 - f;
			m = min(m, dot(r, r));
		}
	}
	return smoothstep(0.02, 0.12, m);
}

vec3 tcol(int t) {
	return t == 1 ? team_a : (t == 2 ? team_b : team_c);
}

vec4 fetch_ink(ivec2 c) {
	int n = int(paint_px) - 1;
	c = clamp(c, ivec2(0), ivec2(n));
	int t = int(texelFetch(paint_tex, c, 0).r * 255.0 + 0.5);
	if (t == 0) {
		return vec4(0.0);
	}
	return vec4(tcol(t), 1.0);
}

// bilinear por cor: nunca mistura o código de dois times num terceiro
vec4 ink_at(vec2 uv) {
	vec2 f = uv * paint_px - 0.5;
	ivec2 i = ivec2(floor(f));
	vec2 w = fract(f);
	vec4 a = fetch_ink(i);
	vec4 b = fetch_ink(i + ivec2(1, 0));
	vec4 c = fetch_ink(i + ivec2(0, 1));
	vec4 d = fetch_ink(i + ivec2(1, 1));
	return mix(mix(a, b, w.x), mix(c, d, w.x), w.y);
}

vec3 floor_color(vec2 p, float nz, out float seam_out) {
	vec3 base;
	float seam = 0.0;
	if (style == 3) {
		// teto de contêiner: chapa ondulada pintada, com a cor do contêiner no COLOR da malha
		float rib = 0.5 + 0.5 * sin(p.x * 18.0 + p.y * 0.0);
		base = floor_a * (0.86 + 0.14 * rib) * (0.94 + 0.12 * nz);
		seam = 0.0;
		seam_out = seam;
		return base;
	}
	if (style == 4) {
		base = floor_a * (0.9 + 0.15 * nz);
		seam_out = 0.0;
		return base;
	}
	if (style == 2) {
		// gramado: tons de verde em manchas, folhas finas e falhas de terra
		float blades = texture(noise_tex, p * 1.9).r * 0.6 + texture(noise_tex, p * 5.3).r * 0.4;
		float patch = smoothstep(0.35, 0.75, texture(noise_tex, p * 0.11).r);
		base = mix(floor_a, floor_b, patch) * (0.78 + 0.4 * blades);
		float dirt = smoothstep(0.7, 0.85, texture(noise_tex, p * 0.07 + vec2(0.3, 0.6)).r);
		base = mix(base, grout, dirt * 0.55);
		seam_out = 0.0;
		return base;
	}
	if (style == 1) {
		// deque: tábuas de 0,3 m em fiadas desencontradas, com veio, pregos e madeira desbotada pelo sol
		float w = 0.3;
		float row = floor(p.y / w);
		float along = p.x / 2.4 + hash(vec2(row, 3.1));
		float plank = floor(along);
		vec2 f = vec2(fract(along), fract(p.y / w));
		float h = hash(vec2(plank, row));
		float grain = texture(noise_tex, vec2(p.x * 0.08, p.y * 1.7)).r;
		base = mix(floor_a, floor_b, h) * (0.86 + 0.28 * grain);
		base = mix(base, vec3(dot(base, vec3(0.333))) * 1.08, 0.25 * smoothstep(0.35, 0.75, nz));
		seam = max(1.0 - smoothstep(0.0, 0.07, f.y), 1.0 - smoothstep(0.0, 0.012, f.x));
		float nail = 1.0 - step(0.022, length(vec2(min(f.x, 1.0 - f.x) * 2.4 - 0.07, (f.y - 0.5) * w)));
		base = mix(base, grout, max(seam, nail * 0.8));
	} else {
		// placas de concreto de 2 m com juntas; calçadão em ondas num anel em volta do centro
		vec2 q = p / 2.0;
		vec2 f = fract(q);
		vec2 c = floor(q);
		float h = hash(c);
		base = mix(floor_a, floor_b, h) * (0.9 + 0.2 * nz);
		seam = max(1.0 - smoothstep(0.0, 0.025, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.025, min(f.y, 1.0 - f.y)));
		float r = length(p);
		if (ring_on && r > ring_r0 && r < ring_r1) {
			float wave = sin(p.x * 0.9 + sin(p.y * 0.45) * 2.2);
			float band = smoothstep(-0.12, 0.12, wave);
			float cb = cobble(p * 7.0);
			vec3 cal = mix(accent_b, accent_a, band) * (0.88 + 0.18 * hash(floor(p * 7.0)));
			base = mix(grout * 0.9, cal, cb);
			seam = 0.0;
			float rim = min(abs(r - ring_r0), abs(r - ring_r1));
			base = mix(grout, base, smoothstep(0.0, 0.12, rim));
		}
		base = mix(base, grout, seam);
	}
	seam_out = seam;
	return base;
}

void fragment() {
	vec2 p = wp.xz;
	float ed = edge_dist(p);
	if (ed < 0.0) {
		discard;
	}
	float nz = texture(noise_tex, p * 0.05).r;
	float seam;
	vec3 base = floor_color(p, nz, seam) * COLOR.rgb;
	// sujeira e sombra de contato junto à mureta
	base *= mix(0.68, 1.0, smoothstep(0.0, 0.9, ed)) * mix(1.0, 1.0, edge_fade);

	// ---- tinta ----
	vec2 uv = p / (2.0 * half_size) + 0.5;
	uv += (texture(noise_tex, p * 0.45).rg - 0.5) * 0.003;
	// e um tremido fino, menor que um ponto da imagem, para a borda não mostrar degraus
	uv += (vec2(texture(noise_tex, p * 3.1).r, texture(noise_tex, p * 3.1 + vec2(0.41, 0.13)).r) - 0.5) * (1.7 / paint_px);
	vec4 pc = ink_at(uv);
	float a = smoothstep(0.32, 0.58, pc.a);
	vec3 col = pc.rgb / max(pc.a, 0.001);
	if (pattern_on) {
		if (distance(col, team_b) < 0.15) {
			if (mod(p.x + p.y, 0.45) < 0.15) { col *= 0.6; }
		} else if (distance(col, team_c) < 0.15) {
			vec2 qq = mod(p, 0.4) - 0.2;
			if (dot(qq, qq) < 0.006) { col *= 0.6; }
		}
	}
	// espessura: a borda da mancha inclina a normal, como uma camada de tinta com volume
	float px = 1.6 / paint_px;
	float aL = smoothstep(0.2, 0.7, ink_at(uv - vec2(px, 0.0)).a);
	float aR = smoothstep(0.2, 0.7, ink_at(uv + vec2(px, 0.0)).a);
	float aD = smoothstep(0.2, 0.7, ink_at(uv - vec2(0.0, px)).a);
	float aU = smoothstep(0.2, 0.7, ink_at(uv + vec2(0.0, px)).a);
	vec2 grad = vec2(aR - aL, aU - aD) * ink_relief;
	vec3 n_world = normalize(vec3(-grad.x, 1.0, -grad.y));
	// menisco: a borda da mancha fica um pouco mais escura e densa
	float rim = a * (1.0 - smoothstep(0.55, 0.95, pc.a));
	float var_ink = 0.94 + 0.08 * texture(noise_tex, p * 0.8).r;
	vec3 ink = col * var_ink * mix(1.0, 0.84, rim);

	if (style == 4) {
		a = 0.0;
	}
	ALBEDO = mix(base, ink, a);
	ROUGHNESS = mix(0.9 + 0.06 * seam, 0.42, a);
	SPECULAR = mix(0.28, 0.36, a);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n_world, 0.0)).xyz, a));
}
