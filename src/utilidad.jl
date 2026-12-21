# Pesos relativos en el orden que devuelve mundos_compatibles.
function pesos_mundos(vista, juego)
    if vista.envios == 0
        # J1 observa a. Para J2 caben a o la pérdida del primer correo en b.
        return vista isa ObservacionJ1 ? (1.0,) : (1 - juego.p, juego.p * juego.ε)
    end
    # En el segundo mundo se entregó un mensaje más. El resto de los
    # factores se cancela al condicionar por el número de envíos propios.
    return (1.0, 1 - juego.ε)
end

const CREENCIAS_INICIALES = (1/3, 1/3, 1/3)  # D0, D1 y D2, en este orden.

"""UE usa los pesos iniciales. El aprendiz aporta los de la última partida."""
function valorar_acciones(vista::Observacion, juego::Parametros;
                          creencias=CREENCIAS_INICIALES, visitas=nothing)
    otro = vista isa ObservacionJ1 ? J2 : J1
    hipotesis = (d0, politica_epistemica(1; visitas), politica_epistemica(2; visitas))
    pesos = pesos_mundos(vista, juego)
    peso_total = sum(pesos)
    utilidad_a = 0.0
    utilidad_b = 0.0
    probabilidad_b = 0.0

    for (mundo, peso) in zip(mundos_compatibles(vista), pesos)
        if !isnothing(visitas)
            visitas[] += 1
        end
        vista_otro = observar(mundo, otro)
        for (politica, prior) in zip(hipotesis, creencias)
            probabilidad = (peso / peso_total) * prior
            accion_otro = politica(vista_otro, juego)
            if accion_otro == B
                probabilidad_b += probabilidad
            end
            # La matriz es simétrica entre roles. Colocamos nuestra acción
            # primero para leer siempre el pago propio en la primera posición.
            utilidad_a += probabilidad * calcular_pagos(juego, mundo.estado, A, accion_otro)[1]
            utilidad_b += probabilidad * calcular_pagos(juego, mundo.estado, B, accion_otro)[1]
        end
    end

    # La suma de probabilidades puede superar 1 por redondeo.
    probabilidad_b = min(probabilidad_b, 1.0)
    # En caso de empate, incluido el redondeo de un cero, se elige A.
    empate = abs(utilidad_b - utilidad_a) <= 8 * eps(juego.M)
    accion = utilidad_b > utilidad_a && !empate ? B : A
    return (; accion, utilidad_a, utilidad_b, probabilidad_b)
end

function utilidad_esperada(vista, juego)
    return valorar_acciones(vista, juego).accion
end
