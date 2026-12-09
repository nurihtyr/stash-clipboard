# Changelog

## 0.3.1

**Değişti — cam artık gerçekten saydam (macOS 26+).** 0.3.0'da şeridin camı koyu
mor bir tona boyanıp altından %30 karartılıyordu. Sonuç opak, "koyu tema" gibi bir
şeritti: arkadaki duvar kağıdının rengi içinden geçmiyordu. Ton kaldırıldı,
karartma %25'e indi; şerit artık arkasını geçiriyor. Okunabilirlik camı
koyulaştırmak yerine metne verildi: gövde metni ve etiketler aydınlatıldı, her
metin ince bir koyu hale taşıyor (Dock'taki uygulama adlarındaki gibi). Ölçüm:
tonlanmamış cam düz beyaz bir zeminde orta griye dönüyor ve üstündeki açık metni
2,2:1'e düşürüyordu; %25 karartmayla 3,9:1, haleyle okunur (yakın çekimle
doğrulandı). macOS 14–15'e dokunulmadı.

## 0.3.0 — paketi geri alındı

**Yeni — kartın tamamı yerine bir parçasını al.** Kart içindeki metin artık
seçilebilir: sürükle, ⌘C. Seçim yokken ⌘C seçili kartın tamamını panoya
kopyalıyor ve şeridi kapatıyor; yapıştırmıyor, ⌘V'ye sen basıyorsun.
"Kopyalandı" sesi de kopyalamanın sesi, yapıştırmanın değil. Maskeli kart
açığa çıkarılmadan seçilemiyor. Fareyle iki hareket birbirine karışmıyor: tek
tık kartı seçiyor, sürükleme yalnızca metni. Başka karta geçmek (ok tuşu ya da
tıklama) metin seçimini siliyor — ⌘C, bir önceki karttan kalan bir parçayı
kopyalayamaz. İki kartta birden seçim kalırsa en son dokunulan kopyalanıyor.

**Yeni — Space ile büyük önizleme.** Seçili kart şeridin üstünde açılıyor ve
şeritle AYNI pencerede: şerit yukarı doğru uzuyor, alt kenarı ve kartlar yerinde
kalıyor. Uzun metin kaydırılır ve seçilebilir, görsel tam boy ve oranı bozulmadan
görünür. Space ya da Esc yalnızca önizlemeyi kapatıyor, şerit açık kalıyor; ↵
yapıştırır (⌥↵ süzgeçlerle), ⌘C seçimi kopyalar — seçim yoksa kartın tamamını.
← → seçimi gezdirirken önizleme de yeni karta kayıyor. Arama yazarken Space boşluk
yazmaya devam ediyor; yazmaya başlamak açık önizlemeyi kapatıyor. Hassas içerik
önizlemede de maskeli açılıyor ve bir kartta "Reveal" denmiş olması sıradaki
maskeli kartı açmıyor.

**Yeni — sağ tık menüsü.** Kartın herhangi bir yerinde: Copy, Preview, Pin /
Unpin, Move to Shelf, Delete. Hover kontrollerindeki ilke aynen geçerli: menü
tıklanan kart üzerinde çalışır, seçili kart üzerinde değil.

**Yeni — macOS 26 ve üzerinde Liquid Glass.** Şeridin kendisi, kartlar, sekme
kapsülleri, arama kutusu ve kart üstü kontroller sistemin Liquid Glass yüzeyiyle
çiziliyor: arka plan camdan seçiliyor, kenarlarda ışık kırılıyor. Cam koyu mor bir
tonla ve %30 karartmayla çekiliyor; onsuz açık bir zemin üzerinde 10–11pt'lik
etiketler 3,7:1'e düşüyordu, şimdi gövde metni 6,8:1 ve etiketler 4,5:1 (beyaz
zemin üzerinde, ekran görüntüsünden ölçüldü). Önizleme de bu yüzden ayrı pencere
değil: cam, klavye odağı olmayan pencerede soluk griye dönüyor ve üstündeki metin
2,9:1'e düşüyordu. macOS 14–15'te görünüm 0.2.0'daki gibi kalıyor.

