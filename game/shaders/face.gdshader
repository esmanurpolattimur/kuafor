shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_opaque;
// Işığı Blender'da işlenmiş portre + üstüne sürülen maske.
#include "mask_common.gdshaderinc"
#include "color.gdshaderinc"
#include "sparkle.gdshaderinc"
#include "dye.gdshaderinc"

uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bald : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;   // saç açıkken: aynı yüz, saçsız baş
uniform float hair_open = 0.0;
uniform sampler2D hair_mask : filter_linear_mipmap, repeat_disable, hint_default_black;   // R tokalı saç, G saç dipleri
uniform sampler2D eyes_closed : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_normal : filter_linear_mipmap, repeat_disable;
// Göz karesinin portre içindeki yeri: sol üst köşe ve boyut (UV).
uniform vec4 eye_rect = vec4(0.336, 0.276, 0.328, 0.2);
uniform float lids : hint_range(0.0, 1.0) = 0.0;   // 0 açık, 1 kapalı

uniform sampler2D mask_map : filter_linear, repeat_disable, hint_default_black;  // R kalınlık, G kuruluk
uniform bool jelly = false;
uniform bool clay = false;
uniform sampler2D tint_map : source_color, filter_linear, repeat_disable;   // jöle rengi, alfa ışıltı
uniform vec4 fold = vec4(0.0);                      // kat çizgisi: nokta (xy) ve çekme yönü (zw)
uniform bool detached = false;
uniform float residue = 0.0;                        // soyma sonrası kalan küçük parçalar

const int MAX_DROPS = 32;
uniform vec4 drops[32];                              // xy: yer, z: yarıçap, w: biçim tohumu
uniform int drop_count = 0;
uniform vec4 roller = vec4(0.0);                     // xy: yer, z: taşın açısı, w: basınç
uniform sampler2D moist_map : filter_linear, repeat_disable, hint_default_black;

const int MAX_BLEMISHES = 12;
uniform vec4 blemishes[12];                          // xy yer, z yarıçap, w açı
uniform vec4 blemish_look[12];                       // kabarıklık, içindeki, çıkan, kızarıklık
uniform int blemish_count = 0;
const int MAX_PLUGS = 46;
uniform vec4 plugs[46];                              // burundaki küçük tıkalı gözenekler, aynı düzende
uniform vec4 plug_look[46];
uniform int plug_count = 0;
uniform vec3 squeeze = vec3(0.0);                    // sıkılan yer ve gücü

uniform vec2 pads = vec2(0.0);                        // göz pedleri: sol ve sağ, 0..1
uniform vec4 spots[24];                              // alınan tüylerin yerindeki pembelik: xy yer, z tazelik
uniform int spot_count = 0;
uniform vec4 flushes[4];                             // ağda bandının yeri: xy orta, z açı, w tazelik
uniform int flush_count = 0;

// Makyaj (makeup.gd): renkler maskeyle aynı alanda
uniform bool painted = false;
uniform sampler2D base_map : source_color, filter_linear, repeat_disable, hint_default_transparent;    // fondöten, alfa örtme
uniform sampler2D dots_map : source_color, filter_linear, repeat_disable, hint_default_transparent;    // yedirilmemiş noktalar
uniform sampler2D color_map : source_color, filter_linear, repeat_disable, hint_default_transparent;   // allık, far, ruj
uniform sampler2D gloss_map : filter_linear, repeat_disable, hint_default_black;     // R parlatıcı, G ruj
uniform sampler2D glow_map : source_color, filter_linear, repeat_disable, hint_default_transparent;    // ışıltı: aydınlatıcı ve sedefli far
uniform vec2 sway = vec2(0.0);
uniform sampler2D lip_map : filter_linear, repeat_disable, hint_default_black;       // R dudak, G kabarıklık
uniform float finish = 0.35;                         // 0 mat, 1 ışıltılı

const float FRAME = 3.5;
const vec2 EYE = vec2(0.329, 0.38);
// build_head.py çıktısı: dışa doğru -18..18 mm, 3 mm aralıkla kapak çizgisi (mm)
const float LID_OPEN[13] = float[](-0.65, -0.65, -0.65, 1.33, 2.61, 3.22, 3.53, 3.44, 2.92, 2.12, 0.74, -0.35, -0.35);
const float LID_SHUT[13] = float[](-2.15, -2.15, -2.15, -3.3, -3.7, -4.11, -4.36, -4.44, -4.36, -3.86, -2.92, -1.45, -1.45);

