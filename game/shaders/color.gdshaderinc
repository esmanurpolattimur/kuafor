// Bilgisayardaki çizici doğrusal renkle, tarayıcıdaki ekran rengiyle (sRGB) çalışır ve hiçbir
// şeyi çevirmez. Renkler burada çevrilir ki iki yerde de aynı görünsün.
// srgb: OUTPUT_IS_SRGB

// Resimden okunan renk, hesaba girmeden önce
vec3 from_image(vec3 c, bool srgb) {
	return srgb ? mix(c / 12.92, pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) : c;
}

// Hesaplanan doğrusal renk, ekrana giderken
vec3 shown_color(vec3 c, bool srgb) {
	c = srgb ? max(c, vec3(0.0)) : c;
	return srgb ? mix(c * 12.92, 1.055 * pow(c, vec3(0.41667)) - 0.055, step(0.0031308, c)) : c;
}

// Tarayıcı saydamlığı da sRGB'de karıştırır; koyu ve ince şeyler olduğundan dolgun görünür.
// Bu karşılık, doğrusal karıştırmadaki görünümü geri verir.
float dark_alpha(float a, bool srgb) {
	return srgb ? 1.0 - pow(1.0 - clamp(a, 0.0, 1.0), 0.4545) : a;
}
