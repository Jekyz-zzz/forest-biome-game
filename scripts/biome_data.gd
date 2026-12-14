class_name BiomeData
extends RefCounted
## Data statis semua bioma: teks dialog, kuis, warna, dan mini-game-nya.
## Semua teks diambil dari dokumen desain "KEBANGKITAN".
##
## "quiz" = bank soal bioma (Hutan Hujan dan Sabana 10 soal, Mangrove 5). Tiap kuis
## mengambil 5 soal acak dengan urutan acak, dan isi pilihan A-D tiap soal ikut
## diacak (quiz.gd, draw_questions()). Teks soal: dokumen soal_kuis.txt dari tim.
##
## Format soal kuis:
##   "q":           teks soal
##   "options":     4 pilihan, urutan sesuai dokumen soal (di layar diacak)
##   "answer":      indeks pilihan yang benar DI DATA INI (0 = A, 1 = B, 2 = C, 3 = D);
##                  setelah pilihan diacak, quiz.gd memindahkannya ke posisi baru
##   "explanation": penjelasan yang tampil setelah pemain menjawab
##   "image":       gambar objek di kartu jawaban (sesudah menjawab). Kosong = soal
##                  umum (cuaca, lokasi, manfaat): kartu memakai "zone_icon" bioma.
##                  File yang belum ada juga memakai "zone_icon"; taruh file dengan
##                  nama yang sama dan gambar objek langsung muncul.
##
## "zone_icon" bioma: ikon zona yang tampil di layar soal (sama untuk semua soal
## bioma itu, supaya gambar tidak membocorkan jawaban).
##
## "quiz_exclusive_pairs" bioma: pasangan NOMOR soal (1 = soal pertama di "quiz",
## sama dengan nomor di dokumen soal) yang tidak boleh keluar dalam satu kuis,
## mis. dua soal yang mirip, atau teks soal yang satu menyebut jawaban soal lain.
## Tanpa key ini = tidak ada larangan. Cek dengan tools/test_quiz_acak.tscn.

