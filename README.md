# Köz Yarığı v13 — İki kişilik co-op

Tek başına veya iki kişi oynanan, oturum tabanlı bir aksiyon RPG’si. Godot 4.3+ için GDScript ile hazırlandı. Godot 4.7.1 ile test edildi. Haritayı, karakterleri, efektleri ve sesleri oyun üretir. İnternet, harici görsel ve ses dosyası gerekmez.

## Başlangıç

Godot’ta project.godot dosyasını içe aktar ve F5 ile çalıştır. Pencere boyutunu oyundan değiştirmek için Godot’un gömülü oynatma seçeneğini kapat. Bir karakter kartına tıkla veya 1–4 tuşlarını kullan. Tek başına oynamak için **Tek Oyunculu Başla** düğmesine tıkla veya Enter’a bas.

## Birlikte oynama

1. İki oyuncu da aynı sürümü çalıştırıp kendi karakterini seçer. Aynı karakter de seçilebilir.
2. İlk oyuncu **Oda Kur** düğmesiyle UDP 7777 üzerinde bir oda açar. İkinci oyuncu gelene kadar bekler. Esc veya İptal ile bağlantıdan vazgeçebilir.
3. İkinci oyuncu **IP Adresi** alanına oda sahibinin yerel ağ IP adresini yazıp **Odaya Katıl** düğmesine tıklar. Aynı bilgisayarda iki ayrı oyun penceresiyle deniyorsan 127.0.0.1 kullan. Bu adres diğer bilgisayarlara bağlanmaz.
4. İkinci oyuncu bağlandığında iki karakter birlikte Köz Meydanı’nda başlar. P1 oda sahibi, P2 katılan oyuncudur.

Bağlantı doğrudan ENet üzerinden kurulur. Güvendiğin oyuncularla erişilebilir bir yerel ağda kullan. Oda listesi, aracı sunucu, otomatik port yönlendirmesi ve devam eden oyuna yeniden bağlanma yoktur. İki kişi ayrı ağlardaysa iki makine arasında UDP 7777 üzerinden doğrudan erişim gerekir.

Düşmanlar, hasar sonuçları, kamp yenilenmesi ve bölge geçişleri oda sahibinin oyununda yönetilir. Oyunculardan biri kapıdan geçtiğinde ikisi de birlikte gider. Zindan görüşü ve keşfi, görevler, sandıklar, envanterler ve yükseltmeler kişiseldir. Düşen XP küreleri ve ganimetler aynı konumda her oyuncu için ayrı ayrı toplanabilir. Cellat can düşürmez. Hasar veren kahraman ulti enerjisini ve varsa can çalma etkisini alır.

Co-op sırasında Esc, Tab, diyaloglar ve seviye seçimi yalnızca kendi kontrollerini durdurur. Oyun ve düşman saldırıları devam eder. Takım arkadaşın hayattaysa 8 saniye sonra onun yanında yarım canla dönersin. İkiniz de düşerseniz oyun biter. Biri odadan ayrılırsa veya bağlantı kesilirse iki taraf da karakter seçimine döner.

## Kontroller

| Tuş | İşlev |
|---|---|
| WASD veya yön tuşları | Hareket |
| Fare | Hedefleme |
| Sol tık veya Boşluk | Temel saldırı |
| Q ve E | Karakter yetenekleri. Yakında konuşma düğmesi görünürken E diyalog açar. |
| R | Enerji doluyken ulti, tek oyunculuda ölünce aynı karakterle yeni oyun, co-op bittiğinde ana menü |
| F veya ekrandaki düğme | Yakındaki sandığı aç, mağaraya gir veya zindan kapısını kullan |
| J | Kabul ettiğin görevler arasında geçiş yap |
| Tab | Envanter ve statlar. Eşyayı kullanmak için simgesine veya satırına tıkla. |
| Esc | Tek oyunculuda duraklat, görüntü modunu değiştir veya ana menüye dön. Co-op sırasında menüyü aç ya da odadan ayrıl. |

Karakter oturum boyunca sabittir. Ana menüye dönmek ve yeniden başlatmak bütün ilerlemeyi siler. Kayıt sistemi yoktur.

## Köz Meydanı ve Karanlık Mahzen

Meydandaki kamp ateşinin solunda tüccar Mira, sağında bilge Eren bulunur. Sağ üstteki haritada beyaz nokta seni, altın halka meydanı, mor kemer zindanı ve kırmızı baklava Ejderha Mağarası’nı gösterir.

