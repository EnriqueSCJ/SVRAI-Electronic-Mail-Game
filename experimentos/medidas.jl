function comprobar_emparejamiento(antes, despues)
    length(antes) == length(despues) > 0 || throw(ArgumentError("Se necesitan dos series emparejadas"))
    for i in eachindex(antes, despues)
        antes[i].traza == despues[i].traza || throw(ArgumentError("Las trazas difieren en la partida $i"))
    end
end

"""Compara el mismo rol en las mismas partidas al subir un nivel de exigencia."""
function cambios_agente(antes, despues, rol)
    rol in (1, 2) || throw(ArgumentError("El rol debe ser 1 o 2"))
    comprobar_emparejamiento(antes, despues)
    n = length(antes)
    otro = rol == 1 ? 2 : 1
    de_b_a = de_a_b = solo_otro = ambos = 0
    evita_penalizacion = pierde_premio = 0
    saldo = saldo_cambia = saldo_solo_otro = 0.0

    for (previa, nueva) in zip(antes, despues)
        cambia = previa.acciones[rol] != nueva.acciones[rol]
        cambia_otro = previa.acciones[otro] != nueva.acciones[otro]
        diferencia = nueva.pagos[rol] - previa.pagos[rol]
        saldo += diferencia
        if cambia
            de_b_a += previa.acciones[rol] == B
            de_a_b += previa.acciones[rol] == A
            ambos += cambia_otro
            evita_penalizacion += previa.pagos[rol] < 0 && nueva.pagos[rol] >= 0
            pierde_premio += previa.pagos[rol] > 0 && nueva.pagos[rol] <= 0
            saldo_cambia += diferencia
        elseif cambia_otro
            solo_otro += 1
            saldo_solo_otro += diferencia
        end
    end

    # Un grupo sin observaciones no tiene media. No confundirlo con un saldo de cero.
    cambios = de_b_a + de_a_b
    return (rol="J$rol", n=n, de_B_a_A=de_b_a, de_A_a_B=de_a_b, tasa_cambio=cambios/n,
            solo_otro=solo_otro, ambos=ambos, evita_penalizacion=evita_penalizacion,
            pierde_premio=pierde_premio, delta_total=saldo/n,
            delta_si_cambia=cambios == 0 ? missing : saldo_cambia/cambios,
            delta_si_solo_otro=solo_otro == 0 ? missing : saldo_solo_otro/solo_otro)
end

"""Distingue los desacuerdos que desaparecen de los que surgen en otras partidas."""
function cambios_pareja(antes, despues)
    comprobar_emparejamiento(antes, despues)
    evitados = nuevos = aciertos_perdidos = aciertos_ganados = 0
    for (previa, nueva) in zip(antes, despues)
        discrepaban = previa.acciones[1] != previa.acciones[2]
        discrepan = nueva.acciones[1] != nueva.acciones[2]
        evitados += discrepaban && !discrepan
        nuevos += !discrepaban && discrepan
        # Los dos roles reciben un pago positivo exactamente cuando hay acierto.
        aciertos_perdidos += previa.pagos[1] > 0 && nueva.pagos[1] <= 0
        aciertos_ganados += previa.pagos[1] <= 0 && nueva.pagos[1] > 0
    end
    return (n=length(antes), desacuerdos_evitados=evitados, desacuerdos_nuevos=nuevos,
            aciertos_perdidos=aciertos_perdidos, aciertos_ganados=aciertos_ganados)
end

"""Media y semiamplitud del IC del 95 % de una medida calculada por lote."""
function estimar_media(valores)
    # El cuantil t(0,975) corresponde a los 29 grados de libertad del diseño de R08.
    n = length(valores)
    n == 30 || throw(ArgumentError("El cuantil de Student utilizado corresponde a 30 lotes"))
    media = sum(valores) / n
    varianza = sum((x - media)^2 for x in valores) / (n - 1)
    return (media=media, margen=2.045229642 * sqrt(varianza / n))
end

"""Emparejar antes de estimar conserva la variación compartida entre políticas."""
function intervalo_pareado(antes, despues)
    length(antes) == length(despues) || throw(ArgumentError("Faltan lotes emparejados"))
    ic = estimar_media(despues .- antes)
    return (delta=ic.media, inferior=ic.media - ic.margen, superior=ic.media + ic.margen)
end

"""Puntos y barras de error de las figuras, solo para partidas en b."""
function estimar_curvas(porcentaje, d, lotes)
    acierto = estimar_media([100*f.acierto for f in lotes])
    media = estimar_media([f.media for f in lotes])
    j1 = estimar_media([f.j1 for f in lotes])
    j2 = estimar_media([f.j2 for f in lotes])
    return (perdida_pct=porcentaje, d=d, acierto_pct=acierto.media, margen_pct=acierto.margen,
            media=media.media, margen_media=media.margen, j1=j1.media, margen_j1=j1.margen,
            j2=j2.media, margen_j2=j2.margen)
end
