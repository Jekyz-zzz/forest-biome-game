// Memudarkan bagian bawah gambar (dipakai Art ikon zona peta yang isinya
// terpotong lurus di tepi bawah kanvas, mis. rumput zone_sabana.png).
// bottom_fade = tinggi bagian yang dipudarkan, pecahan tinggi gambar.
// GLSL ES 3.0 dasar, aman untuk renderer Compatibility (web/HP).
shader_type canvas_item;

uniform float bottom_fade = 0.0;

void fragment() {
	// COLOR sudah = warna tekstur x modulate.
	if (bottom_fade > 0.0) {
		COLOR.a *= smoothstep(1.0, 1.0 - bottom_fade, UV.y);
	}
}
