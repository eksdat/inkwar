extends GutTest
## Dados e regras de justiça em autoload/game_data.gd e autoload/save.gd.


func _sum(st: Dictionary) -> int:
	var total := 0
	for k in st:
		total += int(st[k])
	return total


func test_todas_as_armas_tem_o_mesmo_orcamento_de_atributos() -> void:
	for w: Dictionary in GameData.WEAPONS:
		assert_eq(_sum(w.st), 16, "orçamento da arma %s" % w.name)


func test_mods_trocam_atributos_sem_somar_poder() -> void:
	for wi in GameData.WEAPONS.size():
		for mod in [0, 1, 2]:
			var stars: Dictionary = GameData.weapon_stars(wi, mod)
			assert_eq(_sum(stars.st), 16, "arma %d com mod %d" % [wi, mod])


func test_weapon_for_nao_altera_a_tabela_original() -> void:
	var before: float = GameData.WEAPONS[0].range
	var w: Dictionary = GameData.weapon_for(0, 1)
	assert_gt(float(w.range), before)
	assert_eq(float(GameData.WEAPONS[0].range), before)


func test_nivel_comeca_em_1_e_sobe_com_150_de_xp() -> void:
	assert_eq(GameData.level_info(0).l, 1)
	assert_eq(GameData.level_info(149).l, 1)
	assert_eq(GameData.level_info(150).l, 2)


func test_cada_nivel_pede_50_de_xp_a_mais() -> void:
	assert_eq(GameData.level_info(0).need, 150)
	assert_eq(GameData.level_info(150).need, 200)
	assert_eq(GameData.level_info(350).need, 250)


func test_tanques_liberados_por_nivel() -> void:
	assert_eq(GameData.unlocked_tanks(0), 1)
	assert_eq(GameData.unlocked_tanks(150), 2)
	assert_eq(GameData.unlocked_tanks(999999), GameData.TANKS.size())


func test_tanque_maior_sempre_deixa_mais_lento() -> void:
	for i in range(1, GameData.TANKS.size()):
		assert_gt(float(GameData.TANKS[i].cap), float(GameData.TANKS[i - 1].cap))
		assert_lt(float(GameData.TANKS[i].mul), float(GameData.TANKS[i - 1].mul))


func test_medidas_do_personagem_sao_referencia_unica() -> void:
	assert_eq(GameData.PLAYER_H, 1.3)
	assert_eq(GameData.PLAYER_R, 0.35)


func test_nomes_validos() -> void:
	for n in ["Ana", "João_2", "Lu-Ma", "Bia.S", "12"]:
		assert_true(Save.valid_name(n), "deveria aceitar %s" % n)


func test_nomes_invalidos() -> void:
	for n in ["A", "", "   ", "NomeMuitoLongo1", "<script>", "a/b", "x\ny"]:
		assert_false(Save.valid_name(n), "deveria recusar %s" % n.c_escape())
