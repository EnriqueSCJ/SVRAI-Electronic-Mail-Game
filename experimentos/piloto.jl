include("../src/juego.jl")
include("../src/conocimiento.jl")
include("../src/agentes.jl")
include("../src/partida.jl")
include("comparacion.jl")

function mostrar_fila(nombre, origen, datos)
    porcentaje(x) = string(round(100*x; digits=2), "%")
    pago(x) = string(round(x; digits=4))
    println(rpad(nombre, 12), rpad(origen, 11),
            lpad(porcentaje(datos.acierto), 9), lpad(porcentaje(datos.desacuerdo), 12),
            lpad(porcentaje(datos.acuerdo_incorrecto), 17),
            lpad(pago(datos.j1), 9), lpad(pago(datos.j2), 9), lpad(pago(datos.media), 9))
end

function ejecutar_piloto(juego; n=1000, semilla=2026)
    n > 0 || throw(ArgumentError("El tamaño del lote debe ser positivo"))
    rng = MersenneTwister(semilla)
    # La posición de cada traza identifica la misma partida para las tres parejas.
    trazas = [generar_traza(rng, juego) for i in 1:n]
    parejas = [("Siempre A", siempre_a), ("D0", d0), ("D1", d1)]
    resultados = [(nombre, politica, evaluar_pareja(juego, trazas, politica))
                  for (nombre, politica) in parejas]

    println("Semilla $semilla | p = $(juego.p) | ε = $(juego.ε) | M = $(juego.M) | L = $(juego.L)")
    # Los dos primeros intentos explican todos los desacuerdos de D0 y D1.
    primer_correo = count(t -> t.t1 + t.t2 == 1, trazas)
    primera_respuesta = count(t -> t.t1 + t.t2 == 2, trazas)
    println("Pérdidas del primer correo = $primer_correo | de la primera respuesta = $primera_respuesta")
    for solo_b in (false, true)
        titulo = solo_b ? "Solo estado b" : "Todas las partidas"
        total = solo_b ? count(t -> t.estado == b, trazas) : n
        println("\n$titulo (n = $total)")
        total == 0 && continue
        println(rpad("Pareja", 12), rpad("Origen", 11), lpad("Acierto", 9), lpad("Desacuerdo", 12),
                lpad("Ac. incorrecto", 17), lpad("J1", 9), lpad("J2", 9), lpad("Media", 9))
        for (nombre, politica, partidas) in resultados
            grupo = solo_b ? filter(p -> p.traza.estado == b, partidas) : partidas
            mostrar_fila(nombre, "Simulación", resumir(grupo))
            mostrar_fila(nombre, "Teoría", predecir(juego, politica; solo_b=solo_b))
        end
    end
end

juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
ejecutar_piloto(juego)
