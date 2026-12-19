shader_type canvas_item;
// Fundo dos menus: asfalto do cais com três manchas grandes de tinta (uma por time),
// respingos, escorridos, retícula de pontos em volta e uma faixa de fita amarela.
// Tudo procedural: não depende de textura.

uniform vec4 team_a : source_color = vec4(0.204, 0.471, 0.965, 1.0);
uniform vec4 team_b : source_color = vec4(0.851, 0.176, 0.227, 1.0);
uniform vec4 team_c : source_color = vec4(0.592, 0.871, 0.239, 1.0);
uniform vec4 base : source_color = vec4(0.082, 0.078, 0.102, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.824, 0.247, 1.0);
uniform vec2 res = vec2(1280.0, 720.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Distância (em pixels) até a borda de uma mancha de tinta. Negativo = dentro.
float splat(vec2 p, vec2 c, float R, float seed) {
	vec2 d = p - c;
	float ang = atan(d.y, d.x);
	float wob = 0.11 * sin(ang * 5.0 + seed * 3.1) + 0.07 * sin(ang * 9.0 + seed * 7.7) + 0.045 * sin(ang * 14.0 + seed * 1.3);
	float s = length(d) - R * (1.0 + wob);
	for (int i = 0; i < 8; i++) {
		float fi = float(i);
		float a = seed * 2.0 + fi * 0.83 + hash(vec2(seed, fi)) * 0.5;
		float r = R * (1.22 + 0.5 * hash(vec2(fi, seed)));
		float rr = R * (0.035 + 0.085 * hash(vec2(seed * 3.0, fi)));
		vec2 q = c + vec2(cos(a), sin(a)) * r;
		s = smin(s, length(p - q) - rr, R * 0.07);
	}
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float x = c.x + R * (-0.55 + 0.5 * fi + 0.25 * (hash(vec2(fi, seed + 5.0)) - 0.5));
		float len = R * (0.55 + 0.85 * hash(vec2(seed + 9.0, fi)));
		float w = R * (0.045 + 0.035 * hash(vec2(fi + 2.0, seed)));
		vec2 a = vec2(x, c.y + R * 0.55);
		vec2 b = vec2(x, c.y + R * 0.55 + len);
		vec2 pa = p - a;
		vec2 ba = b - a;
		float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
		s = smin(s, length(pa - ba * h) - w * (1.0 - 0.25 * h), R * 0.12);
		s = smin(s, length(p - b) - w * 1.45, R * 0.05);
	}
	return s;
}

vec3 paint(vec3 col, vec3 ink, vec2 p, vec2 c, float R, float seed) {
	float s = splat(p, c, R, seed);
	// retícula de pontos em volta da mancha
	float cell = 14.0;
	vec2 g = (fract(p / cell) - 0.5) * cell;
	float band = clamp(1.0 - s / (R * 0.45), 0.0, 1.0);
	float dot_r = cell * 0.42 * band * band;
	float dots = (1.0 - smoothstep(dot_r - 0.8, dot_r + 0.8, length(g))) * step(0.0, s);
	col = mix(col, ink * 0.75, dots * 0.55);
	// a tinta: borda um pouco mais escura e um brilho molhado puxado para cima e à esquerda
	float inside = 1.0 - smoothstep(-1.0, 1.0, s);
	float rim = smoothstep(-R * 0.08, 0.0, s);
	vec3 c2 = mix(ink, ink * 0.72, rim * 0.6);
	float sh = splat(p + vec2(R * 0.05, R * 0.07), c, R, seed);
	float gloss = (1.0 - smoothstep(-2.0, 2.0, sh)) * smoothstep(-R * 0.02, -R * 0.12, s);
	c2 = mix(c2, ink * 0.82, (1.0 - gloss) * 0.35 * (1.0 - rim));
	float spec = smoothstep(R * 0.35, 0.0, length(p - (c + vec2(-R * 0.35, -R * 0.4))) ) * smoothstep(-R * 0.05, -R * 0.25, s);
	c2 += vec3(spec * 0.22);
	return mix(col, c2, inside);
}

void fragment() {
	vec2 p = UV * res;
	float k = res.y / 720.0;
	// asfalto: variação larga, grão fino e pedrinhas claras
	float big = fbm(p / (260.0 * k));
	float grain = hash(floor(p)) * 0.05;
	float speck = step(0.985, hash(floor(p / 3.0))) * 0.06;
	vec3 col = base.rgb * (0.82 + 0.35 * big) + vec3(grain + speck);
	// marcas antigas de tinta, bem apagadas
	float old = smoothstep(0.62, 0.66, fbm(p / (90.0 * k) + 3.7));
	col = mix(col, mix(col, team_a.rgb, 0.12), old * 0.6);
	// as três manchas (vermelho atrás do personagem, azul no alto, verde embaixo à direita)
	col = paint(col, team_b.rgb, p, vec2(0.25, 0.55) * res, 250.0 * k, 1.7);
	col = paint(col, team_a.rgb, p, vec2(0.86, 0.13) * res, 190.0 * k, 4.2);
	col = paint(col, team_c.rgb, p, vec2(0.95, 0.98) * res, 230.0 * k, 7.9);
	// fita amarela e preta atravessando o canto de baixo à esquerda
	vec2 tp = p / k - vec2(0.0, 720.0 * res.y / (720.0 * k) - 120.0);
	float along = dot(tp, normalize(vec2(1.0, 0.32)));
	float across = dot(tp, normalize(vec2(-0.32, 1.0)));
	float tape = 1.0 - smoothstep(19.0, 21.0, abs(across));
	float stripe = step(0.5, fract((along + across * 0.9) / 46.0));
	vec3 tcol = mix(accent.rgb, base.rgb * 0.6, stripe);
	tcol *= 0.92 + 0.08 * noise(p * 0.08);
	col = mix(col, tcol, tape * step(along, 520.0) * 0.95);
	// vinheta
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.55;
	COLOR = vec4(col, 1.0);
}
