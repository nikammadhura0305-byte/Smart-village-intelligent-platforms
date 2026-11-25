"""Add phone number to user accounts.

Revision ID: phase9_user_phone_number
Revises: phase8_village_taluka
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "phase9_user_phone_number"
down_revision: Union[str, Sequence[str], None] = "phase8_village_taluka"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("users"):
        columns = {
            column["name"]
            for column in inspector.get_columns("users")
        }

        if "phone_number" not in columns:
            op.add_column(
                "users",
                sa.Column("phone_number", sa.String(length=20), nullable=True),
            )

        indexes = {
            index["name"]
            for index in sa.inspect(bind).get_indexes("users")
        }

        if "ix_users_phone_number" not in indexes:
            op.create_index(
                "ix_users_phone_number",
                "users",
                ["phone_number"],
                unique=True,
            )


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("users"):
        indexes = {
            index["name"]
            for index in inspector.get_indexes("users")
        }

        if "ix_users_phone_number" in indexes:
            op.drop_index("ix_users_phone_number", table_name="users")

        columns = {
            column["name"]
            for column in inspector.get_columns("users")
        }

        if "phone_number" in columns:
            with op.batch_alter_table("users") as batch_op:
                batch_op.drop_column("phone_number")
