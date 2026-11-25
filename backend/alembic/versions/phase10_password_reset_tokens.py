"""Create password reset tokens table.

Revision ID: phase10_password_reset_tokens
Revises: phase9_user_phone_number
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "phase10_password_reset_tokens"
down_revision: Union[str, Sequence[str], None] = "phase9_user_phone_number"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if not inspector.has_table("password_reset_tokens"):
        op.create_table(
            "password_reset_tokens",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "user_id",
                sa.Integer(),
                sa.ForeignKey("users.id", ondelete="CASCADE"),
                nullable=False,
            ),
            sa.Column("otp_hash", sa.String(length=64), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("attempts", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("used_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column(
                "created_at",
                sa.DateTime(timezone=True),
                nullable=False,
                server_default=sa.func.now(),
            ),
        )

    indexes = {
        index["name"]
        for index in sa.inspect(bind).get_indexes("password_reset_tokens")
    }

    if "ix_password_reset_tokens_user_id" not in indexes:
        op.create_index(
            "ix_password_reset_tokens_user_id",
            "password_reset_tokens",
            ["user_id"],
        )

    if "ix_password_reset_user_created" not in indexes:
        op.create_index(
            "ix_password_reset_user_created",
            "password_reset_tokens",
            ["user_id", "created_at"],
        )


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("password_reset_tokens"):
        indexes = {
            index["name"]
            for index in inspector.get_indexes("password_reset_tokens")
        }

        if "ix_password_reset_user_created" in indexes:
            op.drop_index(
                "ix_password_reset_user_created",
                table_name="password_reset_tokens",
            )

        if "ix_password_reset_tokens_user_id" in indexes:
            op.drop_index(
                "ix_password_reset_tokens_user_id",
                table_name="password_reset_tokens",
            )

        op.drop_table("password_reset_tokens")