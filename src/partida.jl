"""Evalúa las dos decisiones sobre una misma traza y devuelve acciones y pagos en orden (J1, J2)."""
function jugar_partida(juego::Parametros, traza::Traza, politica_j1, politica_j2;
                       primero::Jugador=J1)
    vista_j1 = observar(traza, J1)
    vista_j2 = observar(traza, J2)

    # El orden de ejecución puede variar. Ninguna política recibe la decisión de la otra.
    if primero == J1
        accion_j1 = politica_j1(vista_j1, juego)::Accion
        accion_j2 = politica_j2(vista_j2, juego)::Accion
    else
        accion_j2 = politica_j2(vista_j2, juego)::Accion
        accion_j1 = politica_j1(vista_j1, juego)::Accion
    end

    pagos = calcular_pagos(juego, traza.estado, accion_j1, accion_j2)
    return (acciones=(accion_j1, accion_j2), pagos=pagos)
end
