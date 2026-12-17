"""Open Library'den ISBN ile kitap bilgisi okuma (anahtar gerektirmeyen açık servis)."""

import logging
import re

import httpx

ADRES = "https://openlibrary.org/api/books"
ZAMAN_ASIMI = 8.0  # saniye

log = logging.getLogger("kitapligim")


class ServisHatasi(Exception):
    """Open Library'ye ulaşılamadı ya da beklenmeyen bir yanıt geldi."""


def _getir(isbn: str) -> dict:
    """Servisten ham JSON'u okur. Testler bu fonksiyonu sahtesiyle değiştirir."""
    try:
        yanit = httpx.get(
            ADRES,
            params={"bibkeys": f"ISBN:{isbn}", "format": "json", "jscmd": "data"},
            headers={"User-Agent": "Kitapligim/1.0 (ders projesi)"},
            timeout=ZAMAN_ASIMI,
        )
        yanit.raise_for_status()
        veri = yanit.json()
    except (httpx.HTTPError, ValueError) as hata:
        log.warning("Open Library sorgusu başarısız: %s", type(hata).__name__)
        raise ServisHatasi from hata
    if not isinstance(veri, dict):
        raise ServisHatasi
    return veri


def _metin(deger: object, en_fazla: int = 255) -> str | None:
    if not isinstance(deger, str):
        return None
    return deger.strip()[:en_fazla] or None


def _adlar(liste: object) -> str | None:
    """[{"name": "..."}] listesindeki adları virgülle birleştirir."""
    if not isinstance(liste, list):
        return None
    adlar = [o["name"].strip() for o in liste if isinstance(o, dict) and isinstance(o.get("name"), str)]
    return _metin(", ".join(a for a in adlar if a))


def ara(isbn: str) -> dict | None:
    """Kitabın bilgilerini döner; Open Library'de yoksa None."""
    kayit = _getir(isbn).get(f"ISBN:{isbn}")
    if not isinstance(kayit, dict):
        return None
    # Basım tarihi serbest metindir ("March 2009", "2009"); içindeki dört haneli yıl alınır.
    yil = re.search(r"\b(1[5-9]\d\d|20\d\d)\b", str(kayit.get("publish_date", "")))
    sayfa = kayit.get("number_of_pages")
    return {
        "isbn": isbn,
        "title": _metin(kayit.get("title")),
        "author": _adlar(kayit.get("authors")),
        "publisher": _adlar(kayit.get("publishers")),
        "year": int(yil.group()) if yil else None,
        "pages": sayfa if isinstance(sayfa, int) and 1 <= sayfa <= 50000 else None,
    }
