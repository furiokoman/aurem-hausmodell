// Gemeinsames für haus.gdshader und haus_glas.gdshader: Bruchstücke bewegen
// und echte Stoffe (Putz, Holz, Ziegel ...) auf die Farben des Modells legen.

global uniform float haus_zeit;
global uniform vec3 wacht;          // wo die Wacht steht
uniform sampler2D bruch0 : filter_nearest, repeat_disable;   // Mitte, halbe Dicke
uniform sampler2D bruch1 : filter_nearest, repeat_disable;   // Tempo, Beginn (0 = ganz, < 0 = kehrt zurück)
uniform sampler2D bruch2 : filter_nearest, repeat_disable;   // Falldauer, Restgröße, Schaden, Alter bei Umkehr
uniform sampler2DArray stoff_farbe : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray stoff_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool fein = true;

//                          putz   beton  ziegel furn.  holz   metall glatt  stoff  flausch leder  keramik asphalt kies  gras   rinde  laub   erde   stein  glas   papier chrom  schaum
const int LAGE[22] = int[](   0,     1,     2,     3,     4,     5,     6,     7,     8,     9,     6,     10,    11,   12,    13,    6,     16,    17,    6,     6,     5,     8);
const float WEIT[22] = float[](0.14, 0.13,  0.10,  0.17,  0.20,  0.12,  0.25,  0.55,  0.45,  0.30,  0.10,  0.12,  0.13, 0.09,  0.14,  0.50,  0.11,  0.12,  0.20,  0.30,  0.18,  0.25);
const float TIEF[22] = float[](0.9,  1.0,   1.3,   0.8,   1.0,   0.35,  0.12,  1.1,   1.4,   1.0,   0.08,  1.0,   1.3,  1.3,   1.6,   0.5,   1.2,   0.6,   0.0,   0.4,   0.12,  0.8);
const float MUSTER[22] = float[](0.8, 1.0,  1.0,   1.0,   1.0,   0.45,  0.3,   1.0,   1.0,   0.8,   0.3,   1.0,   1.0,  0.9,   1.0,   0.3,   1.0,   0.8,   0.0,   0.4,   0.25,  0.8);
const float RAU[22] = float[](0.92,  0.85,  0.9,   0.48,  0.72,  0.42,  0.42,  0.95,  1.0,   0.55,  0.16,  0.9,   0.9,  1.0,   0.95,  0.6,   1.0,   0.4,   0.06,  0.9,   0.12,  0.95);
const float ERZ[22] = float[](0.0,   0.0,   0.0,   0.0,   0.0,   0.85,  0.0,   0.0,   0.0,   0.0,   0.0,   0.0,   0.0,  0.0,   0.0,   0.0,   0.0,   0.0,   0.0,   0.0,   1.0,   0.0);

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 zufall3(float n) {
	return fract(sin(vec3(n, n + 17.3, n + 41.7) * vec3(12.9898, 78.233, 37.719)) * 43758.5453) * 2.0 - 1.0;
}

