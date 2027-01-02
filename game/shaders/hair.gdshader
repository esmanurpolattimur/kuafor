shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_opaque;
// Canlı saç: her tel, tutamının kılavuz yolunu izler. Dalga, bukle ve kabarıklık tutamın
// sekiz parçasında ayrı tutulur; topuz, açık yol ile toplanmış yol arasındaki geçiştir.
#include "color.gdshaderinc"

uniform sampler2D paths : filter_nearest, repeat_disable;     // üst yarı açık, alt yarı topuz
uniform sampler2D style : filter_nearest, repeat_disable;     // R dalga, G bukle, B kabarıklık, A topuz
uniform int locks = 560;
uniform float shown = 1.0;          // 0: saç toplu dururken çizilmez
uniform float loose = 1.0;          // tokadan çıkarken 0..1
uniform vec4 wind = vec4(0.0);      // xy: üflenen yer, z: güç, w: zaman
uniform float breath = 0.0;
uniform sampler2D dye : filter_nearest, repeat_disable;       // parça başına renk (karekökü)
uniform float cut_to = 1.0;         // 0 kısa, 1 orta, 2 uzun
uniform vec2 turn = vec2(1.0, 0.0); // başın dönüşü: kosinüs, sinüs
uniform bool solid = false;         // baş dönerken gerçek derinlik; önden bakışta saç yüzün önünde ya da arkasındadır
const float PIVOT = 0.20;

const int K = 40;
const float SEGMENTS = 8.0;

varying vec3 along;
varying vec3 outward;
varying vec4 tone;                  // x renk, y derinlik, z boydaki yer, w kesit
varying float seed;
varying float lock_tone;            // her tutamın tonu biraz başka
varying vec3 paint;
varying float bound;                // topuza toplanmış

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

vec3 path(int lock, float t, int kind) {
	float f = clamp(t, 0.0, 1.0) * float(K - 1);
	int i = min(int(f), K - 2);
	float k = f - float(i);
	int row = lock + kind * locks;
	vec3 a = texelFetch(paths, ivec2(max(i - 1, 0), row), 0).xyz;
	vec3 b = texelFetch(paths, ivec2(i, row), 0).xyz;
	vec3 c = texelFetch(paths, ivec2(i + 1, row), 0).xyz;
	vec3 d = texelFetch(paths, ivec2(min(i + 2, K - 1), row), 0).xyz;
	return 0.5 * (2.0 * b + (c - a) * k + (2.0 * a - 5.0 * b + 4.0 * c - d) * k * k + (3.0 * b - a - 3.0 * c + d) * k * k * k);
}

vec4 style_at(int lock, float t) {
	float f = clamp(t * SEGMENTS - 0.5, 0.0, SEGMENTS - 1.001);
	int i = int(f);
	return mix(texelFetch(style, ivec2(i, lock), 0), texelFetch(style, ivec2(i + 1, lock), 0), smoothstep(0.0, 1.0, f - float(i)));
}

vec3 dye_at(int lock, float t) {
	float f = clamp(t * SEGMENTS - 0.5, 0.0, SEGMENTS - 1.001);
	int i = int(f);
	return mix(texelFetch(dye, ivec2(i, lock), 0).rgb, texelFetch(dye, ivec2(i + 1, lock), 0).rgb, f - float(i));
}

// Seçilen boyun yoldaki yeri
float trim_at(int lock, float way) {
	float middle = texelFetch(paths, ivec2(2, lock), 0).w;
	return way > 1.0 ? mix(middle, 1.0, way - 1.0) : mix(texelFetch(paths, ivec2(3, lock), 0).w, middle, way);
}

vec3 turned(vec3 v) {
	return vec3(v.x * turn.x + v.z * turn.y, v.y, v.z * turn.x - v.x * turn.y);
}

// Komşu tutamların dalgası birbirini izler
float root_phase(vec3 p) {
	return p.x * 1.2;
}