const BIOMES := {
	"hujan": {
		"name": "Hutan Hujan Tropis",
		"short_name": "Hutan Hujan",
		"hint": "Geser ke kanan untuk menjelajah. Dekati objek untuk mengenalnya.",
		"gate_text": "Hutan ini sedang diburu bahaya. Maukah kamu menyelamatkan penghuninya?",
		"briefing": "Lari dari terkaman Harimau Sumatera!",
		"tutorial": "Tap / tekan Spasi untuk melompat dan menghindar dari harimau!",
		"minigame_scene": "res://scenes/minigame_runner.tscn",
		"zone_icon": "res://assets/sprites/map/zones/zone_hujan.png",
		"sky": Color("15352a"),
		"far": Color("1f4a37"),
		"ground": Color("3b2b1a"),
		"ground_top": Color("4f8c3f"),
		"accent": Color("66bb6a"),
		"objects": [
			{
				"name": "Pohon Meranti",
				"voice": "hujan_meranti",  # assets/audio/voice/hujan_meranti.ogg
				"text": "Aku menjulang tinggi di tanah yang basah, hangat, dan lembap sepanjang tahun. Hujan nyaris tak pernah berhenti menyapuku, dan di bawah teduhku, ribuan kehidupan tumbuh.",
			},
			{
				"name": "Harimau Sumatera",
				"voice": "hujan_harimau",  # assets/audio/voice/hujan_harimau.ogg
				"text": "Aku penjaga rimba yang hanya hidup di Sumatera. Setiap jejakku menandakan hutan ini masih sehat. Jika rumahku hilang, aku pun ikut lenyap.",
			},
			{
				"name": "Rafflesia arnoldii",
				"voice": "hujan_rafflesia",  # assets/audio/voice/hujan_rafflesia.ogg
				"text": "Aku bunga terbesar di dunia, tumbuh di rimba yang menjadi paru-paru dunia. Hutan ini menyaring udara dan menyimpan napas bagi kita semua.",
			},
		],
		"quiz": [
			# Soal 1
			{
				"q": "Hutan yang selalu hijau, sangat basah, hangat, dan lembap sepanjang tahun disebut...",
				"options": ["Sabana", "Hutan Mangrove", "Hutan Hujan Tropis", "Gurun"],
				"answer": 2,
				"explanation": "Hujan turun hampir sepanjang tahun dan udaranya hangat, jadi pohon tumbuh lebat dan hijau.",
				"image": "",
			},
			# Soal 2
			{
				"q": "Di Indonesia, hutan hujan tropis yang luas banyak ditemukan di...",
				"options": [
					"Nusa Tenggara Timur",
					"Sumatera dan Kalimantan",
					"Pulau Madura",
					"Kepulauan Seribu",
				],
				"answer": 1,
				"explanation": "Dua pulau besar ini punya hujan melimpah, sehingga hutannya luas dan rimbun.",
				"image": "",
			},
			# Soal 3
			{
				"q": "Pohon raksasa khas hutan hujan yang menjulang tinggi adalah pohon...",
				"options": ["Akasia", "Bakau merah", "Meranti", "Kelapa"],
				"answer": 2,
				"explanation": "Meranti tumbuh tinggi di tanah yang basah, hangat, dan lembap.",
				"image": "res://assets/sprites/map/trees/tree_meranti_1.png",
			},
			# Soal 4
			{
				"q": "Hewan pemangsa langka yang hidup di hutan hujan Sumatera adalah...",
				"options": ["Komodo", "Bekantan", "Singa", "Harimau Sumatera"],
				"answer": 3,
				"explanation": "Harimau Sumatera hanya hidup liar di Pulau Sumatera. Kalau hutannya hilang, rumahnya ikut hilang.",
				"image": "res://assets/sprites/animals/harimau_sumatera.png",
			},
			# Soal 5
			{
				"q": "Rafflesia arnoldii dikenal sebagai...",
				"options": [
					"Pohon tertinggi di dunia",
					"Bunga terbesar di dunia",
					"Rumput tertinggi",
					"Buah termanis",
				],
				"answer": 1,
				"explanation": "Rafflesia arnoldii tumbuh di lantai hutan hujan, dan bunganya bisa selebar sekitar satu meter.",
				"image": "res://assets/sprites/plants/rafflesia.png",
			},
			# Soal 6
			{
				"q": "Mengapa hutan hujan tropis sering disebut \"paru-paru dunia\"?",
				"options": [
					"Pohonnya menyerap karbon dioksida dan melepas oksigen",
					"Bentuknya mirip paru-paru",
					"Tidak punya pohon",
					"Membuat udara jadi beku",
				],
				"answer": 0,
				"explanation": "Lewat fotosintesis, pohon ikut menyaring udara dan menyimpan karbon.",
				"image": "",
			},
			# Soal 7
			{
				"q": "Mengapa udara di hutan hujan tropis terasa lembap?",
				"options": [
					"Karena ada salju",
					"Karena dekat gurun",
					"Karena hujan sering turun dan air menguap dari tanah dan daun",
					"Karena angin laut kencang",
				],
				"answer": 2,
				"explanation": "Air hujan yang melimpah dan suhu hangat membuat udara selalu penuh uap air.",
				"image": "",
			},
			# Soal 8
			{
				"q": "Daun pohon hutan hujan banyak yang lebar dengan ujung meruncing. Apa fungsinya?",
				"options": [
					"Supaya daun mudah gugur",
					"Supaya air hujan cepat menetes jatuh",
					"Supaya menarik lebah",
					"Supaya bisa terbang",
				],
				"answer": 1,
				"explanation": "Ujung yang meruncing membantu air hujan mengalir turun, jadi daun tidak basah terlalu lama.",
				"image": "",
			},
			# Soal 9
			{
				"q": "Mengapa pohon besar seperti meranti penting bagi hutan hujan?",
				"options": [
					"Karena membuat hutan jadi kering",
					"Karena teduhnya menjadi tempat hidup ribuan makhluk",
					"Karena menghalangi hujan",
					"Karena tidak punya daun",
				],
				"answer": 1,
				"explanation": "Di bawah teduh meranti, banyak tumbuhan dan satwa bisa tumbuh dan berlindung.",
				"image": "res://assets/sprites/map/trees/tree_meranti_1.png",
			},
			# Soal 10
			{
				"q": "Apa yang terjadi pada Harimau Sumatera kalau hutan hujan ditebang?",
				"options": [
					"Harimau jadi lebih banyak",
					"Rumah dan tempat berburunya hilang",
					"Harimau pindah ke laut",
					"Tidak terjadi apa-apa",
				],
				"answer": 1,
				"explanation": "Saat hutan hilang, harimau kehilangan tempat tinggal dan mangsanya, sehingga makin langka.",
				"image": "res://assets/sprites/animals/harimau_sumatera.png",
			},
		],
		# (3, 9) dan (4, 10): soal yang mirip. (2, 4) dan (2, 10): teks soal 4 dan 10
		# menyebut "Sumatera", petunjuk untuk jawaban soal 2.
		"quiz_exclusive_pairs": [[3, 9], [4, 10], [2, 4], [2, 10]],
	},
	"sabana": {
		"name": "Hutan Sabana",
		"short_name": "Hutan Sabana",
		"hint": "Geser ke kanan untuk menjelajah. Dekati objek untuk mengenalnya.",
		"gate_text": "Api mulai menjalar di padang. Maukah kamu memadamkannya?",
		"briefing": "Padamkan api dan jangan biarkan menyebar!",
		"tutorial": "Tap api sebelum menyebar!",
		"minigame_scene": "res://scenes/minigame_fire.tscn",
		"zone_icon": "res://assets/sprites/map/zones/zone_sabana.png",
		"sky": Color("f0c060"),
		"far": Color("d8a44a"),
		"ground": Color("8a6b3f"),
		"ground_top": Color("c4b25c"),
		"accent": Color("e6c35c"),
		"objects": [
			{
				"name": "Pohon Akasia",
				"voice": "sabana_akasia",  # assets/audio/voice/sabana_akasia.ogg
				"text": "Aku berdiri di tanah yang dilanda kemarau panjang dan kering. Siang hari terik membakar, tapi teduhku jadi tempat berlindung bagi siapa pun yang lelah.",
			},
			{
				"name": "Komodo",
				"voice": "sabana_komodo",  # assets/audio/voice/sabana_komodo.ogg
				"text": "Aku penguasa padang di Nusa Tenggara Timur. Langkahku lambat, tapi aku tahu padang ini adalah satu-satunya rumahku.",
			},
			{
				"name": "Rumput Gajah",
				"voice": "sabana_rumput_gajah",  # assets/audio/voice/sabana_rumput_gajah.ogg
				"text": "Aku makanan bagi para mamalia dan herbivora besar. Selama aku tumbuh, padang ini tetap menjadi habitat bagi mereka.",
			},
		],
		"quiz": [
			# Soal 1
			{
				"q": "Ciri utama sabana adalah...",
				"options": [
					"Pohon rapat sampai tanah gelap",
					"Padang rumput luas dengan pohon yang jarang",
					"Dipenuhi es",
					"Tergenang air laut",
				],
				"answer": 1,
				"explanation": "Sabana punya musim kemarau yang panjang, jadi rumput lebih dominan daripada pohon.",
				"image": "",
			},
			# Soal 2
			{
				"q": "Di Indonesia, sabana banyak ditemukan di...",
				"options": [
					"Sumatera Barat",
					"Kalimantan Tengah",
					"Jawa Barat",
					"Nusa Tenggara Timur dan Nusa Tenggara Barat",
				],
				"answer": 3,
				"explanation": "Daerah ini lebih kering dan kemaraunya panjang, jadi padang rumput luas mudah tumbuh.",
				"image": "",
			},
			# Soal 3
			{
				"q": "Bagaimana cuaca di sabana?",
				"options": [
					"Hujan turun setiap hari",
					"Dingin dan bersalju",
					"Musim kemarau sangat panjang, kering, dan terik di siang hari",
					"Lembap dan berkabut sepanjang tahun",
				],
				"answer": 2,
				"explanation": "Saat kemarau, tanah sabana kering dan retak, jadi hanya tumbuhan yang tahan panas yang bisa bertahan.",
				"image": "",
			},
			# Soal 4
			{
				"q": "Pohon berkanopi lebar yang memberi teduh di sabana adalah...",
				"options": ["Akasia", "Meranti", "Bakau merah", "Api-api"],
				"answer": 0,
				"explanation": "Akasia tahan tanah kering, dan teduhnya menjadi tempat berlindung bagi yang kepanasan.",
				"image": "res://assets/sprites/map/trees/tree_akasia.png",
			},
			# Soal 5
			{
				"q": "Kadal terbesar di dunia yang hidup di padang sabana Nusa Tenggara Timur adalah...",
				"options": ["Bunglon", "Komodo", "Cicak", "Bekantan"],
				"answer": 1,
				"explanation": "Komodo hanya hidup liar di Indonesia, di Nusa Tenggara Timur.",
				"image": "res://assets/sprites/animals/komodo.png",
			},
			# Soal 6
			{
				"q": "Rumput tinggi yang menjadi makanan penting bagi herbivora besar di sabana adalah rumput...",
				"options": ["Laut", "Teki", "Gajah", "Jepang"],
				"answer": 2,
				"explanation": "Selama rumput gajah tumbuh, padang sabana tetap menjadi habitat bagi herbivora besar.",
				"image": "res://assets/sprites/plants/rumput_gajah.png",
			},
			# Soal 7
			{
				"q": "Sabana penting karena menjadi habitat bagi...",
				"options": [
					"Ikan dan kepiting",
					"Beruang kutub",
					"Pinguin",
					"Mamalia herbivora besar",
				],
				"answer": 3,
				"explanation": "Rumput yang melimpah menjadi makanan mereka, jadi padang sabana harus dijaga.",
				"image": "",
			},
			# Soal 8
			{
				"q": "Mengapa pohon di sabana tumbuh jarang?",
				"options": [
					"Hujan turun setiap hari",
					"Tanahnya selalu tergenang",
					"Musim kemarau panjang dan hujannya lebih sedikit",
					"Suhunya selalu beku",
				],
				"answer": 2,
				"explanation": "Air yang terbatas membuat rumput lebih mudah bertahan daripada pohon besar.",
				"image": "",
			},
			# Soal 9
			{
				"q": "Apa bahaya yang sering mengancam sabana saat kemarau panjang?",
				"options": [
					"Banjir besar",
					"Kebakaran padang rumput",
					"Hujan salju",
					"Gelombang pasang",
				],
				"answer": 1,
				"explanation": "Rumput kering mudah terbakar dan apinya bisa menyebar cepat, sehingga mengancam satwa di sekitarnya.",
				"image": "",
			},
			# Soal 10
			{
				"q": "Mengapa teduh pohon akasia penting di sabana?",
				"options": [
					"Karena siang hari sangat dingin",
					"Karena siang hari terik dan teduhnya jadi tempat berlindung",
					"Karena sering turun salju",
					"Karena tanahnya tergenang",
				],
				"answer": 1,
				"explanation": "Matahari di sabana sangat terik di siang hari, jadi pohon berkanopi lebar jadi tempat berteduh.",
				"image": "res://assets/sprites/map/trees/tree_akasia.png",
			},
		],
		# (3, 8) dan (4, 10): soal yang mirip. (6, 7): teks soal 6 menyebut "herbivora
		# besar" (jawaban soal 7). (2, 5): teks soal 5 menyebut "Nusa Tenggara Timur"
		# (jawaban soal 2).
		"quiz_exclusive_pairs": [[3, 8], [4, 10], [6, 7], [2, 5]],
	},
	"mangrove": {
		"name": "Hutan Mangrove",
		"short_name": "Hutan Mangrove",
		"hint": "Geser ke kanan untuk menjelajah. Dekati objek untuk mengenalnya.",
		"gate_text": "Bantu bersihkan hutan mangrove?",
		"briefing": "Tarik sampah sampai bersih!",
		"tutorial": "Tarik sampah ke luar dari akar bakau!",
		"minigame_scene": "res://scenes/minigame_trash.tscn",
		# Sementara placeholder; ganti ke res://assets/sprites/map/zones/zone_mangrove.png
		# bila gambar final sudah ada.
		"zone_icon": "res://assets/placeholders/zone_mangrove.png",
		"sky": Color("8fc7c2"),
		"far": Color("5f9e9a"),
		"ground": Color("5b4632"),
		"ground_top": Color("6d8a4f"),
		"accent": Color("7ec8a9"),
		"objects": [
			{
				"name": "Bakau Merah",
				"voice": "mangrove_bakau_merah",  # assets/audio/voice/mangrove_bakau_merah.ogg
				"text": "Aku tumbuh di antara panas, lembap, dan angin laut yang kencang. Air pasang datang dan pergi tiap hari, tapi akarku tetap kokoh menahan semuanya.",
			},
			{
				"name": "Bekantan",
				"voice": "mangrove_bekantan",  # assets/audio/voice/mangrove_bekantan.ogg
				"text": "Aku hanya hidup di hutan bakau Kalimantan. Dahan-dahan ini rumahku, tempat bermain, sekaligus tempat aku mencari makan.",
			},
			{
				"name": "Pohon Api-api",
				"voice": "mangrove_api_api",  # assets/audio/voice/mangrove_api_api.ogg
				"text": "Bersama saudara-saudaraku, kami menjadi benteng pantai. Kami meredam ombak dan menahan abrasi agar daratan tidak ikut hanyut.",
			},
		],
		"quiz": [
			{
				"q": "Pohon utama mangrove yang akar tunjangnya menopang batang di dalam air adalah...",
				"options": ["Meranti", "Akasia", "Bakau merah", "Rumput gajah"],
				"answer": 2,
				"explanation": "Akar tunjang membuat bakau merah kokoh, tidak mudah tumbang walau diterjang pasang surut dan angin laut.",
				"image": "res://assets/sprites/plants/bakau_merah.png",
			},
			{
				"q": "Monyet berhidung panjang yang hidup di hutan mangrove adalah...",
				"options": ["Bekantan", "Zebra", "Pinguin", "Singa"],
				"answer": 0,
				"explanation": "Bekantan memakan daun dan buah dari pepohonan mangrove. Kalau mangrove rusak, tempat tinggal dan makanannya ikut hilang.",
				"image": "res://assets/sprites/animals/bekantan.png",
			},
			{
				"q": "Pohon api-api bersama pohon mangrove lainnya menjadi benteng pantai karena...",
				"options": [
					"Menambah tinggi ombak",
					"Mengeringkan air laut",
					"Membuat pantai makin sempit",
					"Meredam ombak dan menahan abrasi",
				],
				"answer": 3,
				"explanation": "Akar mangrove menahan gelombang, jadi daratan di belakangnya terlindung dari hantaman ombak.",
				"image": "res://assets/sprites/plants/api_api.png",
			},
			{
				"q": "Apa yang terjadi di hutan mangrove setiap hari?",
				"options": [
					"Salju turun",
					"Air laut pasang dan surut",
					"Tanah selalu kering",
					"Daun berubah warna",
				],
				"answer": 1,
				"explanation": "Air laut naik-turun setiap hari, makanya akar mangrove harus kokoh mencengkeram lumpur.",
				"image": "",
			},
			{
				"q": "Hutan mangrove di Indonesia banyak dijumpai di...",
				"options": [
					"Pesisir Papua, Sumatera, dan Jawa",
					"Puncak gunung",
					"Gurun pasir",
					"Danau di dataran tinggi",
				],
				"answer": 0,
				"explanation": "Mangrove tumbuh di pesisir, di tempat air laut dan air sungai bertemu.",
				"image": "",
			},
		],
	},
}


static func get_biome(biome_id: String) -> Dictionary:
	return BIOMES.get(biome_id, BIOMES["hujan"])


static func biome_ids() -> Array:
	return BIOMES.keys()
