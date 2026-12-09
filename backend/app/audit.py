import logging

from app.models import AuditLog, User

logger = logging.getLogger(__name__)


def log_action(
    actor: User | None,
    action: str,
    target_type: str,
    target_id: int | None,
    details: str = "",
) -> AuditLog:
    """Build an audit row; the caller adds it to the request's DB session."""
    actor_label = f"{actor.email} (id={actor.id})" if actor else "system"
    logger.info(
        "Admin action: %s by %s on %s#%s details=%s",
        action,
        actor_label,
        target_type,
        target_id,
        details or "-",
    )
    return AuditLog(
        actor_id=actor.id if actor else None,
        action=action,
        target_type=target_type,
        target_id=target_id,
        details=(details or "")[:255],
    )
