shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
// Simli eyeliner: renkli jel içinde ayrı ayrı parlayan pullar.
#include "color.gdshaderinc"
#include "sparkle.gdshaderinc"

uniform float lids = 0.0;
uniform vec2 sway = vec2(0.0);           // bakış değiştikçe başka pullar parlar

varying vec2 at;
varying float tall;

void vertex() {
	VERTEX.xy = mix(VERTEX.xy, CUSTOM0.xy, lids);
	at = CUSTOM0.xy;
	tall = CUSTOM0.z;
}

void fragment() {
	float y = UV.x * tall;
	float soft = max(fwidth(y), 0.0006);
	float edge = smoothstep(0.0, soft * 1.6, tall - y) * smoothstep(0.0, soft, y);
	vec3 col = COLOR.rgb * (0.75 + 0.45 * UV.x);
	vec2 s = sparkle(at, 210.0, sway);
	vec2 fine = sparkle(at + 3.7, 360.0, sway * 1.3);
	float g = COLOR.a;
	// Pulun kendi rengi açık; ışığı yakalayan birkaçı beyaza döner
	col = mix(col, COLOR.rgb * 1.7 + 0.05, clamp(s.x + fine.x, 0.0, 1.0) * 0.65 * g);
	col += (COLOR.rgb * 1.3 + vec3(0.55)) * (s.y + 0.6 * fine.y) * g;
	ALBEDO = shown_color(col, OUTPUT_IS_SRGB);
	ALPHA = edge * 0.95;
}
