# El simulador y los experimentos reconstruyen cada lote con la misma semilla.
const PERDIDAS = (1, 5, 10, 20, 40, 50)
const PAGOS = ((2, 3), (1, 3), (1, 5), (1, 10))
const LOTES = 30
const TAMANO = 1_000

semilla_lote(porcentaje, lote) = 100_000 + 100*porcentaje + lote

function generar_lote(juego, semilla, n)
    rng = MersenneTwister(semilla)
    return [generar_traza(rng, juego) for i in 1:n]
end
