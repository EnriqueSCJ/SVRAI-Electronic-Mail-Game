include("../src/juego.jl")
include("../src/conocimiento.jl")
include("../src/agentes.jl")
include("../src/partida.jl")
include("comparacion.jl")
include("medidas.jl")
include("muestras.jl")

const NIVELES = (nothing, 0, 1, 2, 3, 4)  # Siempre A no tiene profundidad.
const POLITICAS = map(d -> isnothing(d) ? "Siempre_A" : "D$d", NIVELES)
const PASOS = (("D0", "D1"), ("D1", "D2"), ("D2", "D3"), ("D3", "D4"))

# R08, R09 y R10 comparten los pagos y la probabilidad del estado b.
juego_del_canal(porcentaje) = Parametros(p=0.4, ε=porcentaje/100, M=1, L=3)
politica_del_nivel(d; visitas=nothing) = isnothing(d) ? siempre_a : politica_epistemica(d; visitas)

rango_lote(lote, tamano) = ((lote - 1)*tamano + 1):(lote*tamano)

function contar_piloto(juego, porcentaje)
    semilla = 100*porcentaje
    trazas = generar_lote(juego, semilla, 1000)
    intentos = [t.t1 + t.t2 for t in trazas]
    return (epsilon=juego.ε, semilla=semilla, n=length(trazas), n_b=count(>(0), intentos),
            n1=count(==(1), intentos), n2=count(==(2), intentos), n3=count(==(3), intentos),
            n4=count(==(4), intentos), n5=count(==(5), intentos))
end

function generar_trazas_canal(juego, porcentaje, tamano)
    trazas = Traza[]
    for lote in 1:LOTES
        semilla = semilla_lote(porcentaje, lote)
        append!(trazas, generar_lote(juego, semilla, tamano))
    end
    return trazas
end

function evaluar_canal(juego, porcentaje, tamano)
    trazas = generar_trazas_canal(juego, porcentaje, tamano)
    # La misma posición corresponde a la misma traza para todas las políticas.
    resultados = [evaluar_pareja(juego, trazas, politica_del_nivel(d)) for d in NIVELES]
    return trazas, resultados
end

function seleccionar_grupo(partidas, grupo)
    if grupo == "global"
        return partidas
    elseif grupo == "b"
        return filter(p -> p.traza.estado == b, partidas)
    end
    throw(ArgumentError("El grupo debe ser global o b"))
end

function resumir_lotes(partidas, grupo, tamano)
    resumenes = NamedTuple[]
    for lote in 1:LOTES
        # Primero recuperamos el lote original. Filtrar antes mezclaría las semillas.
        original = view(partidas, rango_lote(lote, tamano))
        muestra = seleccionar_grupo(original, grupo)
        push!(resumenes, (n=length(muestra), medidas=resumir(muestra)))
    end
    return resumenes
end

"""Guarda los lotes con su semilla y devuelve las medidas en ese mismo orden."""
function registrar_lotes!(filas, datos, partidas, porcentaje, tamano)
    lotes = resumir_lotes(partidas, datos.grupo, tamano)
    for (lote, fila) in enumerate(lotes)
        semilla = semilla_lote(porcentaje, lote)
        push!(filas, (; datos..., lote, semilla, n=fila.n, fila.medidas...))
    end
    return [fila.medidas for fila in lotes]
end

function registrar_contrastes!(filas, parametros, por_lote)
    contrastes = (("D0", "D4"), ("Siempre_A", "D0"), ("Siempre_A", "D4"), PASOS...)
    for (desde, hasta) in contrastes
        for metrica in keys(first(por_lote[desde]))
            antes = [fila[metrica] for fila in por_lote[desde]]
            despues = [fila[metrica] for fila in por_lote[hasta]]
            ic = intervalo_pareado(antes, despues)
            push!(filas, (; parametros..., desde, hasta, metrica, lotes=LOTES, ic...))
        end
    end
end

