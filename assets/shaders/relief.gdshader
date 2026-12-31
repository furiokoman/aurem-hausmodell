shader_type spatial;
// Gegner und Bosse (scripts/core/relief.gd): Farben aus den Ecken, Oberfläche
// wie zähe Haut und altes Horn. Helle Farben glühen.
render_mode diffuse_burley, cull_disabled;
#include "figur.gdshaderinc"

varying vec3 base;

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	base = COLOR.rgb;
	op = VERTEX * 0.02;          // Pixel des 2D-Spiels -> Meter
}

void fragment() {
	vec3 c = lin(base);
	float g = n3(op * 14.0);
	float f = n3(op * 47.0);
	float hell = smoothstep(0.55, 1.0, max(base.r, max(base.g, base.b)));
	float bunt = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
	ALBEDO = c * (0.72 + 0.35 * g + 0.22 * f);
	ROUGHNESS = 0.42 + 0.4 * f;
	SPECULAR = 0.5;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = beule(n, VERTEX, (g * 0.022 + f * 0.007) * (1.0 - hell * 0.7));
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = c * 0.05 + vec3(0.4, 0.45, 0.8) * r * 0.07 + c * hell * (0.2 + 1.3 * bunt * bunt);
}
