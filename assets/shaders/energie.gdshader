shader_type spatial;
// Leuchtende Kräfte (scripts/fx/wucht.gd): Feuerball, Strahl, Flammenaura,
// Schnitt, Wirbel und Druckwelle. Immer addierend, heller als weiß.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.2);
uniform vec3 kern : source_color = vec3(1.0);
uniform float hell = 3.0;
uniform float fade = 1.0;
uniform float loch = 0.0;       // 0 dicht, 1 aufgelöst
uniform float weit = 1.0;       // Länge des Strahls (m)
uniform int form = 0;           // 0 Ball, 1 Strahl, 2 Aura, 3 Schnitt, 4 Wirbel, 5 Druckwelle, 6 Bodenring

void fragment() {
	float t = TIME;
	float fr = abs(dot(normalize(NORMAL), VIEW));
	vec2 u = UV;
	float a = 0.0;
	float heiss = 0.0;
	if (form == 0) {
		float n = texture(rauschen, u * vec2(2.0, 1.0) + vec2(t * 0.13, -t * 0.4)).r * 0.6 + texture(rauschen, u * vec2(5.0, 3.0) - vec2(t * 0.2, t * 0.5)).r * 0.4;
		float d = n + fr * 0.22 - loch * 1.25;
		a = smoothstep(0.25, 0.62, d) * 0.8;
		heiss = smoothstep(0.55, 0.95, d) * (0.35 + 0.65 * fr);
	} else if (form == 1) {
		float s = u.y * weit;
		float n = texture(rauschen, vec2(u.x * 2.0 + s * 0.03, s * 0.05 + t * 2.6)).r;
		float m = texture(rauschen, vec2(u.x * 3.0 - s * 0.05, s * 0.13 + t * 4.4)).r;
		float band = 0.5 + 0.5 * sin((u.x + s * 0.045) * 12.566 + t * 26.0);
		a = pow(fr, 1.6) * (0.30 + 0.75 * n) + pow(fr, 1.2) * smoothstep(0.55, 0.8, m) * 0.7 + band * band * band * 0.22 * fr;
		heiss = pow(fr, 3.0) * 0.8 + smoothstep(0.6, 0.85, m) * 0.5;
	} else if (form == 2) {
		float h = 1.0 - u.y;                        // 0 unten, 1 oben
		float n = texture(rauschen, vec2(u.x * 3.0, h * 0.55 - t * 0.95)).r * 0.62 + texture(rauschen, vec2(u.x * 6.0 + 0.3, h * 1.1 - t * 1.7)).r * 0.38;
		float f = n * 1.35 - h * 0.78 - loch;
		float rand = 0.16 + 0.84 * pow(1.0 - fr, 1.3);   // die Figur bleibt zu sehen
		a = smoothstep(0.08, 0.38, f) * rand * smoothstep(0.0, 0.06, h);
		heiss = smoothstep(0.35, 0.75, f);
	} else if (form == 3) {
		float quer = u.x;                           // 0 hinten, 1 Schneide
		float ende = sin(clamp(u.y, 0.0, 1.0) * PI);
		float n = texture(rauschen, vec2(u.y * 1.5, quer * 0.6 + t * 2.4)).r;
		float schneide = smoothstep(0.72, 0.96, quer) * smoothstep(1.0, 0.985, quer);
		a = (schneide * 1.2 + smoothstep(0.25, 0.75, n * quer * 1.5) * quer * 0.55) * smoothstep(0.0, 0.35, ende);
		heiss = schneide;
	} else if (form == 4) {
		float s = u.x + u.y * 0.9;
		float n = texture(rauschen, vec2(s * 2.0 - t * 1.9, u.y * 1.2)).r;
		float m = texture(rauschen, vec2(s * 4.0 - t * 3.3, u.y * 2.0 + 0.4)).r;
		a = smoothstep(0.42, 0.72, n) * 0.75 + smoothstep(0.55, 0.8, m) * 0.5 + pow(1.0 - fr, 2.5) * 0.8;
		heiss = smoothstep(0.62, 0.85, n) + pow(1.0 - fr, 5.0) * 0.5;
	} else if (form == 5) {
		float n = texture(rauschen, u * vec2(3.0, 1.5) + t * 0.2).r;
		a = pow(1.0 - fr, 3.5) * (0.6 + n * 0.8);
		heiss = pow(1.0 - fr, 9.0);
	} else {
		vec2 q = u * 2.0 - 1.0;
		float r = length(q);
		float w = atan(q.y, q.x) / TAU;
		float n = texture(rauschen, vec2(w * 4.0, r * 0.7 - t * 0.6)).r;
		float ring = smoothstep(0.62, 0.94, r) * smoothstep(1.0, 0.95, r);
		float strahl = smoothstep(0.55, 0.8, texture(rauschen, vec2(w * 9.0, 0.3)).r) * smoothstep(0.0, 0.3, r) * smoothstep(1.0, 0.6, r);
		a = ring * (0.5 + n) + strahl * 0.35 * (1.0 - loch);
		heiss = smoothstep(0.86, 0.95, r) * ring;
	}
	ALBEDO = mix(color, kern, clamp(heiss, 0.0, 1.0)) * hell * (0.55 + heiss);
	ALPHA = clamp(a * fade, 0.0, 1.0);
}