// Telin t'deki yeri. who: x tutam, y tel açısı, z tutamdaki uzaklık, w tohum
vec3 place(vec4 who, float cut, float t, out vec3 out_dir) {
	int lock = int(who.x + 0.5);
	vec4 s = style_at(lock, t);
	float bun = smoothstep(0.0, 1.0, max(s.a, 1.0 - loose));
	float free = 1.0 - bun;
	int lead = int(texelFetch(paths, ivec2(1, lock), 0).w + 0.5);
	float r1 = hash(float(lead) + 0.37), r2 = hash(float(lead) * 1.7 + 4.1);
	float own = hash(who.x + 0.37);
	float whole = trim_at(lock, cut_to);
	float long_ = whole / trim_at(lock, 1.0);          // orta boya göre uzunluk
	float u = t * cut * whole;
	float curl = s.g * free, wave = s.r * (1.0 - s.g) * free;
	u *= 1.0 - 0.20 * curl - 0.05 * wave;               // kıvrılan saç kısalır
	float ramp = smoothstep(0.14, 0.46, t * long_);
	// Kıvrılan tutamlar öncülerinin çevresinde toplanır
	vec3 p = mix(path(lock, u, 0), path(lead, u, 0), (0.90 * curl + 0.55 * wave + 0.12 * (1.0 - curl) * (1.0 - wave)) * ramp);
	vec3 tangent = normalize(path(lock, u + 0.03, 0) - path(lock, u - 0.03, 0) + vec3(0.0, -0.0001, 0.0));
	if (bun > 0.001) {
		vec3 q = path(lock, t * mix(0.94, 1.0, cut), 1);
		vec3 qt = path(lock, t + 0.03, 1) - path(lock, t - 0.03, 1);
		q += min(t, 0.0) * 12.0 * (path(lock, 0.05, 1) - path(lock, 0.0, 1)) * 1.6;
		// Kısa saçın topuzu küçük, uzun saçınki dolgun olur
		vec3 ball = vec3(0.0, 1.45, 0.20);
		q = mix(q, ball + (q - ball) * mix(0.74, 1.14, cut_to * 0.5), smoothstep(1.40, 1.50, q.y));
		p = mix(p, q, bun);
		tangent = normalize(mix(tangent, normalize(qt + vec3(0.0001)), bun));
	}
	vec3 center = mix(vec3(0.0, min(p.y, 0.62), 0.25), vec3(0.0, 1.63, 0.22), bun * smoothstep(1.28, 1.60, p.y));
	vec3 n = p - center;
	n = normalize(n - tangent * dot(n, tangent) + vec3(0.0, 0.0, 0.001));
	vec3 b = cross(tangent, n);

	// Tutamın biçimi: dalgada yatay S, buklede burgu
	float wp = 6.2832 * (2.5 * t * long_ + 0.04 * own) + r1 * 0.5 + root_phase(path(lead, 0.0, 0));
	p += (b * sin(wp) * 0.120 + n * (0.7 + cos(wp)) * 0.070) * mix(0.75, 1.25, r2) * wave * ramp;
	float twist = path(lead, 0.5, 0).x > 0.0 ? 1.0 : -1.0;
	float cp = 6.2832 * (3.5 + 1.0 * r1) * t * long_ * twist + r2 * 6.2832 + (own - 0.5) * 0.9;
	float cr = mix(0.095, 0.070, t) * (0.80 + 0.40 * r1);
	p += (b * sin(cp) + n * (0.9 + cos(cp))) * cr * curl * smoothstep(0.22, 0.55, t * long_);

	// Tel, tutamın içinde: düz saçta yayılıp örtü olur, buklede sıkışır
	float spread = mix(0.105, 0.070, wave) * mix(mix(0.65, 1.35, own), 1.0, curl);
	spread = mix(spread, 0.030, curl);
	spread *= mix(1.0, mix(0.50, 0.42, curl), smoothstep(0.50, 1.0, t));
	spread *= 0.55 + 0.45 * smoothstep(0.0, 0.2, t);
	spread = mix(spread, mix(0.100, 0.042, smoothstep(0.0, 0.40, t)), bun);
	vec2 o = vec2(cos(who.y), sin(who.y)) * who.z;
	p += (b * o.x + n * o.y * 0.45) * spread;

	// Hiçbir tel komşusuna tam koşut uzanmaz
	float body = (1.0 - bun) * smoothstep(0.05, 0.5, t) * (1.0 - curl);
	p += (b * sin(t * (3.0 + 4.0 * hash(who.w + 11.0)) + who.w * 40.0) + n * sin(t * 5.0 + who.w * 90.0) * 0.6) * 0.009 * body;
	// Uçlar boyna doğru yumuşakça kıvrılır
	float tuck = smoothstep(0.55, 1.0, t) * smoothstep(0.55, 1.0, t);
	p -= n * (0.11 + 0.05 * own) * tuck * (1.0 - bun) * (1.0 - curl);

	// Kabarıklık: taranmamış telin kendi kıvrımı
	float fz = s.b * (1.0 - 0.75 * bun) * smoothstep(0.02, 0.35, t);
	float fp = t * (8.0 + 6.0 * hash(who.w + 2.0)) + who.w * 6.2832;
	p += (b * sin(fp) + n * cos(fp * 0.83 + who.w * 9.0)) * fz * (0.004 + 0.009 * hash(who.w + 5.0) * hash(who.w + 6.0));
	float stray = step(0.90, hash(who.w * 3.1 + 1.0)) * (0.45 + 0.55 * s.b);
	p += (b * (hash(who.w + 8.0) - 0.5) + n * (0.25 + 0.55 * hash(who.w + 21.0))) * stray * 0.13 * (1.0 - 0.7 * curl) * sin(min(t * 1.6, 1.0) * 1.57) * (1.0 - 0.7 * bun);

	// Sıcak hava teli oynatır
	vec2 blown = turned(p - vec3(0.0, 0.0, PIVOT)).xy - wind.xy;
	float near = wind.z * exp(-dot(blown, blown) * 9.0) * ramp * free;
	p += (b * sin(wind.w * 21.0 + who.w * 6.0 + t * 9.0) + n * (0.6 + 0.4 * sin(wind.w * 17.0 + r1 * 6.0))) * near * 0.030;
	p.x += sin(wind.w * 0.9 + p.y * 1.3) * 0.004 * t * t * free;
	// Buklenin dışa bakan yüzü aydınlık, içe kıvrılan yüzü karanlık
	vec3 coil = b * sin(cp) + n * cos(cp);
	vec3 bend = n + (b * cos(wp) * 0.7 - tangent * sin(wp) * 1.0);
	out_dir = normalize(mix(mix(n, bend, wave * ramp), coil, 0.85 * curl * ramp) + b * o.x * 0.55);
	return p;
}

