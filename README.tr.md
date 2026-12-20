<p align="center">
  <img src="images/icon.png" width="112" alt="DiskGlade">
</p>

# DiskGlade

[English](README.md) · [Türkçe](README.tr.md)

Mac’inde hangi dosyaların yer kapladığını gör. Bir klasörü tara, halka veya kutu haritasında incele ve Çöp Sepeti’ne taşımak istediğin dosyaları gözden geçir.

[**DiskGlade 1.0.0’ı indir**](https://github.com/dogaerdemir/DiskGlade/releases/download/v1.0.0/DiskGlade-1.0.0.dmg) · [Sürüm notları](https://github.com/dogaerdemir/DiskGlade/releases) · [SHA-256](https://github.com/dogaerdemir/DiskGlade/releases/download/v1.0.0/DiskGlade-1.0.0.dmg.sha256)

![DiskGlade ile macOS sistem klasörlerinin halka haritası](images/rings-tr.jpg)

## Kurulum

Apple Silicon veya Intel işlemcili, macOS 26 ve üzeri bir Mac gerekir. İmzalı ve Apple noter onaylı DMG’yi aç, DiskGlade’i Uygulamalar klasörüne sürükleyip oradan çalıştır. Uygulama, Sistem Ayarları’ndaki dil tercihine göre Türkçe veya İngilizce açılır.

Dağıtılan sürüm çalışırken günde bir kez GitHub’ı denetler. Sparkle güncelleme listesinin ve indirilen disk imajının imzasını doğrular. Otomatik yükleme varsayılan olarak açıktır. Kurulum uygulamadan çıktığında tamamlanabilir. DiskGlade menüsünden bu tercihleri değiştirebilir veya **Güncellemeleri Denetle…** seçeneğini kullanabilirsin.

## Klasörü inceleme

- **Alan Haritası** dosya ve klasörlerin kapladığı alanı gösterir. Bir klasörün içeriğine girebilir veya yol çubuğuyla üst klasöre dönebilirsin.
- **Kategoriler** disk kullanımını dosya türüne göre gruplar. Bir kategoriyi **Büyük Dosyalar** ekranında açıp boyut, tarih veya konuma göre filtreleyebilirsin.
- **Kopya Dosyalar** boyutu, örnek parçaları ve tüm içeriğin SHA-256 özetini karşılaştırır. Önerilen seçim her grupta en eski kopyayı korur. Önizleme, kalacak bir kopyayı gösterir. Taşıma öncesinde içerik tekrar denetlenir.

![Klasörlerin kapladığı alanın kutu haritası](images/map-tr.jpg)

## Kaldırmadan önce

**Sistem Çöpü** yerel önbellekleri, günlükleri, geliştirici dosyalarını ve Çöp Sepeti’ni inceler. **Uygulamalar** ortak ve kullanıcıya ait uygulama klasörlerini tarar. Her iki ekran da alan haritası için seçtiğin klasörden bağımsız çalışır. Uygulama verileri ve paylaşılabilecek öğeler başlangıçta seçili değildir. Özellikle aynı geliştiricinin birden çok uygulamasını veya farklı Xcode sürümlerini kullanıyorsan bu öğeleri ayrı ayrı incele.

Normal dosyalar Çöp Sepeti’ne taşınır. Yer, Çöp Sepeti’ni boşalttığında açılır. Çöp Sepeti’ndeki öğeleri silmek ve simülatör cihazlarını veya çalışma zamanlarını kaldırmak kalıcıdır. Bu işlemler için ayrıca onay gerekir. Önemli dosyalarını önceden yedekle.

## Boyutlar nasıl hesaplanır?

DiskGlade diskte ayrılan blokları ölçer. Harita küçük dosyaları gruplar. Ayrıntılı listelerde diskte en az 1 MB yer kaplayan öğeler bulunur. Uygulama paketleri tek öğe olarak görünür. Kopya araması paketleri, sabit bağlantılı dosyaları ve içeriği 1 MB’tan küçük dosyaları atlar. APFS’in paylaşılan blokları, erişim izinleri ve yalnızca bulutta duran veriler nedeniyle açılacak alan tahminden farklı olabilir.

Tam Disk Erişimi isteğe bağlıdır. Bazı konumlar okunamayabilir. Taramalar Mac’inde çalışır. Reklam veya analitik yoktur. İzinler ve güncelleme trafiği için [gizlilik açıklamasına](PRIVACY.md) bakabilirsin.

## Derleme ve lisans

Xcode’da `DiskGlade.xcodeproj` dosyasını aç, DiskGlade şemasını seç ve My Mac üzerinde çalıştır. [Derleme kılavuzu](BUILDING.md) proje yapısını, paketlemeyi, Homebrew Cask oluşturmayı ve güncelleme imzalarını açıklar.

Telif hakkı © 2026 Doğa Erdemir. [GPL-3.0-only](LICENSE) lisansıyla dağıtılır. Yayın paketi [Sparkle](https://github.com/sparkle-project/Sparkle) ve ilgili lisans metinlerini içerir.
