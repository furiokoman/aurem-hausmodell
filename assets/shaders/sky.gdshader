shader_type sky;
// Himmel über dem Haus: Tag, Abendrot, Nacht. Der Riss ist immer zu sehen.

// Nicht TIME: sonst rechnet Godot die Spiegelungen in jedem Bild neu.
global uniform float haus_zeit;
uniform vec3 sun = vec3(0.3, 0.6, 0.5);   // Richtung zur Sonne

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.28 + noise(p * 4.3) * 0.17; }

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	float day = smoothstep(-0.12, 0.25, sun.y);
	float dusk = smoothstep(-0.25, 0.02, sun.y) * smoothstep(0.42, 0.08, sun.y);
	vec3 c = mix(vec3(0.045, 0.05, 0.13), vec3(0.012, 0.016, 0.055), smoothstep(0.0, 0.6, h));
	c = mix(c, mix(vec3(0.66, 0.80, 0.88), vec3(0.16, 0.38, 0.70), smoothstep(0.0, 0.7, h)), day);
	float toward = clamp(dot(normalize(vec3(d.x, 0.0, d.z) + 1e-4), normalize(vec3(sun.x, 0.0, sun.z))) * 0.5 + 0.5, 0.0, 1.0);
	c = mix(c, mix(vec3(0.95, 0.42, 0.18), vec3(0.42, 0.20, 0.36), smoothstep(0.0, 0.45, h)), dusk * (0.35 + 0.65 * toward) * smoothstep(0.75, 0.0, h));
	float sd = distance(d, normalize(sun));
	c += vec3(1.0, 0.85, 0.6) * (1.0 - smoothstep(0.03, 0.036, sd)) * smoothstep(-0.05, 0.0, sun.y);
	c += vec3(1.0, 0.7, 0.4) * exp(-sd * 7.0) * 0.35 * smoothstep(-0.1, 0.05, sun.y);
	vec2 sp = d.xz / (abs(d.y) + 0.35) * 60.0;
	c += vec3(0.8, 0.85, 1.0) * (1.0 - smoothstep(0.02, 0.16, length(fract(sp) - 0.5))) * step(0.98, hash(floor(sp))) * smoothstep(0.05, 0.3, h) * (1.0 - day);
	vec3 m = normalize(-sun + vec3(0.2, 0.35, 0.0));
	float md = distance(d, m);
	c += vec3(0.95, 0.92, 0.85) * (1.0 - smoothstep(0.07, 0.075, md)) * (1.0 - day);
	vec2 cp = d.xz / (h + 0.25) * 1.5 + vec2(haus_zeit * 0.006, 0.0);
	cp += vec2(fbm(cp * 1.7), fbm(cp * 1.7 + 5.2)) * 0.5;
	float dick = fbm(cp) * 0.8 + fbm(cp * 5.0 + 3.0) * 0.2;
	float cl = smoothstep(0.46, 0.72, dick);
	float schein = clamp((dick - fbm(cp + normalize(sun.xz + 1e-4) * 0.16)) * 3.5 + 0.72, 0.35, 1.25);   // der Sonne zugewandt = hell
	c = mix(c, mix(vec3(0.07, 0.07, 0.13), mix(vec3(1.0), vec3(1.0, 0.62, 0.45), dusk) * schein, max(day, dusk * 0.6)), cl * 0.85 * smoothstep(0.02, 0.2, d.y));
	// Der Riss
	if (d.z > -0.3) {
		vec2 r = vec2(d.x + 0.22, h - 0.55);
		float path = r.x - r.y * 0.45 - (noise(vec2(h * 9.0, 2.0)) - 0.5) * 0.17 - (noise(vec2(h * 31.0, 7.0)) - 0.5) * 0.05;
		float width = 0.026 * smoothstep(0.40, 0.0, abs(r.y));
		float inside = 1.0 - smoothstep(width * 0.6, width + 0.002, abs(path));
		float halo = exp(-abs(path) * 16.0) * smoothstep(0.45, 0.05, abs(r.y));
		float mask = smoothstep(-0.3, 0.0, d.z);
		c += vec3(0.42, 0.16, 0.85) * halo * 0.75 * mask * (0.85 + 0.15 * sin(haus_zeit * 1.3));
		c = mix(c, vec3(0.93, 0.78, 1.0), inside * mask);
	}
	COLOR = max(c, vec3(0.0));
}
