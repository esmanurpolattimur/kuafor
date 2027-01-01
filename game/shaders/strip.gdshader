shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_mix;
// Ağda bandı. x ekseni tutulan uçtan öbür uca gider. Kat çizgisine (lift) kadar olan bölüm
// ters dönüp geriye katlanır ve ağdalı arka yüzünü gösterir.
#include "color.gdshaderinc"

uniform sampler2D coat : filter_linear, repeat_disable;
uniform vec4 region;
uniform vec4 from = vec4(0.0, 0.0, 1.0, 0.0);   // bandın yapıştığı yer: uç ve eksen
uniform vec2 size = vec2(0.4, 0.13);
uniform float lift = 0.0;
uniform float pressed = 0.0;
uniform float laid = 0.0;
uniform float fade = 1.0;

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
	at = VERTEX.xy;
}

float wax(vec2 q) {
	vec2 p = from.xy + from.zw * q.x + vec2(-from.w, from.z) * q.y;
	return laid * smoothstep(0.12, 0.45, texture(coat, vec2((p.x - region.x) / region.z, (region.y - p.y) / region.w)).r);
}

// Dokuma ve hafif tüylü kenar
vec4 cloth(vec2 q, float pixel) {
	float fray = 0.0026 * (noise(vec2(q.x * 420.0, 3.0)) - 0.5) + 0.0016 * (noise(vec2(q.x * 60.0, 9.0)) - 0.5);
	float side = size.y * 0.5 - abs(q.y) + fray;
	float end = min(q.x, size.x - q.x) + 0.0030 * (noise(vec2(q.y * 420.0, 5.0)) - 0.5);
	float a = smoothstep(-pixel, pixel, min(side, end));
	float thread = sin(q.x * 1100.0) * sin(q.y * 1100.0) * clamp(0.0022 / pixel - 0.6, 0.0, 1.0);
	return vec4(vec3(0.90, 0.865, 0.80) * (1.0 + 0.06 * thread), a);
}

void fragment() {
	float pixel = max(fwidth(at.x) + fwidth(at.y), 0.0002);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float held = lift > 0.0 ? 1.0 : 0.0;

	// Yumuşak gölge: katlanan bölümün altında daha geniş
	float right = max(size.x, 2.0 * lift);
	vec2 box = vec2(max(lift - at.x, at.x - right), abs(at.y + 0.006) - size.y * 0.5);
	float gap = length(max(box, vec2(0.0)));
	a = (0.26 + 0.16 * held) * smoothstep(0.016 + 0.020 * held, 0.0, gap);

	a = dark_alpha(a, OUTPUT_IS_SRGB);

	if (at.x >= lift && at.x <= size.x + 0.002) {
		vec4 k = cloth(at, pixel);
		// Bastırdıkça ağda bezden görünür
		float w = wax(at);
		k.rgb = mix(k.rgb, k.rgb * vec3(0.95, 0.70, 0.36), w * pressed * 0.75);
		k.rgb *= 1.0 - 0.45 * held * smoothstep(2.0 * lift + 0.05, 2.0 * lift, at.x);
		c = mix(c, k.rgb, k.a);
		a = max(a, k.a);
	}
	float s = 2.0 * lift - at.x;
	if (lift > 0.0 && at.x >= lift && s >= -0.002) {
		vec4 k = cloth(vec2(s, at.y), pixel);
		float w = wax(vec2(s, at.y));
		float grain = 0.65 * noise(vec2(s * 30.0, at.y * 150.0)) + 0.35 * noise(vec2(s * 120.0, at.y * 260.0));
		vec3 honey = mix(vec3(0.80, 0.41, 0.09), vec3(0.94, 0.60, 0.20), grain * 0.5);
		honey += vec3(0.30, 0.26, 0.18) * smoothstep(0.62, 0.90, grain);
		k.rgb = mix(k.rgb * 0.95, honey, w * 0.90);
		// Kıvrım yuvarlaktır: ortası parlak, kendisi koyu
		float bend = (at.x - lift) / 0.030;
		k.rgb *= mix(0.62, 1.0, smoothstep(0.0, 0.8, bend)) + 0.18 * exp(-12.25 * (bend - 0.55) * (bend - 0.55));
		c = mix(c, k.rgb, k.a);
		a = max(a, k.a);
	}
	ALBEDO = shown_color(pow(clamp(c, 0.0, 1.0), vec3(2.2)), OUTPUT_IS_SRGB);
	ALPHA = a * fade;
}
