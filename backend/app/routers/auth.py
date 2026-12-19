import logging
import os
import uuid
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.config import settings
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

ALLOWED_AVATAR_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
AVATAR_MEDIA_TYPES = {
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
}
MAX_AVATAR_BYTES = 5 * 1024 * 1024  # 5 MB


def _avatar_dir() -> Path:
    path = Path(settings.UPLOAD_DIR) / "avatars"
    path.mkdir(parents=True, exist_ok=True)
    return path


def _delete_avatar_file(stored_name: str | None) -> None:
    if not stored_name:
        return
    file_path = _avatar_dir() / os.path.basename(stored_name)
    if file_path.is_file():
        file_path.unlink(missing_ok=True)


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
    """Update the current user's name, city, and phone number."""
    if payload.full_name is not None:
        current_user.full_name = payload.full_name.strip()
    if payload.city is not None:
        current_user.city = payload.city.strip() or None
    if payload.phone is not None:
        current_user.phone = payload.phone.strip() or None

    db.commit()
    db.refresh(current_user)
    logger.info("Profile updated for %s", current_user.email)
    return current_user


@router.post("/me/avatar", response_model=UserOut)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: User = Depends(require_permission("profile:edit")),
    db: Session = Depends(get_db),
):
    """Upload or replace the current user's profile picture (JPG, PNG, or WEBP)."""
    original_name = os.path.basename(file.filename or "").strip()
    ext = Path(original_name).suffix.lower()
    if ext not in ALLOWED_AVATAR_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only .jpg, .jpeg, .png, and .webp images are allowed",
        )

    content = await file.read()
    if not content:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded image is empty",
        )
    if len(content) > MAX_AVATAR_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Image size exceeds the 5 MB limit",
        )

    stored_name = f"{uuid.uuid4().hex}{ext}"
    dest = _avatar_dir() / stored_name
    dest.write_bytes(content)

    old_stored = current_user.avatar_path
    current_user.avatar_path = stored_name
    db.commit()
    db.refresh(current_user)

    _delete_avatar_file(old_stored)
    logger.info("Avatar updated for %s", current_user.email)
    return current_user


@router.delete("/me/avatar", response_model=UserOut)
def delete_avatar(
    current_user: User = Depends(require_permission("profile:edit")),
    db: Session = Depends(get_db),
):
    """Remove the current user's profile picture."""
    old_stored = current_user.avatar_path
    current_user.avatar_path = None
    db.commit()
    db.refresh(current_user)
    _delete_avatar_file(old_stored)
    return current_user


@router.get("/avatars/{filename}")
def get_avatar(filename: str):
    """Serve a user profile image stored under avatars/."""
    safe_name = os.path.basename(filename)
    file_path = _avatar_dir() / safe_name
    if not file_path.is_file():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Avatar not found")
    ext = Path(safe_name).suffix.lower()
    return FileResponse(
        path=str(file_path),
        media_type=AVATAR_MEDIA_TYPES.get(ext, "application/octet-stream"),
    )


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
