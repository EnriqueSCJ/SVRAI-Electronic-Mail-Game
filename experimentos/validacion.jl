include("principal.jl")

include("coste.jl")

# Solo el evaluador conoce el total de intentos. El agente decide con su vista privada.
function acciones_previstas(t, d)
    n = t.t1 + t.t2
    if isnothing(d) || n <= d   # Siempre A, silencio o muy pocas entregas
        return (A, A)
    elseif n == d + 1
        return iseven(d) ? (B, A) : (A, B)
    end
    return (B, B)
end

function comparar(teoria, valores)
    ic = estimar_media(valores)
    inferior, superior = ic.media - ic.margen, ic.media + ic.margen
    return (; teoria, observado=ic.media, diferencia=ic.media - teoria, inferior, superior,
            variable=!allequal(valores), cubre=inferior <= teoria <= superior)
end

function comprobar_acciones(trazas, partidas, d)
    for i in eachindex(trazas, partidas)
        previstas = acciones_previstas(trazas[i], d)
        observadas = partidas[i].acciones
        if observadas != previstas
            error("Profundidad $d, traza $i: se esperaba $previstas y se obtuvo $observadas")
        end
    end
end

"""Comprueba las decisiones una a una y las seis métricas por lotes de R08."""
function validar_canal!(filas, juego, trazas, resultados)
    length(POLITICAS) == length(NIVELES) == length(resultados) || error("Faltan políticas por validar")
    for (nombre, d, partidas) in zip(POLITICAS, NIVELES, resultados)
        comprobar_acciones(trazas, partidas, d)
        politica = isnothing(d) ? siempre_a : d
        for grupo in ("global", "b")
            teoria = predecir(juego, politica; solo_b=grupo == "b")
            lotes = resumir_lotes(partidas, grupo, TAMANO)
            for metrica in keys(teoria)
                valores = [fila.medidas[metrica] for fila in lotes]
                contraste = comparar(teoria[metrica], valores)
                push!(filas, (; epsilon=juego.ε, grupo, politica=nombre, metrica, contraste...))
            end
        end
    end
end

"""En b el canal pierde el último intento. La media teórica de intentos es 1/ε."""
function controlar_canal(juego, trazas)
    medias = map(1:LOTES) do lote
        muestra = view(trazas, rango_lote(lote, TAMANO))
        sum(t.t1 + t.t2 for t in muestra) / count(t -> t.estado == b, muestra)
    end
    return (; epsilon=juego.ε, n=length(trazas), n_b=count(t -> t.estado == b, trazas),
            comparar(1/juego.ε, medias)...)
end

"""Reconstruye D0 menos Siempre A en b a partir de las pérdidas del primer mensaje."""
function revisar_empate(serie, tamano, base_semilla)
    juego = juego_del_canal(40)
    n_b = primeras = 0
    diferencias = Float64[]
    for lote in 1:LOTES
        trazas = generar_lote(juego, base_semilla + lote, tamano)
        casos = filter(t -> t.estado == b, trazas)
        perdidos = count(t -> t.t2 == 0, casos)
        n_b += length(casos)
        primeras += perdidos
        pago_d0 = resumir(evaluar_pareja(juego, casos, d0)).media
        pago_a = resumir(evaluar_pareja(juego, casos, siempre_a)).media
        # Si llega el correo ambos cobran M. Si se pierde, solo J1 paga L.
        frecuencia = perdidos / length(casos)
        estimado = (1 - frecuencia)*juego.M - frecuencia*juego.L/2
        isapprox(pago_d0 - pago_a, estimado; atol=1e-14) || error("Revisar el lote $lote de $serie")
        push!(diferencias, pago_d0 - pago_a)
    end
    return (; serie, tamano, semilla_inicial=base_semilla+1, lotes=LOTES, n_b, primeras,
            esperadas=juego.ε*n_b, fraccion=primeras/n_b, comparar(0.0, diferencias)...)
end

function ejecutar_validacion(destino)
    validacion, canal = NamedTuple[], NamedTuple[]
    coste, tiempos = NamedTuple[], NamedTuple[]
    for porcentaje in PERDIDAS
        juego = juego_del_canal(porcentaje)
        trazas, resultados = evaluar_canal(juego, porcentaje, TAMANO)
        validar_canal!(validacion, juego, trazas, resultados)
        push!(canal, controlar_canal(juego, trazas))
        println("Pérdida $porcentaje % | $(length(trazas) * length(resultados)) pares de acciones verificados")
        if porcentaje in (10, 40)
            medir_coste!(coste, tiempos, juego, filter(t -> t.estado == b, trazas))
        end
    end

    base = semilla_lote(40, 0)
    empate = [revisar_empate("principal", TAMANO, base),
              revisar_empate("ampliada", 10_000, base),
              revisar_empate("replica", TAMANO, 900_000)]
    mkpath(destino)
    for (nombre, tabla) in pairs((; validacion, canal, empate, coste, tiempos))
        guardar_csv(joinpath(destino, "$nombre.csv"), tabla)
    end
    registrar_equipo(joinpath(destino, "equipo.txt"))
    variables = filter(f -> f.variable, validacion)
    println("Predicción dentro del IC del 95 % en $(count(f -> f.cubre, variables)) de ",
            "$(length(variables)) comparaciones con variación entre lotes.")
    println("Resultados en ", abspath(destino))
end

if abspath(PROGRAM_FILE) == @__FILE__
    ejecutar_validacion(joinpath(@__DIR__, "..", "resultados", "r09"))
end