vec3 qdreh(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

// Bringt eine Ecke dorthin, wo ihr Bruchstück gerade ist.
void bruch(vec3 auge, inout vec3 v, inout vec3 n, vec2 uv2, out vec3 rest, out vec3 rnor, out vec4 dreh, out vec4 zustand) {
	int id = int(uv2.x + 0.5);
	int nb = int(uv2.y + 0.5);
	rest = v;
	rnor = n;
	dreh = vec4(0.0, 0.0, 0.0, 1.0);
	zustand = vec4(0.0);
	if (id == 0) {
		return;
	}
	int w = textureSize(bruch1, 0).x;
	ivec2 at = ivec2(id % w, id / w);
	vec4 b1 = texelFetch(bruch1, at, 0);
	vec4 b2 = texelFetch(bruch2, at, 0);
	float r = fract(float(id) * 0.61803);
	zustand = vec4(b2.z, r, nb > 0 ? 1.0 : 0.0, 0.0);
	if (nb > 0 && b1.w == 0.0) {
		// Schnittfläche: erst zu sehen, wenn der Nachbar fehlt
		if (texelFetch(bruch1, ivec2(nb % w, nb / w), 0).w == 0.0 && b2.z < 0.3) {
			v = vec3(0.0, -90.0, 0.0);
			return;
		}
	}
	if (b1.w == 0.0) {
		v += zufall3(float(id)) * 0.09 * smoothstep(0.3, 1.0, b2.z);
		return;
	}
	vec3 c = texelFetch(bruch0, at, 0).xyz;
	float age = b1.w > 0.0 ? haus_zeit - b1.w : b2.w * (1.0 - smoothstep(0.0, 1.0, (haus_zeit + b1.w) / 1.4));
	age = max(age, 0.0);
	float a = min(age, b2.x);
	vec3 ax = normalize(zufall3(float(id) * 1.7) + 0.001);
	float ang = a * (1.2 + 4.0 * r) * 0.5;
	dreh = vec4(ax * sin(ang), cos(ang));
	float land = smoothstep(b2.x, b2.x + 0.12, age);
	float s = mix(1.0, b2.y, land);
	// Trümmer zwischen Kamera und Wacht verdecken nichts: Sie werden klein.
	vec3 wo = c + b1.xyz * a + vec3(0.0, -11.0 * a * a, 0.0);
	vec3 blick = wacht + vec3(0.0, 1.0, 0.0) - auge;
	float q = clamp(dot(wo - auge, blick) / max(dot(blick, blick), 0.01), 0.0, 1.0);
	s *= length(blick) < 14.0 ? smoothstep(0.8, 3.4, distance(wo, auge + blick * q)) : 1.0;
	v = c + b1.xyz * a + vec3(0.0, -11.0 * a * a, 0.0) + qdreh(dreh, v - c) * s;
	n = qdreh(dreh, n);
	zustand.w = land;
	zustand.x = max(zustand.x, 0.55);
}

void lage(int l, vec3 p, vec3 n, vec3 dx, vec3 dy, float g, out vec4 col, out vec3 dn, out float ao) {
	vec3 a = abs(n);
	vec2 u; vec2 ux; vec2 uy; vec3 t; vec3 b;
	if (a.y > a.x && a.y > a.z) { u = p.xz; ux = dx.xz; uy = dy.xz; t = vec3(1, 0, 0); b = vec3(0, 0, -1); }
	else if (a.x > a.z) { u = vec2(p.z, -p.y); ux = vec2(dx.z, -dx.y); uy = vec2(dy.z, -dy.y); t = vec3(0, 0, 1); b = vec3(0, 1, 0); }
	else { u = vec2(p.x, -p.y); ux = vec2(dx.x, -dx.y); uy = vec2(dy.x, -dy.y); t = vec3(1, 0, 0); b = vec3(0, 1, 0); }
	col = textureGrad(stoff_farbe, vec3(u * g, float(l)), ux * g, uy * g);
	vec3 r = textureGrad(stoff_relief, vec3(u * g, float(l)), ux * g, uy * g).xyz;
	dn = t * (r.x * 2.0 - 1.0) + b * (r.y * 2.0 - 1.0);
	ao = r.z;
	col.rgb *= col.rgb * 4.0;      // 0.5 = unverändert
}

float korn2(vec3 p) {
	return textureLod(stoff_farbe, vec3(p.xz * 0.021 + p.y * vec2(0.017, 0.013), 1.0), 2.0).g * 2.0 - 1.0;
}

struct Stoff { vec3 farbe; float rau; float erz; vec3 normal; float ao; };

Stoff stoff(int k, vec3 c, float rough, bool vorn, vec3 rest, vec3 rnor, vec4 dreh, vec4 zustand) {
	Stoff s;
	vec3 n = normalize(rnor);
	vec3 dx = dFdx(rest);
	vec3 dy = dFdy(rest);
	float dmg = zustand.x;
	vec4 t; vec3 dn; float ao;
	float flecken = korn2(rest) + (zustand.y - 0.5) * 0.3;
	if (!vorn && zustand.z < 0.5 && dmg > 0.0) {
		// Blick in ein hohles Teil
		c *= 0.7;
	}
	bool roh = false;
	if ((k == 0 || k == 10) && zustand.z < 0.5 && dmg > 0.45 && flecken < (dmg - 0.45) * 1.5 - 0.35) {
		k = 2;                        // Putz ab: Ziegel
		c = vec3(0.36, 0.165, 0.10);
		rough = 0.9;
		roh = true;
	}
	lage(LAGE[k], rest, n, dx, dy, WEIT[k], t, dn, ao);
	s.farbe = c * mix(vec3(1.0), t.rgb, MUSTER[k]);
	float tief = TIEF[k];
	s.rau = clamp(mix(RAU[k], rough, 0.35) + (t.a - 0.6) * 0.35 * MUSTER[k], 0.04, 1.0);
	s.erz = ERZ[k];
	if (fein) {
		// Feines Korn für die Augen einer Wacht von 17 cm
		vec4 t2; vec3 dn2; float ao2;
		lage(LAGE[k], rest.yzx * 1.0 + 3.1, n.yzx, dx.yzx, dy.yzx, WEIT[k] * 5.3, t2, dn2, ao2);
		s.farbe *= mix(vec3(1.0), t2.rgb, MUSTER[k] * 0.35);
		dn += dn2.zxy * 0.35;
	}
	// Große, weiche Flecken: nichts ist überall gleich sauber
	s.farbe *= 1.0 + flecken * 0.10 * (1.0 - ERZ[k]);
	if (dmg > 0.02) {
		vec4 r; vec3 rn; float ra;
		lage(15, rest + zustand.y * 7.0, n, dx, dy, 0.16, r, rn, ra);
		float riss = smoothstep(0.75, 0.25, r.g) * smoothstep(0.02, 0.35, dmg);
		if (k == 7 || k == 8 || k == 15 || k == 21) { riss *= 0.35; }
		s.farbe *= 1.0 - riss * 0.6;
		dn = mix(dn, rn * 1.6, smoothstep(0.0, 0.5, dmg) * 0.7);
		tief = max(tief, 0.7);
		s.farbe = mix(s.farbe, vec3(dot(s.farbe, vec3(0.33))) * vec3(0.95, 0.91, 0.86), smoothstep(0.2, 1.0, dmg) * (0.35 + 0.3 * flecken));
		s.rau = mix(s.rau, 0.95, smoothstep(0.1, 0.7, dmg));
		s.erz *= 1.0 - 0.5 * dmg;
	}
	vec3 rn2 = normalize(n + dn * tief);
	s.normal = qdreh(dreh, rn2);
	s.ao = mix(1.0, ao, min(tief, 1.0));
	return s;
}
