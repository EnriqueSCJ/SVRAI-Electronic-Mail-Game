using Random

# Las minúsculas son estados y las mayúsculas son acciones
@enum Estado a b
@enum Accion A B

struct Parametros
    p::Float64  # Probabilidad del estado b
    ε::Float64  # Probabilidad de perder cada mensaje
    M::Float64  # Premio por coordinarse en la acción correcta
    L::Float64  # Magnitud de la penalización por desacuerdo

    function Parametros(; p::Real, ε::Real, M::Real, L::Real)
        # Comprobamos los valores tal como quedarán almacenados en el juego
        juego = new(p, ε, M, L)
        0 < juego.p < 0.5 || throw(ArgumentError("Se exige 0 < p < 1/2"))
        0 < juego.ε < 1 || throw(ArgumentError("Se exige 0 < ε < 1"))
        0 < juego.M < juego.L < Inf || throw(ArgumentError("M y L deben ser finitos y cumplir L > M > 0"))
        return juego
    end
end

"""Devuelve los pagos en el orden (J1, J2)."""
function calcular_pagos(juego::Parametros, estado::Estado, accion_j1::Accion, accion_j2::Accion)
    # Pierde quien eligió B en el desacuerdo
    if accion_j1 == A && accion_j2 == B
        return (0.0, -juego.L)
    elseif accion_j1 == B && accion_j2 == A
        return (-juego.L, 0.0)
    end

    # Ambos eligieron la misma acción. El estado determina si hay premio
    accion_correcta = estado == a ? A : B
    if accion_j1 == accion_correcta
        return (juego.M, juego.M)
    end
    return (0.0, 0.0)
end

"""Estado y número de envíos de cada ordenador al terminar la comunicación."""
struct Traza
    estado::Estado
    t1::Int
    t2::Int

    function Traza(estado::Estado; perdida_en::Int=0)
        if estado == a
            perdida_en == 0 || throw(ArgumentError("En a no hay mensajes que perder"))
            return new(a, 0, 0)
        end

        perdida_en > 0 || throw(ArgumentError("En b la pérdida debe ocurrir en el intento 1 o posterior"))
        # J1 envía los intentos impares y J2 los pares. El intento perdido también cuenta
        t1 = cld(perdida_en, 2)  # División redondeada hacia arriba
        t2 = fld(perdida_en, 2)  # División redondeada hacia abajo
        return new(b, t1, t2)
    end
end

"""Sortea el estado y, si ocurre b, simula los envíos hasta la primera pérdida."""
function generar_traza(rng::AbstractRNG, juego::Parametros)
    estado = rand(rng) < juego.p ? b : a
    if estado == a
        return Traza(a)
    end

    intento = 1
    while rand(rng) >= juego.ε
        # Cada entrega provoca automáticamente el envío de una confirmación.
        intento += 1
    end
    return Traza(b; perdida_en=intento)
end
