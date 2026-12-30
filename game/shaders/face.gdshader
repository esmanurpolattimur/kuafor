shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_opaque;
// Işığı Blender'da işlenmiş portre + üstüne sürülen maske.
#include "mask_common.gdshaderinc"

uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D eyes_closed : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_normal : filter_linear_mipmap, repeat_disable;
// Göz karesinin portre içindeki yeri: sol üst köşe ve boyut (UV).
uniform vec4 eye_rect = vec4(0.336, 0.276, 0.328, 0.2);
uniform float lids : hint_range(0.0, 1.0) = 0.0;   // 0 açık, 1 kapalı

uniform sampler2D mask_map : filter_linear, repeat_disable, hint_default_black;  // R kalınlık, G kuruluk
uniform vec4 fold = vec4(0.0);                      // kat çizgisi: nokta (xy) ve çekme yönü (zw)
uniform bool detached = false;
uniform float residue = 0.0;                        // soyma sonrası kalan küçük parçalar

const int MAX_DROPS = 32;
uniform vec4 drops[32];                              // xy: yer, z: yarıçap, w: biçim tohumu
uniform int drop_count = 0;

const float FRAME = 3.5;
const vec2 EYE = vec2(0.329, 0.38);
// build_head.py çıktısı: dışa doğru -18..18 mm, 3 mm aralıkla kapak çizgisi (mm)
const float LID_OPEN[13] = float[](-0.65, -0.65, -0.65, 1.33, 2.61, 3.22, 3.53, 3.44, 2.92, 2.12, 0.74, -0.35, -0.35);
const float LID_SHUT[13] = float[](-2.15, -2.15, -2.15, -3.3, -3.7, -4.11, -4.36, -4.44, -4.36, -3.86, -2.92, -1.45, -1.45);

// Seyrek, yuvarlak hatlı küçük parçalar: her hücrede en çok bir tane.
float crumbs(vec2 p) {
	vec2 g = p * 15.0 + 3.0;
	vec2 cell = floor(g);
	if (hash21(cell + 11.0) > 0.20) {
		return 0.0;
	}
	vec2 d = fract(g) - vec2(0.30 + 0.40 * hash21(cell + 23.0), 0.30 + 0.40 * hash21(cell + 37.0));
	float a = 6.283 * hash21(cell + 51.0);
	d = vec2(cos(a) * d.x + sin(a) * d.y, (cos(a) * d.y - sin(a) * d.x) * 1.5);
	float r = mix(0.05, 0.17, pow(hash21(cell + 67.0), 2.0));
	float edge = length(d) + 0.07 * (vnoise(p * 130.0) - 0.5);
	return smoothstep(r + 0.018, r - 0.018, edge);
}

vec3 eye_frame(vec2 uv) {
	return texture(eyes_closed, clamp((uv - eye_rect.xy) / eye_rect.zw, 0.0, 1.0)).rgb;
}

vec3 with_eyelids(vec3 base, vec2 uv, vec2 p) {
	if (lids <= 0.001) {
		return base;
	}
	vec2 d = vec2((abs(p.x) - EYE.x), p.y - EYE.y) * 100.0;   // mm
	float k = clamp((d.x + 18.0) / 3.0, 0.0, 11.999);
	int i = int(k);
	float open_y = mix(LID_OPEN[i], LID_OPEN[i + 1], fract(k));
	float shut_y = mix(LID_SHUT[i], LID_SHUT[i + 1], fract(k));
	float line_y = mix(open_y, shut_y, lids);
	// Kapağın üstü: kapalı kare, kenarı o anki çizgiye gelecek kadar yukarı kaydırılır.
	float pull = (line_y - shut_y) * smoothstep(16.0, 1.0, d.y - line_y);
	vec3 lid = eye_frame(uv + vec2(0.0, pull / 100.0 / FRAME));
	vec3 shut = eye_frame(uv);
	float above = smoothstep(-0.25, 0.25, d.y - line_y + 0.5);
	above *= smoothstep(19.0, 15.0, abs(d.x)) * smoothstep(17.0, 10.0, d.y) * smoothstep(0.0, 0.25, lids);
	vec3 c = mix(base, lid, above);
	// Tamamen kapanınca kirpikler dahil gerçek kapalı kare.
	vec2 e = (uv - eye_rect.xy) / eye_rect.zw;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.06, 0.09), e) * smoothstep(vec2(0.0), vec2(0.06, 0.09), 1.0 - e);
	return mix(c, shut, edge.x * edge.y * smoothstep(0.86, 1.0, lids));
}

// Stüdyo ışık kutularının ıslak yüzeydeki yansıması.
float softbox(vec3 r, vec3 dir, vec2 half_size, float blur) {
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
	vec3 y = cross(dir, x);
	float f = step(0.0, dot(r, dir));
	vec2 q = abs(vec2(dot(r, x), dot(r, y))) - half_size;
	return f * smoothstep(blur, -blur, max(q.x, q.y));
}

// Saydam damla: v, damla içindeki yer (kenar 1). Işık yukarıdan girer, alt kenarda toplanır.
vec3 drop_light(vec3 skin, vec2 v, float d) {
	vec3 n = normalize(vec3(v * 1.05, sqrt(max(1.0 - d * d, 0.0)) + 0.12));
	vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
	vec3 col = skin * (1.0 - 0.26 * smoothstep(-0.1, 0.95, v.y));
	col += skin * 0.34 * smoothstep(0.15, -0.80, v.y) * smoothstep(1.02, 0.70, d);
	col *= 1.0 - 0.34 * smoothstep(0.80, 1.0, d) * smoothstep(-1.1, 0.6, v.y);
	col += 0.90 * softbox(r, normalize(vec3(-0.42, 0.62, 0.66)), vec2(0.15, 0.11), 0.05);
	col += 0.22 * softbox(r, normalize(vec3(0.66, -0.58, 0.48)), vec2(0.20, 0.05), 0.09);
	return col;
}

