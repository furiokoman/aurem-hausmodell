shader_type spatial;
// Wie toon.gdshader, aber mit Farben aus den Ecken (scripts/core/relief.gd).
render_mode ambient_light_disabled, cull_disabled;

varying vec3 base;

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	base = COLOR.rgb;
}

void fragment() {
	vec3 c = lin(base);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float bright = smoothstep(0.55, 1.0, max(base.r, max(base.g, base.b)));
	EMISSION = c * vec3(0.32, 0.32, 0.44) + vec3(0.4, 0.45, 0.8) * r * 0.16 + c * bright * 0.25;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.02, 0.12, n) * 0.65 + smoothstep(0.45, 0.55, n) * 0.35;
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
