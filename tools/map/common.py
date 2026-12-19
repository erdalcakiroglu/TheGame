"""Harita ayar dosyası (tools/maps/<id>.json): bütün harita araçları ölçüleri buradan okur.

Alanlar docs/HARITA_REHBERI.md içinde anlatılır. Oyun arazi örneğini her zaman 3 oyun birimi aralıkla
okur (content_packages.gd › STEP); bu yüzden bir örnek 3 × unit_m metredir.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STEP = 3            # arazi örneği başına oyun birimi (oyunla aynı olmalı)
REGION = 512        # terrain.bin bölge kenarı, örnek
HEIGHT_SCALE = 20   # yükseklik PNG'sinde metre başına değer (16 bit; en çok 3.276 m)


def load(path):
    config = json.loads(Path(path).read_text(encoding="utf-8"))
    cols, rows = (int(v) // STEP for v in config["size_units"])
    assert cols * STEP == config["size_units"][0] and rows * STEP == config["size_units"][1], "size_units 3'ün katı olmalı"
    assert cols % 1024 == 0 and rows % 1024 == 0, "size_units 3072'nin katı olmalı (1024 örnek)"
    config["grid"] = (cols, rows)
    config["sample_m"] = STEP * float(config["unit_m"])
    return config


def proj4(config):
    p = config["projection"]
    return "+proj=%s +lat_0=%s +lon_0=%s +k=1 +datum=WGS84 +units=m +no_defs" % (p["proj"], p["lat_0"], p["lon_0"])


def package(config):
    return ROOT / config["package"]


def docs(config, name):
    """Yükseklik ve kabartma resimleri: <docs>/<id>-<name>.png."""
    return ROOT / config["docs"] / ("%s-%s.png" % (config["id"], name))
