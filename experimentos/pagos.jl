"""Comprueba si cambiar los pagos altera la decisión de alguno de los agentes."""
function comprobar_decisiones(referencia, partidas)
    comprobar_emparejamiento(referencia, partidas)
    for i in eachindex(partidas)
        if partidas[i].acciones != referencia[i].acciones
            error("Cambió la decisión al variar los pagos en la traza $(partidas[i].traza)")
        end
    end
end

"""Compara D4 con D0 dentro de un mismo canal y con los mismos pagos."""
function contraste_pagos(juego, d0_lotes, d4_lotes)
    u0 = [fila.media for fila in d0_lotes]
    u4 = [fila.media for fila in d4_lotes]
    cambio = intervalo_pareado(u0, u4)
    prevista = predecir(juego, 4; solo_b=true).media - predecir(juego, 0; solo_b=true).media
    return (d0=sum(u0)/LOTES, d4=sum(u4)/LOTES, cambio..., teoria=prevista)
end

function ejecutar_pagos(destino)
    lotes = NamedTuple[]
    contrastes = NamedTuple[]
    for porcentaje in PERDIDAS
        # Recuperamos la muestra principal una sola vez por canal.
        base = juego_del_canal(porcentaje)
        trazas, referencia = evaluar_canal(base, porcentaje, TAMANO)
        for (M, L) in PAGOS
            juego = Parametros(p=base.p, ε=base.ε, M=M, L=L)
            datos = (epsilon=juego.ε, p=juego.p, M=juego.M, L=juego.L, grupo="b")
            por_lote = Dict{String, Vector{NamedTuple}}()
            for (nombre, d, originales) in zip(POLITICAS, NIVELES, referencia)
                if juego == base
                    partidas = originales
                else
                    partidas = evaluar_pareja(juego, trazas, politica_del_nivel(d))
                    comprobar_decisiones(originales, partidas)
                end
                serie = (; datos..., politica=nombre)
                por_lote[nombre] = registrar_lotes!(lotes, serie, partidas, porcentaje, TAMANO)
            end
            resultado = contraste_pagos(juego, por_lote["D0"], por_lote["D4"])
            push!(contrastes, (; datos..., perdida_pct=porcentaje, resultado...))
        end
        println("Pérdida $porcentaje % | mismas acciones en los cuatro escenarios")
    end
    mkpath(destino)
    guardar_csv(joinpath(destino, "lotes.csv"), lotes)
    guardar_csv(joinpath(destino, "contrastes.csv"), contrastes)
end

if abspath(PROGRAM_FILE) == @__FILE__
    include("principal.jl")
    ejecutar_pagos(joinpath(@__DIR__, "..", "resultados", "pagos"))
end
