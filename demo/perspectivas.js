let consultaLocal = 0

function jugadorActual() {
    return perspectiva === 1 ? partida.j1 : partida.j2
}

function pasoDecision(rol, envios) {
    // J1 envía primero. J2 recibe antes de cada envío. El último paso es la decisión.
    if (rol === 1) return Math.max(1, 2 * envios)
    return 2 * envios + 1
}

function indiceLocal(fin) {
    // El receptor nunca ve el último intento. El remitente sí ve su envío
    // antes de llegar al paso de decisión, que comparten los dos jugadores.
    return paso === total + 1 ? fin : Math.min(paso, fin - 1)
}

function suceso(rol, estado, indice) {
    if (indice === 0) {
        const inicio = rol === 1 ? 'Observa el estado ' + tex(estado) + '.' : 'Desconoce el estado inicial.'
        return ['Inicio', inicio]
    }
    const envia = rol === 1 ? indice % 2 === 1 : indice % 2 === 0
    const numero = Math.ceil(indice / 2)
    if (envia) {
        const primero = rol === 1 && numero === 1
        return ['Envío ' + numero, primero ? 'Su ordenador envía el primer correo.' : 'Su ordenador responde automáticamente.']
    }
    const primero = rol === 2 && numero === 1
    return ['Recepción ' + numero, primero ? 'Recibe el correo inicial de J1.' : 'Recibe una confirmación de J' + (3 - rol) + '.']
}

function mostrarRegistro(rol, agente, indice, alDecidir) {
    buscar('#tituloLocal').textContent = 'Observaciones de J' + rol
    buscar('#politicaLocal').textContent = 'Política · ' + agente.nombre
    const filas = []
    // Solo se muestran observaciones pasadas. La longitud del recorrido no se anticipa.
    for (let i = Math.max(0, indice - 3); i <= indice; i++) {
        const [titulo, descripcion] = alDecidir && i === indice
            ? ['Decisión', 'Consulta el contador de envíos de su ordenador.']
            : suceso(rol, agente.estado, i)
        filas.push('<li><span>' + titulo + '</span><span>' + descripcion + '</span></li>')
    }
    buscar('#sucesos').innerHTML = filas.join('')
    buscar('#reiniciarLocal').disabled = buscar('#anteriorLocal').disabled = indice === 0
    buscar('#siguienteLocal').disabled = buscar('#decisionLocal').disabled = alDecidir
    buscar('#reproducirLocal').textContent = reloj ? 'Pausar' : 'Reproducir'
}

function informacionParcial(rol, datos) {
    const contador = tex('t_' + rol + '=' + datos.envios)
    const certeza = datos.certeza ? tex(datos.certeza) : 'Estado desconocido'
    const mundos = datos.mundos.map(tex).join(' &nbsp; ') + (datos.mas ? ' &nbsp;…' : '')
    return '<h2>Información disponible</h2><article><dl>' +
        '<dt>Envíos propios</dt><dd>' + contador + '</dd>' +
        '<dt>Certeza</dt><dd>' + certeza + '</dd>' +
        '<dt>Finales posibles</dt><dd>' + mundos + '</dd></dl>' +
        '<p>' + datos.motivo + '</p></article>'
}

async function mostrarPerspectiva() {
    const rol = perspectiva
    const agente = jugadorActual()
    const fin = pasoDecision(rol, agente.envios)
    const indice = indiceLocal(fin)
    const alDecidir = indice === fin
    mostrarRegistro(rol, agente, indice, alDecidir)
    const detalle = buscar('#razonamiento')
    const id = ++consultaLocal
    if (alDecidir) {
        detalle.innerHTML = '<h2>Información al decidir</h2>' + razonamiento(agente, rol)
        return
    }
    // Julia recibe solo la observación hasta este paso, sin la traza ni el contador final.
    detalle.replaceChildren()
    try {
        const datos = await consultarObservacion([rol, agente.estado, indice])
        if (id === consultaLocal && perspectiva === rol) detalle.innerHTML = informacionParcial(rol, datos)
    } catch (error) {
        if (id === consultaLocal && perspectiva === rol) detalle.textContent = 'No se pudo consultar la observación en Julia.'
        console.error(error)
    }
}

function iniciarPerspectivas() {
    const finLocal = () => pasoDecision(perspectiva, jugadorActual().envios)
    function mover(delta) {
        const fin = finLocal()
        const indice = indiceLocal(fin) + delta
        irA(indice === fin ? total + 1 : indice)
    }
    buscar('#reiniciarLocal').onclick = () => irA(0)
    buscar('#anteriorLocal').onclick = () => mover(-1)
    buscar('#siguienteLocal').onclick = () => mover(1)
    buscar('#decisionLocal').onclick = () => irA(total + 1)
    buscar('#reproducirLocal').onclick = () => {
        if (reloj) {
            pausar()
            buscar('#reproducirLocal').textContent = 'Reproducir'
            return
        }
        const fin = finLocal()
        if (paso === total + 1) paso = 0
        reloj = setInterval(() => {
            const indice = indiceLocal(fin) + 1
            paso = indice === fin ? total + 1 : indice
            if (paso === total + 1) pausar()
            mostrarPerspectiva()
        }, 1600)
        mostrarPerspectiva()
    }
}
