"""KitchenOwlPlus: recipe_items.original_text and recipe_items.prep

Stores each ingredient's line as imported ("3 cloves garlic, minced") and its
preparation note ("minced"). Both nullable, so existing rows and older clients
are unaffected.

Fork migration: when an upstream sync adds a migration on top of 9be931bd22d6,
add an Alembic merge revision (`flask db merge heads`).

Revision ID: a1b2c3d4e5f6
Revises: 9be931bd22d6
Create Date: 2026-12-21 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'a1b2c3d4e5f6'
down_revision = '9be931bd22d6'
branch_labels = None
depends_on = None


def upgrade():
    with op.batch_alter_table('recipe_items', schema=None) as batch_op:
        batch_op.add_column(sa.Column('original_text', sa.String(), nullable=True))
        batch_op.add_column(sa.Column('prep', sa.String(), nullable=True))


def downgrade():
    with op.batch_alter_table('recipe_items', schema=None) as batch_op:
        batch_op.drop_column('prep')
        batch_op.drop_column('original_text')
