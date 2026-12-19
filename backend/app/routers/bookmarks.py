from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Article, Bookmark, Event, User
from app.permissions import require_permission
from app.schemas import BookmarkCreate, BookmarkOut

router = APIRouter(prefix="/bookmarks", tags=["bookmarks"])


def _enrich_bookmark(bm: Bookmark, db: Session) -> BookmarkOut:
    """Attach human-readable title and subtitle for the bookmarked article or event."""
    title = None
    subtitle = None
    if bm.item_type == "article":
        article = db.query(Article).filter(Article.id == bm.item_id).first()
        if article:
            title = article.title
            author = article.author.full_name if article.author else None
            subtitle = f"{article.category} · By {author}" if author else article.category
    elif bm.item_type == "event":
        event = db.query(Event).filter(Event.id == bm.item_id).first()
        if event:
            title = event.title
            subtitle = event.location

    return BookmarkOut(
        id=bm.id,
        user_id=bm.user_id,
        item_type=bm.item_type,
        item_id=bm.item_id,
        title=title,
        subtitle=subtitle,
        created_at=bm.created_at,
    )


@router.get("", response_model=list[BookmarkOut])
def list_bookmarks(
    current_user: User = Depends(require_permission("bookmark:manage")),
    db: Session = Depends(get_db),
):
    """Return the current user's bookmarks with titles and subtitles (newest first)."""
    rows = (
        db.query(Bookmark)
        .filter(Bookmark.user_id == current_user.id)
        .order_by(Bookmark.created_at.desc())
        .all()
    )
    return [_enrich_bookmark(bm, db) for bm in rows]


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
    return _enrich_bookmark(bookmark, db)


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