Meydandan güneye in. İlk büyük kavşakta batıya, kurtlara giden yola sap. İkinci ayrımda güneye dön. Mor ışıklı taş kemere yaklaş ve Zindana gir düğmesine tıkla veya F’ye bas. Dönüş için başlangıç odasının güneyindeki altın ışıklı kemeri kullan.

Zindanda dokuz oda, sekiz koridor, dört gizli sandık ve 18 muhafız var. İlk girişte haritada sadece sen görünürsün. Yürüdükçe altı hücrelik bir yarıçap içinde dolaşılabilir zemin açılır. Aynı oyunda ormana gidip gelirken keşfin, açılmış sandıkların ve toplamadığın ganimetlerin korunur. Zindan muhafızları yeniden doğmaz. İksir süreleri ve yeteneklerin bekleme süreleri bölge değiştirince sıfırlanmaz.

Zindandaki yaratıkların ormandaki türlerine göre yaklaşık %55 daha fazla canı vardır, vuruşları 6 ek hasar verir ve yaklaşık %50 daha fazla XP bırakırlar. Her birinden bağımsız olarak %18 olasılıkla bir mücevher, %30 olasılıkla koleksiyonunda eksik bir kitap düşebilir. Zindan sandıkları normal ganimete ek olarak eksik bir kitap, koleksiyon tamamlandıysa mücevher verir. Ormanda önceden edindiğin bir kitabın sandığına rastlarsan ek bir XP kristali alırsın.

## Sekiz Mühür

Meydandaki Eren, batıdaki Bora, doğudaki Lale ve güneydeki Saye birbirinden bağımsız üçer görev verir. Bir NPC’ye yaklaş, E ile konuş ve görevi kabul et. Teslim etmek için aynı kişiye dön. Her birinden aynı anda bir görev alabilirsin. J ile izlediğin görevi değiştir. Mini haritada altın halka ilgili kişiyi gösterir.

Her yeni oyunda görev koşulları ve kitapların sandıklardaki yerleri yeniden belirlenir. Görev almadan önceki avlar, kamp temizlikleri ve zaferler de sayılır. Dört normal kamptan birindeki son yaratığı yenmek bir kamp temizliği sayılır. Kuzey kavşağının batısındaki Kül Muhafızı ayrı bir hedeftir. Saye’nin ikinci görevi teslim sırasında azami canını oturum boyunca 10 azaltır.

| Görev veren | 1. ödül | 2. ödül | Son ödül |
|---|---|---|---|
| Eren | 2 XP kristali | Elmas ayakkabı | Tüm hasarlara +%15 |
| Bora | Demir başlık ve ayakkabı | 2 güç iksiri | +1 savunma |
| Lale | Çelik gövde | 3 can iksiri | +8 azami can |
| Saye | 2 hız iksiri | Altın bacaklık | +4 hareket hızı |

### Kitaplar ve mücevherler

Ormandaki sekiz sandıkta sekiz farklı kitap vardır. Kızıl Alev, Gölge, Bilgelik, Doğa, Yıldırım, Kadim Zırh, Ölüm ve Gelgit kitapları yere çıkar ve yaklaştığında toplanır. Kitaplar görev tesliminde sende kalır. Gerekli iksirler ve mücevherler ancak tüm koşullar sağlandığında harcanır.

Ormandaki her yaratık, Kül Muhafızı ve ejderha yenildiğinde tek bir mücevher düşme ihtimali toplam %4’tür. Yakut, Safir, Zümrüt ve Karanlık Elmas eşit olasılıklıdır. Her görev zincirinin son aşaması farklı bir mücevher ister. Ejderha mücevher düşürürse ormana dönüşte mağara girişinde toplayabilirsin. Toplanmayan kitap ve taşlar süreyle kaybolmaz. Mini haritada renkli noktalarla görünür.

Tab ile çantayı aç ve sol alttan Kitaplar ve mücevherler düğmesini seç. Bu sayfada eksik kitaplar, taş sayıları ve her NPC için tamamlanan görev sayısı görünür. Oturum sıfırlandığında tüm ödüller ve görevler sıfırlanır.

**Takas** — Meydanın solundaki Mira bir can iksirini güç iksirine, bir güç iksirini hız iksirine, iki XP kristalini bir can iksirine dönüştürür. Altı av hakkı da bir can iksiri eder. Bu hakları harcamak av sayacını değiştirmez.

