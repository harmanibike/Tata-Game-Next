# Super Pixel Adventure — playable prototype

A first self-contained 2D platform level is generated at runtime by `AdventureGame`. It includes a side-follow camera, platforms, coin pickups, a finish marker, keyboard movement/jump and on-screen touch controls.

## Create the scene
Open the project in Unity 6 LTS, wait for scripts to compile, then select **Tata Game > Setup > Create Adventure Scene**. This generates `Assets/Scenes/Game_Adventure.unity` and adds it to Build Settings (with the launcher scene).

This is an early prototype. Test and fix any Unity compile/runtime issues before distributing an APK.


## Tantangan prototipe terbaru

- Dua musuh patroli bergerak bolak-balik di area level.
- Pemain memiliki 3 nyawa; menyentuh musuh mengurangi satu nyawa dan mengembalikan pemain ke titik awal.
- Saat nyawa habis, layar menampilkan GAME OVER dan tombol PLAY AGAIN.
- Koin tetap dihitung pada HUD bersama jumlah nyawa.

Catatan: ini masih prototipe kode runtime. Wajib dibuka dan diuji di Unity Editor untuk memeriksa kompilasi, tabrakan, kontrol sentuh, dan perilaku level sebelum membuat APK rilis.

## Progression dan penyimpanan

- Checkpoint berada di bagian tengah level; setelah disentuh, titik respawn berpindah ke checkpoint.
- Jatuh dari platform atau terkena musuh akan mengembalikan pemain ke titik respawn aktif.
- Skor koin terbaik disimpan secara lokal menggunakan PlayerPrefs dan tetap tersedia setelah aplikasi ditutup.
- Tombol lompat memakai input keyboard tanpa ketergantungan pada mapping tombol "Jump" lama.

## Tiga level dan progres

- Level 1: padang rumput dengan susunan platform dasar.
- Level 2: tema es dengan lompatan platform yang lebih rapat dan musuh patroli.
- Level 3: tema lava dengan lebih banyak platform, koin, dan musuh.
- Menyelesaikan level membuka level berikutnya; progres level terbuka disimpan di PlayerPrefs.
- Tombol NEXT LEVEL memulai level berikutnya. Tombol PLAY AGAIN mengulang level aktif.
- Setelah level 3 selesai, permainan menampilkan ALL LEVELS COMPLETE.

Catatan pengujian: susunan level dibuat saat runtime. Perlu uji di Unity Editor untuk memastikan semua lompatan, checkpoint, musuh, dan pemicu akhir level dapat dijangkau dengan nyaman pada rasio layar Android.


## Karakter pixel-art

- Karakter pemain dibuat dari sprite pixel-art prosedural sehingga tidak membutuhkan aset gambar eksternal.
- Animasi berganti otomatis untuk kondisi diam, berlari, dan melompat.
- Karakter menghadap kiri/kanan mengikuti arah gerak.
- Sprite menggunakan filter Point agar piksel tetap tajam saat diperbesar.

Catatan: animasi dan tampilan karakter belum diuji di Unity Editor pada perangkat Android. Tahap berikutnya adalah menambahkan latar belakang/paralaks, efek visual, dan audio setelah validasi scene.


## Lingkungan dan latar belakang

- Latar belakang pegunungan dan bukit memakai gerak paralaks agar dunia terasa memiliki kedalaman saat kamera mengikuti pemain.
- Level 1 memiliki matahari, awan, dan pepohonan.
- Level 2 memiliki suasana es dengan awan pucat dan pohon pinus bersalju.
- Level 3 memiliki cahaya lava dan formasi batuan.
- Dekorasi dibuat secara prosedural dari sprite sederhana; belum menggunakan paket aset eksternal.

Catatan: ini peningkatan visual prototipe, belum hasil final. Perlu pemeriksaan di Unity Editor untuk memastikan urutan render, skala objek, dan performa pada perangkat Android.


## Peningkatan visual bergaya ilustrasi 2D

- Platform memakai tekstur prosedural beresolusi lebih tinggi dengan lapisan permukaan dan sisi tanah.
- Material menyesuaikan tema: rumput/tanah untuk Green Valley, es untuk Frozen World, dan batu/lava untuk Lava World.
- Koin memiliki tepian, bidang pantul, kilau, gerakan mengambang, dan rotasi.
- Sprite terrain digunakan ulang melalui cache agar tidak membuat tekstur baru untuk setiap platform.

Arah visual saat ini adalah 2D ilustratif yang lebih berdimensi, bukan fotorealisme 3D. Karakter utama dan sebagian dekorasi masih memakai sprite prosedural sederhana. Hasil akhir tetap perlu diuji di Unity Editor dan perangkat Android untuk menilai kualitas visual, performa, serta kecocokan collider.


## Detail karakter musuh dan vegetasi

- Musuh patroli kini memakai sprite prosedural ber-outline, gradasi warna, mata, dan highlight, ditambah animasi gerak ringan.
- Pohon Green Valley memakai lapisan tajuk, highlight daun, bayangan, dan tekstur batang.
- Pohon Frozen World memiliki beberapa lapisan dahan es dan salju.
- Sprite vegetasi dan musuh dibuat sekali lalu digunakan ulang agar mengurangi pembuatan tekstur berulang.

Catatan: gaya visual masih berupa ilustrasi 2D prosedural. Untuk kualitas mendekati game komersial, tahap berikutnya perlu mengganti sprite pemain, musuh, dan latar dengan aset ilustrasi final yang konsisten, lalu menguji hasilnya di Unity Editor dan Android.


## Peningkatan karakter utama

Karakter utama kini menggunakan sprite ilustrasi prosedural beresolusi 48×64 dengan siluet membulat, outline, gradasi pakaian, detail wajah, rambut, sepatu, dan anggota tubuh berlapis. Empat pose tetap disediakan untuk idle, dua variasi lari, dan melompat. Sprite menggunakan filter bilinear agar tampil lebih halus saat diperbesar.
