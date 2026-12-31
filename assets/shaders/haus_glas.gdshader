shader_type spatial;
// Wie haus.gdshader, aber durchscheinend (Glas, Vorhänge, Gitter).
render_mode cull_disabled, depth_draw_opaque;
#include "haus.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform int kl = 18;
uniform mat3 uv_m = mat3(1.0);
uniform float rough = 0.88;
uniform float glow = 0.0;
uniform float alpha = 1.0;

varying vec3 rest;          // Ort und Normale, bevor etwas fiel
varying vec3 rnor;
varying flat vec4 dreh;
varying flat vec4 zustand;  // Schaden, Zufall, Schnittfläche?, liegt am Boden?

void vertex() {
	vec3 v = VERTEX; vec3 n = NORMAL; vec3 a; vec3 b; vec4 d; vec4 z;
	bruch(CAMERA_POSITION_WORLD, v, n, UV2, a, b, d, z);
	VERTEX = v;
	NORMAL = n;
	rest = a;
	rnor = b;
	dreh = d;
	zustand = z;
}

void fragment() {
	vec3 c = color;
	float a = alpha;
	if (use_tex) {
		vec4 t = texture(tex, (uv_m * vec3(UV, 1.0)).xy);
		c *= t.rgb;
		a *= t.a;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	if (kl != 18) {
		Stoff s = stoff(kl, c, rough, FRONT_FACING, rest, rnor, dreh, zustand);
		ALBEDO = s.farbe;
		ROUGHNESS = s.rau;
		vec3 n = normalize((VIEW_MATRIX * vec4(s.normal, 0.0)).xyz);
		NORMAL = FRONT_FACING ? n : -n;
	} else {
		float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
		a = mix(a, 1.0, f * 0.7);
		if (zustand.x > 0.05) {
			// Sprünge im Glas
			vec3 p = rest * 0.9 + zustand.y * 9.0;
			vec2 u = abs(rnor.y) > 0.7 ? p.xz : (abs(rnor.x) > 0.7 ? p.zy : p.xy);
			vec4 q = texture(stoff_farbe, vec3(u * 0.22, 15.0));
			float riss = smoothstep(0.42, 0.3, q.g);
			ALBEDO = mix(ALBEDO, vec3(0.95), riss);
			a = mix(a, 0.95, riss * smoothstep(0.0, 0.3, zustand.x));
		}
	}
	EMISSION = c * glow * step(zustand.x, 0.3);
	ALPHA = a;
}
