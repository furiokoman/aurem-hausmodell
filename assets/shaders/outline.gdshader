shader_type spatial;
// Tuschelinie: dieselbe Form, etwas größer, nur von innen sichtbar.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 color : source_color = vec4(0.03, 0.025, 0.06, 1.0);
uniform float width = 0.014;
global uniform float kontur;        // Strichstärke je Grafikstufe

void vertex() {
	VERTEX += NORMAL * width * kontur;
}

void fragment() {
	ALBEDO = color.rgb;
}
