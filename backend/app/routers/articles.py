import os
import uuid
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Query, Response, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.audit import log_action
from app.cache import cache_delete_prefix, cache_get, cache_set
from app.config import settings
from app.database import get_db
from app.models import Article, User
from app.permissions import require_permission
from app.schemas import ArticleCreate, ArticleOut, ArticleRejectRequest, ArticleUpdate

router = APIRouter(prefix="/articles", tags=["articles"])

# Only Word documents and PDFs are permitted for article attachments.
ALLOWED_EXTENSIONS = {".doc", ".docx", ".pdf"}
MEDIA_TYPES = {
    ".pdf": "application/pdf",
    ".doc": "application/msword",
    ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
}


def _article_upload_dir() -> Path:
    path = Path(settings.UPLOAD_DIR) / "articles"
    path.mkdir(parents=True, exist_ok=True)
    return path


def _remove_attachment_file(stored_name: str | None) -> None:
    if not stored_name:
        return
    file_path = _article_upload_dir() / os.path.basename(stored_name)
    if file_path.is_file():
        file_path.unlink(missing_ok=True)


def _serialize_article(article: Article) -> ArticleOut:
    return ArticleOut(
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


@router.get("", response_model=list[ArticleOut])
def list_published_articles(
    response: Response,
    q: str | None = Query(default=None),
    category: str | None = Query(default=None),
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=20),
    current_user: User = Depends(require_permission("article:read")),
    db: Session = Depends(get_db),
):
    """List published articles with optional search (?q=) and category (?category=)."""
    has_filters = bool((q and q.strip()) or (category and category.strip()))
    cache_key = f"articles:published:{current_user.role}:p{page}:l{limit}"

    if not has_filters:
        cached = cache_get(cache_key)
        if cached is not None:
            response.headers["X-Cache"] = "HIT"
            return cached

    query = db.query(Article).filter(Article.status == "published")

    if q and q.strip():
        pattern = f"%{q.strip()}%"
        query = query.filter(or_(Article.title.ilike(pattern), Article.body.ilike(pattern)))

    if category and category.strip():
        query = query.filter(func.lower(Article.category) == category.strip().lower())

    offset = (page - 1) * limit
    items = (
        query.order_by(Article.published_at.desc(), Article.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    payload = [_serialize_article(a).model_dump(mode="json") for a in items]

    if not has_filters:
        cache_set(cache_key, payload)
        response.headers["X-Cache"] = "MISS"

    return payload


@router.get("/mine", response_model=list[ArticleOut])
def list_my_articles(
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Return all articles written by the current user (draft, pending, published, rejected)."""
    items = (
        db.query(Article)
        .filter(Article.author_id == current_user.id)
        .order_by(Article.created_at.desc())
        .all()
    )
    return [_serialize_article(a) for a in items]


@router.get("/pending", response_model=list[ArticleOut])
def list_pending_articles(
    _admin: User = Depends(require_permission("article:review")),
    db: Session = Depends(get_db),
):
    """Return articles awaiting admin review."""
    items = (
        db.query(Article)
        .filter(Article.status == "pending")
        .order_by(Article.created_at.asc())
        .all()
    )
    return [_serialize_article(a) for a in items]


@router.get("/{article_id}", response_model=ArticleOut)
def get_article(
    article_id: int,
    current_user: User = Depends(require_permission("article:read")),
    db: Session = Depends(get_db),
):
    """Return an article if published, or owned by the author, or viewed by an admin."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if (
        article.status != "published"
        and article.author_id != current_user.id
        and current_user.role != "admin"
    ):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Article not published")

    return _serialize_article(article)


@router.post("", response_model=ArticleOut, status_code=status.HTTP_201_CREATED)
def create_article(
    payload: ArticleCreate,
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Create a new article in draft status (sparrow or admin)."""
    article = Article(
        author_id=current_user.id,
        title=payload.title.strip(),
        body=payload.body.strip(),
        category=payload.category.strip(),
        status="draft",
    )
    db.add(article)
    db.commit()
    db.refresh(article)
    return _serialize_article(article)


@router.patch("/{article_id}", response_model=ArticleOut)
def update_article(
    article_id: int,
    payload: ArticleUpdate,
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Edit an article (author only, while draft or rejected)."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if article.author_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the author can edit this article",
        )
    if article.status not in ("draft", "rejected"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only draft or rejected articles can be edited",
        )

    if payload.title is not None:
        article.title = payload.title.strip()
    if payload.body is not None:
        article.body = payload.body.strip()
    if payload.category is not None:
        article.category = payload.category.strip()

    db.commit()
    db.refresh(article)
    cache_delete_prefix("articles:")
    return _serialize_article(article)


@router.post("/{article_id}/attachment", response_model=ArticleOut)
async def upload_article_attachment(
    article_id: int,
    file: UploadFile = File(...),
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Upload or replace a .doc, .docx, or .pdf attachment on an author's draft/rejected article."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if article.author_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the author can attach a file to this article",
        )
    if article.status not in ("draft", "rejected"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only draft or rejected articles can be edited",
        )

    original_name = os.path.basename(file.filename or "").strip()
    ext = Path(original_name).suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only .doc, .docx, and .pdf files are allowed",
        )

    content = await file.read()
    if not content:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty",
        )
    if len(content) > settings.MAX_ATTACHMENT_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="File size exceeds the 10 MB limit",
        )

    # Save under a random UUID name so user filenames can never cause path traversal.
    stored_name = f"{uuid.uuid4().hex}{ext}"
    dest = _article_upload_dir() / stored_name
    dest.write_bytes(content)

    old_stored = article.attachment_path
    article.attachment_filename = original_name[:255]
    article.attachment_path = stored_name
    db.commit()
    db.refresh(article)

    _remove_attachment_file(old_stored)
    cache_delete_prefix("articles:")
    return _serialize_article(article)


@router.delete("/{article_id}/attachment", response_model=ArticleOut)
def delete_article_attachment(
    article_id: int,
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Remove the attachment from an author's draft or rejected article."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if article.author_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the author can remove this attachment",
        )
    if article.status not in ("draft", "rejected"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only draft or rejected articles can be edited",
        )

    old_stored = article.attachment_path
    article.attachment_filename = None
    article.attachment_path = None
    db.commit()
    db.refresh(article)

    _remove_attachment_file(old_stored)
    cache_delete_prefix("articles:")
    return _serialize_article(article)


@router.get("/{article_id}/attachment")
def download_article_attachment(
    article_id: int,
    current_user: User = Depends(require_permission("article:read")),
    db: Session = Depends(get_db),
):
    """Download an article's attached .doc, .docx, or .pdf file."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if (
        article.status != "published"
        and article.author_id != current_user.id
        and current_user.role != "admin"
    ):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Article not published")

    if not article.attachment_path or not article.attachment_filename:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No attachment found")

    file_path = _article_upload_dir() / os.path.basename(article.attachment_path)
    if not file_path.is_file():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment file missing")

    ext = Path(article.attachment_filename).suffix.lower()
    return FileResponse(
        path=str(file_path),
        media_type=MEDIA_TYPES.get(ext, "application/octet-stream"),
        filename=article.attachment_filename,
    )


@router.post("/{article_id}/submit", response_model=ArticleOut)
def submit_article(
    article_id: int,
    current_user: User = Depends(require_permission("article:write")),
    db: Session = Depends(get_db),
):
    """Submit a draft or rejected article for admin review."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    if article.author_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the author can submit this article",
        )
    if article.status not in ("draft", "rejected"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only draft or rejected articles can be submitted",
        )

    article.status = "pending"
    article.reject_reason = None
    db.commit()
    db.refresh(article)
    return _serialize_article(article)


@router.post("/{article_id}/approve", response_model=ArticleOut)
def approve_article(
    article_id: int,
    admin: User = Depends(require_permission("article:review")),
    db: Session = Depends(get_db),
):
    """Approve a pending article and publish it."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    article.status = "published"
    article.reject_reason = None
    article.reviewed_by = admin.id
    article.published_at = func.now()
    db.add(log_action(admin, "article.approve", "article", article.id, article.title))
    db.commit()
    db.refresh(article)
    cache_delete_prefix("articles:")
    return _serialize_article(article)


@router.post("/{article_id}/reject", response_model=ArticleOut)
def reject_article(
    article_id: int,
    payload: ArticleRejectRequest,
    admin: User = Depends(require_permission("article:review")),
    db: Session = Depends(get_db),
):
    """Reject a pending article with a reason so the author can revise it."""
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Article not found")

    article.status = "rejected"
    article.reject_reason = payload.reason.strip()
    article.reviewed_by = admin.id
    db.add(
        log_action(
            admin,
            "article.reject",
            "article",
            article.id,
            f"{article.title}: {article.reject_reason}",
        )
    )
    db.commit()
    db.refresh(article)
    cache_delete_prefix("articles:")
    return _serialize_article(article)
