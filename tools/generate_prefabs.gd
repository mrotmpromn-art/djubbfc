@tool
extends EditorScript

## Генератор 3D-ассетов Missile Evolution (Godot 4.7)
## Запуск: Script Editor -> подключить этот файл -> Файл -> Запустить (Ctrl + Shift + X)
## Префабы уже сгенерированы и лежат в репозитории; этот скрипт нужен,
## только если вы хотите пересоздать их с другими параметрами.


func _run() -> void:
	var builder := preload("res://tools/prefab_builder.gd")
	builder.build_all()
	EditorInterface.get_resource_filesystem().scan()
