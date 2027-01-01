shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
// Katlanan maske parçası: kat çizgisinin ötesine yansıtılmış arka yüz ve altındaki gölge.
#include "mask_common.gdshaderinc"
#include "color.gdshaderinc"

uniform sampler2D mask_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D pore_map : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec4 fold = vec4(0.0);
uniform bool jelly = false;
uniform sampler2D tint_map : source_color, filter_linear, repeat_disable;
uniform float stretch = 1.0;           // Kalkan kısım çekme yönünde bu kadar uzar
uniform bool detached = false;
// Kopan parça: merkez, dönüş, ölçek
uniform vec2 piece_from = vec2(0.0);
uniform vec2 piece_at = vec2(0.0);
uniform float piece_angle = 0.0;
uniform vec2 piece_scale = vec2(1.0);
uniform float fade = 1.0;

varying vec2 plane;

void vertex() {
	plane = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
}

// Ekrandaki noktaya, maskenin hangi noktasının arka yüzü geliyor?
vec2 source_of(vec2 q) {
	if (detached) {
		vec2 d = q - piece_at;
		float s = sin(-piece_angle), c = cos(-piece_angle);
		d = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
		d /= piece_scale;
		return piece_from + vec2(-d.x, d.y);
	}
	return q - (1.0 + 1.0 / stretch) * dot(q - fold.xy, fold.zw) * fold.zw;
}

float coverage(vec2 q) {
	vec2 p = source_of(q);
	vec2 uv = mask_uv(p);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	float side = detached ? 1.0 : smoothstep(0.003, -0.003, dot(p - fold.xy, fold.zw));
	float t = bicubic(mask_map, uv).r;
	t += t * ((vnoise(p * 60.0) - 0.5) * 0.10 + (vnoise(p * 150.0) - 0.5) * 0.05);
	return smoothstep(0.47, 0.53, t) * side;
}

void fragment() {
	if (!detached && dot(fold.zw, fold.zw) == 0.0) {
		discard;
	}
	vec2 q = plane;
	float a = coverage(q);
	float shadow = 0.0;
	for (int i = 0; i < 6; i++) {
		float ang = float(i) * 1.047;
		shadow += coverage(q + vec2(-0.012, 0.030) + 0.022 * vec2(cos(ang), sin(ang)));
	}
	shadow = shadow / 6.0 * (jelly ? 0.26 : 0.42);

	vec2 p = source_of(q);
	float grain = vnoise(p * 45.0) * 0.6 + vnoise(p * 120.0) * 0.4;
	vec3 c = vec3(0.017, 0.016, 0.018) + 0.022 * grain;
	float solid = 1.0;
	if (jelly) {
		// Arka yüz: ışığı geçiren, saten parlaklıkta renkli jel. Gerildikçe incelir.
		vec4 tint = texture(tint_map, mask_uv(p));
		tint.rgb = from_image(tint.rgb, OUTPUT_IS_SRGB);
		float edge = 1.0 - smoothstep(0.5, 0.95, bicubic(mask_map, mask_uv(p)).r);
		c = tint.rgb * (0.70 + 0.16 * grain + 0.28 * edge);
		c += vec3(0.22) * smoothstep(0.62, 0.95, vnoise(q * 7.0 + 3.0)) + vec3(1.0, 0.95, 0.82) * glitter(p) * tint.a * 0.5;
		solid = mix(0.80, 0.95, edge) - 0.45 * clamp(stretch - 1.0, 0.0, 0.5);
	}
	float pores = texture(pore_map, mask_uv(p)).r;
	c = mix(c, vec3(0.80, 0.74, 0.60), smoothstep(0.25, 0.7, pores));
	if (!detached) {
		// Kıvrım: silindir gibi yuvarlanır, sırtında ince parlak hat
		float s = dot(q - fold.xy, fold.zw);
		c *= mix(jelly ? 0.80 : 0.55, 1.0, smoothstep(0.0, 0.10, s));
		c += vec3(0.34) * smoothstep(0.0055, 0.0, abs(s - 0.009)) * (0.6 + 0.4 * vnoise(p * 30.0));
	}
	// ince kenar kalınlığı
	float rim = coverage(q + vec2(0.0, 0.008));
	c += vec3(0.16) * a * (1.0 - rim);
	a *= solid;
	shadow = dark_alpha(shadow, OUTPUT_IS_SRGB);
	float alpha = a + shadow * (1.0 - a);
	ALBEDO = OUTPUT_IS_SRGB ? shown_color(c, true) * a / max(alpha, 0.001) : c * a / max(alpha, 0.001);
	ALPHA = alpha * fade;
}