function analizar_grupo!(tablas, juego, porcentaje, resultados, grupo, tamano)
    parametros = (epsilon=juego.ε, p=juego.p, M=juego.M, L=juego.L, grupo=grupo)
    por_lote = Dict{String, Vector{NamedTuple}}()
    por_partida = Dict(nombre => seleccionar_grupo(partidas, grupo)
                       for (nombre, partidas) in zip(POLITICAS, resultados))
    for (nombre, d, partidas) in zip(POLITICAS, NIVELES, resultados)
        datos = (; parametros..., politica=nombre)
        muestra = por_partida[nombre]
        push!(tablas.resumen, (; datos..., n=length(muestra), resumir(muestra)...))
        por_lote[nombre] = registrar_lotes!(tablas.lotes, datos, partidas, porcentaje, tamano)
        if grupo == "b" && !isnothing(d)
            push!(tablas.curvas, estimar_curvas(porcentaje, d, por_lote[nombre]))
        end
    end
    registrar_contrastes!(tablas.contrastes, parametros, por_lote)

    # Para saber quién cambió de acción hacen falta las partidas, no solo las medias.
    for (desde, hasta) in PASOS
        paso = (; parametros..., desde, hasta)
        antes, despues = por_partida[desde], por_partida[hasta]
        push!(tablas.parejas, (; paso..., cambios_pareja(antes, despues)...))
        for rol in 1:2
            push!(tablas.agentes, (; paso..., cambios_agente(antes, despues, rol)...))
        end
    end
end

# Las columnas contienen solo números o etiquetas sin comas. Un campo vacío indica ausencia de casos.
function guardar_csv(ruta, filas)
    open(ruta, "w") do archivo
        println(archivo, join(keys(first(filas)), ","))
        for fila in filas
            println(archivo, join((coalesce(valor, "") for valor in fila), ","))
        end
    end
end

function guardar_partidas(ruta, trazas, resultados, tamano)
    open(ruta, "w") do archivo
        println(archivo, "lote,partida,estado,t1,t2,", join(POLITICAS, ","))
        for (i, t) in enumerate(trazas)
            lote, indice = divrem(i-1, tamano)
            print(archivo, lote+1, ",", indice+1, ",", t.estado, ",", t.t1, ",", t.t2)
            for partidas in resultados
                j1, j2 = partidas[i].acciones
                print(archivo, ",", j1, j2)
            end
            println(archivo)
        end
    end
end

function simular_experimento(tamano; destino_detalle=nothing)
    tablas = (pilotos=NamedTuple[], lotes=NamedTuple[], resumen=NamedTuple[],
              contrastes=NamedTuple[], agentes=NamedTuple[], parejas=NamedTuple[], curvas=NamedTuple[])
    for porcentaje in PERDIDAS
        juego = juego_del_canal(porcentaje)
        push!(tablas.pilotos, contar_piloto(juego, porcentaje))
        trazas, resultados = evaluar_canal(juego, porcentaje, tamano)
        for grupo in ("global", "b")
            analizar_grupo!(tablas, juego, porcentaje, resultados, grupo, tamano)
        end
        if !isnothing(destino_detalle)
            ruta = joinpath(destino_detalle, "partidas_$(porcentaje).csv")
            guardar_partidas(ruta, trazas, resultados, tamano)
        end
        println("Pérdida $porcentaje % | $(length(trazas)) partidas | $(count(t -> t.estado == b, trazas)) en b")
    end
    return tablas
end

function ejecutar_principal(destino; detalle=false)
    mkpath(destino)
    tablas = simular_experimento(TAMANO; destino_detalle=detalle ? destino : nothing)
    for (nombre, filas) in pairs(tablas)
        guardar_csv(joinpath(destino, "$nombre.csv"), filas)
    end
    decimal(x) = replace(string(round(x; digits=4)), "." => ",")
    println("\nCambio de utilidad por jugador en b al pasar de D0 a D4")
    for f in tablas.contrastes
        if f.grupo == "b" && f.desde == "D0" && f.hasta == "D4" && f.metrica == :media
            println("Pérdida $(round(Int, 100*f.epsilon)) % | Δ = $(decimal(f.delta))",
                    " | IC 95 % [$(decimal(f.inferior)) a $(decimal(f.superior))]")
        end
    end
    println("Resultados en ", abspath(destino))
    return tablas
end

if abspath(PROGRAM_FILE) == @__FILE__
    ejecutar_principal(joinpath(@__DIR__, "..", "resultados", "r08"); detalle="--detalle" in ARGS)
end
