// Maske ızgarasının ortak okuma işlevleri. Koordinatlar yüz düzleminde, 1 birim = 10 cm.
const vec2 MASK_TOP_LEFT = vec2(-1.1, 1.22);
const float MASK_SIZE = 2.2;

vec2 mask_uv(vec2 p) {
	return vec2(p.x - MASK_TOP_LEFT.x, MASK_TOP_LEFT.y - p.y) / MASK_SIZE;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Işıltılı renklerdeki ince pul parıltısı.
float glitter(vec2 p) {
	vec2 g = p * 170.0;
	float pick = hash21(floor(g) + 5.0);
	return step(0.90, pick) * smoothstep(0.42, 0.10, length(fract(g) - 0.5)) * (0.4 + 0.6 * fract(pick * 97.0));
}

// Kaba ızgaradan pürüzsüz kenar için B-spline örnekleme (4 doğrusal okuma).
vec4 bicubic(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 st = uv * size - 0.5;
	vec2 i = floor(st), f = st - i;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1, g1 = w2 + w3;
	vec2 h0 = (i - 0.5 + w1 / g0) / size;
	vec2 h1 = (i + 1.5 + w3 / g1) / size;
	return (textureLod(tex, h0, 0.0) * g0.x + textureLod(tex, vec2(h1.x, h0.y), 0.0) * g1.x) * g0.y
			+ (textureLod(tex, vec2(h0.x, h1.y), 0.0) * g0.x + textureLod(tex, h1, 0.0) * g1.x) * g1.y;
}
