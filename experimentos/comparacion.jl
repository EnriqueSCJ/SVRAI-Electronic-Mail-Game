"""Juega las trazas en orden. Si solo se indica una política, ambos agentes la usan."""
function evaluar_pareja(juego, trazas, politica_j1, politica_j2=politica_j1)
    return map(trazas) do traza
        resultado = jugar_partida(juego, traza, politica_j1, politica_j2)
        # La traza permite comprobar después que se compara la misma partida.
        (; traza, acciones=resultado.acciones, pagos=resultado.pagos)
    end
end

"""Calcula las tasas y los pagos medios sobre las partidas recibidas."""
function resumir(partidas)
    n = length(partidas)
    n > 0 || throw(ArgumentError("Se necesita al menos una partida"))
    aciertos = 0
    desacuerdos = 0
    incorrectos = 0
    suma_j1 = 0.0
    suma_j2 = 0.0

    for partida in partidas
        accion_j1, accion_j2 = partida.acciones
        correcta = partida.traza.estado == a ? A : B
        if accion_j1 != accion_j2
            desacuerdos += 1
        elseif accion_j1 == correcta
            aciertos += 1
        else
            incorrectos += 1
        end
        suma_j1 += partida.pagos[1]
        suma_j2 += partida.pagos[2]
    end

    return (acierto=aciertos/n, desacuerdo=desacuerdos/n, acuerdo_incorrecto=incorrectos/n,
            j1=suma_j1/n, j2=suma_j2/n, media=(suma_j1 + suma_j2)/(2*n))
end

"""Tasas y pagos esperados para Siempre A o una pareja homogénea de profundidad d."""
function predecir(juego, politica; solo_b=false)
    # En a, todas las parejas aciertan. Al condicionar a b, asignamos todo el peso a b.
    peso_b = solo_b ? 1.0 : juego.p
    q = 1 - juego.ε

    if politica == siempre_a
        acierto = 1 - peso_b
        pierde_j1 = 0.0
        pierde_j2 = 0.0
        incorrecto = peso_b
    else
        # El piloto pasa las funciones d0 y d1. El experimento general pasa el entero d.
        if politica == d0
            d = 0
        elseif politica == d1
            d = 1
        else
            d = politica
        end
        d isa Int && d >= 0 || throw(ArgumentError("Se requiere Siempre A o una profundidad válida"))
        # Se necesitan d+1 entregas. Si solo llegan d mensajes, pierde quien envía el siguiente.
        acierto = (1 - peso_b) + peso_b*q^(d+1)
        desacuerdo = peso_b*q^d*juego.ε
        pierde_j1 = iseven(d) ? desacuerdo : 0.0
        pierde_j2 = isodd(d) ? desacuerdo : 0.0
        incorrecto = peso_b*(1 - q^d)
    end

    j1 = acierto*juego.M - pierde_j1*juego.L
    j2 = acierto*juego.M - pierde_j2*juego.L
    return (acierto=acierto, desacuerdo=pierde_j1 + pierde_j2, acuerdo_incorrecto=incorrecto,
            j1=j1, j2=j2, media=(j1 + j2)/2)
end
