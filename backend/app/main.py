import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import settings
from app.logging_config import configure_logging
from app.routers import admin, announcements, articles, auth, bookmarks, events, sparrows

configure_logging()
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    """Log when the API starts and stops."""
    logger.info("NOVA API starting")
    yield
    logger.info("NOVA API stopped")


app = FastAPI(
    title="NOVA API",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
    lifespan=lifespan,
)

# Restrict CORS to configured admin origin(s) plus local dev ports (e.g. Flutter Web in Chrome)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_origin_regex=r"^http://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(_request: Request, exc: RequestValidationError):
    """Flatten Pydantic validation errors into {"detail": "message"}."""
    first_error = exc.errors()[0] if exc.errors() else {}
    loc = ".".join(str(part) for part in first_error.get("loc", []) if part != "body")
    msg = first_error.get("msg", "Invalid request data")
    detail = f"{loc}: {msg}" if loc else msg
    return JSONResponse(
        status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
        content={"detail": detail},
    )


@app.get("/api/health", tags=["health"])
def health_check():
    """Public liveness endpoint."""
    return {"status": "ok"}


@app.get("/health", include_in_schema=False)
def health_check_alias():
    """Alias for monitors that call /health instead of /api/health."""
    return {"status": "ok"}


@app.get("/v1/models", include_in_schema=False)
def openai_models_probe():
    """Empty OpenAI-compatible model list for local client discovery probes."""
    return {"object": "list", "data": []}


# Mount all feature routers under /api
app.include_router(auth.router, prefix="/api")
app.include_router(announcements.router, prefix="/api")
app.include_router(events.router, prefix="/api")
app.include_router(sparrows.router, prefix="/api")
app.include_router(admin.router, prefix="/api")
app.include_router(articles.router, prefix="/api")
app.include_router(bookmarks.router, prefix="/api")
