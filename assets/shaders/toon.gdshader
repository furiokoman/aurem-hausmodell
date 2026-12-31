shader_type spatial;
// Figuren und Bauten aus dem Baukasten: echtes Licht auf Stoff, Haut, Haar und Metall.
render_mode diffuse_burley;
#include "figur.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.55, 0.6, 1.0, 1.0);
uniform float rim_strength = 0.25;
uniform float glow = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform bool use_vertex_color = false;
uniform int art = 0;               // 0 Stoff, 1 Haut, 2 Haar, 3 Metall, 4 Leder, 5 glatt

varying vec3 base;

void vertex() {
	base = COLOR.rgb;
	op = VERTEX;
}

void fragment() {
	vec3 c = color.rgb * (use_vertex_color ? base : vec3(1.0));
	float weit = length(fwidth(op));
	float h = 0.0;
	float rau = 0.85;
	if (art == 0) {
		float falten = n3(op * vec3(9.0, 5.0, 9.0)) + 0.5 * n3(op * 23.0);
		float faden = sin(op.y * 430.0) * sin((op.x + op.z) * 430.0);
		float nah = smoothstep(0.012, 0.003, weit);
		h = falten * 0.012 + faden * 0.0006 * nah;
		c *= 0.82 + 0.24 * falten * 0.8 + 0.10 * faden * nah;
		rau = 0.92;
	} else if (art == 1) {
		h = n3(op * 60.0) * 0.0009;
		c *= 0.95 + 0.1 * n3(op * 12.0);
		rau = 0.5;
		BACKLIGHT = c * vec3(0.35, 0.10, 0.07);
	} else if (art == 2) {
		float s = n3(vec3(op.x * 70.0, op.y * 6.0, op.z * 70.0));
		h = s * 0.005;
		c *= 0.62 + 0.62 * s;
		rau = 0.42;
	} else if (art == 3) {
		float s = n3(op * vec3(140.0, 140.0, 10.0));
		c *= 0.9 + 0.2 * s;
		rau = 0.22 + 0.12 * s;
		METALLIC = 0.9;
	} else if (art == 4) {
		float s = n3(op * 48.0);
		h = s * 0.004;
		c *= 0.8 + 0.35 * s;
		rau = 0.55;
	} else {
		rau = 0.25;
	}
	ALBEDO = mix(c, vec3(1.0), flash.a);
	ROUGHNESS = rau;
	SPECULAR = 0.45;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = beule(n, VERTEX, h);
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = c * 0.035 + rim.rgb * r * rim_strength * 0.22 * (0.3 + c) + c * glow + flash.rgb * flash.a * 1.2;
}
