// Tepsi üstündeki maske parçası. Hem çıplak gözle görünüm hem mercek aynı yüzeyi okur.
#include "mask_common.gdshaderinc"

uniform sampler2D tray : filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_map : filter_linear, repeat_disable, hint_default_black;
uniform bool jelly = false;
uniform sampler2D tint_map : source_color, filter_linear, repeat_disable;
uniform vec2 tray_size = vec2(1200.0, 800.0);
uniform vec2 piece_from = vec2(0.0);   // Parçanın ortası, yüz düzleminde
uniform float ppu = 700.0;             // Bir yüz birimi kaç piksel

// Tepsideki piksel -> yüz düzlemi. Parça ters durduğu için sağı solu yer değiştirir.
vec2 face_point(vec2 px) {
	return piece_from - (px - tray_size * 0.5) / ppu;
}

float piece(vec2 px) {
	vec2 p = face_point(px);
	vec2 uv = mask_uv(p);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	float t = bicubic(mask_map, uv).r;
	t += t * ((vnoise(p * 60.0) - 0.5) * 0.10 + (vnoise(p * 150.0) - 0.5) * 0.05);
	return smoothstep(0.47, 0.53, t);
}

// Tepsi, parçanın gölgesi ve arka yüzü. a: parçanın bu pikseldeki örtüsü
vec4 surface(vec2 px, out float a) {
	vec4 metal = texture(tray, px / tray_size);
	metal.rgb *= 1.22;
	a = piece(px);
	float shadow = 0.0;
	for (int i = 0; i < 8; i++) {
		float ang = float(i) * 0.7854;
		shadow += piece(px - vec2(5.0, 10.0) + 8.0 * vec2(cos(ang), sin(ang)));
	}
	metal.rgb *= 1.0 - 0.55 * shadow / 8.0;
	vec2 p = face_point(px);
	float grain = vnoise(p * 45.0) * 0.5 + vnoise(p * 120.0) * 0.3 + vnoise(p * 310.0) * 0.2;
	vec3 back = mix(vec3(0.095, 0.080, 0.078), vec3(0.205, 0.185, 0.180), grain);
	back += 0.30 * a * (1.0 - piece(px - vec2(1.5, 2.5)));   // Işığa bakan kenarın kalınlığı
	if (jelly) {
		vec4 tint = texture(tint_map, mask_uv(p));
		float body = smoothstep(0.5, 0.95, bicubic(mask_map, mask_uv(p)).r);
		vec3 gel = tint.rgb * (0.80 + 0.22 * grain) + 0.10 * smoothstep(0.62, 0.95, vnoise(p * 6.0 + 3.0));
		gel += vec3(1.0, 0.95, 0.82) * glitter(p) * tint.a * 0.5;
		back = mix(metal.rgb * tint.rgb * 1.25, gel, 0.55 + 0.20 * (1.0 - body));
		back += 0.22 * a * (1.0 - piece(px - vec2(1.5, 2.5)));
	}
	return vec4(mix(metal.rgb, back, a), metal.a);
}
