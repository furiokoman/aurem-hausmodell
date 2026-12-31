shader_type spatial;
// Druckwelle in der Luft: verschiebt, was dahinter liegt (nur am PC).
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D bild : hint_screen_texture, filter_linear, repeat_disable;
uniform float kraft = 0.05;
uniform float fade = 1.0;

void fragment() {
	float fr = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rand = pow(1.0 - fr, 2.0) * smoothstep(0.0, 0.18, fr);
	vec2 weg = normalize(NORMAL.xy + 1e-4) * rand * kraft * fade;
	weg.y = -weg.y;
	vec3 c = vec3(texture(bild, SCREEN_UV - weg).r, texture(bild, SCREEN_UV - weg * 1.12).g, texture(bild, SCREEN_UV - weg * 1.24).b);
	ALBEDO = c;
	ALPHA = smoothstep(0.0, 0.05, rand) * step(0.001, fade);
}
