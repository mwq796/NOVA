import json
import logging

import redis
from redis.exceptions import RedisError

from app.config import settings

logger = logging.getLogger(__name__)

CACHE_TTL_SECONDS = 60

_redis_client: redis.Redis | None = None


def _get_client() -> redis.Redis | None:
    """Return a lazily initialized Redis client, or None if REDIS_URL is not set."""
    global _redis_client
    if not settings.REDIS_URL:
        return None
    if _redis_client is None:
        _redis_client = redis.from_url(
            settings.REDIS_URL,
            decode_responses=True,
            socket_connect_timeout=1,
            socket_timeout=1,
        )
    return _redis_client


def cache_get(key: str):
    """Read a JSON-encoded value from Redis; return None on miss or Redis failure."""
    client = _get_client()
    if client is None:
        return None
    try:
        raw = client.get(key)
        return json.loads(raw) if raw is not None else None
    except (RedisError, json.JSONDecodeError) as exc:
        logger.warning("Redis GET failed for %s: %s", key, exc)
        return None


def cache_set(key: str, value, ttl: int = CACHE_TTL_SECONDS) -> None:
    """Write a JSON-encoded value to Redis with a 60-second TTL; ignore Redis failures."""
    client = _get_client()
    if client is None:
        return
    try:
        client.setex(key, ttl, json.dumps(value))
    except (RedisError, TypeError) as exc:
        logger.warning("Redis SET failed for %s: %s", key, exc)


def cache_delete_prefix(prefix: str) -> None:
    """Invalidate all cached keys matching `<prefix>*` on write operations."""
    client = _get_client()
    if client is None:
        return
    try:
        keys = list(client.scan_iter(match=f"{prefix}*"))
        if keys:
            client.delete(*keys)
    except RedisError as exc:
        logger.warning("Redis DELETE prefix failed for %s: %s", prefix, exc)
