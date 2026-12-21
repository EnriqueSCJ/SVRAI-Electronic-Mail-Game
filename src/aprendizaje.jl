"""Un aprendiz por serie, siempre en el mismo rol y con el mismo compañero."""
mutable struct Aprendiz
    creencias::NTuple{3,Float64}
end

Aprendiz() = Aprendiz(CREENCIAS_INICIALES)

function (agente::Aprendiz)(vista, juego)
    return valorar_acciones(vista, juego; creencias=agente.creencias).accion
end

"""Probabilidad de cobrar este pago si el compañero siguiera la regla indicada."""
function probabilidad_pago(vista, juego, accion, pago, politica)
    otro = vista isa ObservacionJ1 ? J2 : J1
    pesos = pesos_mundos(vista, juego)
    favorable = 0.0
    for (mundo, peso) in zip(mundos_compatibles(vista), pesos)
        respuesta = politica(observar(mundo, otro), juego)
        # Por simetría podemos colocar nuestra acción en la primera posición.
        previsto = calcular_pagos(juego, mundo.estado, accion, respuesta)[1]
        if previsto == pago
            favorable += peso
        end
    end
    return favorable / sum(pesos)
end

"""Actualiza las creencias al terminar la partida, usando solo el pago propio."""
function aprender!(agente::Aprendiz, vista, juego, accion, pago)
    verosimilitudes = map((d0, d1, politica_epistemica(2))) do politica
        probabilidad_pago(vista, juego, accion, pago, politica)
    end
    pesos = agente.creencias .* verosimilitudes
    total = sum(pesos)
    total > 0 || throw(ArgumentError("Pago incompatible con las hipótesis del agente"))
    # Si todas las reglas explican igual el pago, se conservan los pesos exactos.
    if !allequal(verosimilitudes)
        agente.creencias = pesos ./ total
    end
    return agente.creencias
end

"""Compara al aprendiz y a UE en las mismas partidas contra un compañero fijo."""
function jugar_serie(juego, trazas, jugador::Jugador, companero)
    agente = Aprendiz()
    rol = jugador == J1 ? 1 : 2
    return map(trazas) do traza
        if jugador == J1
            partida = jugar_partida(juego, traza, agente, companero)
            referencia = jugar_partida(juego, traza, utilidad_esperada, companero)
        else
            partida = jugar_partida(juego, traza, companero, agente)
            referencia = jugar_partida(juego, traza, companero, utilidad_esperada)
        end
        vista = observar(traza, jugador)
        accion = partida.acciones[rol]
        pago = partida.pagos[rol]
        aprender!(agente, vista, juego, accion, pago)

        # El resultado de UE se guarda solo para la comparación posterior.
        (; vista.envios, accion, pago, agente.creencias,
           accion_ue=referencia.acciones[rol], pago_ue=referencia.pagos[rol])
    end
end
