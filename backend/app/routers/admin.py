import csv
import io
from datetime import date, timedelta

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.audit import log_action
from app.database import get_db
from app.models import (
    Announcement,
    Article,
    AuditLog,
    Event,
    EventRegistration,
    SparrowApplication,
    User,
)
from app.permissions import require_permission
from app.schemas import (
    AdminStatsOut,
    AdminUserListOut,
    AdminUserUpdate,
    ArticleOut,
    AuditListOut,
    AuditLogOut,
    DailySignup,
    EventAttendeeOut,
    EventRegistrationStat,
    RoleCounts,
    UserOut,
)

router = APIRouter(prefix="/admin", tags=["admin"])


@router.get("/stats", response_model=AdminStatsOut)
def admin_stats(
    _admin: User = Depends(require_permission("dashboard:read")),
    db: Session = Depends(get_db),
):
    """Return dashboard counts and chart data (admin only)."""
    users_by_role = RoleCounts()
    for role, count in db.query(User.role, func.count(User.id)).group_by(User.role).all():
        if hasattr(users_by_role, role):
            setattr(users_by_role, role, count)

    registration_rows = (
        db.query(
            Event.id,
            Event.title,
            func.count(EventRegistration.id).label("registrations"),
        )
        .outerjoin(EventRegistration, EventRegistration.event_id == Event.id)
        .group_by(Event.id, Event.title)
        .order_by(func.count(EventRegistration.id).desc())
        .limit(10)
        .all()
    )

    start = date.today() - timedelta(days=13)
    signup_rows = (
        db.query(func.date(User.created_at), func.count(User.id))
        .filter(User.created_at >= start)
        .group_by(func.date(User.created_at))
        .all()
    )
    signup_map = {str(day): count for day, count in signup_rows}
    signups = []
    for offset in range(14):
        day = (start + timedelta(days=offset)).isoformat()
        signups.append(DailySignup(date=day, count=signup_map.get(day, 0)))

    return AdminStatsOut(
        users_by_role=users_by_role,
        total_announcements=db.query(func.count(Announcement.id)).scalar() or 0,
        total_events=db.query(func.count(Event.id)).scalar() or 0,
        total_registrations=db.query(func.count(EventRegistration.id)).scalar() or 0,
        pending_articles=(
            db.query(func.count(Article.id))
            .filter(Article.status == "pending")
            .scalar()
            or 0
        ),
        pending_sparrow_applications=(
            db.query(func.count(SparrowApplication.id))
            .filter(SparrowApplication.status == "pending")
            .scalar()
            or 0
        ),
        registrations_per_event=[
            EventRegistrationStat(event_id=row.id, title=row.title, registrations=row.registrations)
            for row in registration_rows
        ],
        signups_last_14_days=signups,
    )


@router.get("/users", response_model=AdminUserListOut)
def list_users(
    q: str | None = Query(default=None),
    role: str | None = Query(default=None),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    _admin: User = Depends(require_permission("user:manage")),
    db: Session = Depends(get_db),
):
    """List users with search, role filter and pagination (admin only)."""
    query = db.query(User)

    if q and q.strip():
        pattern = f"%{q.strip()}%"
        query = query.filter(or_(User.full_name.ilike(pattern), User.email.ilike(pattern)))
    if role and role.strip():
        query = query.filter(User.role == role.strip())

    total = query.count()
    items = (
        query.order_by(User.id.asc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )
    return AdminUserListOut(
        items=[UserOut.model_validate(user) for user in items],
        total=total,
        page=page,
        page_size=page_size,
    )


@router.patch("/users/{user_id}", response_model=UserOut)
def update_user(
    user_id: int,
    payload: AdminUserUpdate,
    admin: User = Depends(require_permission("user:manage")),
    db: Session = Depends(get_db),
):
    """Update a user's role or active status; admins cannot change themselves."""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    if user.id == admin.id:
        if payload.role is not None and payload.role != user.role:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="You cannot change your own role",
            )
        if payload.is_active is False:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="You cannot deactivate your own account",
            )

    if payload.role is not None and payload.role != user.role:
        old_role = user.role
        user.role = payload.role
        db.add(
            log_action(
                admin,
                "user.role_change",
                "user",
                user.id,
                f"{old_role} -> {user.role}",
            )
        )

    if payload.is_active is not None and payload.is_active != user.is_active:
        user.is_active = payload.is_active
        action = "user.activate" if user.is_active else "user.deactivate"
        db.add(log_action(admin, action, "user", user.id, user.email))

    db.commit()
    db.refresh(user)
    return user


