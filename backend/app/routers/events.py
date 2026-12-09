import uuid

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.audit import log_action
from app.cache import cache_delete_prefix, cache_get, cache_set
from app.database import get_db
from app.models import Event, EventRegistration, User
from app.permissions import get_current_user, require_permission
from app.schemas import (
    CheckinRequest,
    CheckinResponse,
    EventCreate,
    EventOut,
    EventUpdate,
    TicketOut,
)

router = APIRouter(prefix="/events", tags=["events"])


def _serialize_event(event: Event, current_user_id: int, db: Session) -> EventOut:
    """Build EventOut including total registration count and current user's RSVP state."""
    reg_count = (
        db.query(func.count(EventRegistration.id))
        .filter(EventRegistration.event_id == event.id)
        .scalar()
        or 0
    )
    is_reg = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == event.id,
            EventRegistration.user_id == current_user_id,
        )
        .first()
        is not None
    )
    checked_in_count = (
        db.query(func.count(EventRegistration.id))
        .filter(
            EventRegistration.event_id == event.id,
            EventRegistration.checked_in_at.isnot(None),
        )
        .scalar()
        or 0
    )
    return EventOut(
        id=event.id,
        title=event.title,
        description=event.description,
        location=event.location,
        starts_at=event.starts_at,
        created_by=event.created_by,
        created_at=event.created_at,
        registration_count=reg_count,
        checked_in_count=checked_in_count,
        is_registered=is_reg,
    )


@router.get("", response_model=list[EventOut])
def list_events(
    response: Response,
    q: str | None = Query(default=None),
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=20),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return paginated upcoming events with optional search (?q=), ordered by start time."""
    has_search = bool(q and q.strip())
    cache_key = f"events:{current_user.role}:u{current_user.id}:p{page}:l{limit}"

    if not has_search:
        cached = cache_get(cache_key)
        if cached is not None:
            response.headers["X-Cache"] = "HIT"
            return cached

    query = db.query(Event).filter(Event.starts_at >= func.now())

    if has_search:
        pattern = f"%{q.strip()}%"
        query = query.filter(or_(Event.title.ilike(pattern), Event.description.ilike(pattern)))

    offset = (page - 1) * limit
    events = (
        query.order_by(Event.starts_at.asc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    payload = [_serialize_event(ev, current_user.id, db).model_dump(mode="json") for ev in events]

    if not has_search:
        cache_set(cache_key, payload)
        response.headers["X-Cache"] = "MISS"
    return payload


@router.get("/{event_id}", response_model=EventOut)
def get_event(
    event_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return details for a single event."""
    event = db.query(Event).filter(Event.id == event_id).first()
    if not event:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found")
    return _serialize_event(event, current_user.id, db)


@router.post("/{event_id}/register", status_code=status.HTTP_201_CREATED)
def register_for_event(
    event_id: int,
    current_user: User = Depends(require_permission("event:register")),
    db: Session = Depends(get_db),
):
    """Register the logged-in user for an event (once per user)."""
    event = db.query(Event).filter(Event.id == event_id).first()
    if not event:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found")

    existing = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == event_id,
            EventRegistration.user_id == current_user.id,
        )
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Already registered for this event",
        )

    reg = EventRegistration(
        event_id=event_id,
        user_id=current_user.id,
        ticket_code=str(uuid.uuid4()),
    )
    db.add(reg)
    db.commit()
    cache_delete_prefix("events:")
    return {"detail": "Registered for event"}


@router.delete("/{event_id}/register")
def cancel_event_registration(
    event_id: int,
    current_user: User = Depends(require_permission("event:register")),
    db: Session = Depends(get_db),
):
    """Cancel the logged-in user's registration for an event."""
    reg = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == event_id,
            EventRegistration.user_id == current_user.id,
        )
        .first()
    )
    if not reg:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Registration not found",
        )

    db.delete(reg)
    db.commit()
    cache_delete_prefix("events:")
    return {"detail": "Registration cancelled"}


@router.get("/{event_id}/my-ticket", response_model=TicketOut)
def my_ticket(
    event_id: int,
    current_user: User = Depends(require_permission("event:register")),
    db: Session = Depends(get_db),
):
    """Return the current user's QR ticket code for an event (Phase 7E)."""
    reg = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == event_id,
            EventRegistration.user_id == current_user.id,
        )
        .first()
    )
    if not reg:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="You are not registered for this event",
        )
    return TicketOut(ticket_code=reg.ticket_code)


@router.post("/checkin", response_model=CheckinResponse)
def checkin(
    payload: CheckinRequest,
    admin: User = Depends(require_permission("event:checkin")),
    db: Session = Depends(get_db),
):
    """Check in an attendee by ticket code (Phase 7E)."""
    reg = (
        db.query(EventRegistration)
        .filter(EventRegistration.ticket_code == payload.ticket_code.strip())
        .first()
    )
    if not reg:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Unknown ticket code")
    if reg.checked_in_at is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Ticket already checked in",
        )

    attendee = db.query(User).filter(User.id == reg.user_id).first()
    event = db.query(Event).filter(Event.id == reg.event_id).first()

    reg.checked_in_at = func.now()
    db.add(
        log_action(
            admin,
            "event.checkin",
            "event",
            reg.event_id,
            f"{attendee.full_name if attendee else 'Unknown attendee'} checked in",
        )
    )
    db.commit()
    cache_delete_prefix("events:")

    return CheckinResponse(
        detail="Checked in",
        attendee_name=attendee.full_name if attendee else "Unknown attendee",
        event_title=event.title if event else "Unknown event",
    )


@router.post("", response_model=EventOut, status_code=status.HTTP_201_CREATED)
def create_event(
    payload: EventCreate,
    admin: User = Depends(require_permission("event:manage")),
    db: Session = Depends(get_db),
):
    """Create a new event (admin only)."""
    event = Event(
        title=payload.title.strip(),
        description=payload.description.strip(),
        location=payload.location.strip(),
        starts_at=payload.starts_at,
        created_by=admin.id,
    )
    db.add(event)
    db.flush()
    db.add(log_action(admin, "event.create", "event", event.id, event.title))
    db.commit()
    db.refresh(event)
    cache_delete_prefix("events:")
    return _serialize_event(event, admin.id, db)


@router.patch("/{event_id}", response_model=EventOut)
def update_event(
    event_id: int,
    payload: EventUpdate,
    admin: User = Depends(require_permission("event:manage")),
    db: Session = Depends(get_db),
):
    """Update an existing event (admin only)."""
    event = db.query(Event).filter(Event.id == event_id).first()
    if not event:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found")

    if payload.title is not None:
        event.title = payload.title.strip()
    if payload.description is not None:
        event.description = payload.description.strip()
    if payload.location is not None:
        event.location = payload.location.strip()
    if payload.starts_at is not None:
        event.starts_at = payload.starts_at

    db.add(log_action(admin, "event.update", "event", event.id, event.title))
    db.commit()
    db.refresh(event)
    cache_delete_prefix("events:")
    return _serialize_event(event, admin.id, db)


@router.delete("/{event_id}")
def delete_event(
    event_id: int,
    admin: User = Depends(require_permission("event:manage")),
    db: Session = Depends(get_db),
):
    """Delete an event (admin only)."""
    event = db.query(Event).filter(Event.id == event_id).first()
    if not event:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found")

    db.add(log_action(admin, "event.delete", "event", event.id, event.title))
    db.delete(event)
    db.commit()
    cache_delete_prefix("events:")
    return {"detail": "Event deleted"}
