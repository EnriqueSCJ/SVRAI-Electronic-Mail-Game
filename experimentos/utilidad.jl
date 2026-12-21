"""Compara D2 con UE cambiando solo al jugador indicado, traza a traza."""
function comparar_con_d2(juego, trazas, jugador, companero)
    d2 = politica_epistemica(2)
    if jugador == J1
        antes = evaluar_pareja(juego, trazas, d2, companero)
        despues = evaluar_pareja(juego, trazas, utilidad_esperada, companero)
        rol = 1
    else
        antes = evaluar_pareja(juego, trazas, companero, d2)
        despues = evaluar_pareja(juego, trazas, companero, utilidad_esperada)
        rol = 2
    end
    cambios = cambios_agente(antes, despues, rol)
    cambios.solo_otro == cambios.ambos == 0 || error("Cambió la acción del compañero")
    pago_d2 = sum(p.pagos[rol] for p in antes) / length(antes)
    pago_ue = sum(p.pagos[rol] for p in despues) / length(despues)
    pareja = resumir(despues).media - resumir(antes).media
    return (; pago_d2, pago_ue, pareja, cambios.de_A_a_B, cambios.de_B_a_A)
end

"""Promedia los compañeros dentro de cada lote antes de calcular el intervalo."""
function resumen_utilidad(lotes)
    con_d2 = Float64[]
    con_ue = Float64[]
    pareja = Float64[]
    for lote in 1:LOTES
        filas = filter(f -> f.lote == lote, lotes)
        push!(con_d2, sum(f.pago_d2 for f in filas) / length(filas))
        push!(con_ue, sum(f.pago_ue for f in filas) / length(filas))
        push!(pareja, sum(f.pareja for f in filas) / length(filas))
    end
    cambio = intervalo_pareado(con_d2, con_ue)
    return (d2=sum(con_d2)/LOTES, ue=sum(con_ue)/LOTES, cambio..., delta_pareja=sum(pareja)/LOTES)
end

function ejecutar_utilidad(destino)
    lotes = NamedTuple[]
    comparacion = NamedTuple[]
    for porcentaje in PERDIDAS
        base = juego_del_canal(porcentaje)
        # Se conserva la división original en lotes al seleccionar el estado b.
        muestras = map(1:LOTES) do lote
            trazas = generar_lote(base, semilla_lote(porcentaje, lote), TAMANO)
            filter(t -> t.estado == b, trazas)
        end
        for (M, L) in PAGOS, jugador in (J1, J2)
            juego = Parametros(p=base.p, ε=base.ε, M=M, L=L)
            datos = (epsilon=juego.ε, p=juego.p, M=M, L=L, grupo="b", jugador=jugador)
            serie = NamedTuple[]
            for d in 0:2
                companero = politica_epistemica(d)
                for (lote, muestra) in enumerate(muestras)
                    medidas = comparar_con_d2(juego, muestra, jugador, companero)
                    semilla = semilla_lote(porcentaje, lote)
                    push!(serie, (; datos..., companero="D$d", lote, semilla, n=length(muestra), medidas...))
                end
                filas = filter(f -> f.companero == "D$d", serie)
                push!(comparacion, (; datos..., companero="D$d", resumen_utilidad(filas)...))
            end
            append!(lotes, serie)
            push!(comparacion, (; datos..., companero="equiprobable", resumen_utilidad(serie)...))
        end
    end
    mkpath(destino)
    guardar_csv(joinpath(destino, "lotes.csv"), lotes)
    guardar_csv(joinpath(destino, "comparacion.csv"), comparacion)
    println("Comparación de UE y D2 en ", abspath(destino))
end

if abspath(PROGRAM_FILE) == @__FILE__
    include("principal.jl")
    include("pagos.jl")
    include("../src/utilidad.jl")
    ejecutar_utilidad(joinpath(@__DIR__, "..", "resultados", "utilidad"))
end
