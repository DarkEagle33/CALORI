"""Authentication and Supabase user schemas."""

from pydantic import BaseModel


class AuthenticatedUser(BaseModel):
    """Verified user claims decoded from a Supabase Auth JWT."""

    user_id: str
    email: str | None = None
    role: str = "authenticated"
