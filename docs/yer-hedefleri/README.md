# Yer hedeflerinin görünümü

Godot 4.7.2 ile aynı ışık ve sabit kamerada alınmış model önizlemeleri. Görseller yüzey ayrıntılarına odaklanır. Görev sahnesinde temel bloklarının alt bölümü arazi içinde kalır.

| Tesis | Önce | Sonra |
| --- | --- | --- |
| Depo | ![Eski depo](old_depot.png) | ![Çatı panelleri ve yükleme alanı](new_depot.png) |
| Komuta merkezi | ![Eski avlu](old_command.png) | ![Çatı arması ve bölmeli avlu](new_command.png) |
| Havaalanı | ![Eski apron](old_airfield.png) | ![Park yeri sınırları](new_airfield.png) |

Zemin işaretleri modellerin yerel koordinatlarını kullanır. Model yerleşimi değiştiğinde çizgilerin hizasını bu önizlemeyle kontrol edin.

~~~sh
godot --headless --path . --script tests/test_ground_kit.gd
godot --path . --windowed --resolution 800x600 --script tests/preview_ground_sites.gd -- res://docs/yer-hedefleri/new_
~~~
