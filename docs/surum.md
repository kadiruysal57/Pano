# Pano sürümü hazırlama

1. `kur.sh` içindeki `CFBundleShortVersionString` (örneğin 1.1.1) ve `CFBundleVersion` (artan tam sayı) değerlerini yükselt.
2. `bash Tests/check.sh` ve ardından `bash paketle.sh` çalıştır. Paketleme, Anahtar Zinciri’ndeki `com.pano.app.updates` hesabının Sparkle anahtarıyla imzalar. Özel anahtarı depoya ekleme. Anahtarın güvenli yedeğini sakla. Başka bir anahtar kullanan paketler mevcut kurulumlarda doğrulanamaz.
3. GitHub’da sürüm etiketi olarak `v1.1.1` biçimini kullan. Aynı taslak sürüme hem `build/Pano-1.1.1.dmg` hem de `build/appcast.xml` dosyasını yükle. İmzalı XML dosyasını düzenleme. İkisi de hazır olduğunda sürümü en güncel kararlı sürüm olarak yayımla.
4. `Casks/pano.rb` içindeki sürümü ve SHA-256 değerini paketleme çıktısına göre değiştir. Her iki README dosyasındaki rozet ve indirme bağlantılarını güncelle.
5. Önceki sürümde **Ayarlar → Uygulama → Şimdi denetle** ile yeni sürümü kontrol et. Kurulumu onaylayıp uygulama yeniden açıldığında sürüm numarasını doğrula.
