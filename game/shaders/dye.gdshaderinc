// Saçın işlenmiş görüntüdeki payı boyanın rengine çevrilir; ışığı ve gölgesi kalır.
uniform vec4 root_dye = vec4(0.072, 0.028, 0.014, 0.0);    // saç diplerininki: uçlar boyanınca saç derisi boyanmaz
uniform vec4 hair_dye = vec4(0.072, 0.028, 0.014, 0.0);    // doğrusal renk, w: ne kadarı boyandı

vec3 recolored(vec3 col, vec4 dye, float mask, float usual) {
	float lum = dot(col, vec3(0.30, 0.50, 0.20));
	mask *= smoothstep(0.30, 0.13, lum);       // saç çizgisindeki aydınlık cilt boyanmaz
	vec3 c = dye.rgb * lum / usual;
	// Boyalı saçta parlak yerler beyaza patlamaz
	float high = max(c.r, max(c.g, c.b));
	if (high > 0.35) {
		c *= (0.35 + 0.60 * (1.0 - exp((0.35 - high) / 0.60))) / high;
	}
	return mix(col, c, clamp(mask * dye.w, 0.0, 1.0));
}
