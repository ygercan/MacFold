# MacFold — Teknik Mimari ve Sistem Bağımlılıkları

Bu belge, MacFold'un kullandığı resmi ve özel (private) macOS API'lerini, donanım/sistem gereksinimlerini ve dağıtım mimarisini kayıt altına alır.

## 1. Sistem Erişimleri Envanteri

| Özellik | Kullanılan Yöntem / Sembol | API Türü | Açıklama |
|---|---|---|---|
| **Gerçek Gaussian Blur** | `CGSMainConnectionID`, `CGSSetWindowBackgroundBlurRadius` | Private API (SkyLight / CoreGraphics) | Pencerenin arka planına doğrudan WindowServer düzeyinde piksel tabanlı bulanıklık uygular. Resmi `NSVisualEffectView` soluklaştırma yaptığı için tercih edilmiştir. |
| **Donanımsal Parlaklık** | `DisplayServicesGetBrightness`, `DisplayServicesSetBrightness` | Private Framework (`DisplayServices.framework`) | `dlopen` / `dlsym` ile yüklenir; 40° altında dahili ekranın gerçek arka ışığını kısar ve açılırken geri yükler. |
| **Menteşe Açısı Sensörü** | `IOHIDManagerCreate`, `IOHIDDeviceOpen`, `IOHIDDeviceGetReport` | Public IOKit (`IOKit.hid`) | Apple Lid Angle Sensor (`VendorID: 0x05AC`, `ProductID: 0x8104`, `UsagePage: 0x0020`, `Usage: 0x008A`) üzerinden derece okur. |
| **Arka Plan İmleç Kontrolü** | `CGSSetConnectionProperty(..., "SetsCursorInBackground", true)` + `CGDisplayHideCursor` | Private API + Public CoreGraphics | Bulanıklık %20'yi geçtiğinde donanım imlecini gizler, açılırken geri getirir. |

## 2. Uyumluluk ve Gereksinimler

- **İşlemci:** Apple Silicon MacBook modelleri (M1 / M2 / M3 / M4 ve üzeri; menteşe açısı HID sensörü gerektirir).
- **macOS Sürümü:** macOS 13.0 (Ventura) ve üzeri (macOS 27.3 üzerinde doğrulanmıştır).
- **App Sandbox:** **Kapalı olmalıdır.** App Sandbox etkinleştirildiğinde `IOKit.hid` cihaz erişimi ve WindowServer arka plan özellikleri engellenir.
- **Çoklu Ekran:** `CGDisplayIsBuiltin` filtresi ile yalnızca dahili MacBook ekranını hedefler; harici monitörlere dokunmaz.

## 3. Performans ve Güç Yönetimi

- **Adaptif Polling:**
  - Kapak hareket halindeyken veya yumuşatma filtresi hedefe otururken: **120 Hz** (Düşük Güç Modunda **60 Hz**).
  - Kapak 1,2 saniyedir sabitken (ekran net veya bulanık olsa bile): **4 Hz** + timer coalescing.
  - Ekran uykuda veya kapalıyken: **0 Hz** (`NSWorkspace` bildirimleri ile durdurulur).
- **Uyku / Uyanma:** Uyanma anında ekran her zaman %100 net açılır; kapak `3°+` oynatıldığında veya başlangıç açısının üstüne açıldığında takip yeniden başlar. Ardışık sensör okuma hatalarında otomatik HID yeniden bağlanma uygulanır.

## 4. Dağıtım ve İmzalama Mimarisi

- **Mac App Store:** Private API (`CGSSetWindowBackgroundBlurRadius`, `CGSSetConnectionProperty`) ve `DisplayServices.framework` kullanımı ile App Sandbox kısıtı nedeniyle **uygun değildir**.
- **Hedef Dağıtım Kanalı:** GitHub Releases (`.dmg` / `.zip`) ve Homebrew Cask üzerinden doğrudan dağıtım.
- **İmzalama ve Notarization:**
  - Geliştirme aşaması: Ad-hoc (`codesign --sign -`) veya Personal Team sertifikası.
  - Son kullanıcı dağıtımı: **Developer ID Application** sertifikası ile imzalama + Apple **Notarization** (`xcrun notarytool`) + **Sparkle** otomatik güncelleme.
  - *Not:* Apple Notarization güvenlik/zararlı taramasıdır; private API'lerin gelecek macOS sürümlerinde değişme ihtimaline karşı dinamik yükleme (`dlopen/dlsym`) ve sürüm testleri korunmalıdır.
