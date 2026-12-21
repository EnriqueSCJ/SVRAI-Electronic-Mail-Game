# Una tanda recorre varias veces las mismas observaciones para amortizar el uso del reloj.
const TANDAS = 30
const PASADAS = 10

"""Trabajo esperado en b para una decisión, dando el mismo peso a los dos roles."""
function predecir_visitas(juego, d)
    (isnothing(d) || d == 0) && return 0.0
    tasas = predecir(juego, d; solo_b=true)
    # En BB eligen B los dos. En un desacuerdo la elige exactamente uno.
    prob_b = tasas.acierto + tasas.desacuerdo/2
    # La primera rama basta para justificar A. Para elegir B se recorren todas.
    visitas_a = d + 1
    visitas_b = 2^(d + 2) - 2  # 2 + 4 + ... + 2^(d+1)
    return (1 - prob_b)*visitas_a + prob_b*visitas_b
end

"""Cuenta las visitas por acción en una pasada separada de las mediciones de tiempo."""
function contar_visitas(juego, vistas, d)
    # Las ramas de la búsqueda comparten un contador por decisión.
    visitas = Ref(0)
    politica = politica_del_nivel(d; visitas)
    elige_B = visitas_a = visitas_b = 0
    for (v1, v2) in vistas
        for vista in (v1, v2)
            visitas[] = 0
            if politica(vista, juego) == B
                elige_B += 1
                visitas_b += visitas[]
            else
                visitas_a += visitas[]
            end
        end
    end
    n = 2 * length(vistas)
    return (; decisiones=n, elige_B, visitas=(visitas_a + visitas_b)/n,
            visitas_A=n == elige_B ? missing : visitas_a/(n - elige_B),
            visitas_B=elige_B == 0 ? missing : visitas_b/elige_B)
end

# El vector ya está reservado. Con @noinline cada pasada conserva su propia llamada.
@noinline function decidir_lote!(acciones, politica, vistas, juego)
    for i in eachindex(acciones, vistas)
        v1, v2 = vistas[i]
        acciones[i] = (politica(v1, juego), politica(v2, juego))
    end
end

# Julia prepara una versión para cada tipo de política durante el calentamiento.
function cronometrar!(acciones, politica::P, vistas, juego) where P
    inicio = time_ns()
    for _ in 1:PASADAS
        decidir_lote!(acciones, politica, vistas, juego)
    end
    tiempo_total = time_ns() - inicio
    decisiones_por_pasada = 2 * length(vistas)  # Una por jugador y partida.
    return tiempo_total / (PASADAS * decisiones_por_pasada)
end

function medir_coste!(coste, tiempos, juego, trazas)
    vistas = [(observar(t, J1), observar(t, J2)) for t in trazas]
    acciones = Vector{Tuple{Accion,Accion}}(undef, length(vistas))
    politicas = map(politica_del_nivel, NIVELES)
    muestras = [Float64[] for _ in politicas]
    # Calentar todas las funciones antes de iniciar las tandas que se guardan.
    for politica in politicas
        cronometrar!(acciones, politica, vistas, juego)
    end

    for tanda in 1:TANDAS
        # La rotación reparte por igual las posiciones de cada política entre las tandas.
        for posicion in eachindex(politicas)
            i = mod1(posicion + tanda - 1, length(politicas))
            ns = cronometrar!(acciones, politicas[i], vistas, juego)
            # La comprobación de la salida queda fuera del cronómetro.
            all(acciones[k] == acciones_previstas(trazas[k], NIVELES[i]) for k in eachindex(trazas)) ||
                error("Decisiones inesperadas al cronometrar $(POLITICAS[i])")
            push!(muestras[i], ns)
            push!(tiempos, (; epsilon=juego.ε, politica=POLITICAS[i], tanda, posicion, ns))
        end
    end

    for i in eachindex(politicas)
        trabajo = contar_visitas(juego, vistas, NIVELES[i])
        ns = sort(muestras[i])
        # Con 30 tandas la mediana de cada mitad está en las posiciones 8 y 23.
        previstas = predecir_visitas(juego, NIVELES[i])
        push!(coste, (; epsilon=juego.ε, politica=POLITICAS[i], d=something(NIVELES[i], missing),
                      trabajo..., previstas, mediana_ns=(ns[15]+ns[16])/2, q1_ns=ns[8], q3_ns=ns[23]))
    end
end

function registrar_equipo(ruta)
    open(ruta, "w") do archivo
        println(archivo, "Julia $VERSION, $(Threads.nthreads()) hilo(s) de cálculo")
        println(archivo, "$(Sys.KERNEL) $(Sys.ARCH), ", strip(Sys.cpu_info()[1].model))
        println(archivo, "$(Sys.CPU_THREADS) procesadores lógicos, ",
                round(Sys.total_memory() / 2^30; digits=1), " GiB de RAM")
        println(archivo, "$TANDAS tandas de $PASADAS pasadas por política y canal tras el calentamiento.")
        println(archivo, "Ambos roles en b. Lotes 1 a $LOTES de R08, $TAMANO partidas por lote antes de filtrar.")
    end
end
