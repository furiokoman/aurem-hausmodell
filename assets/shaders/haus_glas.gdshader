shader_type spatial;
// Wie haus.gdshader, aber durchscheinend (Glas, Vorhänge, Gitter).
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 color : source_color = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D korn : filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform mat3 uv_m = mat3(1.0);
uniform float rough = 0.88;
uniform float glow = 0.0;
uniform float grain = 0.05;
uniform float alpha = 1.0;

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
	float a = alpha;
	if (use_tex) {
		vec4 t = texture(tex, (uv_m * vec3(UV, 1.0)).xy);
		c *= t.rgb;
		a *= t.a;
	}
	vec3 w = pow(abs(normalize(wnor)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float fine = grid(wpos * 0.42, w) - 0.5;
	float wide = grid(wpos * 0.047, w) - 0.5;
	c *= 1.0 + (fine * 1.3 + wide) * grain;
	ALBEDO = c;
	ROUGHNESS = clamp(rough + fine * 0.15, 0.05, 1.0);
	SPECULAR = 0.3;
	EMISSION = c * glow;
	ALPHA = a;
}
