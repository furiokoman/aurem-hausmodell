shader_type spatial;
// Halme im Wind, weichen der Wacht aus und werden zum Rand hin kürzer.
render_mode cull_disabled, specular_disabled;

global uniform vec3 wacht;

varying float up;
varying float tone;

void vertex() {
	up = COLOR.r;
	vec3 w = MODEL_MATRIX[3].xyz;
	tone = fract(sin(dot(w.xz, vec2(12.9, 78.2))) * 4375.5);
	float d = distance(w.xz, CAMERA_POSITION_WORLD.xz);
	VERTEX.y *= 1.0 - smoothstep(30.0, 44.0, d);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.x += sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.2) * 0.12 * up * up;
	vec3 off = at - wacht;
	off.y = 0.0;
	float near = 1.0 - smoothstep(0.3, 1.3, length(off));
	at += normalize(off + 0.001) * near * 0.55 * up;
	at.y -= near * 0.3 * up;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 a = mix(vec3(0.10, 0.13, 0.045), vec3(0.36, 0.41, 0.15), up);
	ALBEDO = mix(a, a * vec3(1.35, 1.15, 0.8), tone * 0.6);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