Bu üçü gerçek paneller üzerinde sentetik fare ve klavye olaylarıyla doğrulandı.
Sırasında seçilebilir metnin açtığı üç sorun bulundu ve kapatıldı; hiçbiri
0.2.0'da yoktu, üçü de bu sürümde yaşanmış olurdu:

- Metin seçilince o metnin görünümü klavyeyi ele geçiriyordu: yazma aramaya
  gitmiyor, ok tuşları gezmiyor, Space ve Esc hiçbir şey yapmıyordu. Şerit
  tuşları artık yanıt zincirine düşmeden önce alıyor; önizleme aynı pencerede
  olduğu için onun tuşları da aynı yerden geçiyor.
- Kartın metnine tek tıklamak kartı seçmiyordu (seçilebilir metin tıklamayı
  yutuyordu). Metnin kendisine takılan eşzamanlı hareket tıklamayı görüyor,
  sürüklemeyi görmüyor.
- Metnin üstünde sağ tık sistem metin menüsünü (Cut, Copy, Font, …) açıyordu.
  Sağ tık artık doğrudan kök görünüme gidiyor; SwiftUI menüyü tıklanan yere
  göre kurduğu için doğru kartın menüsü açılıyor.

⌘C'nin "seçim var mı" sorusu AppKit'in Services sözleşmesiyle yanıtlanıyor
(`validRequestor` + `writeSelection`): ⌘C'nin normal yolu (`performKeyEquivalent`)
SwiftUI'nin metin görünümünde tuşu "işlendi" sayıyor ama seçimi panoya
yazmıyor.

**Değişti — derlemek için Xcode gerekiyor.** macOS 27 SDK'sinde SwiftUI'nin
`@State`'i makro oldu ve derleyici eklentisi yalnızca Xcode.app'ın içinde
geliyor. Command Line Tools seçiliyken derleme `plugin for module
'SwiftUIMacros' not found` ile düşüyor. `scripts/bundle.sh`, Xcode kuruluysa
ona kendisi geçiyor (`xcode-select` ayarına dokunmadan).

**Düzeltildi — özel kısayollar `⌥⌘#40` gibi görünüyordu.** Harfler, rakamlar ve
düzenleme/ok/F tuşları artık gerçek adıyla gösteriliyor.

