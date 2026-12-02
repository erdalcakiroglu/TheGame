# Air Force Commander — Claude Çalışma Kuralları

Bu dosyayı her oturumda oku. Projenin kaynağı üç dokümandır ve kod yazmadan önce bunları oku:

- `docs/GDD.md` — oyun tasarımı ve kapsam
- `docs/TDD.md` — teknik mimari ve dizin yapısı
- `docs/ROADMAP.md` — aşamalar ve kabul kriterleri
- `docs/KURALLAR.md` — oyun kuralları ve sayısal başlangıç değerleri

## Çalışma kuralları

1. **Tek aşama:** ROADMAP'te hangi sürümde olduğumuzu belirt. Yalnızca o aşamanın işini yap. Sonraki aşamaya geçme.
2. **Kapsam:** Yeni bağımlılık, eklenti veya GDD'de olmayan bir özellik gerekiyorsa önce sor, sonra yap.
3. **Küçük değişiklik:** Her değişiklikten sonra şunları raporla:
   - Değiştirilen dosyalar
   - Ne yaptığının tek cümlelik açıklaması
   - Nasıl test edileceği (Godot'da hangi adımlar)
   - Bilinen eksikler
4. **Test edilmemiş kodu "çalışıyor" diye raporlama.** Test edemediysen bunu açıkça söyle.
5. **Sayılar koda gömülmez.** Oyun değerleri `data/` altındaki JSON dosyalarında tutulur. Değer değiştirirken KURALLAR.md'yi de güncelle.
6. **Sahne, arayüz ve oyun kuralları ayrı tutulur.** UI doğrudan oyun durumunu değiştirmez; komut ve sinyal kullanır.
7. **Rastgelelik:** Yalnızca görev seed'inden üretilen RandomNumberGenerator kullanılır. `randi()` veya global rastgelelik kullanma.
8. **Godot sürümü:** Kurulu sürümü değiştirme. Sürüm farkı gerekiyorsa önce sor.
9. **Commit:** Her tamamlanan iş paketinden sonra küçük bir Git commit öner. Commit mesajı aşama numarasını içersin (örnek: `0.0.3: tek araç sprite, seçim, hareket`).
10. **Kullanıcı Godot'da kendisi test eder.** Ben kodu yazarım, sen çalıştırıp sonucu bana bildirirsin. Kullanıcının oyun geliştirme deneyimi sınırlı olduğu için her yeni kavramı (sahne, düğüm, sinyal) bir cümleyle açıkla.

## Dil

- Dokümanlar ve kullanıcıyla konuşma: Türkçe.
- Kod, dosya ve değişken adları: İngilizce (GDScript geleneği).
- Oyun metinleri: `data/game_settings.json` içindeki `locale` üzerinden yönetilir.

## Dosya yapısı

TDD §3'teki dizin yapısını uygula. `.godot/` klasörünü Git dışında tut.
