# El simulador recibe una traza completa. Cada explicación se obtiene solo con la vista del rol.
const POLITICAS_DEMO = ["Siempre A", "D0", "D1", "D2", "D3", "D4", "UE"]

function politica_demo(nombre, visitas)
    nombre in POLITICAS_DEMO || throw(ArgumentError("Política desconocida"))
    nombre == "Siempre A" && return siempre_a
    if nombre == "UE"
        return (vista, juego) -> valorar_acciones(vista, juego; visitas).accion
    end
    profundidad = parse(Int, nombre[2:end])
    return politica_epistemica(profundidad; visitas)
end

function mundo_latex(t)
    return "($(t.estado),$(t.t1),$(t.t2))"
end

function condicion_latex(jugador, nivel)
    operadores = String[]
    for paso in 0:nivel
        push!(operadores, "K_{$jugador}(")
        jugador = jugador == 1 ? 2 : 1
    end
    return join(operadores) * "b" * repeat(")", length(operadores))
end

"""Información durante el intercambio. El paso cuenta solo sucesos del propio jugador."""
function observacion_local(datos)
    jugador, estado, paso = datos
    jugador in (1, 2) && paso >= 0 || throw(ArgumentError("Observación local inválida"))

    if jugador == 1 && estado == "a"
        return (envios=0, certeza="K_1(a)", mundos=["(a,0,0)"], mas=false,
                motivo="J1 observa a. En este estado no hay intercambio.")
    end
    if jugador == 2 && paso == 0
        return (envios=0, certeza="", mundos=["(a,0,0)", "(b,1,0)", "(b,1,1)"], mas=true,
                motivo="Antes de recibir un correo, J2 considera posibles ambos estados.")
    end

    # J1 empieza enviando, J2 recibiendo. Enviar no confirma que el mensaje haya llegado.
    envios = jugador == 1 ? cld(paso, 2) : fld(paso, 2)
    recibidos = paso - envios
    # Cada recepción garantiza una respuesta automática, aunque todavía no se muestre.
    # El intercambio puede terminar en ese envío o continuar indefinidamente.
    minimo = jugador == 1 ? 2*recibidos + 1 : 2*recibidos
    mundos = [mundo_latex(Traza(b; perdida_en=n)) for n in minimo:minimo+2]

    # El correo inicial parte de J1, que conoce b. Cada entrega añade una perspectiva.
    if minimo <= 5
        certeza = condicion_latex(jugador, minimo - 1)
    else
        certeza = "\\underbrace{K_{$jugador}(K_{$(3-jugador)}(\\cdots K_1(b)\\cdots))}_{$minimo}"
    end
    if paso == 0
        motivo = "J1 conoce el estado b antes de enviar el primer correo."
    elseif (jugador == 1 && isodd(paso)) || (jugador == 2 && iseven(paso))
        motivo = "El envío aumenta el contador propio. El jugador desconoce si el mensaje llegó."
    elseif jugador == 2 && recibidos == 1
        motivo = "Al recibir el correo, J2 sabe que ocurre b y que J1 lo sabe."
    else
        motivo = "La respuesta confirma que el otro jugador recibió el mensaje anterior."
    end
    return (; envios, certeza, mundos, mas=true, motivo)
end

# La explicación depende únicamente de lo que observa el jugador, incluso en la vista global.
function motivo_decision(vista, nivel, accion)
    if vista isa ObservacionJ1 && vista.estado == a
        return "J1 observó el estado a antes del intercambio."
    elseif vista.envios == 0
        return "J2 no distingue el estado a de la pérdida del primer correo en b."
    elseif nivel == 0
        return "Un envío propio basta para saber que ocurre b."
    elseif nivel == 1 && accion == A
        return "J1 aún considera posible que J2 no recibiera el correo."
    elseif nivel == 2 && vista isa ObservacionJ2 && vista.envios == 1
        return "Si la respuesta se perdió, J1 puede creer que J2 nunca recibió el correo."
    elseif accion == A
        return "Al alternar las perspectivas todavía se puede llegar al estado a."
    end
    return "Todas las cadenas de mundos compatibles terminan en b."
