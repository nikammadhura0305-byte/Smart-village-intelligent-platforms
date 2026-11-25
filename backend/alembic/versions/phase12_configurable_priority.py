"""Persist configurable priority results and history.

Revision ID: phase12_configurable_priority
Revises: phase11_configurable_severity
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "phase12_configurable_priority"
down_revision: Union[str, Sequence[str], None] = "phase11_configurable_severity"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


PRIORITY_COLUMNS = (
    sa.Column("priority_severity_factor", sa.Integer(), nullable=True),
    sa.Column("priority_urgency_factor", sa.Integer(), nullable=True),
    sa.Column("priority_waiting_time_factor", sa.Integer(), nullable=True),
    sa.Column("priority_factor_contributions_json", sa.Text(), nullable=True),
    sa.Column("priority_factor_explanations_json", sa.Text(), nullable=True),
    sa.Column("priority_missing_factors_json", sa.Text(), nullable=True),
    sa.Column("priority_complete", sa.Boolean(), nullable=True),
    sa.Column("priority_algorithm_version", sa.String(length=50), nullable=True),
    sa.Column("priority_calculated_at", sa.DateTime(timezone=True), nullable=True),
)


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("ai_analyses"):
        existing_columns = {
            column["name"] for column in inspector.get_columns("ai_analyses")
        }
        for column in PRIORITY_COLUMNS:
            if column.name not in existing_columns:
                op.add_column("ai_analyses", column)

    if not inspector.has_table("priority_history"):
        op.create_table(
            "priority_history",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "complaint_id",
                sa.Integer(),
                sa.ForeignKey("complaints.id"),
                nullable=False,
            ),
            sa.Column(
                "ai_analysis_id",
                sa.Integer(),
                sa.ForeignKey("ai_analyses.id"),
                nullable=True,
            ),
            sa.Column("previous_priority", sa.String(length=30), nullable=True),
            sa.Column("new_priority", sa.String(length=30), nullable=False),
            sa.Column("previous_score", sa.Float(), nullable=True),
            sa.Column("new_score", sa.Float(), nullable=False),
            sa.Column("reason", sa.Text(), nullable=False),
            sa.Column("change_source", sa.String(length=40), nullable=False),
            sa.Column("event_key", sa.String(length=64), nullable=False),
            sa.Column(
                "actor_id",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                nullable=True,
            ),
            sa.Column(
                "created_at",
                sa.DateTime(timezone=True),
                nullable=False,
                server_default=sa.func.now(),
            ),
            sa.UniqueConstraint("event_key", name="uq_priority_history_event_key"),
        )

    indexes = {
        index["name"] for index in sa.inspect(bind).get_indexes("priority_history")
    }
    for index_name, columns in (
        ("ix_priority_history_complaint_id", ["complaint_id"]),
        ("ix_priority_history_ai_analysis_id", ["ai_analysis_id"]),
        ("ix_priority_history_actor_id", ["actor_id"]),
        ("ix_priority_history_created_at", ["created_at"]),
    ):
        if index_name not in indexes:
            op.create_index(index_name, "priority_history", columns)


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if inspector.has_table("priority_history"):
        indexes = {
            index["name"] for index in inspector.get_indexes("priority_history")
        }
        for index_name in (
            "ix_priority_history_complaint_id",
            "ix_priority_history_ai_analysis_id",
            "ix_priority_history_actor_id",
            "ix_priority_history_created_at",
        ):
            if index_name in indexes:
                op.drop_index(index_name, table_name="priority_history")
        op.drop_table("priority_history")

    if inspector.has_table("ai_analyses"):
        existing_columns = {
            column["name"] for column in sa.inspect(bind).get_columns("ai_analyses")
        }
        removable = [
            column.name for column in reversed(PRIORITY_COLUMNS)
            if column.name in existing_columns
        ]
        if removable:
            with op.batch_alter_table("ai_analyses") as batch_op:
                for column_name in removable:
                    batch_op.drop_column(column_name)
