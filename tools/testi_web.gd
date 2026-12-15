extends SceneTree
## Copia il regolamento di scripts/testi.gd nella pagina dei telefoni: godot --headless --path . -s tools/testi_web.gd
func _init() -> void:
	var f := FileAccess.open("res://web/js/testi.js", FileAccess.WRITE)
	f.store_string("// Regolamento per i telefoni. File generato da tools/testi_web.gd: non modificarlo a mano.\nexport const REGOLE = " + JSON.stringify(Testi.REGOLE) + ";\n")
	f.close()
	quit()
