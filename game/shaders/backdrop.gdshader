shader_type spatial;
render_mode unshaded, shadows_disabled;
// Stüdyo fonu: ortası aydınlık, kenarlara doğru yumuşakça koyulaşan kırık beyaz.
uniform vec3 center_color : source_color = vec3(0.87, 0.865, 0.855);
uniform vec3 edge_color : source_color = vec3(0.72, 0.705, 0.69);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float d = length((UV - vec2(0.5, 0.42)) * vec2(1.5, 1.1));
	vec3 c = mix(center_color, edge_color, smoothstep(0.1, 0.95, d));
	// Geçişte bant oluşmasın diye çok hafif gren.
	ALBEDO = c + (hash(FRAGCOORD.xy) - 0.5) / 255.0;
}
