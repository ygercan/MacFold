# MacFold

<p align="center">
  <a href="#english">English</a> • <a href="#türkçe">Türkçe</a>
</p>

---

## English

**MacFold** is a lightweight macOS menu bar utility that smoothly applies real-time **Gaussian Blur** and gradual display dimming based on your MacBook's lid hinge angle.

> Brings the iPhone Duo fold-angle transition experience to Apple Silicon MacBooks.

### Features

- **True Pixel Blur (`90° → 35°`):** Turns the screen into a clean silhouette without washing out colors.
- **Stage-2 Dimming & Backlight (`40° → 20°`):** Gradually fades to black and lowers hardware display brightness below the threshold.
- **Auto Cursor Hiding:** Hides the cursor once blur passes 20% and restores it immediately when opening the lid.
- **Sleep / Wake Friendly:** Always wakes up crisp and clear; privacy resumes once you move the lid again.
- **Ultra-Low Power:** Adaptive polling — 120 Hz while moving (60 Hz in Low Power Mode) and 4 Hz when idle (~0.3% CPU).
- **Built-in Display Only:** Leaves external monitors untouched.

### Requirements

- Apple Silicon MacBook (with lid angle sensor)
- macOS 13.0 (Ventura) or later

### Installation (Homebrew)

```bash
brew install --cask --no-quarantine ygercan/tap/macfold
```

> Or download the latest `.zip` from [GitHub Releases](https://github.com/ygercan/MacFold/releases) and move `MacFold.app` into **Applications**.

### Build from Source

```bash
./scripts/build.sh
open build/MacFold.app
```

### Why Not on the Mac App Store?

MacFold relies on low-level macOS window blur, hardware backlight control, and direct lid-angle HID sensor access that operate outside the App Sandbox. See [ARCHITECTURE.md](ARCHITECTURE.md) for technical details.

---

## Türkçe

**MacFold**, MacBook kapak menteşesi açısına göre ekranı gerçek zamanlı olarak **Gaussian Blur** ile bulanıklaştıran ve belirli bir açıdan sonra ekran ışığını yumuşakça kısan hafif bir macOS menü çubuğu uygulamasıdır.

> iPhone Duo konseptindeki kapak açısı efektini Apple Silicon MacBook'lara taşır.

### Özellikler

- **Gerçek Piksel Bulanıklığı (`90° → 35°`):** Renkleri soluklaştırmadan arka planı net bir silüete dönüştürür.
- **İkinci Aşama Kararma & Backlight (`40° → 20°`):** Belirli açının altında hem siyah katmanı hem gerçek ekran parlaklığını kısar.
- **Otomatik İmleç Gizleme:** Bulanıklık %20'yi geçtiğinde imleci gizler, kapağı açarken geri getirir.
- **Uyku / Uyanma Uyumu:** Ekran uyandığında net açılır; kapağı tekrar oynatana kadar gizliliği bozmaz.
- **Düşük Güç Tüketimi:** Hareket halinde 120 Hz (Düşük Güç Modunda 60 Hz), sabit dururken 4 Hz adaptif tarama (~%0,3 CPU).
- **Sadece Dahili Ekran:** Harici monitörleri etkilemez.

### Gereksinimler

- Apple Silicon MacBook (menteşe açısı sensörlü)
- macOS 13.0 (Ventura) veya üzeri

### Kurulum (Homebrew)

```bash
brew install --cask --no-quarantine ygercan/tap/macfold
```

> Veya [GitHub Releases](https://github.com/ygercan/MacFold/releases) sayfasından son `.zip` paketini indirip `MacFold.app` dosyasını **Uygulamalar** klasörüne taşıyabilirsiniz.

### Kaynaktan Derleme

```bash
./scripts/build.sh
open build/MacFold.app
```

### Neden Mac App Store'da Değil?

MacFold; gerçek pencere bulanıklığı, donanımsal ekran parlaklığı ve menteşe HID sensörü için App Sandbox dışında kalan sistem API'lerini kullanır. Teknik detaylar için [ARCHITECTURE.md](ARCHITECTURE.md) dosyasına bakabilirsiniz.

---

## License / Lisans

[MIT](LICENSE)