void vertex() {
	vec4 who = INSTANCE_CUSTOM;
	float t = UV.y;
	float cut = COLOR.r;
	// Teller aynı hizadan değil, saç çizgisine dağılarak başlar
	int lock = int(who.x + 0.5);
	float up = smoothstep(0.0, 1.0, max(texelFetch(style, ivec2(0, lock), 0).a, 1.0 - loose));
	float low = mix(-0.004, -0.030, smoothstep(0.62, 0.74, abs(texelFetch(paths, ivec2(0, lock), 0).x)));
	float first = hash(who.w + 3.0);
	t = mix(mix(0.010 * first, mix(low, 0.050, first * first), up), 1.0, t);
	vec3 n, unused;
	vec3 p = place(who, cut, t, n);
	vec3 a = place(who, cut, max(t - 0.006, 0.0), unused);
	vec3 c = place(who, cut, min(t + 0.006, 1.0), unused);
	p = turned(p - vec3(0.0, 0.0, PIVOT)) + vec3(0.0, 0.0, PIVOT);
	along = turned(normalize(c - a + vec3(0.0, -0.00001, 0.0)));
	outward = turned(n);
	paint = dye_at(lock, max(t, 0.0));
	paint *= paint;
	bool ahead = texelFetch(paths, ivec2(0, lock), 0).w > 0.5;
	vec2 flat_way = along.xy;
	float l = length(flat_way);
	vec2 across = l > 0.02 ? vec2(flat_way.y, -flat_way.x) / l : vec2(1.0, 0.0);
	// Tel bir pikselden ince olmasın: ana görüntü, ayna ve fotoğrafta ayrı ayrı
	float least = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = max(COLOR.g * (1.0 - 0.75 * smoothstep(0.80, 1.0, t)) * (0.20 + 0.80 * smoothstep(0.0, 0.13, t - 0.05 * up * first)), least * 0.5);
	p.xy += across * UV.x * w;
	float deep = clamp(0.5 + 0.5 * who.z * sin(who.y), 0.0, 1.0);
	lock_tone = mix(0.84, 1.16, hash(who.x * 1.3 + 2.0));
	tone = vec4(COLOR.b, deep, t, UV.x);
	seed = who.w;
	bound = up;
	// Öndeki saç yüzün önünde, arkadaki başın arkasında çizilir
	VERTEX = vec3(p.x, p.y + breath, solid ? p.z : (ahead ? 2.0 : -2.9) + p.z * 0.75);
	if (shown < 0.5) {
		VERTEX = vec3(0.0, 0.0, 100.0);
	}
}

