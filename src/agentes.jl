# Las políticas de este archivo se basan en la certeza sobre el estado.
# Con la misma observación, cambiar la probabilidad de pérdida no cambia la acción.
function siempre_a(vista::Observacion, juego::Parametros)
    return A
end

"""D0. Un envío propio basta para saber que el estado es b."""
function d0(vista::Observacion, juego::Parametros)
    return vista.envios > 0 ? B : A
end

"""D1. Elegir B solo si en todos mis mundos posibles el otro sabe que ocurre b."""
function d1(vista::Observacion, juego::Parametros)
    return hay_contraejemplo(vista, 1) ? A : B
end

"""Crea una política que exige d atribuciones de conocimiento además de la certeza propia."""
function politica_epistemica(d::Int; visitas=nothing)
    d >= 0 || throw(ArgumentError("La profundidad no puede ser negativa"))
    # D0 usa solo el contador propio, sin reconstruir la perspectiva del otro.
    d == 0 && return d0

    function decidir(vista::Observacion, juego::Parametros)
        return hay_contraejemplo(vista, d, nothing, visitas) ? A : B
    end
    return decidir
end
