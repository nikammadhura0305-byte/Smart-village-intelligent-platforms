"""Persist weighted severity calculations and officer review history.

Revision ID: phase11_configurable_severity
Revises: phase10_password_reset_tokens
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "phase11_configurable_severity"
down_revision: Union[str, Sequence[str], None] = "phase10_password_reset_tokens"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("ai_analyses"):
        existing_columns = {
            column["name"] for column in inspector.get_columns("ai_analyses")
        }
        additions = (
            sa.Column("severity_score", sa.Float(), nullable=True),
            sa.Column("severity_factor_scores_json", sa.Text(), nullable=True),
            sa.Column("severity_missing_factors_json", sa.Text(), nullable=True),
            sa.Column(
                "severity_algorithm_version",
                sa.String(length=50),
                nullable=True,
            ),
        )
        for column in additions:
            if column.name not in existing_columns:
                op.add_column("ai_analyses", column)

    if not inspector.has_table("severity_reviews"):
        op.create_table(
            "severity_reviews",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "ai_analysis_id",
                sa.Integer(),
                sa.ForeignKey("ai_analyses.id"),
                nullable=False,
            ),
            sa.Column(
                "complaint_id",
                sa.Integer(),
                sa.ForeignKey("complaints.id"),
                nullable=False,
            ),
            sa.Column(
                "officer_id",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                nullable=False,
            ),
            sa.Column("calculated_severity", sa.String(length=30), nullable=False),
            sa.Column("previous_severity", sa.String(length=30), nullable=False),
            sa.Column("corrected_severity", sa.String(length=30), nullable=False),
            sa.Column("reason", sa.Text(), nullable=False),
            sa.Column(
                "created_at",
                sa.DateTime(timezone=True),
                nullable=False,
                server_default=sa.func.now(),
            ),
        )

    indexes = {
        index["name"] for index in sa.inspect(bind).get_indexes("severity_reviews")
    }
    for index_name, columns in (
        ("ix_severity_reviews_ai_analysis_id", ["ai_analysis_id"]),
        ("ix_severity_reviews_complaint_id", ["complaint_id"]),
        ("ix_severity_reviews_officer_id", ["officer_id"]),
        ("ix_severity_reviews_created_at", ["created_at"]),
    ):
        if index_name not in indexes:
            op.create_index(index_name, "severity_reviews", columns)


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("severity_reviews"):
        indexes = {
            index["name"] for index in inspector.get_indexes("severity_reviews")
        }
        for index_name in (
            "ix_severity_reviews_ai_analysis_id",
            "ix_severity_reviews_complaint_id",
            "ix_severity_reviews_officer_id",
            "ix_severity_reviews_created_at",
        ):
            if index_name in indexes:
                op.drop_index(index_name, table_name="severity_reviews")
        op.drop_table("severity_reviews")

    if inspector.has_table("ai_analyses"):
        columns = {
            column["name"] for column in inspector.get_columns("ai_analyses")
        }
        removable = [
            "severity_algorithm_version",
            "severity_missing_factors_json",
            "severity_factor_scores_json",
            "severity_score",
        ]
        existing = [column for column in removable if column in columns]
        if existing:
            with op.batch_alter_table("ai_analyses") as batch_op:
                for column_name in existing:
                    batch_op.drop_column(column_name)