end

function explicar(vista, nombre, accion, visitas, juego)
    mundos = mundo_latex.(mundos_compatibles(vista))
    condicion = ""
    cadena = String[]
    estimacion = nothing
    if nombre == "Siempre A"
        motivo = "Esta política elige A en todas las partidas."
    elseif nombre == "UE"
        pagos = valorar_acciones(vista, juego)
        estimacion = (; pagos.utilidad_a, pagos.utilidad_b, pagos.probabilidad_b)
        condicion = "B\\;\\text{si}\\;U(B)>U(A)"
        motivo = "Se estima la probabilidad de que el compañero elija B dando el mismo peso a D0, D1 y D2. En caso de empate se elige A."
    else
        nivel = parse(Int, nombre[2:end])
        jugador = vista isa ObservacionJ1 ? 1 : 2
        condicion = condicion_latex(jugador, nivel)
        motivo = motivo_decision(vista, nivel, accion)
        if nivel > 0 && accion == A
            cadena = mundo_latex.(contraejemplo(vista, nivel))
        end
    end
    estado = vista isa ObservacionJ1 ? string(vista.estado) : nothing
    return (; nombre, estado, envios=vista.envios, mundos=collect(mundos), condicion,
            cadena, motivo, visitas, estimacion, accion=string(accion))
end

function resolver_demo(juego, traza, nombre1, nombre2)
    visitas1, visitas2 = Ref(0), Ref(0)
    politica1 = politica_demo(nombre1, visitas1)
    politica2 = politica_demo(nombre2, visitas2)
    resultado = jugar_partida(juego, traza, politica1, politica2)
    j1 = explicar(observar(traza, J1), nombre1, resultado.acciones[1], visitas1[], juego)
    j2 = explicar(observar(traza, J2), nombre2, resultado.acciones[2], visitas2[], juego)
    if resultado.acciones[1] != resultado.acciones[2]
        desenlace = "Desacuerdo"
    elseif resultado.pagos[1] > 0
        desenlace = "Coordinación correcta"
    else
        desenlace = "Acuerdo incorrecto"
    end
    return (; j1, j2, desenlace, pagos=collect(resultado.pagos))
end

function consultar_demo(datos)
    modo, p, perdida, premio, penalizacion, intento, nombre1, nombre2 = datos
    juego = Parametros(p=p, ε=perdida, M=premio, L=penalizacion)
    if modo == "aleatoria"
        traza = generar_traza(Random.default_rng(), juego)
    elseif modo != "manual"
        throw(ArgumentError("Modo de partida desconocido"))
    elseif intento == 0
        traza = Traza(a)
    else
        traza = Traza(b; perdida_en=Int(intento))
    end
    return resolver_demo(juego, traza, nombre1, nombre2)
end

"""Cada consulta reproduce un lote completo, sin conservar memoria de otra serie."""
function consultar_serie(datos)
    rol, nivel, porcentaje, escenario, lote = Int.(datos)
    rol in 1:2 && nivel in 0:2 || throw(ArgumentError("Pareja desconocida"))
    porcentaje in PERDIDAS && escenario in eachindex(PAGOS) && lote in 1:LOTES ||
        throw(ArgumentError("Serie fuera del experimento"))
    M, L = PAGOS[escenario]
    juego = Parametros(p=0.4, ε=porcentaje/100, M=M, L=L)
    semilla = semilla_lote(porcentaje, lote)
    trazas = generar_lote(juego, semilla, TAMANO)
    jugador = rol == 1 ? J1 : J2
    serie = jugar_serie(juego, trazas, jugador, politica_epistemica(nivel))
    rondas = [(; r.envios, accion=string(r.accion), r.pago, creencias=collect(r.creencias),
                accion_ue=string(r.accion_ue), r.pago_ue) for r in serie]
    return (; semilla, inicial=collect(CREENCIAS_INICIALES), rondas)
end
