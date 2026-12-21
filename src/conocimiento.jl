@enum Jugador J1 J2

abstract type Observacion end

# J1 recuerda el estado que observó antes del intercambio.
struct ObservacionJ1 <: Observacion
    estado::Estado
    envios::Int
end

# J2 solo ve el contador de su ordenador.
struct ObservacionJ2 <: Observacion
    envios::Int
end

"""Extrae de la traza únicamente la información que recibe el jugador."""
function observar(traza::Traza, jugador::Jugador)
    if jugador == J1
        return ObservacionJ1(traza.estado, traza.t1)
    end
    return ObservacionJ2(traza.t2)
end

"""Reconstruye todas las trazas que producirían la misma observación privada."""
function mundos_compatibles(vista::ObservacionJ1)
    if vista.estado == a
        return (Traza(a),)
    end

    # El envío número n de J1 es el intento 2n−1. Pudo perderse él o su respuesta.
    n = vista.envios
    return (Traza(b; perdida_en=2*n - 1), Traza(b; perdida_en=2*n))
end

function mundos_compatibles(vista::ObservacionJ2)
    n = vista.envios
    if n == 0
        # J2 no distingue el silencio en a de la pérdida del primer correo en b.
        return (Traza(a), Traza(b; perdida_en=1))
    end

    # El envío número n de J2 es el intento 2n.
    return (Traza(b; perdida_en=2*n), Traza(b; perdida_en=2*n + 1))
end

"""
Busca una cadena de mundos compatibles que refute la condición para elegir B.
Con profundidad cero basta encontrar un mundo en a. Con un nivel más,
hay que comprobar qué podría observar el otro jugador en cada mundo.
"""
function hay_contraejemplo(vista::Observacion, profundidad::Int, cadena=nothing, visitas=nothing)
    profundidad >= 0 || throw(ArgumentError("La profundidad no puede ser negativa"))
    otro = vista isa ObservacionJ1 ? J2 : J1
    for mundo in mundos_compatibles(vista)
        # Si dos ramas llegan al mismo mundo, examinarlo dos veces cuesta dos visitas.
        if !isnothing(visitas)
            visitas[] += 1
        end
        if profundidad == 0
            encontrado = mundo.estado == a
        else
            vista_otro = observar(mundo, otro)
            encontrado = hay_contraejemplo(vista_otro, profundidad - 1, cadena, visitas)
        end
        if encontrado
            # La recursión ya encontró el resto de la cadena. Este mundo va delante.
            if !isnothing(cadena)
                pushfirst!(cadena, mundo)
            end
            return true
        end
    end
    return false
end

"""Devuelve una cadena de mundos que acaba en a, o nothing si se cumple la certeza exigida."""
function contraejemplo(vista::Observacion, profundidad::Int)
    cadena = Traza[]
    return hay_contraejemplo(vista, profundidad, cadena) ? cadena : nothing
end

"""Para D1, muestra también qué observaría el otro jugador en el primer mundo."""
function contraejemplo_d1(vista::Observacion)
    cadena = contraejemplo(vista, 1)
    isnothing(cadena) && return nothing
    otro = vista isa ObservacionJ1 ? J2 : J1
    return (mundo=cadena[1], vista_otro=observar(cadena[1], otro), alternativa=cadena[2])
end
