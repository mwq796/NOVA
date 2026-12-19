from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field, field_validator


def _validate_email_format(value: str) -> str:
    """Validate basic email syntax while allowing .test demo domains."""
    email = value.strip().lower()
    if "@" not in email or "." not in email.split("@", 1)[-1] or " " in email:
        raise ValueError("Invalid email address")
    return email


# --- Auth & Users ---

class RegisterRequest(BaseModel):
    full_name: str = Field(..., min_length=1, max_length=150)
    email: str = Field(..., max_length=255)
    password: str = Field(..., min_length=8, max_length=128)

    @field_validator("email")
    @classmethod
    def check_email(cls, v: str) -> str:
        return _validate_email_format(v)


class LoginRequest(BaseModel):
    email: str = Field(..., max_length=255)
    password: str = Field(..., min_length=1)

    @field_validator("email")
    @classmethod
    def check_email(cls, v: str) -> str:
        return _validate_email_format(v)


class UserOut(BaseModel):
    id: int
    full_name: str
    email: str
    role: str
    is_active: bool
    city: str | None = None
    phone: str | None = None
    avatar_url: str | None = None
    created_at: datetime

    model_config = {"from_attributes": True}


class LoginResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: str
    permissions: list[str]
    user: UserOut


class MeResponse(BaseModel):
    user: UserOut
    permissions: list[str]


class AdminUserUpdate(BaseModel):
    role: Literal["member", "sparrow", "admin"] | None = None
    is_active: bool | None = None


class AdminUserListOut(BaseModel):
    items: list[UserOut]
    total: int
    page: int
    page_size: int


class RoleCounts(BaseModel):
    member: int = 0
    sparrow: int = 0
    admin: int = 0


class EventRegistrationStat(BaseModel):
    event_id: int
    title: str
    registrations: int


class DailySignup(BaseModel):
    date: str
    count: int


class AdminStatsOut(BaseModel):
    users_by_role: RoleCounts
    total_announcements: int
    total_events: int
    total_registrations: int
    pending_articles: int
    pending_sparrow_applications: int
    registrations_per_event: list[EventRegistrationStat]
    signups_last_14_days: list[DailySignup]


class EventAttendeeOut(BaseModel):
    user_id: int
    full_name: str
    email: str
    role: str
    registered_at: datetime
    checked_in_at: datetime | None = None


class AuditLogOut(BaseModel):
    id: int
    actor_id: int | None = None
    actor_name: str | None = None
    actor_email: str | None = None
    action: str
    target_type: str
    target_id: int | None = None
    details: str
    created_at: datetime


class AuditListOut(BaseModel):
    items: list[AuditLogOut]
    total: int
    page: int
    page_size: int


class ProfileUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=1, max_length=150)
    city: str | None = Field(default=None, max_length=120)
    phone: str | None = Field(default=None, max_length=40)


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(..., min_length=1)
    new_password: str = Field(..., min_length=8, max_length=128)


# --- Announcements ---

class AnnouncementCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    body: str = Field(..., min_length=1)
    audience: Literal["everyone", "sparrow"] = "everyone"
    is_pinned: bool = False


class AnnouncementUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    body: str | None = Field(default=None, min_length=1)
    audience: Literal["everyone", "sparrow"] | None = None
    is_pinned: bool | None = None


class AnnouncementOut(BaseModel):
    id: int
    title: str
    body: str
    audience: str
    is_pinned: bool
    created_by: int | None
    created_at: datetime

    model_config = {"from_attributes": True}


# --- Events ---

class EventCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    description: str = Field(..., min_length=1)
    location: str = Field(..., min_length=1, max_length=255)
    starts_at: datetime


class EventUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    description: str | None = Field(default=None, min_length=1)
    location: str | None = Field(default=None, min_length=1, max_length=255)
    starts_at: datetime | None = None


class EventOut(BaseModel):
    id: int
    title: str
    description: str
    location: str
    starts_at: datetime
    created_by: int | None
    created_at: datetime
    registration_count: int = 0
    checked_in_count: int = 0
    is_registered: bool = False


class TicketOut(BaseModel):
    ticket_code: str


class CheckinRequest(BaseModel):
    ticket_code: str = Field(..., min_length=1, max_length=36)


class CheckinResponse(BaseModel):
    detail: str
    attendee_name: str
    event_title: str


# --- Sparrow Applications ---

class SparrowApplyRequest(BaseModel):
    city: str = Field(..., min_length=1, max_length=120)
    motivation: str = Field(..., min_length=1)


class SparrowReviewRequest(BaseModel):
    reviewer_note: str | None = Field(default=None, max_length=500)


class SparrowApplicationOut(BaseModel):
    id: int
    user_id: int
    applicant_name: str | None = None
    applicant_email: str | None = None
    city: str
    motivation: str
    status: str
    reviewed_by: int | None
    reviewer_note: str | None = None
    created_at: datetime


# --- Articles (Phase 7A) ---

class ArticleCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    body: str = Field(..., min_length=1)
    category: str = Field(..., min_length=1, max_length=80)


class ArticleUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    body: str | None = Field(default=None, min_length=1)
    category: str | None = Field(default=None, min_length=1, max_length=80)


class ArticleRejectRequest(BaseModel):
    reason: str = Field(..., min_length=1, max_length=500)


class ArticleOut(BaseModel):
    id: int
    author_id: int
    author_name: str | None = None
    title: str
    body: str
    category: str
    status: str
    reject_reason: str | None = None
    attachment_filename: str | None = None
    reviewed_by: int | None = None
    created_at: datetime
    published_at: datetime | None = None


# --- Bookmarks (Phase 7B) ---

class BookmarkCreate(BaseModel):
    item_type: Literal["article", "event"]
    item_id: int


class BookmarkOut(BaseModel):
    id: int
    user_id: int
    item_type: str
    item_id: int
    title: str | None = None
    subtitle: str | None = None
    created_at: datetime

    model_config = {"from_attributes": True}