// Jelin içindeki seyrek hava kabarcıkları: x parlak halka, y koyu iç
vec2 bubbles(vec2 p) {
	vec2 g = p * 26.0;
	vec2 cell = floor(g);
	if (hash21(cell + 71.0) > 0.16) {
		return vec2(0.0);
	}
	vec2 d = fract(g) - vec2(0.3 + 0.4 * hash21(cell + 3.0), 0.3 + 0.4 * hash21(cell + 13.0));
	float r = mix(0.05, 0.15, hash21(cell + 29.0));
	float k = length(d) / r;
	return vec2(smoothstep(1.15, 0.95, k) * smoothstep(0.60, 0.95, k) * (0.6 + 0.4 * sign(d.y)), smoothstep(1.0, 0.7, k));
}

// Jöle: altındaki cildi renkli cam gibi gösterir; ıslakken parlak, kuruyunca saten.
vec3 jelly_look(vec3 skin, vec4 tint, vec3 n, float t, float dry, float wet, float rim, float lit, vec2 p) {
	float body = smoothstep(0.45, 1.0, t);
	vec3 through = skin * mix(vec3(1.0), tint.rgb * 1.12, 0.72 + 0.22 * body);
	vec3 gel = tint.rgb * (0.38 + 0.62 * lit);
	vec3 c = mix(through, gel, mix(0.34, 0.50, dry) * (0.55 + 0.45 * body));
	vec2 air = bubbles(p) * (1.0 - 0.5 * dry);
	c = c * (1.0 - 0.10 * air.y) + 0.22 * air.x;
	c += vec3(0.90, 0.92, 0.95) * wet * mix(0.85, 0.10, dry);
	c += vec3(0.16) * pow(lit, 16.0) * dry;
	c += tint.rgb * rim * 0.30;
	c += vec3(1.0, 0.95, 0.82) * glitter(p) * tint.a * 0.55;
	return c;
}

// Kuruyan kilin çatlakları: xy en yakın çatlağa doğru yön, z ona uzaklık.
vec3 crack(vec2 p) {
	vec2 g = p * 14.0 + (vec2(vnoise(p * 60.0), vnoise(p * 60.0 + 17.0)) - 0.5) * 0.22;
	vec2 cell = floor(g), f = fract(g), near = vec2(0.0);
	float best = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + 0.1 + 0.8 * vec2(hash21(cell + o + 3.0), hash21(cell + o + 47.0)) - f;
			float d = dot(r, r);
			if (d < best) {
				best = d;
				near = r;
			}
		}
	}
	vec3 found = vec3(0.0, 0.0, 8.0);
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + 0.1 + 0.8 * vec2(hash21(cell + o + 3.0), hash21(cell + o + 47.0)) - f;
			vec2 gap = r - near;
			if (dot(gap, gap) > 0.0001) {
				vec2 way = normalize(gap);
				float d = dot(0.5 * (near + r), way);
				if (d < found.z) {
					found = vec3(way, d);
				}
			}
		}
	}
	return found;
}

const vec3 CLAY_WET = vec3(0.235, 0.240, 0.185);
const vec3 CLAY_DRY = vec3(0.555, 0.560, 0.465);

// Kil: mat ve örtücü; ince yerinde cilt sezilir, kuruyunca açılıp çatlar.
vec3 clay_look(vec3 skin, float t, float dry, float wet, float lit, float bristle, vec2 p) {
	float light = 0.62 + 0.48 * lit;
	vec3 c = mix(CLAY_WET, CLAY_DRY, dry) * light * (0.93 + 0.10 * bristle + 0.07 * vnoise(p * 190.0));
	c += vec3(0.07) * wet * (1.0 - dry);
	c = mix(skin * 0.55 + c * 0.45, c, smoothstep(0.50, 0.80, t + 0.10 * bristle));
	float open = smoothstep(0.55, 1.0, dry);
	if (open > 0.0) {
		vec3 k = crack(p);
		float width = 0.046 * open * (0.15 + 1.1 * vnoise(p * 6.0 + 9.0));
		float line = smoothstep(width, width * 0.45, k.z);
		// Pul kenarları hafif kalkık: ışığa bakan kenar parlar, öteki gölgelenir
		c *= 1.0 + 0.13 * open * dot(k.xy, normalize(vec2(0.15, 1.0))) * smoothstep(width + 0.13, width, k.z);
		c = mix(c, mix(skin * 0.55, CLAY_WET * 0.55, 0.45), line * 0.72);
	}
	return c;
}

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

