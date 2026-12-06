extends CanvasLayer
## Interface en jeu. Pour l'instant : commandes tactiles et aide clavier sur PC.

@onready var _help: Label = $Help


func _ready() -> void:
	EventBus.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_help.visible = not InputRouter.uses_touch()
