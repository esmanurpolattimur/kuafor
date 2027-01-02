shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// Dönen baş: on iki açıdan işlenmiş kareler 3B ağa giydirilir. Yüzde yapılanlar (makyaj, kaş, kirpik)
// önden çekilen karedeki değişimden gelir.
#include "color.gdshaderinc"
#include "dye.gdshaderinc"

uniform sampler2DArray views : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D front_now : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bald : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D hair_mask : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform bool has_front = false;
uniform float yaw = 0.0;

const float FRAME = 3.5;
const float COUNT = 12.0;
const float PIVOT = 0.20;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

vec3 turned(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a));
}

vec4 seen(float i, float share, vec3 n, bool srgb) {
	float a = i * TAU / COUNT;
	vec2 q = turned(at - vec3(0.0, 0.0, PIVOT), a).xy / FRAME;
	vec4 c = texture(views, vec3(q.x + 0.5, 0.5 - q.y, mod(i, COUNT)));
	float w = (share + 0.0005) * (smoothstep(0.02, 0.35, turned(n, a).z) + 0.002) * smoothstep(0.50, 0.95, c.a);
	return vec4(from_image(c.rgb, srgb) * w, w);
}

void fragment() {
	vec3 n = normalize(facing);
	float f = mod(yaw / TAU * COUNT, COUNT);
	float i = floor(f);
	vec4 sum = seen(i, 1.0 - fract(f), n, OUTPUT_IS_SRGB) + seen(i + 1.0, fract(f), n, OUTPUT_IS_SRGB);
	vec3 col = sum.rgb / max(sum.a, 0.000001);

	// Saç dibi boyanan renge döner
	float lum = dot(col, vec3(0.30, 0.50, 0.20));
	float place = max(smoothstep(0.44, 0.54, at.y), smoothstep(0.10, -0.20, at.z) * smoothstep(-0.50, -0.34, at.y));
	col = recolored(col, root_dye, smoothstep(0.13, 0.06, lum) * place, 0.040);

	vec2 uv = vec2(at.x / FRAME + 0.5, 0.5 - at.y / FRAME);
	vec2 gx = dFdx(uv);        // dalın içinde türev alınmaz
	vec2 gy = dFdy(uv);
	if (has_front && at.z > 0.3 && at.y > -1.0) {
		vec3 now = from_image(textureGrad(front_now, uv, gx, gy).rgb, OUTPUT_IS_SRGB);
		vec3 was = from_image(textureGrad(bald, uv, gx, gy).rgb, OUTPUT_IS_SRGB);
		float w = smoothstep(0.08, 0.34, n.z) * (1.0 - textureGrad(hair_mask, uv, gx, gy).r);
		col *= mix(vec3(1.0), clamp((now + 0.003) / (was + 0.003), 0.0, 4.0), w);
	}
	ALBEDO = shown_color(col, OUTPUT_IS_SRGB);
}
