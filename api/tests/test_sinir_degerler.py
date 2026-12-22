"""Veritabanına sığmayan ya da bozuk değerler 500 değil, Türkçe mesajlı 422 döner."""

import pytest

BUYUK = 99_999_999_999  # PostgreSQL integer sınırının (2.147.483.647) üstünde


@pytest.mark.parametrize(
    "yol", [f"/books/{BUYUK}", f"/books?category={BUYUK}", f"/books?shelf={BUYUK}", f"/loans?book_id={BUYUK}"]
)
def test_cok_buyuk_numara_422(client, oturum, yol):
    yanit = client.get(yol, headers=oturum())
    assert yanit.status_code == 422, yanit.text
    assert yanit.json() == {"detail": "Girdiğin bilgileri kontrol et", "kod": 422, "hatalar": []}


@pytest.mark.parametrize(
    ("yol", "govde"),
    [
        ("/books", {"title": "a\x00b", "author": "Y"}),
        ("/shelves", {"name": "a\x00b"}),
        ("/loans", {"book_id": BUYUK, "borrower": "Ayşe"}),
    ],
)
def test_saklanamayan_govde_422_ve_sonraki_istek_calisir(client, oturum, yol, govde):
    baslik = oturum()
    assert client.post(yol, json=govde, headers=baslik).status_code == 422
    assert client.get("/books", headers=baslik).status_code == 200


@pytest.mark.parametrize(
    ("yol", "govde", "beklenen"),
    [
        ("/loans", {"book_id": 1, "borrower": "A", "due_at": "yarın"}, ("due_at", "Geçerli bir tarih yaz (YYYY-AA-GG)")),
        ("/loans", {"book_id": 1, "borrower": "A", "due_at": 1.5}, ("due_at", "Geçerli bir tarih yaz (YYYY-AA-GG)")),
        ("/books", {"title": 5, "author": "Y"}, ("title", "Metin olmalı")),
        ("/books", [1], ("istek", "Geçersiz değer")),
    ],
)
def test_dogrulama_mesajlari_ingilizce_kalmaz(client, oturum, yol, govde, beklenen):
    hatalar = client.post(yol, json=govde, headers=oturum()).json()["hatalar"]
    assert {"alan": beklenen[0], "mesaj": beklenen[1]} in hatalar


def test_bozuk_json_ve_eposta_mesaji(client, oturum):
    baslik = {**oturum(), "Content-Type": "application/json"}
    bozuk = client.post("/books", content=b"{bozuk", headers=baslik)
    assert bozuk.status_code == 422
    assert bozuk.json()["hatalar"] == [{"alan": "istek", "mesaj": "Gönderilen JSON bozuk"}]
    kayit = client.post("/auth/register", json={"email": "x", "password": "gizli-sifre-123", "display_name": "S"})
    assert kayit.json()["hatalar"] == [{"alan": "email", "mesaj": "Geçerli bir e-posta yaz"}]


def test_isbn_yalniz_0_9_rakamlari(client, oturum):
    assert client.get("/books/isbn/١٢٣٤٥٦٧٨٩٠", headers=oturum()).status_code == 422
