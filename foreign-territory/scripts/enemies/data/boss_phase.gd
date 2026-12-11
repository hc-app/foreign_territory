extends Resource
class_name BossPhase

enum OnEnter { NONE, SUMMON, SPAWN_DECOYS, CATCH_FIRE }

# phase starts when the hp fraction is less than or eq. this vla;
@export_range(0.0, 1.0, 0.01) var hp_below: float = 1.0
@export var move_style: EnemyData.MoveStyle = EnemyData.MoveStyle.CHASE
@export var attacks: Array[AttackData] = []
@export var speed_mult: float = 1.0
# true = no attacks only contact damage
@export var contact_only: bool = false
@export var on_enter: OnEnter = OnEnter.NONE
@export var on_enter_data: EnemyData
@export var on_enter_count: int = 0