def _get_attendees(event_id: int, db: Session) -> list[EventAttendeeOut]:
    """Load one event's registrations, or raise 404 if the event is missing."""
    event = db.query(Event).filter(Event.id == event_id).first()
    if not event:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found")

    rows = (
        db.query(EventRegistration, User)
        .join(User, User.id == EventRegistration.user_id)
        .filter(EventRegistration.event_id == event_id)
        .order_by(EventRegistration.created_at.asc())
        .all()
    )
    return [
        EventAttendeeOut(
            user_id=user.id,
            full_name=user.full_name,
            email=user.email,
            role=user.role,
            registered_at=registration.created_at,
            checked_in_at=registration.checked_in_at,
        )
        for registration, user in rows
    ]


@router.get("/events/{event_id}/registrations", response_model=list[EventAttendeeOut])
def event_registrations(
    event_id: int,
    _admin: User = Depends(require_permission("event:manage")),
    db: Session = Depends(get_db),
):
    """Return the attendee list for one event (admin only)."""
    return _get_attendees(event_id, db)


@router.get("/events/{event_id}/registrations.csv")
def event_registrations_csv(
    event_id: int,
    _admin: User = Depends(require_permission("event:manage")),
    db: Session = Depends(get_db),
):
    """Download the attendee list as a CSV file (admin only)."""
    attendees = _get_attendees(event_id, db)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(["Name", "Email", "Role", "Registered At", "Checked In At"])
    for attendee in attendees:
        writer.writerow(
            [
                attendee.full_name,
                attendee.email,
                attendee.role,
                attendee.registered_at.isoformat(),
                attendee.checked_in_at.isoformat() if attendee.checked_in_at else "",
            ]
        )

    return Response(
        content=output.getvalue(),
        media_type="text/csv",
        headers={
            "Content-Disposition": f'attachment; filename="event-{event_id}-registrations.csv"'
        },
    )


@router.get("/articles", response_model=list[ArticleOut])
def list_all_articles(
    status_filter: str | None = Query(default=None, alias="status"),
    _admin: User = Depends(require_permission("article:review")),
    db: Session = Depends(get_db),
):
    """List every article, optionally filtered by status, for admin review (8D)."""
    query = db.query(Article)
    if status_filter and status_filter.strip():
        query = query.filter(Article.status == status_filter.strip())

    articles = query.order_by(Article.created_at.desc()).all()
    return [
        ArticleOut(
            id=article.id,
            author_id=article.author_id,
            author_name=article.author.full_name if article.author else None,
            title=article.title,
            body=article.body,
            category=article.category,
            status=article.status,
            reject_reason=article.reject_reason,
            attachment_filename=article.attachment_filename,
            reviewed_by=article.reviewed_by,
            created_at=article.created_at,
            published_at=article.published_at,
        )
        for article in articles
    ]


@router.get("/audit", response_model=AuditListOut)
def list_audit(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    action: str | None = Query(default=None),
    actor: str | None = Query(default=None),
    _admin: User = Depends(require_permission("audit:read")),
    db: Session = Depends(get_db),
):
    """Return audit rows, newest first, with action and actor filters (admin only)."""
    query = db.query(AuditLog)

    if action and action.strip():
        query = query.filter(AuditLog.action == action.strip())
    if actor and actor.strip():
        pattern = f"%{actor.strip()}%"
        query = query.join(User, User.id == AuditLog.actor_id).filter(
            or_(User.full_name.ilike(pattern), User.email.ilike(pattern))
        )

    total = query.count()
    rows = (
        query.order_by(AuditLog.created_at.desc(), AuditLog.id.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )

    items = [
        AuditLogOut(
            id=row.id,
            actor_id=row.actor_id,
            actor_name=row.actor.full_name if row.actor else None,
            actor_email=row.actor.email if row.actor else None,
            action=row.action,
            target_type=row.target_type,
            target_id=row.target_id,
            details=row.details,
            created_at=row.created_at,
        )
        for row in rows
    ]
    return AuditListOut(items=items, total=total, page=page, page_size=page_size)
