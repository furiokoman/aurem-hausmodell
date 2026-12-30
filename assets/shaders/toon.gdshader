shader_type spatial;
// Flächiger Look mit zwei Lichtstufen und hellem Rand, für Figuren und Bauten.
render_mode ambient_light_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.25, 0.25, 0.4, 1.0); // Farbe im Schatten
uniform vec4 rim : source_color = vec4(0.55, 0.6, 1.0, 1.0);
uniform float rim_strength = 0.25;
uniform float glow = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform bool use_vertex_color = false;

varying vec3 base;

void vertex() {
	base = COLOR.rgb;
}

void fragment() {
	vec3 c = color.rgb * (use_vertex_color ? base : vec3(1.0));
	ALBEDO = mix(c, vec3(1.0), flash.a);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * shade.rgb + rim.rgb * r * rim_strength * (0.4 + c) + c * glow + flash.rgb * flash.a * 1.2;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.02, 0.12, n) * 0.65 + smoothstep(0.45, 0.55, n) * 0.35;
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
