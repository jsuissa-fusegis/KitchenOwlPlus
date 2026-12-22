"""KitchenOwlPlus: meal plan slots, notes and calendar feed

- planner.meal (breakfast/lunch/dinner/snack, NULL = any time)
- planner.servings (fractional servings, e.g. 0.5)
- planner_note + planner_note_items: non-recipe plan entries with shopping items
- planner_calendar_feed: a household's secret iCal address for "not cooking" days

All additive; existing rows are unchanged.

Revision ID: b2c3d4e5f6a7
Revises: a1b2c3d4e5f6
Create Date: 2026-12-22 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'b2c3d4e5f6a7'
down_revision = 'a1b2c3d4e5f6'
branch_labels = None
depends_on = None


def upgrade():
    with op.batch_alter_table('planner', schema=None) as batch_op:
        batch_op.add_column(sa.Column('meal', sa.String(length=16), nullable=True))
        batch_op.add_column(sa.Column('servings', sa.Float(), nullable=True))

    op.create_table('planner_note',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('household_id', sa.Integer(), nullable=False),
    sa.Column('date', sa.Date(), nullable=True),
    sa.Column('meal', sa.String(length=16), nullable=True),
    sa.Column('title', sa.String(length=256), nullable=False),
    sa.Column('source_uid', sa.String(length=512), nullable=True),
    sa.Column('created_at', sa.DateTime(), nullable=False),
    sa.Column('updated_at', sa.DateTime(), nullable=False),
    sa.ForeignKeyConstraint(['household_id'], ['household.id'], name=op.f('fk_planner_note_household_id_household')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_planner_note'))
    )
    with op.batch_alter_table('planner_note', schema=None) as batch_op:
        batch_op.create_index(batch_op.f('ix_planner_note_household_id'), ['household_id'], unique=False)
        batch_op.create_index(batch_op.f('ix_planner_note_date'), ['date'], unique=False)
        batch_op.create_index(batch_op.f('ix_planner_note_source_uid'), ['source_uid'], unique=False)

    op.create_table('planner_note_items',
    sa.Column('note_id', sa.Integer(), nullable=False),
    sa.Column('item_id', sa.Integer(), nullable=False),
    sa.Column('description', sa.String(), nullable=True),
    sa.Column('created_at', sa.DateTime(), nullable=False),
    sa.Column('updated_at', sa.DateTime(), nullable=False),
    sa.ForeignKeyConstraint(['item_id'], ['item.id'], name=op.f('fk_planner_note_items_item_id_item')),
    sa.ForeignKeyConstraint(['note_id'], ['planner_note.id'], name=op.f('fk_planner_note_items_note_id_planner_note')),
    sa.PrimaryKeyConstraint('note_id', 'item_id', name=op.f('pk_planner_note_items'))
    )

    op.create_table('planner_calendar_feed',
    sa.Column('household_id', sa.Integer(), nullable=False),
    sa.Column('url', sa.String(length=2048), nullable=False),
    sa.Column('keywords', sa.String(length=1024), nullable=False),
    sa.Column('last_sync', sa.DateTime(), nullable=True),
    sa.Column('last_error', sa.String(length=512), nullable=True),
    sa.Column('created_at', sa.DateTime(), nullable=False),
    sa.Column('updated_at', sa.DateTime(), nullable=False),
    sa.ForeignKeyConstraint(['household_id'], ['household.id'], name=op.f('fk_planner_calendar_feed_household_id_household')),
    sa.PrimaryKeyConstraint('household_id', name=op.f('pk_planner_calendar_feed'))
    )


def downgrade():
    op.drop_table('planner_calendar_feed')
    op.drop_table('planner_note_items')
    with op.batch_alter_table('planner_note', schema=None) as batch_op:
        batch_op.drop_index(batch_op.f('ix_planner_note_source_uid'))
        batch_op.drop_index(batch_op.f('ix_planner_note_date'))
        batch_op.drop_index(batch_op.f('ix_planner_note_household_id'))
    op.drop_table('planner_note')
    with op.batch_alter_table('planner', schema=None) as batch_op:
        batch_op.drop_column('servings')
        batch_op.drop_column('meal')
