<img src="Resources/Pano.png" width="112" alt="Pano">

# Pano

[![macOS için indir](https://img.shields.io/badge/macOS%20%C4%B0%C3%87%C4%B0N%20%C4%B0ND%C4%B0R-v1.3.1-087f68?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/kadiruysal57/Pano/releases/download/v1.3.1/Pano-1.3.1.dmg)

**Türkçe** · [English](README.en.md) · [Kurulum](#kurulum) · [İlk kartın](#ilk-kartın) · [Kısayollar](#kısayollar) · [Temalar](#temalar)

**Bir kart seç, her ⌘V’de farklı bir değer yapıştır.** Pano, sık kullandığın metinleri kartlar halinde saklayan bir macOS menü çubuğu uygulaması. Ad, e-posta ve şirket bilgilerini bir kez kaydet. Bir form doldururken notlarına dönmeden **⌘V → Tab → ⌘V → Tab → ⌘V** ile üç alanı tamamla.

![Örnek akışta Pano kartındaki ad, e-posta ve şirket bilgileri sırayla üç form alanına yapıştırılıyor](docs/pano.gif)

**macOS 13+** · Swift ve SwiftUI · Türkçe ve İngilizce arayüz · Yerel depolama

## Nerede işine yarar?

- **Form doldururken** iletişim ve teslimat bilgilerini alanların sırasına göre kaydet.
- **Sunucuya bağlanırken** adres, port ve kullanıcı adını tek kartta tut. Yalnızca port lazımsa ikinci satırın kopyalama simgesine tıkla.
- **Destek yanıtı yazarken** sık kullandığın çok satırlı metni tek adımda sakla. Kartın adını yazarak bul ve yapıştır.

## Kurulum

### Terminal kullanmadan

macOS 13 ve üzerindeki Intel ve Apple Silicon Mac’lerde [DMG dosyasını indir](https://github.com/kadiruysal57/Pano/releases/download/v1.3.1/Pano-1.3.1.dmg), aç ve **Pano**’yu **Uygulamalar** klasörüne sürükle. Uygulamalar’dan Pano’yu aç ve **⌥V** ile ilk kartını oluştur.

### Homebrew

Bu depo kendi [Homebrew paketini](Casks/pano.rb) sunar. Paketi inceleyip güveniyorsan şu komutları çalıştır.

```sh
brew tap kadiruysal57/pano https://github.com/kadiruysal57/Pano.git
brew trust --cask kadiruysal57/pano/pano
brew install --cask kadiruysal57/pano/pano
```

### Kaynak koddan kurulum

macOS 13 Ventura veya üzeri ve Apple Command Line Tools gerekir. Derleyici kurulu değilse Terminal’de `xcode-select --install` çalıştır ve kurulumun tamamlanmasını bekle.

```bash
git clone https://github.com/kadiruysal57/Pano.git
cd Pano
bash kur.sh
```

Git kullanmadan kurmak için [ZIP dosyasını indir](https://github.com/kadiruysal57/Pano/archive/refs/heads/main.zip), arşivi aç ve çıkarılan klasörde Terminal’den `bash kur.sh` çalıştır.

[Kurulum betiği](kur.sh) Pano’yu Mac’inde derleyip yerel olarak imzalar, `/Applications` veya `~/Applications` klasörüne kurar ve açar. Sonrasında **⌥V (Option + V)** ile her uygulamadan çağırabilirsin. Kısayol başka bir uygulamada kullanılıyorsa menü çubuğundaki Pano simgesinden değiştir.

## Kartlar mı, Hızlı Sıra mı?

**Kartlar** tekrar kullanacağın metinleri saklar. **Hızlı Sıra** tek seferlik bir liste oluşturur.

1. **⌥⇧V** ile toplamaya başla. Farklı uygulamalardan **⌘C** ile metin kopyala. Çok satırlı bir kopya tek öğe sayılır.
2. Topladığın öğeleri görmek veya gizlemek için göstergeye tıkla. Önizlemedeki satırları sürükleyerek yapıştırma sırasını değiştir. Göstergeyi taşımak için başlığını sürükle. Pano konumunu hatırlar. Sağ üst köşeye dönmek için **Ayarlar → Genel → Hızlı Sıra konumunu sıfırla** seçeneğini kullan. **⌥⇧V** ile tam listeyi aç. Öğeleri sürükleyerek sırala, sil veya **Kart olarak kaydet** ile düzenleyiciye aktar. **Karttan ekle** ile bir kartın tamamını veya tek bir satırı seç. Toplarken kartlara göz atmak panoyu değiştirmez.
3. Hedef uygulamada ilk **⌘V** toplamayı bitirir ve ilk metni yapıştırır. Her **⌘V** bir öğe ilerler. Paneli tekrar açman gerekmez. macOS Erişilebilirlik izni istediğinde Pano’yu etkinleştir. Açık sıra otomatik devam eder.

Toplama açıkken Pano sistem panosundaki metin değişikliklerini izler. Gizli olarak işaretlenmiş pano içeriklerini atlar. Geçici listeyi diske kaydetmez. Otomatik modda **Esc** ile veya menü çubuğundan iptal edebilirsin. Son yapıştırmada, yapıştırırken yeni bir şey kopyaladığında veya beş dakika işlem yapmadığında sıra kapanır. Son metin sistem panosunda kalır.

## İlk kartın

Aşağıdaki üç satırı birlikte kopyala.

```text
Ad soyad: Deniz Kaya
E-posta: deniz@example.com
Şirket: Studio 57
```

1. **⌥V** ile Pano’yu aç. **Panodan ekle** seçeneğine tıkla. Pano her satırı ayrı bir adıma dönüştürür.
2. Kartın adını **İletişim** yap, **⌘Return** ile kaydet ve **Esc** ile kapat.
3. Formdaki ilk alana tıkla. **⌥V** ile Pano’yu aç, `İletişim` yaz ve **Return** tuşuna bas. İlk değer artık panoda.
4. **⌘V** ile yapıştır. Ekranın üstündeki gösterge **2/3** olduğunda **Tab** ile sonraki alana geç ve yeniden yapıştır. Üçüncü alan için tekrarla.

**Sadece e-posta mı lazım?** Kart seçiliyken **⌘2** tuşlarına bas. İlk satırın metnine tıklamak sırayı başlatır. Sağındaki kopyalama simgesi yalnızca o değeri alır.

<details>
<summary>Kart düzenleyicisini gör</summary>

![Etiket, değer ve gizlilik seçenekleriyle üç adımlı kart düzenleyicisi](build/Kart.png)

</details>

## Otomatik geçiş ve izinler

**Ayarlar → İzinler** sekmesinde çalışan Pano’nun izin durumunu görebilirsin. **Erişilebilirlik ayarlarını aç** düğmesi seni doğrudan ilgili macOS ekranına götürür.

**Otomatik geçiş** için **Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik** bölümünde Pano’ya izin ver. Pano yalnızca sıra etkin olduğunda diğer uygulamalardaki **⌘V** ve **⌘⇧V** kısayollarını izler. Hedef uygulama yapıştırmayı reddetse bile kısayol sırayı ilerletebilir.

**İzin vermeden de kullanabilirsin.** Yapıştırdıktan sonra **⌥B** ile sonraki değeri hazırla. Sağ tık menüsünden yapıştırıyorsan da bu kısayolu kullan. Başka bir şey kopyaladığında sıra durur. Menü çubuğundan da iptal edebilirsin.

**Otomatik kopyala** ayarı kartlar arasında gezinirken seçilen kartın ilk değerini panoya alır. Mevcut pano içeriğini koruyarak gezinmek için bu ayarı kapatabilirsin. Yapıştırma sonrası otomatik geçiş çalışmaya devam eder.

## Temalar

Sol üstteki **[Ayarlar](docs/ayarlar.png)** düğmesiyle veya **⌘,** ile dil, tema, arka plan saydamlığı ve otomatik kopyalamayı yönetebilirsin. **Sistem** seçeneği Mac’inin tercih ettiği desteklenen dili kullanır. İstersen **Türkçe** veya **English** seç. Kart içerikleri aynı kalır.

**Arka plan saydamlığı** kaydırıcısını sağa çektikçe masaüstü daha görünür olur. Pano her tema için %0–100 arasındaki tercihini ayrı kaydeder. macOS’te **Saydamlığı azalt** açıksa arka plan opak kalır.

![Jarvis temasında Pano, arama alanı, ayarlar düğmesi ve kopyalama kartları](build/Pano.png)

| Minimal · Açık ve sade | Kehribar · Gün batımı |
| --- | --- |
| [![Minimal teması](build/Minimal.png)](build/Minimal.png) | [![Kehribar teması](build/Kehribar.png)](build/Kehribar.png) |

## Kısayollar

| İşlem | Varsayılan kısayol |
| --- | --- |
| Pano’yu aç veya kapat | ⌥V |
| Hızlı Sıra’yı başlat veya listeyi göster | ⌥⇧V |
| Kart veya adım ara | Yazmaya başla veya ⌘F |
| Kartlar arasında gezin | Yön tuşları veya kaydırma |
| Seçili karttan sırayı başlat | Return |
| Tek bir adımı kopyala | ⌘1 … ⌘9 |
| Sonraki adımı elle hazırla | ⌥B |
| Yeni kart oluştur / panodan ekle / düzenle | Kart ekranında ⌘N / ⌘V / ⌘E |
| Düzenleyicide ileri / geri git | Tab / ⇧Tab |
| Kaydet | ⌘Return |
| Kartı taşı | Arama kapalıyken ⌘← / ⌘→ |
| Silme moduna geç | ⌘Delete, ardından silinecek karta tıkla |
| Son silmeyi geri al | Pano açıkken 8 saniye içinde ⌘Z |

## Gizlilik

Kartlar macOS Anahtar Zinciri’nde saklanır. **Gizli** olarak işaretlediğin değerler maskelenir ve aramaya dahil edilmez. Kart adları ve etiketler görünür kalır.

Pano, gizli değerleri yerel panoya yazar ve pano geçmişi uygulamalarına kaydetmemeleri için işaretler. Diğer uygulamalar yine de pano içeriğini okuyabilir veya saklayabilir. Pano çalışmaya devam ediyorsa ve pano değişmediyse gizli değer 90 saniye sonra temizlenir.

## Güncelleme ve kaldırma

1.1.0 ve sonrasında **Ayarlar → Uygulama** bölümünde sürümünü görebilir ve **Şimdi denetle** ile GitHub’daki son kararlı sürümü kontrol edebilirsin. Günlük denetimi buradan kapatabilirsin. Denetim için GitHub’a sürüm bilgisi gönderilir. Kartların ve pano içeriğin gönderilmez.

Yeni sürüm hazır olduğunda sağ üstteki indirme simgesine veya menü çubuğundaki sürüm bilgisine tıkla. Taslağını kaydet ve **Güncelle**’yi seç. [Sparkle](https://sparkle-project.org/) güncelleme imzasını doğrular ve kurulum için onay ister. Daha eski sürümlerden ilk geçiş için yeni DMG’yi elle kur.

**Pano’yu kaldır → Çöp Sepeti’ne taşı** ile çalışan uygulamayı kaldırabilirsin. Başlangıç kaydı kaldırılır. Anahtar Zinciri’ndeki kartların ve ayarların korunur. Bu seçenek yalnızca `/Applications/Pano.app` veya `~/Applications/Pano.app` için kullanılabilir.

Homebrew ile kurduysan paket kaydını da güncel tutmak için `brew upgrade --cask kadiruysal57/pano/pano` veya `brew uninstall --cask kadiruysal57/pano/pano` kullan.

## Kaynak koddan güncelleme ve katkı

Açık taslağını kaydet. Git ile kurduysan proje klasöründe `git pull --ff-only && bash kur.sh` çalıştır. Betik çalışan sürümü kapatır ve uygulamayı yeniler. Otomatik geçiş için yeniden izin vermen gerekebilir.

İlk derlemede betik Sparkle’ı indirip SHA-256 değerini doğrular. Sparkle kendi lisansına tabidir.

Değişikliklerini `bash Tests/check.sh` ile sınayabilirsin. Testler gerçek pano ve Anahtar Zinciri yerine bellekte örnek veriler kullanır.

Pano işini kolaylaştırdıysa projeye **★ Star** vererek başkalarının da keşfetmesine yardımcı olabilirsin. [Hata bildir veya yeni bir kullanım fikri paylaş](https://github.com/kadiruysal57/Pano/issues). Örneklerinde gerçek parolalarını veya kişisel bilgilerini kullanma.

## Lisans

Pano’yu kişisel amaçlarla ve işinde ücretsiz kullanabilir, geliştirebilir ve projeye katkı sunabilirsin. Kurulum, yedekleme ve geliştirme için gerekli kopyalara izin verilir. Yazılı izin olmadan Pano’yu veya değiştirilmiş sürümlerini satamaz ya da yeniden dağıtamazsın. Ayrıntılar için [Pano Kullanım ve Geliştirme Lisansı](LICENSE) metnini incele.
