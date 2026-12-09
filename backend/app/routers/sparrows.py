from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from app.audit import log_action
from app.database import get_db
from app.models import SparrowApplication, User
from app.permissions import require_permission
from app.schemas import SparrowApplicationOut, SparrowApplyRequest, SparrowReviewRequest

router = APIRouter(prefix="/sparrows", tags=["sparrows"])


def _serialize_application(app: SparrowApplication) -> SparrowApplicationOut:
    return SparrowApplicationOut(
        id=app.id,
        user_id=app.user_id,
        applicant_name=app.applicant.full_name if app.applicant else None,
        applicant_email=app.applicant.email if app.applicant else None,
        city=app.city,
        motivation=app.motivation,
        status=app.status,
        reviewed_by=app.reviewed_by,
        reviewer_note=app.reviewer_note,
        created_at=app.created_at,
    )


@router.post("/apply", response_model=SparrowApplicationOut, status_code=status.HTTP_201_CREATED)
def apply_for_sparrow(
    payload: SparrowApplyRequest,
    current_user: User = Depends(require_permission("sparrow:apply")),
    db: Session = Depends(get_db),
):
    """Submit a sparrow application (members only, one application per member)."""
    existing = (
        db.query(SparrowApplication)
        .filter(SparrowApplication.user_id == current_user.id)
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="You have already submitted a sparrow application",
        )

    app = SparrowApplication(
        user_id=current_user.id,
        city=payload.city.strip(),
        motivation=payload.motivation.strip(),
        status="pending",
    )
    db.add(app)
    db.commit()
    db.refresh(app)
    return _serialize_application(app)


@router.get("/me", response_model=SparrowApplicationOut)
def my_sparrow_application(
    current_user: User = Depends(require_permission("sparrow:apply")),
    db: Session = Depends(get_db),
):
    """Return the current member's sparrow application and its status."""
    app = (
        db.query(SparrowApplication)
        .filter(SparrowApplication.user_id == current_user.id)
        .first()
    )
    if not app:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No sparrow application found",
        )
    return _serialize_application(app)


@router.get("/applications", response_model=list[SparrowApplicationOut])
def list_sparrow_applications(
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=20),
    _admin: User = Depends(require_permission("sparrow:review")),
    db: Session = Depends(get_db),
):
    """List sparrow applications for admin review (newest first)."""
    offset = (page - 1) * limit
    apps = (
        db.query(SparrowApplication)
        .order_by(SparrowApplication.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return [_serialize_application(a) for a in apps]


@router.post("/applications/{app_id}/approve", response_model=SparrowApplicationOut)
def approve_application(
    app_id: int,
    payload: SparrowReviewRequest | None = None,
    admin: User = Depends(require_permission("sparrow:review")),
    db: Session = Depends(get_db),
):
    """Approve a sparrow application and upgrade the applicant's role to 'sparrow'."""
    app = db.query(SparrowApplication).filter(SparrowApplication.id == app_id).first()
    if not app:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Application not found")

    note = payload.reviewer_note.strip() if payload and payload.reviewer_note else None
    app.status = "approved"
    app.reviewed_by = admin.id
    app.reviewer_note = note

    applicant = db.query(User).filter(User.id == app.user_id).first()
    if applicant:
        applicant.role = "sparrow"

    details = applicant.full_name if applicant else f"User #{app.user_id}"
    if note:
        details = f"{details}: {note}"

    db.add(
        log_action(
            admin,
            "sparrow.approve",
            "sparrow_application",
            app.id,
            details,
        )
    )
    db.commit()
    db.refresh(app)
    return _serialize_application(app)


@router.post("/applications/{app_id}/reject", response_model=SparrowApplicationOut)
def reject_application(
    app_id: int,
    payload: SparrowReviewRequest | None = None,
    admin: User = Depends(require_permission("sparrow:review")),
    db: Session = Depends(get_db),
):
    """Reject a sparrow application (admin only)."""
    app = db.query(SparrowApplication).filter(SparrowApplication.id == app_id).first()
    if not app:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Application not found")

    note = payload.reviewer_note.strip() if payload and payload.reviewer_note else None
    app.status = "rejected"
    app.reviewed_by = admin.id
    app.reviewer_note = note

    applicant = db.query(User).filter(User.id == app.user_id).first()
    details = applicant.full_name if applicant else f"User #{app.user_id}"
    if note:
        details = f"{details}: {note}"

    db.add(
        log_action(
            admin,
            "sparrow.reject",
            "sparrow_application",
            app.id,
            details,
        )
    )
    db.commit()
    db.refresh(app)
    return _serialize_application(app)
