"""KitchenOwlPlus: recipes that contain other recipes

- recipe_link: "making recipe needs N batches of linked_recipe", optionally in place of
  one of its ingredients

Additive; existing rows are unchanged.

Revision ID: c3d4e5f6a7b8
Revises: b2c3d4e5f6a7
Create Date: 2026-12-23 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'c3d4e5f6a7b8'
down_revision = 'b2c3d4e5f6a7'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('recipe_link',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('recipe_id', sa.Integer(), nullable=False),
    sa.Column('linked_recipe_id', sa.Integer(), nullable=False),
    sa.Column('item_id', sa.Integer(), nullable=True),
    sa.Column('batches', sa.Float(), nullable=False),
    sa.Column('created_at', sa.DateTime(), nullable=False),
    sa.Column('updated_at', sa.DateTime(), nullable=False),
    sa.ForeignKeyConstraint(['item_id'], ['item.id'], name=op.f('fk_recipe_link_item_id_item')),
    sa.ForeignKeyConstraint(['linked_recipe_id'], ['recipe.id'], name=op.f('fk_recipe_link_linked_recipe_id_recipe')),
    sa.ForeignKeyConstraint(['recipe_id'], ['recipe.id'], name=op.f('fk_recipe_link_recipe_id_recipe')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_recipe_link')),
    sa.UniqueConstraint('recipe_id', 'linked_recipe_id', name=op.f('uq_recipe_link_recipe_id'))
    )
    with op.batch_alter_table('recipe_link', schema=None) as batch_op:
        batch_op.create_index(batch_op.f('ix_recipe_link_recipe_id'), ['recipe_id'], unique=False)
        batch_op.create_index(batch_op.f('ix_recipe_link_linked_recipe_id'), ['linked_recipe_id'], unique=False)
        batch_op.create_index(batch_op.f('ix_recipe_link_item_id'), ['item_id'], unique=False)


def downgrade():
    op.drop_table('recipe_link')
