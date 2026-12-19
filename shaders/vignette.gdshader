shader_type canvas_item;
// Borda colorida quando o jogador leva tinta.

uniform vec4 tint : source_color = vec4(0.9, 0.33, 0.11, 1.0);
uniform float amount = 0.0;

void fragment() {
	float d = length((UV - 0.5) * vec2(1.6, 1.0));
	COLOR = vec4(tint.rgb, smoothstep(0.45, 1.05, d) * amount);
}
