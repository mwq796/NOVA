from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.audit import log_action
from app.cache import cache_delete_prefix, cache_get, cache_set
from app.database import get_db
from app.models import Announcement, User
from app.permissions import ROLE_PERMISSIONS, get_current_user, require_permission
from app.schemas import AnnouncementCreate, AnnouncementOut, AnnouncementUpdate

router = APIRouter(prefix="/announcements", tags=["announcements"])


@router.get("", response_model=list[AnnouncementOut])
def list_announcements(
    response: Response,
    q: str | None = Query(default=None),
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=20),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return announcements filtered by role and optional search (?q=), pinned first."""
    has_search = bool(q and q.strip())
    cache_key = f"announcements:{current_user.role}:p{page}:l{limit}"

    if not has_search:
        cached = cache_get(cache_key)
        if cached is not None:
            response.headers["X-Cache"] = "HIT"
            return cached

    query = db.query(Announcement)

    # Members only see 'everyone' announcements; sparrows and admins see both
    user_perms = ROLE_PERMISSIONS.get(current_user.role, set())
    if "announcement:read_sparrow" not in user_perms:
        query = query.filter(Announcement.audience == "everyone")

    if has_search:
        pattern = f"%{q.strip()}%"
        query = query.filter(or_(Announcement.title.ilike(pattern), Announcement.body.ilike(pattern)))

    offset = (page - 1) * limit
    items = (
        query.order_by(Announcement.is_pinned.desc(), Announcement.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    payload = [AnnouncementOut.model_validate(item).model_dump(mode="json") for item in items]

    if not has_search:
        cache_set(cache_key, payload)
        response.headers["X-Cache"] = "MISS"
    return payload


@router.post("", response_model=AnnouncementOut, status_code=status.HTTP_201_CREATED)
def create_announcement(
    payload: AnnouncementCreate,
    admin: User = Depends(require_permission("announcement:manage")),
    db: Session = Depends(get_db),
):
    """Create a new announcement (admin only)."""
    item = Announcement(
        title=payload.title.strip(),
        body=payload.body.strip(),
        audience=payload.audience,
        is_pinned=payload.is_pinned,
        created_by=admin.id,
    )
    db.add(item)
    db.flush()
    db.add(log_action(admin, "announcement.create", "announcement", item.id, item.title))
    db.commit()
    db.refresh(item)
    cache_delete_prefix("announcements:")
    return item


@router.patch("/{announcement_id}", response_model=AnnouncementOut)
def update_announcement(
    announcement_id: int,
    payload: AnnouncementUpdate,
    admin: User = Depends(require_permission("announcement:manage")),
    db: Session = Depends(get_db),
):
    """Update an existing announcement, including pin/unpin (admin only)."""
    item = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not item:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found")

    if payload.title is not None:
        item.title = payload.title.strip()
    if payload.body is not None:
        item.body = payload.body.strip()
    if payload.audience is not None:
        item.audience = payload.audience

    if any(
        value is not None
        for value in (payload.title, payload.body, payload.audience)
    ):
        db.add(log_action(admin, "announcement.update", "announcement", item.id, item.title))

    if payload.is_pinned is not None:
        item.is_pinned = payload.is_pinned
        action = "announcement.pin" if payload.is_pinned else "announcement.unpin"
        db.add(log_action(admin, action, "announcement", item.id, item.title))

    db.commit()
    db.refresh(item)
    cache_delete_prefix("announcements:")
    return item


@router.delete("/{announcement_id}")
def delete_announcement(
    announcement_id: int,
    admin: User = Depends(require_permission("announcement:manage")),
    db: Session = Depends(get_db),
):
    """Delete an announcement (admin only)."""
    item = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not item:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found")

    db.add(log_action(admin, "announcement.delete", "announcement", item.id, item.title))
    db.delete(item)
    db.commit()
    cache_delete_prefix("announcements:")
    return {"detail": "Announcement deleted"}
