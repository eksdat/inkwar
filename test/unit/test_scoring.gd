extends GutTest
## Regras de MVP, Mérito e experiência (scripts/scoring.gd).


func _row(pid: int, paint: float, spl: int, ast: int, def: int, rec: float) -> Dictionary:
	var st := {"paint": paint, "spl": spl, "ast": ast, "def": def, "rec": rec}
	return {"pid": pid, "paint": paint, "mvp": Scoring.mvp_score(st), "mer": Scoring.merit_score(st)}


func test_mvp_score_soma_pintura_respingos_e_assistencias() -> void:
	var st := {"paint": 500.0, "spl": 3, "ast": 2, "def": 0, "rec": 0.0}
	assert_eq(Scoring.mvp_score(st), 500.0 + 120.0 * 3 + 60.0 * 2)


func test_merito_soma_assistencias_defesas_e_area_retomada() -> void:
	var st := {"paint": 0.0, "spl": 0, "ast": 2, "def": 1, "rec": 100.0}
	assert_almost_eq(Scoring.merit_score(st), 90.0 * 2 + 120.0 + 0.6 * 100.0, 0.001)


func test_mvp_e_quem_tem_maior_pontuacao() -> void:
	var rows := [_row(1, 300, 1, 0, 0, 0), _row(2, 900, 2, 1, 0, 0), _row(3, 100, 0, 0, 0, 0)]
	assert_eq(Scoring.pick_awards(rows).mvp, 2)


func test_merito_nunca_e_o_mvp() -> void:
	# O jogador 2 lidera MVP e Mérito; o Mérito tem de ir para o segundo melhor em ajuda.
	var rows := [_row(1, 100, 0, 1, 0, 0), _row(2, 900, 3, 4, 2, 50), _row(3, 50, 0, 0, 1, 0)]
	var aw := Scoring.pick_awards(rows)
	assert_eq(aw.mvp, 2)
	assert_ne(aw.mer, 2)
	assert_eq(aw.mer, 3)


func test_empate_no_mvp_decide_por_pintura() -> void:
	var a := {"pid": 5, "paint": 400.0, "mvp": 1000.0, "mer": 0.0}
	var b := {"pid": 6, "paint": 700.0, "mvp": 1000.0, "mer": 0.0}
	assert_eq(Scoring.pick_awards([a, b]).mvp, 6)


func test_empate_total_decide_pelo_menor_id_em_qualquer_ordem() -> void:
	var a := {"pid": 9, "paint": 400.0, "mvp": 1000.0, "mer": 10.0}
	var b := {"pid": 4, "paint": 400.0, "mvp": 1000.0, "mer": 10.0}
	assert_eq(Scoring.pick_awards([a, b]).mvp, 4)
	assert_eq(Scoring.pick_awards([b, a]).mvp, 4)


func test_um_jogador_so_nao_tem_merito() -> void:
	var aw := Scoring.pick_awards([_row(1, 300, 1, 0, 0, 0)])
	assert_eq(aw.mvp, 1)
	assert_eq(aw.mer, -1)


func test_sem_jogadores_nao_ha_premios() -> void:
	var aw := Scoring.pick_awards([])
	assert_eq(aw.mvp, -1)
	assert_eq(aw.mer, -1)


func test_xp_basico_primeiro_lugar() -> void:
	var parts := Scoring.xp_breakdown(600.0, 0, false, false)
	assert_eq(Scoring.xp_total(parts), 80 + 50 + 90)


func test_xp_da_pintura_tem_teto() -> void:
	var parts := Scoring.xp_breakdown(99999.0, 2, false, false)
	assert_eq(Scoring.xp_total(parts), 80 + 150 + 20)


func test_xp_inclui_mvp_e_merito() -> void:
	var sem := Scoring.xp_total(Scoring.xp_breakdown(120.0, 1, false, false))
	var com := Scoring.xp_total(Scoring.xp_breakdown(120.0, 1, true, true))
	assert_eq(com - sem, 100)
