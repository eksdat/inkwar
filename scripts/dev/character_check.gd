extends Node3D
## Checagem numérica da pose: para onde a arma aponta e em que altura fica a mão (rodar sem tela).
var v: CharacterVisual
var n := 0
func _ready() -> void:
	v = CharacterVisual.new()
	add_child(v)
	var wi := 9
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="):
			wi = int(a.substr(4))
	v.build({"body": "f"}, 0, Color.WHITE, wi)
func _process(delta: float) -> void:
	n += 1
	v.set_motion(Vector3.ZERO, true, false, 0.0)
	v.animate(delta, 0.0, 0.0, 1.0, false, 0.0, false, 0.0)
	if n == 30:
		var w: Node3D = v.weapon
		var inner: Node3D = w.get_child(0)
		var fwd := v.global_basis.z
		print("[check] arma ", GameData.WEAPONS[v.get_meta("wi", 0)].id if v.has_meta("wi") else "", " z_arma_mundo=", inner.global_basis.z.normalized(), " y_arma=", inner.global_basis.y.normalized(), " frente_personagem=", fwd, " pos_mao=", w.global_position, " escala=", inner.global_basis.get_scale())
		get_tree().quit()
