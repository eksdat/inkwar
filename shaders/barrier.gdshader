shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Barreira da base de cada time.

uniform vec4 col : source_color = vec4(0.2, 0.6, 0.9, 0.35);
uniform float height = 2.0;
varying float hy;

void vertex() {
	hy = VERTEX.y / height + 0.5;
}

void fragment() {
	float band = 0.5 + 0.5 * sin(hy * 30.0 - TIME * 3.0);
	ALBEDO = col.rgb;
	ALPHA = col.a * (0.35 + 0.65 * band) * (1.0 - hy);
}
