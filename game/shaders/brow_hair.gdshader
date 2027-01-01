shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
// Kaş telleri: her tel MultiMesh'in bir örneği. Eğri burada kurulur, böylece bir teli
// oynatmak yalnızca onun sekiz sayısını değiştirir.
//   INSTANCE_CUSTOM: açı, boy, adım başına kıvrım, yarıçap
//   COLOR: ton, kesildikten sonra kalan pay, opaklık, vurgu
#include "mask_common.gdshaderinc"
#include "color.gdshaderinc"

uniform bool shadow = false;            // aynı tellerin ciltteki yumuşak gölgesi
uniform sampler2D mask_map : filter_linear, repeat_disable, hint_default_black;

varying vec4 hair;
varying float edge;
varying float seen;

void vertex() {
	hair = COLOR;
	float margin = shadow ? 0.0060 : 0.0012;
	float way = UV.y * hair.g;
	float n = way * 6.0;
	float step_ = INSTANCE_CUSTOM.y / 6.0;
	float a = INSTANCE_CUSTOM.x;
	vec2 p = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		p += vec2(cos(a), sin(a)) * step_ * clamp(n - float(i), 0.0, 1.0);
		a -= INSTANCE_CUSTOM.z;
	}
	float t = INSTANCE_CUSTOM.x - INSTANCE_CUSTOM.z * max(n - 0.5, 0.0);
	// Kökte ince başlar, hemen kalınlaşır, uca doğru sivrilir; kesilen ucu küt kalır
	float w = INSTANCE_CUSTOM.w * (1.0 - 0.88 * pow(way, 1.5)) * mix(0.72, 1.0, smoothstep(0.0, 0.14, way));
	w *= 1.0 + 0.7 * hair.a;
	edge = (w + margin) / w;
	VERTEX = vec3(p + vec2(-sin(t), cos(t)) * UV.x * (w + margin), 0.0);
	if (shadow) {
		VERTEX.xy += vec2(0.0016, -0.0034) * (0.3 + way);
	}
	vec2 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	seen = 1.0 - smoothstep(0.08, 0.25, textureLod(mask_map, mask_uv(root), 0.0).r);
	UV.x *= edge;
}

void fragment() {
	float d = abs(UV.x);
	float way = UV.y * hair.g;
	if (shadow) {
		float soft = 1.0 - d / edge;
		ALBEDO = shown_color(vec3(0.115, 0.035, 0.016), OUTPUT_IS_SRGB);
		ALPHA = dark_alpha(0.17 * soft * soft * hair.b * seen * (1.0 - 0.6 * way), OUTPUT_IS_SRGB);
	} else {
		float f = max(fwidth(d), 0.001);
		// Bir pikselden ince tel kalınlaşmaz, soluklaşır
		float cover = clamp((1.0 - d) / f + 0.5, 0.0, 1.0) * clamp(1.5 / f + 0.18, 0.0, 1.0);
		vec3 c = mix(vec3(0.013, 0.0075, 0.0055), vec3(0.090, 0.036, 0.018), hair.r);
		// Silindir ışığı ve telin sırtındaki ince parıltı
		c *= 0.75 + 0.5 * (1.0 - min(d, 1.0) * min(d, 1.0));
		c += vec3(0.090, 0.050, 0.030) * exp(-20.25 * (way - 0.42) * (way - 0.42)) * smoothstep(0.8, 0.1, abs(UV.x - 0.25)) * (0.4 + hair.r);
		c = mix(c, vec3(0.90, 0.36, 0.10), hair.a * 0.85);
		ALBEDO = shown_color(c, OUTPUT_IS_SRGB);
		ALPHA = dark_alpha(cover * hair.b * seen * mix(1.0, 0.70, smoothstep(0.55, 1.0, way)), OUTPUT_IS_SRGB);
	}
}
