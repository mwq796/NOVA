from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Bookmark, User
from app.permissions import require_permission
from app.schemas import BookmarkCreate, BookmarkOut

router = APIRouter(prefix="/bookmarks", tags=["bookmarks"])


@router.get("", response_model=list[BookmarkOut])
def list_bookmarks(
    current_user: User = Depends(require_permission("bookmark:manage")),
    db: Session = Depends(get_db),
):
    """Return the current user's bookmarks (newest first)."""
    return (
        db.query(Bookmark)
        .filter(Bookmark.user_id == current_user.id)
        .order_by(Bookmark.created_at.desc())
        .all()
    )


@router.post("", response_model=BookmarkOut, status_code=status.HTTP_201_CREATED)
def create_bookmark(
    payload: BookmarkCreate,
    current_user: User = Depends(require_permission("bookmark:manage")),
    db: Session = Depends(get_db),
):
    """Bookmark an article or event for the current user."""
    existing = (
        db.query(Bookmark)
        .filter(
            Bookmark.user_id == current_user.id,
            Bookmark.item_type == payload.item_type,
            Bookmark.item_id == payload.item_id,
        )
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Already bookmarked",
        )

    bookmark = Bookmark(
        user_id=current_user.id,
        item_type=payload.item_type,
        item_id=payload.item_id,
    )
    db.add(bookmark)
    db.commit()
    db.refresh(bookmark)
    return bookmark


@router.delete("/{bookmark_id}")
def delete_bookmark(
    bookmark_id: int,
    current_user: User = Depends(require_permission("bookmark:manage")),
    db: Session = Depends(get_db),
):
    """Remove one of the current user's bookmarks."""
    bookmark = (
        db.query(Bookmark)
        .filter(
            Bookmark.id == bookmark_id,
            Bookmark.user_id == current_user.id,
        )
        .first()
    )
    if not bookmark:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Bookmark not found")

    db.delete(bookmark)
    db.commit()
    return {"detail": "Bookmark removed"}
