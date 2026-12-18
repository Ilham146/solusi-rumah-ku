# Datasets — Solusi Rumah Ku (AI Training Pipeline)

Folder ini **tidak menyimpan file gambar mentah di Git**.
Setiap gambar dari pelanggan/mitra yang akan dipakai untuk melatih model AI di Phase 5 wajib:
1. Memiliki persetujuan eksplisit terpisah (*opt-in*) yang tercatat di tabel `ai_training_consents`.
2. Bukan berasal dari `vault_documents`, dokumen identitas/KTP, atau foto yang menampilkan wajah/nomor rumah pribadi.
3. Melewati sanitasi (hapus metadata EXIF/GPS dan blur elemen PII) sebelum masuk bucket dataset terpisah.