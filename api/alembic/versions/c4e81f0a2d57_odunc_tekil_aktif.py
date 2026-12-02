"""ödünç: bir kitabın aynı anda tek açık ödüncü

Revision ID: c4e81f0a2d57
Revises: b7d2e9a41c30
Create Date: 2026-12-01 20:00:00

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "c4e81f0a2d57"
down_revision: Union[str, Sequence[str], None] = "b7d2e9a41c30"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_index(
        "uq_loans_active_book",
        "loans",
        ["book_id"],
        unique=True,
        postgresql_where=sa.text("returned_at IS NULL"),
    )


def downgrade() -> None:
    op.drop_index("uq_loans_active_book", table_name="loans")
