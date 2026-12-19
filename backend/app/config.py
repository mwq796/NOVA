import os


class Settings:
    """Application settings loaded from environment variables."""

    DATABASE_URL: str = os.getenv(
        "DATABASE_URL",
        "postgresql://nova:nova_secret@localhost:5432/nova",
    )
    JWT_SECRET: str = os.getenv("JWT_SECRET", "change-this-dev-secret-in-production")
    JWT_ALGORITHM: str = "HS256"
    JWT_EXPIRE_HOURS: int = 24
    REDIS_URL: str = os.getenv("REDIS_URL", "")
    UPLOAD_DIR: str = os.getenv("UPLOAD_DIR", "/app/uploads")
    MAX_ATTACHMENT_BYTES: int = 10 * 1024 * 1024  # 10 MB limit for article files
    # Comma-separated list of allowed CORS origins (default: React admin panel)
    CORS_ORIGINS: list[str] = [
        origin.strip()
        for origin in os.getenv("CORS_ORIGINS", "http://localhost:3000").split(",")
        if origin.strip()
    ]


settings = Settings()