// Bir ekran pikselinin portredeki boyu. Koşullu dallarda doku bununla okunur: orada kendi türevini
// alan ekran kartları üçgen kenarlarında yanlış ayrıntı düzeyi seçip ızgara izi bırakıyor.
varying flat float texel;

void vertex() {
	texel = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * FRAME);
}

vec3 eye_frame(vec2 uv, bool srgb) {
	return from_image(textureGrad(eyes_closed, clamp((uv - eye_rect.xy) / eye_rect.zw, 0.0, 1.0), vec2(texel / eye_rect.z, 0.0), vec2(0.0, texel / eye_rect.w)).rgb, srgb);
}

vec3 with_eyelids(vec3 base, vec2 uv, vec2 p, bool srgb) {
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
	vec3 lid = eye_frame(uv + vec2(0.0, pull / 100.0 / FRAME), srgb);
	vec3 shut = eye_frame(uv, srgb);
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

// Göz açılınca kapağın boyası da kapakla birlikte toplanır. xy: haritada okunacak yer, z: gözün içinde 0
vec3 on_lid(vec2 p) {
	vec2 d = vec2(abs(p.x) - EYE.x, p.y - EYE.y) * 100.0;
	if (abs(d.x) > 19.0 || d.y > 15.0 || d.y < -6.0) {
		return vec3(p, 1.0);
	}
	float k = clamp((d.x + 18.0) / 3.0, 0.0, 11.999);
	int i = int(k);
	float shut_y = mix(LID_SHUT[i], LID_SHUT[i + 1], fract(k));
	float line_y = mix(mix(LID_OPEN[i], LID_OPEN[i + 1], fract(k)), shut_y, lids);
	float side = smoothstep(19.0, 16.0, abs(d.x));
	float y = d.y > line_y ? mix(shut_y, 15.0, (d.y - line_y) / (15.0 - line_y)) : d.y;
	float inside = smoothstep(shut_y - 0.5, shut_y + 0.2, d.y) * smoothstep(line_y + 0.25, line_y - 0.35, d.y) * side;
	return vec3(p.x, EYE.y + mix(d.y, y, side) / 100.0, 1.0 - inside * smoothstep(0.0, 0.6, line_y - shut_y));
}

vec2 lip_uv(vec2 p) {
	return vec2(p.x + 0.36, -0.14 - p.y) / vec2(0.72, 0.36);
}

// Yedirilmiş makyaj. Cildin kendi ışığı ve dokusu altta kalır, yalnız rengi değişir.
vec3 with_makeup(vec3 col, vec2 uv, vec2 p, bool srgb) {
	vec3 lid = on_lid(p);
	vec2 muv = mask_uv(lid.xy);
	if (any(lessThan(muv, vec2(0.0))) || any(greaterThan(muv, vec2(1.0)))) {
		return col;
	}
	const vec3 GRAY = vec3(0.30, 0.50, 0.20);
	vec4 base = bicubic(base_map, muv);
	base.rgb = from_image(base.rgb, srgb);
	float cover = base.a * lid.z;
	if (cover > 0.004) {
		vec3 low = vec3(0.0);
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(float(i % 2) - 0.5, float(i / 2) - 0.5) * 0.016;
			low += from_image(textureLod(portrait, uv + o, 4.5).rgb, srgb) * 0.25;
		}
		vec2 e = vec2(abs(p.x) - EYE.x, p.y - EYE.y - 0.01) / vec2(0.24, 0.13);
		low = mix(col, low, smoothstep(0.75, 1.15, length(e)));
		float soft = dot(low, GRAY);
		float fine = dot(col, GRAY) / max(soft, 0.01);
		float light = pow(soft / 0.400, mix(0.80, 1.0, finish));
		// Leke ve çil kapanır, gözenek dokusu hafifçe kalır
		vec3 even = base.rgb * light * mix(1.0, clamp(fine, 0.90, 1.30), 0.55);
		col = mix(col, even, cover);
	}
	vec2 luv = lip_uv(p);
	vec2 lip = texture(lip_map, clamp(luv, 0.0, 1.0)).rg;
	vec2 shine = bicubic(gloss_map, muv).rg;
	vec4 tint = bicubic(color_map, muv);
	tint.rgb = from_image(tint.rgb, srgb);
	tint.a *= lid.z;
	if (tint.a > 0.004) {
		float lum = dot(col, GRAY);
		// Toz ve sıvı renk cildin ışığıyla çarpılır; ruj daha örtücüdür
		vec3 powder = mix(tint.rgb * lum / 0.400, col * tint.rgb * 1.7, 0.5);
		vec3 cream = tint.rgb * (0.30 + 0.70 * clamp(lum / 0.235, 0.0, 1.9));
		float stain = smoothstep(0.02, 0.55, shine.y);
		float a = mix(tint.a, smoothstep(0.10, 0.75, tint.a) * 0.95, stain);
		col = mix(col, mix(powder, cream, max(stain, lip.x)), a);
	}
	vec4 glow = bicubic(glow_map, muv);
	float amount = glow.a * lid.z;
	if (amount > 0.004) {
		glow.rgb = from_image(glow.rgb, srgb);
		vec3 n = normalize(textureGrad(face_normal, uv, vec2(texel, 0.0), vec2(0.0, texel)).rgb * 2.0 - 1.0);
		float catch_light = 0.45 + 0.9 * pow(max(dot(n, normalize(vec3(sign(p.x) * 0.22, 0.34, 0.91))), 0.0), 9.0);
		float lum = smoothstep(0.03, 0.40, dot(col, GRAY));
		vec2 e = vec2(abs(p.x) - EYE.x, p.y - EYE.y - 0.03) / vec2(0.25, 0.13);
		float metal = 1.0 - smoothstep(0.85, 1.15, length(e));
		// Kapaktaki pul iri ve belirgin, yanaktaki toz gibi ince
		vec2 flake = sparkle(lid.xy, mix(430.0, 300.0, metal), sway);
		col = mix(col, glow.rgb * (0.30 + 0.75 * lum), amount * mix(0.10, 0.34, metal));
		col += glow.rgb * amount * catch_light * lum * mix(0.17, 0.15, metal);
		col += (glow.rgb + 0.15) * amount * (flake.y * mix(0.35, 0.95, metal) + flake.x * mix(0.02, 0.07, metal)) * lum;
	}
	float wet = smoothstep(0.08, 0.8, shine.x) * lip.x;
	if (wet > 0.0) {
		vec2 e = vec2(2.2) / vec2(512.0, 256.0);
		vec2 slope = vec2(texture(lip_map, luv + vec2(e.x, 0.0)).g - texture(lip_map, luv - vec2(e.x, 0.0)).g,
				texture(lip_map, luv - vec2(0.0, e.y)).g - texture(lip_map, luv + vec2(0.0, e.y)).g);
		float ridge = vnoise(vec2(p.x * 95.0, p.y * 16.0)) - 0.5;
		vec3 n = normalize(vec3(-slope.x * 2.0 + ridge * 0.16 - p.x * 0.9, -slope.y * 3.0 + ridge * 0.08, 1.0));
		vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
		float spark = softbox(r, normalize(vec3(-0.16, 0.50, 0.84)), vec2(0.20, 0.085), 0.07)
				+ 0.55 * softbox(r, normalize(vec3(0.42, 0.30, 0.84)), vec2(0.07, 0.15), 0.07)
				+ 0.28 * softbox(r, normalize(vec3(0.0, -0.45, 0.88)), vec2(0.34, 0.05), 0.08);
		col = mix(col, col * (0.55 + 0.55 * col), wet * 0.55);
		col += vec3(1.0, 0.96, 0.94) * wet * (0.62 * spark + 0.035);
	}
	return col;
}

