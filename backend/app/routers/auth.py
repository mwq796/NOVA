import logging

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import User
from app.permissions import get_current_user, get_permissions_for_role, require_permission
from app.schemas import (
    ChangePasswordRequest,
    LoginRequest,
    LoginResponse,
    MeResponse,
    ProfileUpdate,
    RegisterRequest,
    UserOut,
)
from app.security import create_access_token, hash_password, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])
logger = logging.getLogger(__name__)


@router.post("/register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    """Register a new visitor account with the default 'member' role."""
    existing = db.query(User).filter(User.email == payload.email.lower()).first()
    if existing:
        logger.warning("Registration rejected, email already exists: %s", payload.email.lower())
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email already registered",
        )

    user = User(
        full_name=payload.full_name.strip(),
        email=payload.email.lower(),
        password_hash=hash_password(payload.password),
        role="member",
        is_active=True,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    logger.info("User registered: %s (id=%s)", user.email, user.id)
    return user


@router.post("/login", response_model=LoginResponse)
def login(payload: LoginRequest, request: Request, db: Session = Depends(get_db)):
    """Authenticate with email + password and return JWT, role, and permissions."""
    email = payload.email.lower()
    client = request.client.host if request.client else "-"
    user = db.query(User).filter(User.email == email).first()
    if not user or not verify_password(payload.password, user.password_hash):
        logger.warning("Login failed for %s from %s", email, client)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )

    if not user.is_active:
        logger.warning("Login blocked for inactive user %s from %s", user.email, client)
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is deactivated",
        )

    token = create_access_token(user_id=user.id, role=user.role)
    logger.info("Login success for %s role=%s from %s", user.email, user.role, client)
    return LoginResponse(
        access_token=token,
        role=user.role,
        permissions=get_permissions_for_role(user.role),
        user=UserOut.model_validate(user),
    )


@router.get("/me", response_model=MeResponse)
def me(current_user: User = Depends(get_current_user)):
    """Return the currently logged-in user and their derived permissions."""
    return MeResponse(
        user=UserOut.model_validate(current_user),
        permissions=get_permissions_for_role(current_user.role),
    )


@router.patch("/me", response_model=UserOut)
def update_me(
    payload: ProfileUpdate,
    current_user: User = Depends(require_permission("profile:edit")),
    db: Session = Depends(get_db),
):
    """Update the current user's name and city (Phase 7D)."""
    if payload.full_name is not None:
        current_user.full_name = payload.full_name.strip()
    if payload.city is not None:
        current_user.city = payload.city.strip() or None

    db.commit()
    db.refresh(current_user)
    logger.info("Profile updated for %s", current_user.email)
    return current_user


@router.post("/change-password")
def change_password(
    payload: ChangePasswordRequest,
    current_user: User = Depends(require_permission("profile:edit")),
    db: Session = Depends(get_db),
):
    """Change the current user's password after checking the current one (Phase 7D)."""
    if not verify_password(payload.current_password, current_user.password_hash):
        logger.warning("Password change rejected for %s", current_user.email)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect",
        )

    current_user.password_hash = hash_password(payload.new_password)
    db.commit()
    logger.info("Password changed for %s", current_user.email)
    return {"detail": "Password changed"}
