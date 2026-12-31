shader_type spatial;
// Alles, was aus dem Hausmodell kommt (Bruch und Stoffe: haus.gdshaderinc).
render_mode cull_disabled;
#include "haus.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform bool use_ink = false;      // Farbe, Stoff und Rauheit stehen in den Ecken
uniform int kl = 6;
uniform mat3 uv_m = mat3(1.0);
uniform float rough = 0.88;
uniform float glow = 0.0;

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
	int k = kl;
	float r = rough;
	if (use_tex) {
		c *= texture(tex, (uv_m * vec3(UV, 1.0)).xy).rgb;
	}
	if (use_ink) {
		c = lin(COLOR.rgb);
		int q = int(COLOR.a * 255.0 + 0.5);
		k = q / 8;
		r = float(q % 8) / 7.0;
	}
	Stoff s = stoff(k, c, r, FRONT_FACING, rest, rnor, dreh, zustand);
	ALBEDO = s.farbe;
	ROUGHNESS = s.rau;
	METALLIC = s.erz;
	SPECULAR = 0.4;
	AO = s.ao;
	AO_LIGHT_AFFECT = 0.25;
	vec3 n = normalize((VIEW_MATRIX * vec4(s.normal, 0.0)).xyz);
	NORMAL = FRONT_FACING ? n : -n;
	if (k == 15) {
		BACKLIGHT = s.farbe * 0.55;
	}
	EMISSION = c * glow * step(zustand.x, 0.3);
}
