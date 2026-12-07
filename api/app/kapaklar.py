"""Kapak resimlerinin diske yazılması ve silinmesi. Veritabanında yalnız dosya adı (cover_path) tutulur."""

import uuid
from pathlib import Path

from fastapi import HTTPException, UploadFile, status

from app.config import settings

EN_BUYUK_BOYUT = 5 * 1024 * 1024  # 5 MB


def kapak_klasoru() -> Path:
    klasor = Path(settings.upload_dir)
    klasor.mkdir(parents=True, exist_ok=True)
    return klasor


def _uzanti(veri: bytes) -> str | None:
    """Dosya türü, istemcinin söylediğine değil dosyanın ilk baytlarına bakılarak belirlenir."""
    if veri.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if veri.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if veri[:4] == b"RIFF" and veri[8:12] == b"WEBP":
        return "webp"
    return None


def kaydet(dosya: UploadFile) -> str:
    """Resmi denetleyip rastgele bir adla yazar ve dosya adını döner."""
    veri = dosya.file.read(EN_BUYUK_BOYUT + 1)
    if len(veri) > EN_BUYUK_BOYUT:
        raise HTTPException(status_code=status.HTTP_413_CONTENT_TOO_LARGE, detail="Kapak en fazla 5 MB olabilir")
    uzanti = _uzanti(veri)
    if uzanti is None:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, detail="Yalnız JPEG, PNG ya da WEBP resim yüklenebilir"
        )
    ad = f"{uuid.uuid4().hex}.{uzanti}"
    (kapak_klasoru() / ad).write_bytes(veri)
    return ad


def sil(ad: str | None) -> None:
    if ad:
        (kapak_klasoru() / ad).unlink(missing_ok=True)