// Yedirilmemiş noktalar: küçük, kabarık, ıslak damlacıklar
vec3 with_dots(vec3 col, vec2 p, bool srgb) {
	vec2 muv = mask_uv(p);
	if (any(lessThan(muv, vec2(0.0))) || any(greaterThan(muv, vec2(1.0)))) {
		return col;
	}
	vec4 d = bicubic(dots_map, muv);
	if (d.a < 0.06) {
		return col;
	}
	d.rgb = from_image(d.rgb, srgb);
	float e = 0.6 / 192.0;
	vec2 slope = vec2(bicubic(dots_map, muv + vec2(e, 0.0)).a - bicubic(dots_map, muv - vec2(e, 0.0)).a,
			bicubic(dots_map, muv - vec2(0.0, e)).a - bicubic(dots_map, muv + vec2(0.0, e)).a);
	float body = smoothstep(0.26, 0.38, d.a);
	col *= 1.0 - 0.30 * smoothstep(0.06, 0.30, d.a) * (1.0 - body);
	vec3 n = normalize(vec3(-slope * 2.6, 1.0));
	vec3 look = d.rgb * (0.62 + 0.42 * dot(n, normalize(vec3(-0.25, 0.6, 0.76))));
	look += vec3(0.45) * pow(max(dot(n, normalize(vec3(-0.28, 0.42, 0.86))), 0.0), 70.0);
	return mix(col, look, body * 0.96);
}

