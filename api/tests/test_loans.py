from datetime import date, timedelta

from sqlalchemy import update

from app.db import SessionLocal
from app.models import Loan


def _kitap(client, baslik, ad="Kürk Mantolu Madonna"):
    yanit = client.post("/books", json={"title": ad, "author": "Sabahattin Ali"}, headers=baslik)
    assert yanit.status_code == 201, yanit.text
    return yanit.json()


def _odunc_ver(client, baslik, kitap_id, alan="Ayşe", due_at=None):
    govde = {"book_id": kitap_id, "borrower": alan}
    if due_at is not None:
        govde["due_at"] = due_at.isoformat()
    return client.post("/loans", json=govde, headers=baslik)


def test_odunc_ver_ve_listele(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    son = date.today() + timedelta(days=14)
    yanit = _odunc_ver(client, baslik, kitap["id"], "  Ayşe  ", son)
    assert yanit.status_code == 201, yanit.text
    odunc = yanit.json()
    assert odunc["borrower"] == "Ayşe"
    assert odunc["book_title"] == "Kürk Mantolu Madonna"
    assert odunc["lent_at"] == date.today().isoformat()
    assert odunc["due_at"] == son.isoformat()
    assert odunc["returned_at"] is None
    assert odunc["overdue"] is False
    assert [o["id"] for o in client.get("/loans", headers=baslik).json()] == [odunc["id"]]


def test_kitapta_aktif_odunc_gorunur(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    assert client.get(f"/books/{kitap['id']}", headers=baslik).json()["active_loan"] is None
    odunc = _odunc_ver(client, baslik, kitap["id"]).json()
    aktif = client.get(f"/books/{kitap['id']}", headers=baslik).json()["active_loan"]
    assert aktif["id"] == odunc["id"] and aktif["borrower"] == "Ayşe"
    assert client.get("/books", headers=baslik).json()[0]["active_loan"]["id"] == odunc["id"]


def test_odunctaki_kitap_tekrar_verilemez_409(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    assert _odunc_ver(client, baslik, kitap["id"]).status_code == 201
    yanit = _odunc_ver(client, baslik, kitap["id"], "Mehmet")
    assert yanit.status_code == 409
    assert yanit.json()["detail"] == "Bu kitap zaten ödünçte"


def test_iade_al_sonra_yeniden_verilebilir(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    odunc = _odunc_ver(client, baslik, kitap["id"]).json()
    yanit = client.post(f"/loans/{odunc['id']}/return", headers=baslik)
    assert yanit.status_code == 200, yanit.text
    assert yanit.json()["returned_at"] == date.today().isoformat()
    assert client.get(f"/books/{kitap['id']}", headers=baslik).json()["active_loan"] is None
    assert _odunc_ver(client, baslik, kitap["id"], "Mehmet").status_code == 201


def test_iki_kez_iade_409(client, oturum):
    baslik = oturum()
    odunc = _odunc_ver(client, baslik, _kitap(client, baslik)["id"]).json()
    assert client.post(f"/loans/{odunc['id']}/return", headers=baslik).status_code == 200
    yanit = client.post(f"/loans/{odunc['id']}/return", headers=baslik)
    assert yanit.status_code == 409
    assert yanit.json()["detail"] == "Bu kitap zaten iade edildi"


def test_aktif_ve_kitap_filtresi(client, oturum):
    baslik = oturum()
    a, b = _kitap(client, baslik, "A"), _kitap(client, baslik, "B")
    eski = _odunc_ver(client, baslik, a["id"], "Ali").json()
    client.post(f"/loans/{eski['id']}/return", headers=baslik)
    yeni = _odunc_ver(client, baslik, a["id"], "Veli").json()
    diger = _odunc_ver(client, baslik, b["id"], "Can").json()

    aktifler = client.get("/loans", params={"active": "true"}, headers=baslik).json()
    assert {o["id"] for o in aktifler} == {yeni["id"], diger["id"]}
    gecmis = client.get("/loans", params={"active": "false"}, headers=baslik).json()
    assert [o["id"] for o in gecmis] == [eski["id"]]
    a_gecmisi = client.get("/loans", params={"book_id": a["id"]}, headers=baslik).json()
    assert [o["id"] for o in a_gecmisi] == [yeni["id"], eski["id"]]  # aktif olan önce


def test_siralama_son_tarihi_yakin_once(client, oturum):
    baslik = oturum()
    bugun = date.today()
    uzak = _odunc_ver(client, baslik, _kitap(client, baslik, "Uzak")["id"], due_at=bugun + timedelta(days=30)).json()
    tarihsiz = _odunc_ver(client, baslik, _kitap(client, baslik, "Tarihsiz")["id"]).json()
    yakin = _odunc_ver(client, baslik, _kitap(client, baslik, "Yakın")["id"], due_at=bugun + timedelta(days=2)).json()
    liste = client.get("/loans", headers=baslik).json()
    assert [o["id"] for o in liste] == [yakin["id"], uzak["id"], tarihsiz["id"]]


def test_geciken_odunc_isaretlenir(client, oturum):
    baslik = oturum()
    odunc = _odunc_ver(client, baslik, _kitap(client, baslik)["id"], due_at=date.today()).json()
    assert odunc["overdue"] is False  # son gün bugünse henüz gecikmedi
    with SessionLocal() as db:
        db.execute(update(Loan).where(Loan.id == odunc["id"]).values(due_at=date.today() - timedelta(days=1)))
        db.commit()
    assert client.get("/loans", headers=baslik).json()[0]["overdue"] is True
    client.post(f"/loans/{odunc['id']}/return", headers=baslik)
    assert client.get("/loans", headers=baslik).json()[0]["overdue"] is False  # iade edilen gecikmiş sayılmaz


def test_dogrulama_422(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    assert _odunc_ver(client, baslik, kitap["id"], "   ").status_code == 422
    assert _odunc_ver(client, baslik, kitap["id"], "x" * 151).status_code == 422
    dun = date.today() - timedelta(days=1)
    yanit = _odunc_ver(client, baslik, kitap["id"], due_at=dun)
    assert yanit.status_code == 422
    assert "geçmişte" in yanit.text


def test_baska_kullanicinin_kitabi_ve_oduncu_404(client, oturum):
    a, b = oturum(), oturum()
    kitap = _kitap(client, a)
    assert _odunc_ver(client, b, kitap["id"]).status_code == 404
    odunc = _odunc_ver(client, a, kitap["id"]).json()
    assert client.get("/loans", headers=b).json() == []
    assert client.get("/loans", params={"book_id": kitap["id"]}, headers=b).json() == []
    assert client.post(f"/loans/{odunc['id']}/return", headers=b).status_code == 404
    assert client.delete(f"/loans/{odunc['id']}", headers=b).status_code == 404
    assert client.get(f"/books/{kitap['id']}", headers=a).json()["active_loan"] is not None


def test_odunc_kaydi_silinir(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    odunc = _odunc_ver(client, baslik, kitap["id"]).json()
    assert client.delete(f"/loans/{odunc['id']}", headers=baslik).status_code == 204
    assert client.get("/loans", headers=baslik).json() == []
    assert client.get(f"/books/{kitap['id']}", headers=baslik).json()["active_loan"] is None


def test_kitap_silinince_oduncleri_de_silinir(client, oturum):
    baslik = oturum()
    kitap = _kitap(client, baslik)
    _odunc_ver(client, baslik, kitap["id"])
    assert client.delete(f"/books/{kitap['id']}", headers=baslik).status_code == 204
    assert client.get("/loans", headers=baslik).json() == []


def test_giris_yoksa_401(client):
    assert client.get("/loans").status_code == 401
    assert client.post("/loans", json={"book_id": 1, "borrower": "A"}).status_code == 401
