shader_type canvas_item;
// Merceğin camı: altındaki yüzeyi büyütür, gözenek tıkaçlarını hacimli tanecikler olarak çizer.
#include "tray_common.gdshaderinc"

const int MAX_BEADS = 96;
uniform vec4 beads[96];                // xy: yüz düzleminde yer, z: yarıçap, w: doğrultu
uniform int bead_count = 0;
uniform vec2 lens_at = vec2(0.0);      // Tepsi pikseli
uniform float radius = 160.0;          // Camın yarıçapı, piksel
uniform float magnify = 3.0;

void fragment() {
	vec2 v = (UV * 2.0 - 1.0);
	float d = length(v);
	float inside = smoothstep(1.0, 1.0 - 2.0 / radius, d);
	// Kenara doğru hafif fıçı bozulması
	vec2 px = lens_at + v * radius / magnify * (1.0 + 0.22 * d * d * d);
	float a;
	vec4 under = surface(px, a);
	vec3 c = mix(vec3(0.09, 0.085, 0.08), under.rgb, under.a);

	vec2 p = face_point(px);
	vec3 light = normalize(vec3(-0.45, -0.65, 0.75));
	// Önce bütün gölgeler, sonra tanecikler: gölge komşu taneciği karartmasın
	float shade = 0.0;
	for (int i = 0; i < bead_count; i++) {
		shade = max(shade, smoothstep(1.5, 0.6, length((beads[i].xy - p) / beads[i].z - vec2(0.30, 0.42))));
	}
	c *= 1.0 - 0.55 * shade * a;
	for (int i = 0; i < bead_count; i++) {
		vec4 b = beads[i];
		vec2 q = (b.xy - p) / b.z;     // ekran yönünde: x sağa, y aşağı
		if (dot(q, q) > 5.0) {
			continue;
		}
		float s = sin(b.w), k = cos(b.w);
		vec2 e = vec2(k * q.x + s * q.y, (k * q.y - s * q.x) * 1.35);
		float r = length(e) + 0.16 * (vnoise(q * 2.3 + b.w * 9.0) - 0.5);
		if (r < 1.0) {
			float h = sqrt(1.0 - r * r);
			vec3 n = normalize(vec3(q * 0.9, h + 0.15));
			float diffuse = max(dot(n, light), 0.0);
			float shine = pow(max(reflect(-light, n).z, 0.0), 26.0);
			vec3 cream = mix(vec3(0.62, 0.50, 0.34), vec3(0.98, 0.93, 0.80), 0.18 + 0.82 * diffuse);
			c = mix(c, cream + 0.28 * shine, smoothstep(1.0, 0.86, r) * a);
		}
	}
	// Cam: kenarda koyulaşma, üstte yumuşak yansıma
	c *= 1.0 - 0.32 * smoothstep(0.72, 1.0, d);
	float gleam = smoothstep(0.90, 0.80, d) * smoothstep(0.62, 0.80, length(v - vec2(0.10, 0.16)));
	c += 0.16 * gleam * smoothstep(0.1, -0.7, v.x + v.y);
	COLOR = vec4(c, inside * COLOR.a);
}