void fragment() {
	vec4 c = texture(portrait, UV);
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * FRAME;
	float pixel = fwidth(p.y);

	// Damlalar: gölge ciltte kalır, damlanın içi altındaki cildi büyüterek gösterir
	vec2 seen = p;
	vec2 inside = vec2(0.0);
	float drop = 0.0;
	float drop_d = 0.0;
	float drop_shadow = 0.0;
	for (int i = 0; i < drop_count; i++) {
		vec4 w = drops[i];
		vec2 v = (p - w.xy) / w.z;
		if (dot(v, v) > 4.0) {
			continue;
		}
		float ang = atan(v.y, v.x);
		float shape = 1.0 + 0.035 * sin(ang * 2.0 + w.w) + 0.02 * sin(ang * 3.0 + w.w * 2.3);
		v /= shape;
		float d = length(v);
		drop_shadow = max(drop_shadow, smoothstep(1.35, 0.75, length(v - vec2(0.10, -0.24))));
		float a = smoothstep(1.0 + pixel / w.z, 1.0 - pixel / w.z, d);
		if (a > drop) {
			drop = a;
			drop_d = d;
			inside = v;
			seen = w.xy + (p - w.xy) * mix(0.70, 1.0, d * d * d);
		}
	}
	vec3 col = with_eyelids(c.rgb, UV, p);
	col *= mix(vec3(1.0), vec3(0.66, 0.56, 0.53), drop_shadow * 0.75);
	if (drop > 0.0) {
		vec2 suv = vec2(seen.x / FRAME + 0.5, 0.5 - seen.y / FRAME);
		vec3 skin = with_eyelids(textureLod(portrait, suv, 0.0).rgb, suv, seen);
		col = mix(col, drop_light(skin, inside, min(drop_d, 1.0)), drop);
	}

	vec2 muv = mask_uv(p);
	if (all(greaterThan(muv, vec2(0.0))) && all(lessThan(muv, vec2(1.0)))) {
		float ragged = (vnoise(p * 60.0) - 0.5) * 0.10 + (vnoise(p * 150.0) - 0.5) * 0.05;
		vec4 m = bicubic(mask_map, muv);
		float t = m.r + ragged * m.r;
		// Kaldırılan kısım artık ciltte değil.
		float lifted = 0.0;
		if (detached) {
			lifted = 1.0;
		} else if (dot(fold.zw, fold.zw) > 0.0) {
			float s = dot(p - fold.xy, fold.zw) + (vnoise(p * 38.0) - 0.5) * 0.018;
			lifted = smoothstep(0.004, -0.004, s);
		}
		float crumb = crumbs(p) * residue;
		float keep = max(1.0 - lifted, crumb);

		float w = max(fwidth(t), 0.012);
		float cover = smoothstep(0.5 - w, 0.5 + w, t) * keep;
		float shade = smoothstep(0.16, 0.5, t) * (1.0 - cover) * (1.0 - lifted);
		col *= 1.0 - 0.38 * shade;

		if (cover > 0.001) {
			float e = 1.0 / 192.0;
			float hx = smoothstep(0.4, 0.95, bicubic(mask_map, muv + vec2(e, 0.0)).r)
					- smoothstep(0.4, 0.95, bicubic(mask_map, muv - vec2(e, 0.0)).r);
			float hy = smoothstep(0.4, 0.95, bicubic(mask_map, muv - vec2(0.0, e)).r)
					- smoothstep(0.4, 0.95, bicubic(mask_map, muv + vec2(0.0, e)).r);
			float dry = smoothstep(0.15, 0.95, m.g + (vnoise(p * 22.0) - 0.5) * 0.25);
			vec3 n = texture(face_normal, UV).rgb * 2.0 - 1.0;
			// ıslakken spatula dalgası, kuruyunca ince fırça izi
			vec2 q = p - vec2(0.0, 0.12);
			float swirl = length(q * vec2(1.0, 0.8)) * 95.0 + vnoise(p * 9.0) * 5.0;
			vec2 wave = vec2(vnoise(p * 11.0) - 0.5, vnoise(p * 11.0 + 31.0) - 0.5) * 0.52;
			vec2 streak = normalize(q + 0.001) * sin(swirl) * 0.10;
			n = normalize(n + vec3(-vec2(hx, hy) * 1.5 + mix(wave, streak, dry), 0.0));
			vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
			float wet = softbox(r, normalize(vec3(0.12, 0.62, 0.78)), vec2(0.13, 0.20), 0.05)
					+ 0.45 * softbox(r, normalize(vec3(-0.75, 0.35, 0.55)), vec2(0.07, 0.26), 0.05)
					+ 0.35 * softbox(r, normalize(vec3(0.80, 0.25, 0.55)), vec2(0.06, 0.24), 0.05);
			float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.5);
			float lit = clamp(dot(n, normalize(vec3(0.1, 0.55, 0.8))), 0.0, 1.0);
			vec3 wet_c = vec3(0.012, 0.009, 0.010) + vec3(0.95, 0.96, 0.98) * wet + rim * 0.10;
			vec3 dry_c = vec3(0.020, 0.017, 0.017) * (0.7 + 0.7 * lit)
					+ 0.055 * pow(lit, 14.0) + 0.012 * (vnoise(p * 210.0) - 0.4);
			col = mix(col, mix(wet_c, max(dry_c, vec3(0.0)), dry), cover);
		}
	}
	ALBEDO = col;
	ALPHA = c.a;
}
