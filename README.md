# MacFold

MacBook kapak menteşesi açısına göre ekranı gerçek zamanlı olarak **Gaussian Blur** ile bulanıklaştıran ve belirli bir açıdan sonra ekran ışığını yumuşakça kısan hafif macOS menü çubuğu uygulaması.

> iPhone Duo konseptindeki kapak açısı efektini Apple Silicon MacBook'lara taşır.

## Özellikler

- **Gerçek Piksel Bulanıklığı (90° → 35°):** Renkleri soluklaştırmadan arka planı net bir silüete dönüştürür.
- **İkinci Aşama Kararma & Backlight (40° → 20°):** Belirli açının altında hem siyah katmanı hem gerçek ekran parlaklığını kısar.
- **Otomatik İmleç Gizleme:** Bulanıklık %20'yi geçtiğinde imleci gizler, kapağı açarken geri getirir.
- **Uyku / Uyanma Uyumu:** Ekran uyandığında net açılır; kapağı tekrar oynatana kadar gizliliği bozmaz.
- **Düşük Güç Tüketimi:** Hareket halinde 120 Hz (Düşük Güç Modunda 60 Hz), sabit dururken 4 Hz adaptif tarama (~%0,3–0,4 CPU).
- **Sadece Dahili Ekran:** Harici monitörleri etkilemez.

## Gereksinimler

- Apple Silicon MacBook (menteşe açısı sensörlü)
- macOS 13.0 veya üzeri

## Kurulum (Homebrew)

```bash
brew install --cask --no-quarantine ygercan/tap/macfold
```

> Veya [GitHub Releases](https://github.com/ygercan/MacFold/releases) sayfasından son `.zip` paketini indirip `MacFold.app` dosyasını **Uygulamalar** klasörüne taşıyabilirsiniz.

## Derleme ve Çalıştırma

```bash
./scripts/build.sh
open build/MacFold.app
```

Dağıtım paketi (`.zip` + `.sha256`) üretmek için:

```bash
CREATE_ZIP=1 ./scripts/build.sh
```

Apple Developer Program sertifikasıyla imzalamak için:

```bash
SIGN_IDENTITY="Developer ID Application: Ad Soyad (TEAMID)" CREATE_ZIP=1 ./scripts/build.sh
```

## Güncelleme & Dağıtım Altyapısı

- `v*` etiketi (ör. `git tag v1.0.0 && git push --tags`) atıldığında `.github/workflows/release.yml` otomatik olarak `MacFold.app` derler ve GitHub Release paketini oluşturur.
- İleride Apple Developer Program üyeliği ile **Developer ID + Notarization** ve **Sparkle** otomatik güncelleme eklenmeye hazırdır.

## Neden Mac App Store'da Değil?

MacFold; gerçek pencere bulanıklığı, donanımsal ekran parlaklığı ve menteşe HID sensörü için App Sandbox dışında kalan sistem API'lerini kullanır. Teknik detaylar için [ARCHITECTURE.md](ARCHITECTURE.md) dosyasına bakabilirsiniz.

## Lisans

[MIT](LICENSE)
