# Hesap Makinesi İkon Değiştirme Rehberi

## Otomatik İkon Oluşturma (Önerilen)

### Yöntem 1: flutter_launcher_icons Paketi

1. `pubspec.yaml`'a ekleyin:
```yaml
dev_dependencies:
  flutter_launcher_icons: ^0.13.1

flutter_launcher_icons:
  android: true
  ios: false
  image_path: "assets/icon/calculator_icon.png"
  adaptive_icon_background: "#FF9800"
  adaptive_icon_foreground: "assets/icon/calculator_icon_foreground.png"
```

2. 512x512 PNG ikon oluşturun ve `assets/icon/` klasörüne kaydedin

3. Komutu çalıştırın:
```bash
flutter pub get
flutter pub run flutter_launcher_icons
```

### Yöntem 2: Online Araç (En Kolay)

1. https://icon.kitchen adresine git
2. "Image" → Hesap makinesi ikonunu yükle (verdiğiniz turuncu hesap makinesi)
3. "Background" → #FF9800 (Turuncu)
4. "Foreground" → Beyaz +, -, ×, = işaretleri
5. "Download" → ZIP indir
6. ZIP'i `android/app/src/main/res/` klasörüne çıkar (üzerine yaz)
7. Komutları çalıştır:
```bash
flutter clean
flutter run
```

## Manuel Değiştirme

Aşağıdaki boyutlarda hesap makinesi ikonu oluşturun ve ilgili klasörlere koyun:

```
android/app/src/main/res/
├── mipmap-mdpi/ic_launcher.png (48x48)
├── mipmap-hdpi/ic_launcher.png (72x72)
├── mipmap-xhdpi/ic_launcher.png (96x96)
├── mipmap-xxhdpi/ic_launcher.png (144x144)
└── mipmap-xxxhdpi/ic_launcher.png (192x192)
```

## İkon Tasarım Detayları

- **Renk Şeması:** Turuncu (#FF9800) ve Gri (#BDBDBD)
- **İşaretler:** +, -, ×, = (Beyaz renkte)
- **Stil:** Yuvarlatılmış köşeler, modern hesap makinesi görünümü
- **Arka Plan:** Turuncu gradient veya düz turuncu

## Test

```bash
flutter clean
flutter run
```

Uygulama simgesi hesap makinesi olarak görünmeli.
