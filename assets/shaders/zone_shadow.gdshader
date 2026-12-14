// Bayangan lembut di belakang ikon zona peta (scripts/biome_zone.gd).
// Dipasang di TextureRect berisi gambar yang sama dengan Art, tetapi kotaknya
// lebih besar (pad) supaya bayangan tidak terpotong. Hasilnya siluet gambar
// yang diburamkan, digeser (offset), dan diwarnai (tint).
// Hanya fitur dasar GLSL ES 3.0 (renderer Compatibility, juga di web/HP):
// perulangan dengan batas tetap, texture(), exp(), smoothstep().
shader_type canvas_item;

// Jarak tambahan kiri/atas dan kanan/bawah kotak, sebagai pecahan ukuran
// gambar (bawah bisa lebih kecil supaya bayangan berhenti di atas judul zona).
uniform vec2 pad_start = vec2(0.1);
uniform vec2 pad_end = vec2(0.1);
// Geseran bayangan, sebagai pecahan ukuran gambar (+y = ke bawah).
uniform vec2 offset = vec2(0.0);
// Jari-jari buram, sebagai pecahan ukuran gambar.
uniform vec2 radius = vec2(0.01);
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 0.5);
// Bagian bawah gambar yang dipudarkan (sama dengan fade_bottom.gdshader di Art).
uniform float bottom_fade = 0.0;

float alpha_at(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	float a = texture(tex, uv).a;
	if (bottom_fade > 0.0) {
		a *= smoothstep(1.0, 1.0 - bottom_fade, uv.y);
	}
	return a;
}

void fragment() {
	vec2 art_uv = UV * (1.0 + pad_start + pad_end) - pad_start - offset;
	float a = 0.0;
	float wsum = 0.0;
	// Buram Gaussian 5x5 (25 sampel).
	for (int i = -2; i <= 2; i++) {
		for (int j = -2; j <= 2; j++) {
			vec2 d = vec2(float(i), float(j)) * 0.5;
			float w = exp(-2.0 * dot(d, d));
			a += alpha_at(TEXTURE, art_uv + d * radius) * w;
			wsum += w;
		}
	}
	COLOR = vec4(tint.rgb, tint.a * a / wsum);
}
