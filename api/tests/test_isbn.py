"""Open Library sorgusu: ağa çıkılmaz, servis yanıtı sahtesiyle verilir."""

import httpx
import pytest

from app import openlibrary

ISBN = "9789754700905"


@pytest.fixture
def servis(monkeypatch):
    def _ayarla(yanit):
        def sahte(isbn):
            if isinstance(yanit, Exception):
                raise yanit
            return yanit

        monkeypatch.setattr(openlibrary, "_getir", sahte)

    return _ayarla


def test_kitap_bilgisi_doner(client, oturum, servis):
    servis(
        {
            f"ISBN:{ISBN}": {
                "title": "Tutunamayanlar",
                "authors": [{"name": "Oğuz Atay"}],
                "publishers": [{"name": "İletişim"}],
                "publish_date": "March 2009",
                "number_of_pages": 724,
            }
        }
    )
    yanit = client.get("/books/isbn/978-975-470-090-5", headers=oturum())
    assert yanit.status_code == 200, yanit.text
    assert yanit.json() == {
        "isbn": ISBN,
        "title": "Tutunamayanlar",
        "author": "Oğuz Atay",
        "publisher": "İletişim",
        "year": 2009,
        "pages": 724,
    }


def test_eksik_alanlar_bos_doner(client, oturum, servis):
    servis({f"ISBN:{ISBN}": {"title": "Kitap"}})
    veri = client.get(f"/books/isbn/{ISBN}", headers=oturum()).json()
    assert veri["title"] == "Kitap"
    assert veri["author"] is None and veri["year"] is None and veri["pages"] is None


def test_bulunamayan_isbn_404(client, oturum, servis):
    servis({})
    assert client.get(f"/books/isbn/{ISBN}", headers=oturum()).status_code == 404


def test_servise_ulasilamazsa_502(client, oturum, servis):
    servis(openlibrary.ServisHatasi())
    assert client.get(f"/books/isbn/{ISBN}", headers=oturum()).status_code == 502


def test_gecersiz_isbn_422(client, oturum):
    assert client.get("/books/isbn/123", headers=oturum()).status_code == 422


def test_giris_gerekir(client):
    assert client.get(f"/books/isbn/{ISBN}").status_code == 401


@pytest.mark.parametrize(
    "yanit",
    [
        httpx.Response(500),
        httpx.Response(200, text="json değil"),
        httpx.Response(200, json=["sözlük değil"]),
        httpx.ConnectTimeout("zaman aşımı"),
    ],
)
def test_bozuk_servis_yaniti_servis_hatasi_olur(monkeypatch, yanit):
    def sahte_get(adres, **_):
        if isinstance(yanit, Exception):
            raise yanit
        yanit.request = httpx.Request("GET", adres)
        return yanit

    monkeypatch.setattr(httpx, "get", sahte_get)
    with pytest.raises(openlibrary.ServisHatasi):
        openlibrary.ara(ISBN)


def test_servise_isbn_dogru_bicimde_gider(monkeypatch):
    giden = {}

    def sahte_get(adres, **secenekler):
        giden.update(secenekler["params"])
        return httpx.Response(200, json={}, request=httpx.Request("GET", adres))

    monkeypatch.setattr(httpx, "get", sahte_get)
    assert openlibrary.ara(ISBN) is None
    assert giden["bibkeys"] == f"ISBN:{ISBN}"