float strand_light(vec3 t, vec3 h, float power) {
	float d = dot(t, h);
	return pow(max(1.0 - d * d, 0.0), power * 0.5);
}

void fragment() {
	vec3 t = along / max(length(along), 0.001);
	vec3 n = outward / max(length(outward), 0.001);
	const vec3 V = vec3(0.0, 0.0, 1.0);
	const vec3 KEY = vec3(0.07, 0.50, 0.86);
	float facing = clamp(n.z * 0.5 + 0.5, 0.0, 1.0);
	float pale = max(paint.r, max(paint.g, paint.b));
	vec3 base = paint * mix(1.0, 0.66, smoothstep(0.08, 0.60, pale)) * mix(0.88, 1.22, tone.x) * lock_tone;
	base = mix(base, base * vec3(1.35, 1.22, 1.10), smoothstep(0.5, 1.0, tone.z));
	float key = pow(max(1.0 - pow(dot(t, KEY), 2.0), 0.0), 0.5) * clamp(dot(n, KEY) * 0.65 + 0.35, 0.0, 1.0);
	// Tutamın altında kalan tel gölgededir; dipler de
	float shade = mix(0.58, 1.0, smoothstep(0.05, 0.80, tone.y)) * mix(mix(0.55, 1.05, bound), 1.0, smoothstep(0.0, 0.16, tone.z));
	shade *= mix(0.60, 1.0, smoothstep(0.15, 0.75, facing));
	shade *= mix(1.0, mix(0.84, 1.04, smoothstep(0.05, 0.9, tone.z)), 1.0 - bound);       // dipler koyu, uçlar açık
	// Dağınık ışık ağır basar, parıltı kırıktır: tek parça parlak şerit saçı yağlı gösterir
	vec3 col = base * (0.34 + 1.22 * key);
	float shift = (seed - 0.5) * 0.28 + (lock_tone - 1.0) * 0.5;
	vec3 h = normalize(KEY + V);
	float first = strand_light(normalize(t + n * (0.05 + shift)), h, 70.0);
	float second = strand_light(normalize(t + n * (-0.10 + shift)), h, 20.0);
	float lit = clamp(dot(n, KEY) * 0.8 + 0.3, 0.0, 1.0);
	// Açık saçta parıltı telin rengine karışır, koyuda beyaz kalır
	col += mix(vec3(0.155, 0.130, 0.110), paint * 0.9 + 0.05, smoothstep(0.10, 0.45, pale)) * first * lit * 0.38 * (0.3 + 0.7 * seed);
	col += base * 1.75 * second * lit;
	// Yanlardaki ışık kutuları
	float rim = pow(clamp(abs(n.x), 0.0, 1.0), 3.0) * (1.0 - abs(t.x));
	col += base * 1.1 * rim;
	col *= shade * (1.0 - 0.25 * tone.w * tone.w);
	// Açık renkte parlak yerler beyaza patlamaz
	float high = max(col.r, max(col.g, col.b));
	if (high > 0.35) {
		col *= (0.35 + 0.60 * (1.0 - exp((0.35 - high) / 0.60))) / high;
	}
	// Kıvrılan telde yön sıfırlanabilir; bozuk renk saydam yüzün altından bile sızar
	if (!(dot(col, vec3(1.0)) < 20.0)) {
		col = base * 0.3;
	}
	ALBEDO = shown_color(col, OUTPUT_IS_SRGB);
}
