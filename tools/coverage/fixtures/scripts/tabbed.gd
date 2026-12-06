extends RefCounted

static func top_inline() -> int: return 11

class Outer:
	class Inner:
		static func nested() -> int: return 12
	func uncovered() -> void:
		pass

static func _static_init() -> void:
	pass

var property: int:
	get: return 13
