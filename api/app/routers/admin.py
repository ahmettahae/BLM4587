from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.db import get_db
from app.deps import require_admin
from app.metin import tr_sirala
from app.models import Book, User
from app.schemas import RoleIn, UserAdminOut

router = APIRouter(prefix="/admin", tags=["yönetici"])


@router.get("/ping", summary="Yönetici kontrolü")
def ping(admin: User = Depends(require_admin)) -> dict[str, str]:
    """Yönetici yetkisini denemek için basit uç."""
    return {"durum": "ok", "yonetici": admin.display_name}


def _cikti(user: User, kitap_sayisi: int) -> UserAdminOut:
    return UserAdminOut(
        id=user.id,
        email=user.email,
        display_name=user.display_name,
        role=user.role,
        created_at=user.created_at,
        book_count=kitap_sayisi,
    )


def _kitap_sayisi(db: Session, user_id: int) -> int:
    return db.scalar(select(func.count()).select_from(Book).where(Book.user_id == user_id))


@router.get("/users", response_model=list[UserAdminOut], summary="Kullanıcıları listele")
def kullanicilar(admin: User = Depends(require_admin), db: Session = Depends(get_db)) -> list[UserAdminOut]:
    """Tüm kullanıcılar, ada göre sıralı; her birinin kitap sayısıyla. Kitapların kendisi dönmez."""
    satirlar = db.execute(
        select(User, func.count(Book.id)).outerjoin(Book, Book.user_id == User.id).group_by(User.id).order_by(User.id)
    ).all()
    ciktilar = [_cikti(user, sayi) for user, sayi in satirlar]
    return sorted(ciktilar, key=lambda u: tr_sirala(u.display_name))


@router.put(
    "/users/{user_id}/role",
    response_model=UserAdminOut,
    summary="Kullanıcının rolünü değiştir",
    responses={404: {"description": "Kullanıcı yok"}, 409: {"description": "Kendi rolünü değiştiremezsin"}},
)
def rol_degistir(
    user_id: int, veri: RoleIn, admin: User = Depends(require_admin), db: Session = Depends(get_db)
) -> UserAdminOut:
    """Rolü `user` ya da `admin` yapar. Kimse kendi rolünü değiştiremez, böylece en az bir yönetici kalır."""
    if user_id == admin.id:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Kendi rolünü değiştiremezsin")
    # İki yönetici aynı anda birbirinin yetkisini almasın: yönetici satırlarını kilitle,
    # kilidi aldıktan sonra isteği yapanın hâlâ yönetici olduğunu yeniden kontrol et.
    yoneticiler = db.scalars(select(User.id).where(User.role == "admin").order_by(User.id).with_for_update()).all()
    if admin.id not in yoneticiler:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Bu işlem için yönetici yetkisi gerekir")
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Kullanıcı bulunamadı")
    user.role = veri.role
    db.commit()
    return _cikti(user, _kitap_sayisi(db, user.id))
