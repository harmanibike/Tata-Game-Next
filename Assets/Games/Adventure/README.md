# Super Pixel Adventure — playable prototype

A first self-contained 2D platform level is generated at runtime by `AdventureGame`. It includes a side-follow camera, platforms, coin pickups, a finish marker, keyboard movement/jump and on-screen touch controls.

## Create the scene
Open the project in Unity 6 LTS, wait for scripts to compile, then select **Tata Game > Setup > Create Adventure Scene**. This generates `Assets/Scenes/Game_Adventure.unity` and adds it to Build Settings (with the launcher scene).

This is an early prototype. Character art/animation, enemy AI, sound, multiple levels, persistent rewards and Bluetooth gamepad mapping are still planned. Test and fix any Unity compile/runtime issues before distributing an APK.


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
