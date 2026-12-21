"""Compara las dos asignaciones de D0 y D2 cuando se pierde el tercer envío."""
function ejemplo_intercambio()
    juego = juego_del_canal(10)
    traza = Traza(b; perdida_en=3)
    d2 = politica_epistemica(2)

    antes = jugar_partida(juego, traza, d0, d2)
    despues = jugar_partida(juego, traza, d2, d0)
    println("Se pierde el tercer envío. J1 ha enviado dos mensajes y J2 uno.")
    println("J1 = D0, J2 = D2  |  acciones $(antes.acciones)  |  pagos $(antes.pagos)")
    println("J1 = D2, J2 = D0  |  acciones $(despues.acciones)  |  pagos $(despues.pagos)")
end

"""Compara los mismos dos agentes antes y después del intercambio, lote a lote."""
function efecto_intercambio(antes, despues)
    # El pago de cada agente cambia de columna al intercambiar los roles.
    pago_menor_profundidad = intervalo_pareado([p.j1 for p in antes], [p.j2 for p in despues])
    pago_mayor_profundidad = intervalo_pareado([p.j2 for p in antes], [p.j1 for p in despues])

    acierto = intervalo_pareado([p.acierto for p in antes], [p.acierto for p in despues])
    desacuerdo = intervalo_pareado([p.desacuerdo for p in antes], [p.desacuerdo for p in despues])
    media = intervalo_pareado([p.media for p in antes], [p.media for p in despues])
    return (; pago_menor_profundidad, pago_mayor_profundidad, acierto, desacuerdo, media)
end

function cruzar_politicas(juego, trazas)
    partidas = Dict()
    for nivel_j1 in 0:2
        for nivel_j2 in 0:2
            agente_j1 = politica_epistemica(nivel_j1)
            agente_j2 = politica_epistemica(nivel_j2)
            pareja = (nivel_j1, nivel_j2)
            partidas[pareja] = evaluar_pareja(juego, trazas, agente_j1, agente_j2)
        end
    end
    return partidas
end

function resumir_cruces!(tablas, porcentaje, partidas, grupo)
    por_lote = Dict()
    for nivel_j1 in 0:2, nivel_j2 in 0:2
        pareja = (nivel_j1, nivel_j2)
        datos = (epsilon=porcentaje/100, grupo=grupo, politica_j1="D$nivel_j1", politica_j2="D$nivel_j2")
        muestra = seleccionar_grupo(partidas[pareja], grupo)
        resumen = resumir(muestra)
        push!(tablas.parejas, (; datos..., n=length(muestra), resumen...))

        por_lote[pareja] = registrar_lotes!(tablas.lotes, datos, partidas[pareja], porcentaje, TAMANO)
    end

    # El signo del contraste corresponde a colocar al agente de mayor profundidad en J1.
    for (menor, mayor) in ((0, 1), (0, 2), (1, 2))
        antes = por_lote[(menor, mayor)]
        despues = por_lote[(mayor, menor)]
        cambios = efecto_intercambio(antes, despues)
        for (medida, intervalo) in pairs(cambios)
            push!(tablas.intercambios, (; epsilon=porcentaje/100, grupo,
                  j1_antes="D$menor", j2_antes="D$mayor", medida, intervalo...))
        end
    end
end

function ejecutar_mixtas(destino)
    ejemplo_intercambio()
    tablas = (parejas=NamedTuple[], lotes=NamedTuple[], intercambios=NamedTuple[])
    for porcentaje in PERDIDAS
        juego = juego_del_canal(porcentaje)
        trazas = generar_trazas_canal(juego, porcentaje, TAMANO)
        partidas = cruzar_politicas(juego, trazas)
        resumir_cruces!(tablas, porcentaje, partidas, "global")
        resumir_cruces!(tablas, porcentaje, partidas, "b")
    end
    mkpath(destino)
    guardar_csv(joinpath(destino, "parejas.csv"), tablas.parejas)
    guardar_csv(joinpath(destino, "lotes.csv"), tablas.lotes)
    guardar_csv(joinpath(destino, "intercambios.csv"), tablas.intercambios)
    println("Resultados de los nueve cruces en ", abspath(destino))
end

if abspath(PROGRAM_FILE) == @__FILE__
    include("principal.jl")
    ejecutar_mixtas(joinpath(@__DIR__, "..", "resultados", "r10"))
end
