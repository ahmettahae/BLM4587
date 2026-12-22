"""İlk yöneticiyi atayan komut: python -m app.cli yonetici-yap <e-posta>."""

from app.cli import yonetici_yap


def test_yonetici_yap_rolu_degistirir(client, kayit_ol, giris_yap, capsys):
    kullanici, sifre = kayit_ol()
    assert yonetici_yap(kullanici["email"].upper()) == 0  # büyük harfle yazılsa da bulur
    assert "artık yönetici" in capsys.readouterr().out
    token = giris_yap(kullanici["email"], sifre).json()["access_token"]
    assert client.get("/admin/ping", headers={"Authorization": f"Bearer {token}"}).status_code == 200


def test_olmayan_kullanici_hata_kodu_doner(yeni_eposta, capsys):
    assert yonetici_yap(yeni_eposta()) == 1
    assert "Kullanıcı bulunamadı" in capsys.readouterr().out
