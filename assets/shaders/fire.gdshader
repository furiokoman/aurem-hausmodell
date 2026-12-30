shader_type spatial;
// Flamme auf einer Fläche, die sich zur Kamera dreht.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 w = MODEL_MATRIX[3].xyz + right * VERTEX.x * s.x + vec3(0.0, VERTEX.y * s.y, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = w;
}

void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float n = noise(vec2(u.x * 2.6 + seed, u.y * 2.8 - TIME * 2.6 + seed)) * 0.65 + noise(vec2(u.x * 6.0, u.y * 6.0 - TIME * 4.4 + seed)) * 0.35;
	float shape = (1.0 - abs(u.x) * (1.0 + u.y * 1.3)) * (1.0 - u.y);
	float f = shape * 1.25 + (n - 0.62) * 1.15;
	f *= smoothstep(0.0, 0.08, u.y + 0.04);
	float a = smoothstep(0.12, 0.2, f);
	vec3 c = mix(vec3(0.75, 0.12, 0.04), vec3(1.0, 0.45, 0.08), smoothstep(0.2, 0.36, f));
	c = mix(c, vec3(1.0, 0.86, 0.42), smoothstep(0.42, 0.55, f));
	ALBEDO = c;
	ALPHA = a * 0.9;
}
