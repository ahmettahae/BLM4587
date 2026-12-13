def _kendim(client, baslik):
    return client.get("/me", headers=baslik).json()


def test_giris_yapmadan_ve_normal_kullanici_erisemez(client, oturum):
    assert client.get("/admin/users").status_code == 401
    assert client.put("/admin/users/1/role", json={"role": "admin"}).status_code == 401
    kullanici = oturum()
    assert client.get("/admin/users", headers=kullanici).status_code == 403
    assert client.put("/admin/users/1/role", json={"role": "admin"}, headers=kullanici).status_code == 403


def test_yonetici_kullanicilari_kitap_sayisiyla_gorur(client, oturum, yonetici_oturumu):
    yonetici = yonetici_oturumu()
    kullanici = oturum()
    for baslik in ("Bir", "İki"):
        assert client.post("/books", json={"title": baslik, "author": "Yazar"}, headers=kullanici).status_code == 201
    kimlik = _kendim(client, kullanici)["id"]

    liste = client.get("/admin/users", headers=yonetici)
    assert liste.status_code == 200, liste.text
    satir = next(u for u in liste.json() if u["id"] == kimlik)
    assert satir["book_count"] == 2
    assert satir["role"] == "user"
    assert satir["created_at"]
    assert "password_hash" not in satir
    assert next(u for u in liste.json() if u["id"] == _kendim(client, yonetici)["id"])["book_count"] == 0


def test_rol_verilir_ve_geri_alinir(client, oturum, yonetici_oturumu):
    yonetici = yonetici_oturumu()
    kullanici = oturum()
    kimlik = _kendim(client, kullanici)["id"]

    yanit = client.put(f"/admin/users/{kimlik}/role", json={"role": "admin"}, headers=yonetici)
    assert yanit.status_code == 200, yanit.text
    assert yanit.json()["role"] == "admin"
    # Yetki aynı oturumda hemen geçerli olur.
    assert client.get("/admin/users", headers=kullanici).status_code == 200

    yanit = client.put(f"/admin/users/{kimlik}/role", json={"role": "user"}, headers=yonetici)
    assert yanit.json()["role"] == "user"
    assert client.get("/admin/users", headers=kullanici).status_code == 403


def test_kendi_rolu_degistirilemez(client, yonetici_oturumu):
    yonetici = yonetici_oturumu()
    kimlik = _kendim(client, yonetici)["id"]
    yanit = client.put(f"/admin/users/{kimlik}/role", json={"role": "user"}, headers=yonetici)
    assert yanit.status_code == 409
    assert yanit.json()["detail"] == "Kendi rolünü değiştiremezsin"
    assert _kendim(client, yonetici)["role"] == "admin"


def test_olmayan_kullanici_ve_gecersiz_rol(client, oturum, yonetici_oturumu):
    yonetici = yonetici_oturumu()
    assert client.put("/admin/users/999999999/role", json={"role": "user"}, headers=yonetici).status_code == 404
    kimlik = _kendim(client, oturum())["id"]
    assert client.put(f"/admin/users/{kimlik}/role", json={"role": "patron"}, headers=yonetici).status_code == 422
