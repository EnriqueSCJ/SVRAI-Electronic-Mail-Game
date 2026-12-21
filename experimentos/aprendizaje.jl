# La política real solo se usa aquí para evaluar lo que aprendió el agente.
# Como J2, D0 y D1 coinciden. Como J1, coinciden D1 y D2.
function peso_conducta(creencias, jugador, nivel_companero)
    p0, p1, p2 = creencias
    if jugador == J1
        return nivel_companero == 2 ? p2 : p0 + p1
    end
    return nivel_companero == 0 ? p0 : p1 + p2
end

function medir_serie(serie, jugador, nivel, n)
    rondas = view(serie, 1:n)
    creencias = serie[n].creencias
    peso = peso_conducta(creencias, jugador, nivel)
    ue = sum(r.pago_ue for r in rondas) / n
    aprendiz = sum(r.pago for r in rondas) / n
    cambios = count(r -> r.accion != r.accion_ue, rondas)
    return (; d0=creencias[1], d1=creencias[2], d2=creencias[3], peso, ue, aprendiz, cambios)
end

function ejecutar_aprendizaje(destino)
    lotes = NamedTuple[]
    resumen = NamedTuple[]
    for porcentaje in PERDIDAS
        base = juego_del_canal(porcentaje)
        semillas = [semilla_lote(porcentaje, lote) for lote in 1:LOTES]
        muestras = [generar_lote(base, semilla, TAMANO) for semilla in semillas]
        for (M, L) in PAGOS, jugador in (J1, J2), nivel in 0:2
            juego = Parametros(p=base.p, ε=base.ε, M=M, L=L)
            companero = politica_epistemica(nivel)
            series = [jugar_serie(juego, muestra, jugador, companero) for muestra in muestras]
            # Tres cortes de las mismas series. Solo se reinicia al cambiar de lote.
            for n in (10, 100, TAMANO)
                datos = (; epsilon=juego.ε, juego.p, M, L, jugador, companero="D$nivel", n)
                filas = [medir_serie(s, jugador, nivel, n) for s in series]
                for (lote, fila) in enumerate(filas)
                    push!(lotes, (; datos..., lote, semilla=semillas[lote], fila...))
                end
                ue = [f.ue for f in filas]
                aprendiz = [f.aprendiz for f in filas]
                intervalo = intervalo_pareado(ue, aprendiz)
                peso = sum(f.peso for f in filas) / LOTES
                cambios = sum(f.cambios for f in filas)
                push!(resumen, (; datos..., peso, cambios, ue=sum(ue)/LOTES,
                                 aprendiz=sum(aprendiz)/LOTES, intervalo...))
            end
        end
    end
    mkpath(destino)
    guardar_csv(joinpath(destino, "lotes.csv"), lotes)
    guardar_csv(joinpath(destino, "comparacion.csv"), resumen)
    println("Aprendizaje con compañero fijo en ", abspath(destino))
end

if abspath(PROGRAM_FILE) == @__FILE__
    include("principal.jl")
    include("pagos.jl")
    include("../src/utilidad.jl")
    include("../src/aprendizaje.jl")
    ejecutar_aprendizaje(joinpath(@__DIR__, "..", "resultados", "aprendizaje"))
end
