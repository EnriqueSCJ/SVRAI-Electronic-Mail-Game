// Julia resuelve el lote una sola vez. Retroceder en la vista nunca vuelve a entrenar al agente.
let serie

async function cargarSerie() {
    const campos = [...raiz.querySelectorAll('#serie select')]
    if (campos[0].disabled) return
    for (const campo of campos) campo.disabled = true
    buscar('#recorridoSerie').hidden = true
    buscar('#avisoSerie').textContent = 'Calculando la serie en Julia…'
    buscar('#semilla').textContent = ''
    try {
        serie = await consultarSerie(campos.map(campo => Number(campo.value)))
        const primera = serie.rondas.findIndex(r => r.accion !== r.accion_ue)
        const diferencia = buscar('#diferenciaSerie')
        diferencia.hidden = primera === -1
        diferencia.onclick = () => verRonda(primera + 1)
        buscar('#semilla').innerHTML = tex('p=0{,}4') + ' · Semilla ' + serie.semilla
        verRonda(0)
        buscar('#avisoSerie').textContent = ''
        buscar('#recorridoSerie').hidden = false
    } catch (error) {
        serie = null
        buscar('#avisoSerie').textContent = 'No se pudo consultar Julia. Vuelve a abrir la pestaña Aprendizaje.'
        console.error(error)
    } finally {
        for (const campo of campos) campo.disabled = false
    }
}

function creenciasTras(n) {
    return n === 0 ? serie.inicial : serie.rondas[n-1].creencias
}

function seActualiza(n) {
    const antes = creenciasTras(n-1)
    return creenciasTras(n).some((p, i) => Math.abs(p - antes[i]) > 1e-12)
}

function verRonda(n) {
    const total = serie.rondas.length
    buscar('#ronda').value = n
    buscar('#numeroRonda').textContent = n + ' de ' + total
    buscar('#inicioSerie').disabled = buscar('#atrasSerie').disabled = n === 0
    buscar('#otraRonda').disabled = n === total
    let siguiente = n + 1
    while (siguiente <= total && !seActualiza(siguiente)) siguiente++
    buscar('#cambioSerie').disabled = siguiente > total
    buscar('#cambioSerie').onclick = () => verRonda(siguiente)

    const porcentaje = p => (100*p).toLocaleString('es-ES', {maximumFractionDigits: 2}) + ' %'
    const fila = (titulo, pesos) => '<tr><th>' + titulo + '</th>' +
        Array.from(pesos, p => '<td>' + porcentaje(p) + '</td>').join('') + '</tr>'
    const tabla = buscar('#creencias')
    const texto = buscar('#explicacionSerie')
    const balance = buscar('#balanceSerie')
    if (n === 0) {
        tabla.innerHTML = fila('Inicial', serie.inicial)
        texto.textContent = 'Las tres políticas parten con la misma probabilidad.'
        balance.innerHTML = '<p>Aún no se ha jugado ninguna partida.</p>'
        return
    }
    tabla.innerHTML = fila('Antes', creenciasTras(n-1)) + fila('Después', creenciasTras(n))
    const r = serie.rondas[n-1]
    const descartadas = ['D0', 'D1', 'D2'].filter((_, i) => creenciasTras(n-1)[i] > 0 && r.creencias[i] === 0)
    texto.innerHTML = 'En la partida ' + n + ', el aprendiz registró ' + r.envios +
        (r.envios === 1 ? ' envío propio' : ' envíos propios') + ', eligió ' + tex(r.accion) +
        ' y obtuvo ' + tex(String(r.pago)) + (r.pago === 1 ? ' punto. ' : ' puntos. ')
    if (descartadas.length) {
        texto.append('El pago permite descartar ' + descartadas.join(' y ') + '.')
    } else {
        texto.append(seActualiza(n) ? 'El pago cambió sus estimaciones.' : 'Sus estimaciones se mantuvieron.')
    }
    const jugadas = serie.rondas.slice(0, n)
    const media = campo => (jugadas.reduce((suma, ronda) => suma + ronda[campo], 0) / n)
        .toLocaleString('es-ES', {maximumFractionDigits: 4})
    balance.innerHTML = '<table><thead><tr><th>Agente</th><th>Acción</th><th>Pago</th><th>Media acumulada</th></tr></thead>' +
        '<tbody><tr><th>Aprendiz</th><td>' + r.accion + '</td><td>' + r.pago + '</td><td>' + media('pago') + '</td></tr>' +
        '<tr><th>UE</th><td>' + r.accion_ue + '</td><td>' + r.pago_ue + '</td><td>' + media('pago_ue') + '</td></tr></tbody></table>'
}

function iniciarSerie() {
    const cursor = buscar('#ronda')
    buscar('#serie').onchange = cargarSerie
    cursor.oninput = () => verRonda(cursor.valueAsNumber)
    buscar('#inicioSerie').onclick = () => verRonda(0)
    buscar('#atrasSerie').onclick = () => verRonda(cursor.valueAsNumber - 1)
    buscar('#otraRonda').onclick = () => verRonda(cursor.valueAsNumber + 1)
}
