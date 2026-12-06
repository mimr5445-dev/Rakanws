## Projectile — data for one in-flight projectile. Integrates WITH the scene clock,
## so pausing the timeline freezes projectiles exactly like everything else.
class_name Projectile
extends RefCounted

var node: Node3D
var velocity: Vector3 = Vector3.ZERO
var age_s: float = 0.0
var life_s: float = 4.0
var on_impact: Callable = Callable()
var impacted: bool = false
var gravity: float = -3.0
