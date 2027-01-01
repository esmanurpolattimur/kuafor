shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
// Ciltteki ılık ağda: bal renginde, yarı saydam, parlak. Bandın aldığı yer görünmez.
#include "color.gdshaderinc"

uniform sampler2D coat : filter_linear, repeat_disable;
uniform vec4 region;                    // xy: sol üst köşe, zw: boy (yüz düzleminde)
uniform vec4 strip = vec4(0.0);         // xy: tutulan ucun ortası, zw: eksen
uniform vec3 strip_size = vec3(0.0);    // boy, en, kalkan uzunluk

varying vec2 plane;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	plane = VERTEX.xy;
}

float height(vec2 p) {
	float h = texture(coat, vec2((p.x - region.x) / region.z, (region.y - p.y) / region.w)).r;
	return h * (0.86 + 0.20 * noise(p * vec2(26.0, 95.0)) + 0.06 * noise(p * 210.0));
}

void fragment() {
	float h = height(plane);
	vec2 e = vec2(0.0035, 0.0);
	vec2 slope = vec2(height(plane + e.xy) - height(plane - e.xy), height(plane + e.yx) - height(plane - e.yx));
	vec3 n = normalize(vec3(-slope * 1.7, 1.0));
	vec3 c = mix(vec3(0.93, 0.55, 0.13), vec3(0.70, 0.30, 0.03), smoothstep(0.3, 1.0, h));
	c *= 0.82 + 0.30 * dot(n, normalize(vec3(-0.4, 0.6, 0.7)));
	float shine = pow(max(dot(n, normalize(vec3(-0.30, 0.42, 0.86))), 0.0), 34.0);
	shine *= smoothstep(0.42, 0.22, length(slope));    // Kaş çizgisindeki dik kenar parıldamasın
	c += vec3(1.0, 0.93, 0.80) * shine * 0.9;
	float a = smoothstep(0.10, 0.34, h) * mix(0.58, 0.80, h) + shine * 0.2 * step(0.2, h);
	vec2 d = plane - strip.xy;
	vec2 q = vec2(dot(d, strip.zw), dot(d, vec2(-strip.w, strip.z)));
	if (q.x > 0.0 && q.x < strip_size.z && abs(q.y) < strip_size.y * 0.5) {
		a = 0.0;
	}
	ALBEDO = shown_color(pow(clamp(c, 0.0, 1.0), vec3(2.2)), OUTPUT_IS_SRGB);
	ALPHA = clamp(a, 0.0, 1.0);
}
