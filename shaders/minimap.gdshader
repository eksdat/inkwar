shader_type canvas_item;
// Mapa da partida: fundo com a planta do mapa (gerado pelo PaintLayer) e a tinta por cima.
// "rot" gira o mapa junto com a câmera; "round" recorta em círculo.

uniform sampler2D bg_tex : filter_linear;
uniform sampler2D paint_tex : filter_nearest;
uniform vec3 team_a : source_color = vec3(0.2, 0.47, 0.96);
uniform vec3 team_b : source_color = vec3(0.85, 0.18, 0.23);
uniform vec3 team_c : source_color = vec3(0.59, 0.87, 0.24);
uniform float rot = 0.0;
uniform bool round_mask = true;

void fragment() {
	vec2 d = UV - 0.5;
	if (round_mask && length(d) > 0.5) { discard; }
	float c = cos(rot);
	float s = sin(rot);
	vec2 r = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
	vec2 uv = r + 0.5;
	vec4 bg = texture(bg_tex, uv);
	vec4 outc = vec4(0.09, 0.2, 0.25, round_mask ? 0.85 : 0.0);
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0 && bg.a > 0.5) {
		int t = int(texture(paint_tex, uv).r * 255.0 + 0.5);
		vec3 ink = t == 1 ? team_a : (t == 2 ? team_b : team_c);
		outc = vec4(t == 0 ? bg.rgb : mix(ink, ink * bg.rgb * 1.6, 0.18), 1.0);
	}
	if (round_mask && length(d) > 0.485) { outc = vec4(1.0, 1.0, 1.0, 0.5); }
	COLOR = outc;
}
