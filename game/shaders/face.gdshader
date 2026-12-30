shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_opaque;
// Işığı Blender'da işlenmiş portre. Göz bölgesi üç kare arasında harmanlanır.
uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D eyes_half : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D eyes_closed : source_color, filter_linear_mipmap, repeat_disable;
// Göz karesinin portre içindeki yeri: sol üst köşe ve boyut (UV).
uniform vec4 eye_rect = vec4(0.336, 0.276, 0.328, 0.2);
// 0 açık, 1 kapalı
uniform float lids : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(portrait, UV);
	vec2 e = (UV - eye_rect.xy) / eye_rect.zw;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.06, 0.09), e) * smoothstep(vec2(0.0), vec2(0.06, 0.09), 1.0 - e);
	vec2 inside = clamp(e, 0.0, 1.0);
	vec3 half_c = texture(eyes_half, inside).rgb;
	vec3 closed_c = texture(eyes_closed, inside).rgb;
	vec3 moved = lids < 0.5 ? mix(c.rgb, half_c, lids * 2.0) : mix(half_c, closed_c, lids * 2.0 - 1.0);
	ALBEDO = mix(c.rgb, moved, edge.x * edge.y);
	ALPHA = c.a;
}