// Sivilceler: kızarık hale, kabarık uç, içindeki beyazlık ve sıkınca çıkan ince kıvrım
vec3 one_blemish(vec3 col, vec2 p, float pixel, vec4 b, vec4 s, float dark) {
	vec2 v = (p - b.xy) / b.z;
	float d2 = dot(v, v);
	if (d2 > 20.0) {
		return col;
	}
	float d = sqrt(d2);
	float soft = pixel / b.z;
	float uneven = 0.85 + 0.30 * vnoise(p * 55.0);
	col = mix(col, col * vec3(1.05, 0.56, 0.52), 0.85 * s.w * exp(-d2 * 0.34 * uneven));
	// Kubbenin yukarı bakan yamacı ışık alır, aşağı bakanı gölgede kalır
	vec2 dir = v / max(d, 0.001);
	float slope = 1.5 * d * exp(-d2 * 0.62) * s.x;
	col *= 1.0 + 0.40 * slope * (dir.y * 0.92 + dir.x * 0.18);
	col += vec3(0.13, 0.11, 0.10) * s.x * exp(-dot(v - vec2(0.12, 0.62), v - vec2(0.12, 0.62)) * 5.0);
	float tip = 0.40 * sqrt(s.y);
	if (tip > 0.0) {
		float in_tip = smoothstep(tip + 0.20 + soft, tip - 0.24 - soft, d * (0.84 + 0.32 * vnoise(p * 90.0)));
		vec3 cream = mix(mix(vec3(0.74, 0.56, 0.34), col * 1.25, 0.30), vec3(0.10, 0.055, 0.035), dark) * (1.0 + 0.10 * v.y / max(tip, 0.01));
		col = mix(col, cream, 0.90 * in_tip);
		col += vec3(0.16) * in_tip * exp(-dot(v - vec2(0.05, 0.16), v - vec2(0.05, 0.16)) * 38.0);
	} else {
		col *= 1.0 - 0.55 * smoothstep(0.30 + soft, 0.08, d) * smoothstep(0.0, 0.30, s.x);
	}
	if (s.z > 0.0) {
		vec2 ax = vec2(cos(b.w), sin(b.w));
		vec2 q = vec2(dot(v, ax), dot(v, vec2(-ax.y, ax.x)));
		float len = 1.9 * s.z;
		float x = clamp(q.x, 0.0, len);
		vec2 off = q - vec2(x, 0.24 * sin(x * 2.4));
		float fat = 0.27 - 0.07 * x / 1.9;
		float far = length(off);
		float body = smoothstep(fat + soft, fat - soft, far);
		col *= 1.0 - 0.38 * smoothstep(fat + 0.28, fat, length(off + vec2(ax.y, ax.x) * 0.10)) * (1.0 - body);
		vec2 up = (ax * off.x + vec2(-ax.y, ax.x) * off.y) / fat;
		vec3 paste = vec3(0.84, 0.72, 0.48) * (0.80 + 0.26 * up.y);
		paste += vec3(0.30) * exp(-dot(up - vec2(0.10, 0.45), up - vec2(0.10, 0.45)) * 9.0);
		col = mix(col, paste, body);
	}
	return col;
}

