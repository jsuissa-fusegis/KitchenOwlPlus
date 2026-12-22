from .planner_controller import plannerHousehold

# KitchenOwlPlus: meal plan additions, nested under /household/<id>/planner
from .meal_plan_controller import mealPlan

plannerHousehold.register_blueprint(mealPlan)
