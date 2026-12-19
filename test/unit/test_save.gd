extends GutTest
## Modo de teste do salvamento: partidas automáticas não podem mexer no perfil do jogador.


func test_modo_de_teste_nao_grava_o_perfil() -> void:
	var existed := FileAccess.file_exists(Save.PATH)
	var before := FileAccess.get_modified_time(Save.PATH) if existed else 0
	Save.use_ephemeral()
	Save.data.xp = 123456
	Save.save_data()
	assert_false(Save.persist)
	assert_eq(FileAccess.file_exists(Save.PATH), existed)
	if existed:
		assert_eq(FileAccess.get_modified_time(Save.PATH), before)
	assert_false(FileAccess.file_exists(Save.PATH + ".tmp"))


func test_modo_de_teste_comeca_dos_padroes() -> void:
	Save.use_ephemeral()
	assert_eq(int(Save.data.xp), 0)
	assert_eq(str(Save.data.profile.name), "Jogador")
