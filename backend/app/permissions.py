import logging

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import jwt
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import User
from app.security import decode_access_token

logger = logging.getLogger(__name__)

# Single source of truth for role-to-permission mapping (PRD Section 5 + Phase 7 addendum)
ROLE_PERMISSIONS: dict[str, set[str]] = {
    "member": {
        "announcement:read",
        "event:read",
        "event:register",
        "sparrow:apply",
        "article:read",
        "bookmark:manage",
        "profile:edit",
    },
    "sparrow": {
        "announcement:read",
        "announcement:read_sparrow",
        "event:read",
        "event:register",
        "article:read",
        "article:write",
        "bookmark:manage",
        "profile:edit",
    },
    "admin": {
        "announcement:read",
        "announcement:read_sparrow",
        "event:read",
        "event:register",
        "announcement:manage",
        "event:manage",
        "sparrow:review",
        "user:manage",
        "article:read",
        "article:write",
        "article:review",
        "bookmark:manage",
        "profile:edit",
        "event:checkin",
        "dashboard:read",
        "audit:read",
    },
}

bearer_scheme = HTTPBearer(auto_error=False)


def get_permissions_for_role(role: str) -> list[str]:
    """Return sorted list of permission codes granted to a role."""
    return sorted(ROLE_PERMISSIONS.get(role, set()))


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    """Validate the Bearer JWT and return the active User from the database."""
    if credentials is None or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required",
        )

    try:
        payload = decode_access_token(credentials.credentials)
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found",
        )
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is deactivated",
        )
    return user


def require_permission(code: str):
    """Dependency factory that enforces a single permission code on an endpoint."""

    def _checker(user: User = Depends(get_current_user)) -> User:
        user_permissions = ROLE_PERMISSIONS.get(user.role, set())
        if code not in user_permissions:
            logger.warning(
                "Permission denied: user=%s role=%s permission=%s",
                user.email,
                user.role,
                code,
            )
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Missing permission: {code}",
            )
        return user

    return _checker
