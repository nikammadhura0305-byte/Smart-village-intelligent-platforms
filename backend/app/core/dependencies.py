from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, joinedload

from app.core.config import settings
from app.core.security import decode_access_token
from app.db.session import get_db
from app.models import User

bearer_scheme = HTTPBearer(auto_error=False)


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Bearer token required")

    user_id = decode_access_token(credentials.credentials)
    if user_id is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token")

    active_user_condition = User.is_active.is_(True)
    if not settings.officer_approval_required:
        active_user_condition = or_(
            active_user_condition,
            User.role == "village_officer",
        )
    query = (
        select(User)
        .options(joinedload(User.village))
        .where(active_user_condition)
    )
    if str(user_id).isdigit():
        query = query.where(User.id == int(user_id))
    else:
        query = query.where(User.email == str(user_id))
    user = db.scalar(query)
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    return user


def require_officer(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role not in {"village_officer", "officer", "admin"}:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Officer access required")
    return current_user


def require_admin(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role != "admin":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Admin access required")
    return current_user


def get_authorized_village_ids(user: User, db: Session) -> set[int]:
    """Returns all village IDs where the user holds active server-side authorization."""
    if user.role == "admin":
        return set()  # Admin has global authority

    authorized = set()
    if user.village_id:
        authorized.add(user.village_id)

    if user.role in {"village_officer", "officer"}:
        from app.models.administration import OfficerAssignment
        active_assignments = db.scalars(
            select(OfficerAssignment.village_id).where(
                OfficerAssignment.officer_id == user.id,
                OfficerAssignment.status == "ACTIVE",
            )
        ).all()
        for vid in active_assignments:
            authorized.add(vid)

    return authorized


def verify_village_access(village_id: int, user: User, db: Session) -> None:
    """Revalidates on every protected request whether user has server-side access to village."""
    if user.role == "admin":
        return
    authorized = get_authorized_village_ids(user, db)
    if village_id not in authorized:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Access denied. You do not hold an active assignment for village #{village_id}.",
        )
