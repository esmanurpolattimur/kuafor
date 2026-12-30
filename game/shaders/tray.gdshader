shader_type canvas_item;
// Tepsinin çıplak gözle görünümü.
#include "tray_common.gdshaderinc"

uniform sampler2D pore_map : filter_linear_mipmap, repeat_disable, hint_default_black;

void fragment() {
	float a;
	vec2 px = UV * tray_size;
	vec4 c = surface(px, a);
	float dots = smoothstep(0.25, 0.7, texture(pore_map, mask_uv(face_point(px))).r);
	c.rgb = mix(c.rgb, vec3(0.90, 0.86, 0.76), dots * a);
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
