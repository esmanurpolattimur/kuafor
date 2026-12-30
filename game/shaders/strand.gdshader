shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
// İnce tüyler: kaş ve kirpik. Kirpikler göz kapağıyla birlikte açık ve kapalı biçimleri arasında geçer.

uniform float lids = 0.0;
uniform float fade = 1.0;

void vertex() {
	VERTEX.xy = mix(VERTEX.xy, CUSTOM0.xy, lids);
}

void fragment() {
	// UV.x tüyün kesitinde: 1 kenar. Şerit biraz geniştir, kenar burada yumuşar.
	float d = abs(UV.x);
	ALPHA = clamp((1.0 - d) / max(fwidth(d), 0.001) + 0.5, 0.0, 1.0) * COLOR.a * fade;
	ALBEDO = COLOR.rgb;
}
