// Sim: her gözde bir pul. x pulun gövdesi, y ışığı o an yansıtıp yansıtmadığı.
float sparkle_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 sparkle(vec2 p, float density, vec2 sway) {
	vec2 g = p * density;
	vec2 cell = floor(g);
	vec2 d = fract(g) - vec2(0.3 + 0.4 * sparkle_hash(cell + 1.3), 0.3 + 0.4 * sparkle_hash(cell + 5.1));
	float size = mix(0.16, 0.42, sparkle_hash(cell + 9.7));
	float body = smoothstep(size, size * 0.55, length(d));
	float turn = sparkle_hash(cell + 2.9) * 6.2832 + dot(sway, vec2(sparkle_hash(cell + 7.7) - 0.5, sparkle_hash(cell + 3.3) - 0.5)) * 9.0;
	// Uzaktan bakınca pullar tek tek seçilmez, ortalama parıltı kalır
	float blur = clamp(length(fwidth(g)) * 0.7, 0.0, 1.0);
	float flash = pow(max(cos(turn), 0.0), 14.0);
	return vec2(mix(body, 0.28, blur), mix(body * flash, 0.05, blur));
}
