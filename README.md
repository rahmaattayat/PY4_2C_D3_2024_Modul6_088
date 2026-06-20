# ETS - Vision & Image Processing (PCD)

Aplikasi ini merupakan pengembangan dari proyek Logbook berbasis Flutter dengan tambahan fitur **Computer Vision & Pengolahan Citra Digital (PCD)** menggunakan kamera perangkat.

Fokus utama pada modul ini adalah **pengambilan gambar dari kamera** dan **manipulasi citra setelah capture**.

---

## Fitur Utama (Vision & PCD)

### Kamera (Camera Integration)

* Menggunakan package `camera`
* Menampilkan **live preview kamera**
* Mendukung:

  * Capture gambar
  * Ambil gambar dari galeri
  * Torch (flash)
  * Lifecycle management (init & dispose)

---

### Pengolahan Citra Digital (PCD)

Setelah gambar diambil atau dipilih dari galeri, aplikasi akan melakukan pengolahan citra (PCD).
Pengolahan tidak dilakukan secara real-time untuk menjaga performa aplikasi tetap stabil.

#### 1. Grayscale

Mengubah gambar berwarna menjadi skala abu-abu berdasarkan intensitas pixel.

#### 2. Brightness Adjustment

Mengatur tingkat kecerahan gambar:

* Nilai negatif → lebih gelap
* Nilai positif → lebih terang

#### 3. Contrast Adjustment

Mengatur kontras untuk memperjelas perbedaan area terang dan gelap.

#### 4. Blur

Menghaluskan gambar menggunakan teknik blur sederhana (approximation).

#### 5. Histogram

Menampilkan distribusi intensitas pixel (16-bin histogram) untuk analisis pencahayaan.
Digunakan untuk memahami tingkat terang/gelap gambar.

#### 6. Edge Detection

Menampilkan garis tepi objek menggunakan pendekatan deteksi tepi sederhana.

---

### Overlay Detection (Simulasi AI)

* Menggunakan `CustomPainter`
* Menampilkan:

  * Crosshair
  * Bounding box
  * Label deteksi (mock AI)

---

## Arsitektur Vision

Aplikasi menggunakan konsep **Layered UI (Stack)**:

```
[ Overlay Layer ]  → CustomPaint (deteksi & bounding box)
[ Camera Layer ]   → CameraPreview (live camera feed)
```

* **Background** → Kamera (CameraPreview)
* **Foreground** → Overlay (AI & indikator visual)

---

## Instalasi & Menjalankan Aplikasi

### 1. Clone Project

```bash
git clone <repo-url>
cd logbook_app_088
```

### 2. Install Dependency

```bash
flutter pub get
```

### 3. Setup Environment

Buat file `.env` di root project:

```env
MONGODB_URI=your_mongodb_uri
LOG_LEVEL=3
APP_ROLES=Ketua,Anggota
```

---

### 4. Jalankan Aplikasi

```bash
flutter run
```

---

## Permission (Android)

Tambahkan pada file `AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-feature android:name="android.hardware.camera"/>
```

---

## Catatan Penting

* Kamera harus di-**dispose** saat tidak digunakan untuk menghindari memory leak
* Hindari penggunaan `setState()` berlebihan saat kamera aktif
* Pengolahan citra dilakukan setelah capture (bukan real-time) untuk menghindari lag pada kamera preview

---

## 📌 Teknologi yang Digunakan

* Flutter
* Camera Plugin
* Image Picker (Gallery Input)
* CustomPainter (Overlay UI)
* Image Processing Manual (tanpa OpenCV)
* Hive (Offline Storage)
* MongoDB Atlas (Cloud Sync)

---

## Tujuan Pembelajaran

* Memahami integrasi hardware kamera di Flutter
* Menerapkan konsep dasar Pengolahan Citra Digital (PCD)
* Mengimplementasikan overlay visual menggunakan CustomPainter
* Mengelola lifecycle kamera dengan benar

---

## 👨‍💻 Author

**Rahma Attaya Tamimah (088)**