**Küçük bulgular kapatıldı.** Küçük resim üretimi ImageIO'ya taşındı
(`lockFocus` eski API'ydi); Ayarlardaki uyarı penceresi güncel `alert` API'sini
kullanıyor; güncelleyici her istek için yeni bir `URLSession` açıp bırakıyordu;
derleyicinin iki uyarısı kapatıldı; kimse çağırmayan `ClipStore.search`
kaldırıldı.

**Düzeltildi — tam ekran bir uygulama varken şerit bir daha açılmıyordu.** Belirti
0.2.0'da düzeltilenle birebir aynı ("ne kısayol ne menü çalışıyor, tek çare
uygulamayı yeniden başlatmak") ama sebep başka: ortamda tam ekran bir Space
varken pencere sunucusu paneli aktif OLMAYAN bir Space'e bağlıyor.
`.canJoinAllSpaces` bunu engellemiyor. Panel AppKit'e göre görünür, çerçevesi de
ekranla kesişiyor — yani "açık" sayılıp kapatılıyordu; kullanıcının baktığı
Space'te ise hiç çizilmiyordu. Artık "açık mı" sorusu Space üyeliğini de soruyor,
panel açılırken yanlış Space'e bağlandıysa kendini onarıyor, onaramazsa sıfırdan
kuruluyor (yeni bir pencere her zaman aktif Space'e iliştirilir). Tam ekran
Terminal + komşu Space'e geçiş ile üretildi: düzeltmeden önce üst üste üç ölü
basış, sonra 4/4 doğru aç/kapa.

## 0.2.0

**Düzeltildi — kısayolu değiştirmek işe yaramıyordu.** Ayarlar'dan yeni bir
kombinasyon seçmek onu diske yazıyor ve ekranda gösteriyordu, ama kaydı
değiştirmiyordu: şerit yeniden başlatılana kadar hâlâ ESKİ kısayolla açılıyordu.
Sebep, "önceki kombinasyon"un ayarlar mağazasından okunmasıydı — ayarlar
penceresi mağazayı bildirimden önce güncellediği için karşılaştırma her zaman
"değişmedi" diyordu.

**Düzeltildi — kısayol açılışta sessizce ölü kalabiliyordu.** Ölçüldü: temiz
açılışların yaklaşık 5'te 1'i. `RegisterEventHotKey` `noErr` dönüyor, yani
hiçbir hata görünmüyor, ama tuşa basınca hiçbir şey olmuyordu; menüden "Open
Stash" çalıştığı için de sorun kısayola özeldi. Sebep: aynı anda çalışan ikinci
bir kopya (ör. yeni sürümü eskisi kapanmadan açmak) aynı kombinasyonu
kaydediyor, ölmekte olan kopya sistem yuvasını bizden sonra bırakıyor ve yuva
boşta kalıyordu. Artık açılışta çalışan diğer kopyalar devralınıp kapatılıyor
(veritabanına iki yazar da böylece engelleniyor) ve kayıt iki saniye sonra bir
kez tazeleniyor. Zorla ikinci kopya açarak 3/3, art arda açılışta 8/8 doğrulandı.

**Düzeltildi — ekran uyuduktan sonra şerit bir daha açılmıyordu.** Şerit
açılırken önce ekranın altına konup animasyonla yukarı kayıyor. Animasyon
çalışmadığında (ekran uykudan yeni uyandığında, Erişilebilirlik > "Hareketi
azalt" açıkken, pencere sunucusu animasyonları bastırdığında) panel başlangıç
konumunda kalıyordu: görünmez, ama pencere "açık" sayıldığı için bir sonraki
kısayol basışı onu kapatıyordu — kullanıcı için şerit ne kısayolla ne menüden
açılıyor. Artık son kare garanti altında ve "açık mı" sorusu ekranla kesişime
bakıyor, yani takılmış bir panel kendi kendine onarılıyor. Ekranı uyutup
uyandırarak üretildi ve düzeltmeden sonra 2/2 doğrulandı.

**Yeni — uygulama kendini güncelliyor.** Menüde "Check for Updates…". Günde bir
GitHub'a yeni sürüm olup olmadığı soruluyor (Ayarlar > Updates'ten kapatılabilir);
bulununca menü öğesi "Update to X…" oluyor, tıklayınca indirilip yerine
kuruluyor ve Stash yeniden açılıyor. Silip yeniden indirmek yok.

- İnen bundle, imzası Stash'in yayın kimliğine (ekip `HN964HX2UA`) uymazsa
  reddediliyor ve siliniyor — indirilen kod, doğrulanmadan çalıştırılmıyor.
- Sürüm ve bundle kimliği de kontrol ediliyor: eski bir zip'i yeni diye sunmak
  (downgrade) geçmiyor.
- Takas, Stash kapandıktan sonra bağımsız bir betikle yapılıyor; kopyalama
  başarısız olursa eski kopya geri konuyor.
- Uygulamanın bulunduğu yer yazılabilir değilse, KAPANMADAN önce söylüyor.
- Bu, uygulamanın ağa çıktığı tek yer (bkz. README, Gizlilik).

## 0.1.0 — yayınlanmadı

İlk sürüm.

- Metin, görsel, bağlantı ve dosya kopyalarının geçmişi
- Ekranın altına yapışık kart şeridi, ⌥⌘V ile açılır
- Yazarak arama
- Doğrudan yapıştırma (Erişilebilirlik izniyle), izinsizse panoya kopyalama
- Sabitleme ve raflar
- Yapıştırma filtreleri: düz metin, boşluk temizleme, akıllı tırnak düzeltme
- Hassas içerik koruması: iş birliği tipleri, uygulama kara listesi, desen maskeleme
- Elle temizleme; görseller 2 GB'ı aşarsa en eskiler budanır
- Açılışta başlatma (`SMAppService`, yalnızca `/Applications`'a kurulu bundle için)
