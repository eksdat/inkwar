shader_type spatial;
// Armas do pacote Kenney: as cores saturadas da paleta viram a cor do time
// e o resto fica em tons de oficina (cinza/grafite), para nenhuma arma "trocar" de time.
uniform sampler2D colormap : source_color, filter_nearest;
uniform vec3 team : source_color = vec3(0.2, 0.47, 0.96);
uniform vec3 body : source_color = vec3(0.32, 0.33, 0.37);
uniform float glow = 0.0;

void fragment() {
	vec3 c = texture(colormap, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float accent = smoothstep(0.25, 0.45, sat);
	vec3 grey = body * (0.55 + lum * 1.3);
	ALBEDO = mix(grey, team * (0.7 + lum * 0.6), accent);
	EMISSION = team * glow * accent;
	ROUGHNESS = mix(0.55, 0.35, accent);
	METALLIC = mix(0.25, 0.0, accent);
}