**Kuşanma** — Tab ile çantayı aç. Alt sıradaki ödüle tıklayınca parça ilgili yuvaya yerleşir. Aynı parçaya veya dolu yuvaya tıklayınca çıkar. Aynı malzemeyi iki yuvada kullanamazsın. Demir başlık ve altın bacaklık ayrı ayrı 1 savunma, çelik gövde 5 azami can, demir ayakkabı 2 hız ve elmas ayakkabı 3 hız verir. Savunma gelen hasarı azaltır ve bir isabet en az 1 hasar verir.

## Orman

Mini haritada beyaz nokta sensin. Altın kareler açılmamış sandıkları, kırmızı baklava kuzeydoğudaki mağarayı gösterir. Renkli kamp işaretleri temizlenince griye döner.

| Bölge | Grup | Toplam XP |
|---|---|---|
| Kuzeybatı | Alfa kuş ve üç yavru | 90 |
| Kuzeydoğu | Mavi Muhafız | 102 |
| Güneydoğu | Kızıl Dev | 115 |
| Güneybatı | Alfa kurt ve iki küçük kurt | 106 |

Kampa yaklaşmak ya da uzaktan bir yaratığa vurmak grubu harekete geçirir. Yeterince uzaklaşıp saldırıyı kesersen hayatta kalanlar yuvalarına döner ve iyileşir. Ormandaki normal kamplarda son yaratığın ölümünden 35 saniye sonra kamp yenilenir. Mağaradayken orman bekler. Ejderhayı yendiğinde aynı karakter ve envanterle ormana dönebilirsin.

Kamp yaratıkları ve 510 canlı Kül Muhafızı öldükleri yerde yeşil XP küreleri bırakır. Yaklaşınca küreler sana doğru çekilir. Tecrübe yalnızca küreler toplandığında eklenir. Kül Muhafızı 145 XP, ejderha 200 XP verir. Ejderha yenildiğinde küreleri ormana dönüşte mağaranın önüne taşınır. Çantadaki XP kristalleri kullanıldığında doğrudan XP verir.

İlk seviye 100 XP ister. Sonraki her eşik 35 XP artar. Fazla XP korunur. Her seviye artışında kartlardan birini tıklayarak veya numarasına basarak seç. Kazandığın özellikler oturum sonuna kadar sürer.

Ormandaki sekiz sandığın her biri bir kez açılır. İksir veya XP kristali doğrudan çantana girer. Kitabı almak için yanına yaklaş. İlk dört sandıktan rastgele sırayla her türden birer eşya çıkar. Can iksiri 40 can yeniler ve canın tamken tüketilmez. Güç veya hız iksiri 10 saniye boyunca ilgili değeri %30 artırır. Tekrar içmek süreyi yeniler. XP kristali 65 XP verir.

## Karakterler

| Karakter | Q | E | R |
|---|---|---|---|
| Savaşçı | Fareye doğru hasarlı atılma | Alevli kılıç | Beş kesikli alev yıldızı |
| Büyücü | Yok | Büyüyen dalga, ikinci basışta patlar | Fareyi izleyen ışın |
| Okçu | Basılı tutup bırakılan alevli ok | Otomatik yay tareti | On oklu alev novası |
| Cellat | Gölge Adımı | Tam tur biçme | Hareketli tırpan kasırgası |

Savaşçı kılıç, atılma, alev veya azami can geliştirebilir. Büyücü asa genişliği ve hasarı, patlama veya bekleme süresi seçeneklerine sahiptir. Okçu çift atış açabilir, ok gücünü veya atış ve germe hızını artırabilir. Cellat menzil ve hasar, can çalma veya gölge adımını geliştirir. Her isabette başlangıçta 5 can kazanır ve öldürdüğü orman yaratıklarından kalp düşmez.

## Yükseltmeler

Savaşçının kılıç hasarı ve Okçunun ok hasarı kart başına 0,5 artar. Büyücünün asası 0,8, Celladın tırpanı 0,6 ek hasar kazanır. Cellat can çalmasını her isabette 0,5 artırabilir. Tüm sınıflar 4 azami can veya 3 hareket hızı kazanabilir. Okçunun çift atışı temel hasarın %52’sini taşıyan iki ok üretir. Taretin başlangıç hasarı 15, atış aralığı 0,74 saniyedir. Sivri diş kartı taret okuna 0,5 hasar ekler. Çarklar kartı atış hızını %3 artırır.

Görseller ve 25 ses efekti kodla üretilir. Sesler 24 kHz, 16 bit tek kanallı PCM olarak bellekte oluşturulur.