vec3 with_blemishes(vec3 col, vec2 p, float pixel) {
	for (int i = 0; i < blemish_count; i++) {
		col = one_blemish(col, p, pixel, blemishes[i], blemish_look[i], 0.0);
	}
	if (abs(p.x) < 0.20 && abs(p.y - 0.15) < 0.20) {
		for (int i = 0; i < plug_count; i++) {
			// Kimi açık, kimi kararmış uçlu
			col = one_blemish(col, p, pixel, plugs[i], plug_look[i], 0.85 * step(3.6, plugs[i].w));
		}
	}
	// Halkanın bastığı yerde cilt çöker, ortası gerilip ağarır
	if (squeeze.z > 0.0) {
		vec2 v = (p - squeeze.xy) * vec2(1.0, 0.84);
		float ring = (length(v) - 0.050) / 0.020;
		col *= 1.0 - 0.30 * squeeze.z * exp(-ring * ring);
		col = mix(col, col * vec3(1.06, 1.03, 1.0), 0.6 * squeeze.z * smoothstep(0.050, 0.030, length(v)));
	}
	return col;
}

void fragment() {
	vec4 c = texture(portrait, UV);
	if (hair_open > 0.0) {
		vec4 b = textureGrad(bald, UV, vec2(texel, 0.0), vec2(0.0, texel));
		float a = mix(c.a, b.a, hair_open);
		c = vec4(mix(c.rgb * c.a, b.rgb * b.a, hair_open) / max(a, 0.001), a);
	}
	c.rgb = from_image(c.rgb, OUTPUT_IS_SRGB);
	if (hair_dye.w > 0.0 || root_dye.w > 0.0) {
		vec2 strands = textureGrad(hair_mask, UV, vec2(texel, 0.0), vec2(0.0, texel)).rg;
		c.rgb = recolored(c.rgb, mix(hair_dye, root_dye, hair_open), mix(strands.x, strands.y, hair_open), mix(0.050, 0.040, hair_open));
	}
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * FRAME;
	float pixel = fwidth(p.y);

	// Rulonun altında cilt çöker: çevresi içeri çekilir, ışığa sırtını dönen yamaç koyulaşır
	vec2 uv = UV;
	float dent = 1.0;
	vec3 base = c.rgb;
	if (roller.w > 0.0 && distance(p, roller.xy) < 0.60) {
		vec2 ax = vec2(cos(roller.z), sin(roller.z));
		vec2 v = p - roller.xy;
		vec2 l = vec2(dot(v, ax), dot(v, vec2(-ax.y, ax.x)));
		l.x -= clamp(l.x, -0.10, 0.10);
		float far = length(l);
		vec2 away = (ax * l.x + vec2(-ax.y, ax.x) * l.y) / max(far, 0.0001);
		float slope = far / 0.13 * exp(0.5 - 0.5 * far * far / 0.0169);
		dent -= roller.w * (0.40 * exp(-far * far / 0.0170) + 0.24 * slope * (away.y - away.x * 0.25) * smoothstep(0.36, 0.20, far));
		p += away * 0.045 * slope * roller.w;
		uv = vec2(p.x / FRAME + 0.5, 0.5 - p.y / FRAME);
		// Yüzün dışına taşan okuma siyah kenar bırakmasın
		vec4 pulled = textureGrad(portrait, uv, dFdx(UV), dFdy(UV));
		base = mix(c.rgb, from_image(pulled.rgb, OUTPUT_IS_SRGB), smoothstep(0.90, 1.0, pulled.a));
	}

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
	vec3 col = with_eyelids(base, uv, p, OUTPUT_IS_SRGB);
	if (blemish_count > 0) {
		col = with_blemishes(col, p, pixel);
	}
	if (painted) {
		col = with_makeup(col, uv, p, OUTPUT_IS_SRGB);
	}

	for (int i = 0; i < spot_count; i++) {
		vec2 v = p - spots[i].xy;
		float r = dot(v, v) / 0.00022;
		if (r < 6.0) {
			col = mix(col, col * vec3(1.02, 0.66, 0.62), 0.60 * spots[i].z * exp(-r));
			col *= 1.0 - 0.45 * spots[i].z * smoothstep(0.0025, 0.0012, length(v));
		}
	}

	for (int i = 0; i < flush_count; i++) {
		vec2 v = p - flushes[i].xy;
		float c = cos(flushes[i].z), s = sin(flushes[i].z);
		vec2 q = abs(vec2(v.x * c + v.y * s, v.y * c - v.x * s)) - vec2(0.17, 0.035);
		float near = smoothstep(0.055, 0.0, length(max(q, vec2(0.0))));
		// Kaş kılları kızarmaz, yalnız cilt
		near *= smoothstep(0.16, 0.34, dot(col, vec3(0.333)));
		col = mix(col, col * vec3(1.03, 0.80, 0.77), 0.75 * near * smoothstep(0.0, 0.6, flushes[i].w));
	}

	// Göz pedi: kapalı kirpiklerin altında duran hilal jel; doğal kirpikler üstünde kalır
	float pad_on = p.x < 0.0 ? pads.x : pads.y;
	if (pad_on > 0.0 && abs(abs(p.x) - EYE.x - 0.012) < 0.23 && abs(p.y - 0.27) < 0.14) {
		vec2 d = vec2(abs(p.x) - EYE.x, p.y - EYE.y + (1.0 - pad_on) * 0.05);
		float top = -0.0425 + 1.05 * (d.x - 0.012) * (d.x - 0.012);
		float wide = (d.x - 0.012) / 0.195;
		float depth = 0.118 * sqrt(max(1.0 - wide * wide, 0.0));
		float from_top = top - d.y;
		float inner = min(from_top, (depth - from_top) * 0.9);
		float body = smoothstep(-pixel, pixel, inner) * step(abs(wide), 0.999);
		float under = smoothstep(-0.016, 0.004, inner + 0.004) * (1.0 - body) * smoothstep(1.0, 0.86, abs(wide));
		float lash = smoothstep(0.20, 0.07, dot(col, vec3(0.333))) * smoothstep(0.045, 0.030, from_top);
		float rise = smoothstep(0.0, 0.022, inner);
		vec3 gel = vec3(0.70, 0.60, 0.58) * (0.80 + 0.20 * rise) + 0.05 * vnoise(p * 60.0);
		// Üst kenarda ince ışık, yüzeyde yumuşak kutu yansıması
		gel += vec3(0.30) * smoothstep(0.004, 0.010, inner) * smoothstep(0.020, 0.010, inner) * smoothstep(0.03, 0.0, from_top);
		gel += vec3(0.16) * smoothstep(0.022, 0.006, abs(from_top - 0.045 - 0.10 * wide * wide)) * smoothstep(0.75, 0.35, abs(wide + 0.15));
		col *= 1.0 - 0.30 * under * pad_on;
		col = mix(col, mix(gel, col, 0.10), body * pad_on * (1.0 - lash));
	}

	// Yedirilmiş serum: cilt biraz doygunlaşır, kabartısı ışık alır
	vec2 wuv = mask_uv(p);
	float moist = 0.0;
	if (all(greaterThan(wuv, vec2(0.0))) && all(lessThan(wuv, vec2(1.0)))) {
		moist = bicubic(moist_map, wuv).r;
		if (painted) {
			// Işıltılı bitiş: cilt nemli gibi parlar
			moist = max(moist, 0.75 * max(finish - 0.35, 0.0) * texture(base_map, wuv).a * on_lid(p).z);
		}
	}
	if (moist > 0.004) {
		// Su tabakası ince kabartıyı örter: normal, çevresinin ortalamasıdır
		vec3 n = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.0472;
			n += textureGrad(face_normal, uv + 0.0045 * vec2(cos(ang), sin(ang)), vec2(texel, 0.0), vec2(0.0, texel)).rgb * 2.0 - 1.0;
		}
		n = normalize(n);
		float gloss = pow(max(dot(n, normalize(vec3(0.0, 0.34, 0.94))), 0.0), 60.0)
				+ pow(max(dot(n, normalize(vec3(0.52, 0.16, 0.84))), 0.0), 46.0)
				+ pow(max(dot(n, normalize(vec3(-0.52, 0.16, 0.84))), 0.0), 46.0);
		// Gözenek dokusu parlaklığı ince ince böler; burun kıvrımı gibi koyu yerler parlamaz
		float grain = 0.85 + 0.45 * vnoise(p * 210.0) * vnoise(p * 120.0 + 9.0);
		float lum = smoothstep(0.12, 0.45, dot(col, vec3(0.33)));
		col = mix(col, col * mix(vec3(1.0), col, 0.35), 0.55 * moist);
		col += vec3(0.27, 0.245, 0.22) * (0.10 + gloss) * grain * lum * moist;
	}
	col *= mix(vec3(1.0), vec3(0.66, 0.56, 0.53), drop_shadow * 0.75);
	if (drop > 0.0) {
		vec2 suv = vec2(seen.x / FRAME + 0.5, 0.5 - seen.y / FRAME);
		vec3 skin = with_eyelids(from_image(textureLod(portrait, suv, 0.0).rgb, OUTPUT_IS_SRGB), suv, seen, OUTPUT_IS_SRGB);
		if (blemish_count > 0) {
			skin = with_blemishes(skin, seen, pixel);
		}
		col = mix(col, drop_light(skin, inside, min(drop_d, 1.0)), drop);
	}
	if (painted) {
		col = with_dots(col, p, OUTPUT_IS_SRGB);
	}
	col *= dent;

	vec2 muv = mask_uv(p);
	if (all(greaterThan(muv, vec2(0.0))) && all(lessThan(muv, vec2(1.0)))) {
		float ragged = (vnoise(p * 60.0) - 0.5) * 0.10 + (vnoise(p * 150.0) - 0.5) * 0.05;
		vec4 m = bicubic(mask_map, muv);
		float t = m.r + ragged * m.r;
		float bristle = 0.0;
		if (clay) {
			// Fırça ve sünger izi: burun çevresinde kavis çizen ince teller
			vec2 b = vec2(length(p - vec2(0.0, 0.10)) * 75.0 + vnoise(p * 7.0) * 9.0, atan(p.y - 0.10, p.x) * 5.0);
			bristle = vnoise(b) + 0.5 * vnoise(b * vec2(2.7, 1.0) + 40.0) - 0.75;
			t += bristle * 0.20 * m.r * (1.0 - 0.6 * smoothstep(0.6, 1.0, m.r));
		}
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

		float w = clamp(fwidth(t), 0.012, 0.40);       // dalın kenarında türev bozuk çıkabilir
		float cover = smoothstep(0.5 - w, 0.5 + w, t) * keep;
		float shade = smoothstep(0.16, 0.5, t) * (1.0 - cover) * (1.0 - lifted);
		if (jelly) {
			// Jel ışığı geçirir: gölgesi hafif ve kendi renginde
			col *= mix(vec3(1.0), 0.80 + 0.20 * from_image(texture(tint_map, muv).rgb, OUTPUT_IS_SRGB), shade * 0.8);
		} else if (clay) {
			// Eşiğin altında kalan sulu kil izi
			float film = smoothstep(0.10, 0.5, t) * (0.40 + 0.35 * bristle) * (1.0 - cover);
			col = mix(col, mix(CLAY_WET, CLAY_DRY, 0.35 + 0.4 * m.g), clamp(film, 0.0, 0.6));
		} else {
			col *= 1.0 - 0.38 * shade;
		}

		if (cover > 0.001) {
			float e = 1.0 / 192.0;
			float hx = smoothstep(0.4, 0.95, bicubic(mask_map, muv + vec2(e, 0.0)).r)
					- smoothstep(0.4, 0.95, bicubic(mask_map, muv - vec2(e, 0.0)).r);
			float hy = smoothstep(0.4, 0.95, bicubic(mask_map, muv - vec2(0.0, e)).r)
					- smoothstep(0.4, 0.95, bicubic(mask_map, muv + vec2(0.0, e)).r);
			float dry = smoothstep(0.15, 0.95, m.g + (vnoise(p * 22.0) - 0.5) * 0.25);
			vec3 n = textureGrad(face_normal, UV, vec2(texel, 0.0), vec2(0.0, texel)).rgb * 2.0 - 1.0;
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
			vec3 look = mix(wet_c, max(dry_c, vec3(0.0)), dry);
			if (jelly) {
				vec4 tint = texture(tint_map, muv);
				tint.rgb = from_image(tint.rgb, OUTPUT_IS_SRGB);
				look = jelly_look(col, tint, n, t, dry, wet, rim, lit, p);
			}
			if (clay) {
				look = clay_look(col, t, dry, wet, lit, bristle, p);
			}
			col = mix(col, look, cover);
		}
	}
	ALBEDO = shown_color(col, OUTPUT_IS_SRGB);
	ALPHA = c.a;
}
