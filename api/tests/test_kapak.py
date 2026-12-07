import pytest

from app import kapaklar
from app.config import settings

PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 32
JPG = b"\xff\xd8\xff" + b"1" * 32


@pytest.fixture(autouse=True)
def gecici_klasor(tmp_path, monkeypatch):
    """Testler gerçek kapak klasörüne dokunmasın."""
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    return tmp_path


def _kitap(client, baslik):
    yanit = client.post("/books", json={"title": "Kitap", "author": "Yazar"}, headers=baslik)
    return yanit.json()["id"]


def _yukle(client, baslik, kitap_id, veri=PNG, ad="kapak.png"):
    return client.put(f"/books/{kitap_id}/cover", files={"file": (ad, veri, "image/png")}, headers=baslik)


def test_kapak_yuklenir_indirilir_ve_silinir(client, oturum, gecici_klasor):
    h = oturum()
    k = _kitap(client, h)
    yanit = _yukle(client, h, k)
    assert yanit.status_code == 200, yanit.text
    assert yanit.json()["cover_path"].endswith(".png")
    assert client.get(f"/books/{k}/cover", headers=h).content == PNG
    assert client.delete(f"/books/{k}/cover", headers=h).status_code == 204
    assert client.get(f"/books/{k}/cover", headers=h).status_code == 404
    assert list(gecici_klasor.iterdir()) == []


def test_yeni_kapak_eskisini_siler(client, oturum, gecici_klasor):
    h = oturum()
    k = _kitap(client, h)
    _yukle(client, h, k)
    ikinci = _yukle(client, h, k, JPG, "b.jpg").json()["cover_path"]
    assert [d.name for d in gecici_klasor.iterdir()] == [ikinci]


def test_kitap_silinince_kapak_dosyasi_da_silinir(client, oturum, gecici_klasor):
    h = oturum()
    k = _kitap(client, h)
    _yukle(client, h, k)
    assert client.delete(f"/books/{k}", headers=h).status_code == 204
    assert list(gecici_klasor.iterdir()) == []


def test_resim_olmayan_dosya_reddedilir(client, oturum, gecici_klasor):
    h = oturum()
    k = _kitap(client, h)
    assert _yukle(client, h, k, b"<script>alert(1)</script>").status_code == 415
    assert list(gecici_klasor.iterdir()) == []


def test_buyuk_dosya_reddedilir(client, oturum):
    h = oturum()
    k = _kitap(client, h)
    assert _yukle(client, h, k, PNG + b"0" * kapaklar.EN_BUYUK_BOYUT).status_code == 413


def test_baskasinin_kitabina_erisilemez(client, oturum):
    sahip, yabanci = oturum(), oturum()
    k = _kitap(client, sahip)
    _yukle(client, sahip, k)
    assert _yukle(client, yabanci, k).status_code == 404
    assert client.get(f"/books/{k}/cover", headers=yabanci).status_code == 404
    assert client.delete(f"/books/{k}/cover", headers=yabanci).status_code == 404
    assert client.get(f"/books/{k}/cover").status_code == 401
