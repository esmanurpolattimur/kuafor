shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
// İnce tüyler: kaş ve kirpik. Kirpikler göz kapağıyla birlikte açık ve kapalı biçimleri arasında geçer.
#include "color.gdshaderinc"

uniform float lids = 0.0;
uniform float fade = 1.0;
uniform float chalk = 0.0;               // kalem izi: ciltte pütürlü kalır

varying vec2 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	VERTEX.xy = mix(VERTEX.xy, CUSTOM0.xy, lids);
	at = VERTEX.xy;
}

void fragment() {
	// UV.x tüyün kesitinde: 1 kenar. Şerit biraz geniştir, kenar burada yumuşar.
	float d = abs(UV.x);
	ALPHA = clamp((1.0 - d) / max(fwidth(d), 0.001) + 0.5, 0.0, 1.0) * COLOR.a * fade;
	if (chalk > 0.0) {
		float grain = 0.6 * noise(at * 620.0) + 0.4 * noise(at * 1500.0);
		ALPHA *= smoothstep(0.12, 0.50, grain + 0.55 * (1.0 - d));
	}
	if (OUTPUT_IS_SRGB) {
		float light = dot(COLOR.rgb, vec3(0.33));
		ALPHA = mix(dark_alpha(ALPHA, true), ALPHA, smoothstep(0.03, 0.4, light));
	}
	ALBEDO = shown_color(COLOR.rgb, OUTPUT_IS_SRGB);
}
