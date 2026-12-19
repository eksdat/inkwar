shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Madeira fosca de cais: aduelas (barril) ou tábuas (caixote), com veio, juntas escuras
// e sujeira de contato perto do chão. Usa coordenadas locais em metros, então não depende das UVs.

uniform vec3 tint : source_color = vec3(0.50, 0.40, 0.30);
uniform int mode = 0;            // 0 = aduelas verticais (cilindro), 1 = tábuas horizontais (caixa)
uniform float boards = 14.0;     // aduelas em volta do barril
uniform float board_h = 0.16;    // altura das tábuas do caixote, em metros
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 lp;
varying vec3 ln;
varying float wy;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float hash1(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void fragment() {
	float coord;
	vec2 grain_uv;
	if (mode == 0) {
		float ang = atan(lp.z, lp.x) / 6.2831853 + 0.5;
		coord = ang * boards;
		grain_uv = vec2(ang * 3.0, lp.y * 0.6);
	} else {
		bool top = abs(ln.y) > 0.5;
		coord = top ? (lp.x / board_h) : (lp.y / board_h);
		grain_uv = top ? vec2(lp.z * 0.5, lp.x * 3.0) : vec2((lp.x + lp.z) * 0.5, lp.y * 3.0);
	}
	float id = floor(coord);
	float f = fract(coord);
	float h = hash1(id + float(mode) * 7.0);
	float grain = texture(noise_tex, grain_uv).r;
	vec3 c = tint * (0.84 + 0.24 * h) * (0.86 + 0.26 * grain);
	float seam = 1.0 - smoothstep(0.0, 0.06, min(f, 1.0 - f));
	c *= mix(1.0, 0.5, seam);
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.4, wy));
	ALBEDO = c;
	ROUGHNESS = 0.86 + 0.08 * seam;
	SPECULAR = 0.3;
}
