shader_type spatial;
// Alles, was aus dem Hausmodell kommt. Die Wacht ist nur einen Finger hoch,
// darum legt der Shader feine Körnung über die glatten Farben und Muster.
render_mode cull_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D korn : filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform bool use_ink = false;      // Farbe und Rauheit stehen in den Ecken
uniform mat3 uv_m = mat3(1.0);
uniform float rough = 0.88;
uniform float glow = 0.0;
uniform float grain = 0.08;

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = MODEL_NORMAL_MATRIX * NORMAL;
}

float grid(vec3 p, vec3 w) {
	return texture(korn, p.zy).r * w.x + texture(korn, p.xz).r * w.y + texture(korn, p.xy).r * w.z;
}

void fragment() {
	vec3 c = color;
	if (use_tex) {
		c *= texture(tex, (uv_m * vec3(UV, 1.0)).xy).rgb;
	}
	float r = rough;
	if (use_ink) {
		c = COLOR.rgb;
		r = COLOR.a;
	}
	vec3 w = pow(abs(normalize(wnor)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float fine = grid(wpos * 0.42, w) - 0.5;
	float wide = grid(wpos * 0.047, w) - 0.5;
	c *= 1.0 + (fine * 1.3 + wide) * grain;
	ALBEDO = c;
	ROUGHNESS = clamp(r + fine * 0.15, 0.05, 1.0);
	SPECULAR = 0.3;
	EMISSION = c * glow;
}
