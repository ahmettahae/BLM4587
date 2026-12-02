from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload

from app.db import get_db
from app.deps import get_current_user
from app.models import Book, Loan, User
from app.schemas import LoanIn, LoanOut

router = APIRouter(prefix="/loans", tags=["ödünç"])

_ZATEN_ODUNCTE = "Bu kitap zaten ödünçte"


def _cikti(odunc: Loan) -> LoanOut:
    return LoanOut(
        id=odunc.id,
        book_id=odunc.book_id,
        book_title=odunc.book.title,
        borrower=odunc.borrower,
        lent_at=odunc.lent_at,
        due_at=odunc.due_at,
        returned_at=odunc.returned_at,
        overdue=odunc.overdue,
    )


def _kendi_oduncu(odunc_id: int, user: User, db: Session) -> Loan:
    """Ödünç kaydını yalnızca kitabın sahibine verir; başkasınınki de 'bulunamadı' döner."""
    odunc = db.get(Loan, odunc_id)
    if odunc is None or odunc.book.user_id != user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ödünç kaydı bulunamadı")
    return odunc


def _sira(odunc: Loan) -> tuple:
    """Sürenler önce, iade tarihi en yakın olan başta (tarihsizler sonda); sonra geçmiş, en son iade edilen başta."""
    if odunc.returned_at is None:
        return (0, odunc.due_at is None, odunc.due_at or date.max, -odunc.id)
    return (1, -odunc.returned_at.toordinal(), -odunc.id)


@router.get("", response_model=list[LoanOut], summary="Ödünçlerimi listele")
def listele(
    active: bool | None = Query(default=None, description="true: yalnız sürenler, false: yalnız iade edilenler"),
    book_id: int | None = Query(default=None, description="Yalnız bu kitabın ödünç geçmişi"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[LoanOut]:
    """Kullanıcının kitaplarının ödünç kayıtları. Sürenler önce gelir, iade tarihi yaklaşan en üstte."""
    sorgu = select(Loan).join(Loan.book).where(Book.user_id == user.id).options(joinedload(Loan.book))
    if active is not None:
        sorgu = sorgu.where(Loan.returned_at.is_(None) if active else Loan.returned_at.is_not(None))
    if book_id is not None:
        sorgu = sorgu.where(Loan.book_id == book_id)
    return [_cikti(o) for o in sorted(db.scalars(sorgu), key=_sira)]


@router.post("", response_model=LoanOut, status_code=status.HTTP_201_CREATED, summary="Kitabı ödünç ver")
def ver(veri: LoanIn, user: User = Depends(get_current_user), db: Session = Depends(get_db)) -> LoanOut:
    """Kitap zaten ödünçteyse 409 döner; önce iade alınmalı."""
    kitap = db.get(Book, veri.book_id)
    if kitap is None or kitap.user_id != user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Kitap bulunamadı")
    if kitap.active_loan is not None:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=_ZATEN_ODUNCTE)
    odunc = Loan(book_id=kitap.id, borrower=veri.borrower, due_at=veri.due_at)
    db.add(odunc)
    try:
        db.commit()
    except IntegrityError:  # aynı anda gelen iki istek: veritabanı ikinci açık ödüncü reddeder
        db.rollback()
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=_ZATEN_ODUNCTE)
    db.refresh(odunc)
    return _cikti(odunc)


@router.post("/{odunc_id}/return", response_model=LoanOut, summary="İade al")
def iade_al(odunc_id: int, user: User = Depends(get_current_user), db: Session = Depends(get_db)) -> LoanOut:
    """Ödüncü bugünün tarihiyle kapatır. Zaten iade edildiyse 409 döner."""
    odunc = _kendi_oduncu(odunc_id, user, db)
    if odunc.returned_at is not None:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Bu kitap zaten iade edildi")
    odunc.returned_at = date.today()
    db.commit()
    db.refresh(odunc)
    return _cikti(odunc)


@router.delete("/{odunc_id}", status_code=status.HTTP_204_NO_CONTENT, summary="Ödünç kaydını sil")
def sil(odunc_id: int, user: User = Depends(get_current_user), db: Session = Depends(get_db)) -> Response:
    """Yanlış girilen kaydı tamamen kaldırır (iade almak için /return kullanılır)."""
    db.delete(_kendi_oduncu(odunc_id, user, db))
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
