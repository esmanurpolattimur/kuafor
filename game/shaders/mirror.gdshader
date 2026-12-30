shader_type canvas_item;
// Aynanın camı: yüzün canlı görüntüsü sağı solu ters, hafif soğuk ve çapraz ışık yansımalı.

void fragment() {
	vec2 v = UV * 2.0 - 1.0;
	float d = length(v);
	vec3 c = texture(TEXTURE, vec2(1.0 - UV.x, UV.y)).rgb;
	c = mix(c, c * vec3(0.95, 0.99, 1.02) + 0.02, 0.7);
	float slant = v.x * 0.75 + v.y;
	c += 0.10 * smoothstep(0.16, 0.10, abs(slant + 0.85)) + 0.06 * smoothstep(0.05, 0.02, abs(slant + 0.55));
	c *= 1.0 - 0.28 * smoothstep(0.80, 1.0, d);
	COLOR = vec4(c, smoothstep(1.0, 1.0 - 2.0 * fwidth(d), d));
}
