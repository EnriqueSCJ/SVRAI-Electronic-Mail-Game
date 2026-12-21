const buscar = selector => raiz.querySelector(selector)
const formulario = buscar("#configuracion")
const campos = formulario.elements
const [politica1, politica2] = raiz.querySelectorAll("#politicas select")
const recorrido = buscar("#paso")
let partida, parametros, anterior
let perspectiva = 0, paso = 0, total = 0, reloj = null

// Las expresiones proceden de Julia. MathJax las compone con las fuentes de Pluto.
function tex(expresion) {
    return window.MathJax.tex2svg(expresion, {display: false}).outerHTML
}

function mostrarSecuencia() {
    // En a se pasa del inicio a la decisión sin que aumente ningún contador.
    const envios = Math.min(paso, total)
    const contadores = [Math.ceil(envios / 2), Math.floor(envios / 2)]
    const jugador = i => '<div>Jugador ' + i + ' <span>' + tex('t_' + i + '=' + contadores[i-1]) + '</span></div>'
    buscar("#estadoReal").innerHTML = 'Estado ' + tex(partida.j1.estado)
    let filas = ''
    // En intercambios largos la ventana avanza junto al cursor, sin truncar la partida.
    for (let n = Math.max(1, envios - 3); n <= envios; n++) {
        const perdida = n === total
        const derecha = n % 2 === 1
        let mensaje = n === 1 ? 'Correo' : n === 2 ? 'Respuesta' : 'Confirmación'
        if (perdida) mensaje += n === 1 ? ' perdido' : ' perdida'
        const clase = 'envio ' + (derecha ? 'derecha' : 'izquierda') + (perdida ? ' perdido' : '')
        const direccion = derecha ? 'De J1 a J2' : 'De J2 a J1'
        filas += '<div class="' + clase + '" aria-label="' + direccion + '">' +
            '<span>' + n + '. ' + mensaje + '</span><b aria-hidden="true"></b></div>'
    }
    if (envios === 0) filas = '<p>' + (total ? 'Antes del primer envío' : 'En el estado a no se envían mensajes.') + '</p>'
    buscar("#secuencia").innerHTML = '<div class="roles">' + jugador(1) + jugador(2) + '</div>' +
        '<div class="canal">' + filas + '</div>'
    recorrido.max = total
    recorrido.value = envios
    recorrido.disabled = total === 0
    buscar("#progreso").textContent = envios + ' de ' + total
    buscar("#inicio").disabled = paso === 0
    buscar("#anterior").disabled = envios === 0
    buscar("#siguiente").disabled = total === 0 || paso === total + 1
    if (total === 0) {
        buscar("#reproducir").textContent = paso === 0 ? 'Ver decisión' : 'Reiniciar'
    } else {
        buscar("#reproducir").textContent = reloj ? 'Pausar' : 'Reproducir'
    }
}

function razonamiento(agente, rol) {
    const observacion = (rol === 1 ? agente.estado + ',\\; ' : '') + 't_' + rol + '=' + agente.envios
    const mundos = agente.mundos.map(tex).join(' &nbsp; ')
    const condicion = agente.condicion ? tex(agente.condicion) : 'Ninguna'
    const cadena = agente.cadena.map(tex).join(' → ')
    let contenido = '<div class="linea"><h3>Jugador ' + rol + ' · ' + agente.nombre +
        '</h3><span title="Si se examina un mundo varias veces, cada examen cuenta.">Mundos Examinados ' + agente.visitas + '</span></div>' +
        '<dl><dt>Observación</dt><dd>' + tex(observacion) + '</dd>' +
        '<dt>Mundos posibles</dt><dd>' + mundos + '</dd>' +
        '<dt>Condición</dt><dd>' + condicion + '</dd>'
    if (agente.estimacion) {
        const u = agente.estimacion
        const decimal = x => x.toLocaleString('es-ES', {maximumFractionDigits: 4, useGrouping: false}).replace(',', '{,}')
        contenido += '<dt>Probabilidad</dt><dd>' + tex('P(B_{' + (3-rol) + '})\\approx ' + decimal(u.probabilidad_b)) + '</dd>' +
            '<dt>Pago esperado</dt><dd>' + tex('U(A)\\approx ' + decimal(u.utilidad_a)) + '<br>' +
            tex('U(B)\\approx ' + decimal(u.utilidad_b)) + '</dd>'
    }
    contenido += '</dl>'
    if (cadena) contenido += '<div class="cadena"><small>Contraejemplo</small>' + cadena + '</div>'
    contenido += '<p>' + agente.motivo + '</p>'
    if (perspectiva) contenido += '<div class="accion">Acción elegida &nbsp; ' + tex(agente.accion) + '</div>'
    return '<article>' + contenido + '</article>'
}

function resumen(datos) {
    const pago = (i, accion) => tex('J_' + i + ':\\; ' + accion + ',\\quad u_' + i + '=' + datos.pagos[i-1])
    return '<div class="saldo"><strong>' + datos.desenlace + '</strong>' +
        '<span>' + pago(1, datos.j1.accion) + '</span><span>' + pago(2, datos.j2.accion) + '</span></div>'
}

function mostrar() {
    for (const boton of raiz.querySelectorAll('[data-vista]')) {
        boton.setAttribute('aria-pressed', Number(boton.dataset.vista) === perspectiva)
    }
    buscar('#individual').hidden = perspectiva === 3
    buscar('#aprendizaje').hidden = perspectiva !== 3
    if (perspectiva === 3) {
        if (!serie) cargarSerie()
        return
    }
    const privada = perspectiva !== 0
    for (const id of ['#comunicacion', '#configuracion', '#politicas', '#resultado']) buscar(id).hidden = privada
    buscar('#publico').hidden = !privada
    buscar('#registro').hidden = !privada
    const detalle = buscar('#razonamiento')
    const resultado = buscar('#resultado')
    detalle.innerHTML = resultado.innerHTML = ''
    if (privada) {
        const [p, e, m, l] = parametros
        buscar('#publico').innerHTML = '<h2>Datos públicos</h2>' +
            '<p>' + tex('p=' + p + ',\\quad \\varepsilon=' + e) + '</p>' +
            '<p>' + tex('M=' + m + ',\\quad L=' + l) + '</p>' +
            '<p>En ' + tex('b') + ', J1 inicia el intercambio. Cada entrega genera una respuesta automática hasta que se pierde un mensaje.</p>' +
            '<h2 class="separador">Notación</h2><p>' + tex('t_i') + ' cuenta los envíos propios, incluido el último si se perdió.</p>' +
            '<p>' + tex('K_i(\\varphi)') + ' significa que el jugador ' + tex('i') + ' sabe que se cumple ' + tex('\\varphi') + '.</p>' +
            '<p>Cada terna ' + tex('(s,t_1,t_2)') + ' representa un posible estado y los contadores al terminar la comunicación.</p>'
        mostrarPerspectiva()
        return
    }
    mostrarSecuencia()
    if (paso === 0 && total === 0) return
    if (paso <= total) {
        detalle.innerHTML = '<p>Los agentes deciden cuando termina el intercambio.</p>'
        return
    }
    detalle.innerHTML = '<h2>Razonamiento</h2><div class="agentes">' +
        razonamiento(partida.j1, 1) + razonamiento(partida.j2, 2) + '</div>'
    resultado.innerHTML = resumen(partida)
    if (anterior) {
        resultado.innerHTML += '<div class="anterior">Antes · ' + anterior.j1.nombre + ' / ' +
            anterior.j2.nombre + resumen(anterior) + '</div>'
    }
}

function pausar() {
    clearInterval(reloj)
    reloj = null
}
function irA(n) {
    pausar()
    paso = n
    mostrar()
}
// En la vista global, el último envío muestra también la decisión.
function pasoGlobal(envios) {
    return envios >= total ? total + 1 : envios
}
buscar('#anterior').onclick = () => irA(Math.min(paso, total) - 1)
buscar('#siguiente').onclick = () => irA(pasoGlobal(paso + 1))
buscar('#inicio').onclick = () => irA(0)
recorrido.oninput = () => irA(pasoGlobal(recorrido.valueAsNumber))
buscar('#reproducir').onclick = () => {
    if (total === 0) return irA(paso === 0 ? 1 : 0)
    if (reloj) return irA(paso)
    if (paso === total + 1) paso = 0
    reloj = setInterval(() => {
        paso = pasoGlobal(paso + 1)
        if (paso === total + 1) pausar()
        mostrar()
    }, 1050)
    mostrar()
}
invalidation.then(pausar)

for (const boton of raiz.querySelectorAll('[data-vista]')) {
    boton.onclick = () => {
        pausar()
        perspectiva = Number(boton.dataset.vista)
        mostrar()
    }
}

// El navegador cuenta los pasos desde el mínimo. Si se escribe 0,05, la flecha
// debe llevar a 0,15 y el formulario debe seguir aceptando el valor escrito.
function ajustarDecimas(campo, limite) {
    const valor = campo.valueAsNumber
    if (!(valor > 0 && valor < limite)) return
    const resto = Number((valor - Math.floor(valor * 10) / 10).toPrecision(14))
    campo.min = resto || 0.1
    campo.max = Number((limite - 0.1 + resto).toPrecision(14))
}

function validar() {
    const manual = campos.modo.value === 'manual'
    buscar('#manual').hidden = !manual
    campos.intento.disabled = !manual || campos.estado.value === 'a'
    const {p, perdida, premio, penalizacion, intento} = campos
    ajustarDecimas(p, 0.5)
    ajustarDecimas(perdida, 1)
    p.setCustomValidity(p.value > 0 && p.value < 0.5 ? '' : 'Se requiere 0 < p < 0,5.')
    perdida.setCustomValidity(perdida.value > 0 && perdida.value < 1 ? '' : 'Se requiere 0 < ε < 1.')
    premio.setCustomValidity(premio.value > 0 ? '' : 'El premio debe ser positivo.')
    penalizacion.setCustomValidity(penalizacion.valueAsNumber > premio.valueAsNumber ? '' : 'La penalización debe superar el premio.')
    intento.setCustomValidity(Number.isSafeInteger(intento.valueAsNumber) ? '' : 'Introduce un número entero representable.')
    buscar('#pendiente').hidden = false
}

async function resolver(nueva) {
    pausar()
    const diagrama = buscar('#secuencia')
    const fundir = nueva && partida && !window.matchMedia('(prefers-reduced-motion: reduce)').matches
    const valor = nombre => campos[nombre].valueAsNumber
    const ajustes = nueva ? ['p','perdida','premio','penalizacion'].map(valor) : parametros
    // Al cambiar una política se conserva incluso el último envío de una traza aleatoria.
    const modo = nueva ? campos.modo.value : 'manual'
    const intento = nueva ? (campos.intento.disabled ? 0 : valor('intento')) : total
    const nombres = [politica1, politica2].map(selector => selector.selectedOptions[0].text)
    raiz.inert = true
    buscar('#aviso').textContent = ''
    try {
        const respuesta = await consultar([modo, ...ajustes, intento, ...nombres])
        if (fundir) await diagrama.animate({opacity: [1, 0]}, {duration: 125, easing: 'ease-in'}).finished
        anterior = nueva ? null : partida
        partida = respuesta
        buscar('#notaUE').hidden = !nombres.includes('UE')
        parametros = ajustes
        total = partida.j1.envios + partida.j2.envios
        if (nueva) {
            paso = 0
            buscar('#pendiente').hidden = true
        }
        mostrar()
        if (fundir) await diagrama.animate({opacity: [0, 1]}, {duration: 125, easing: 'ease-out'}).finished
    } catch (error) {
        buscar('#aviso').textContent = 'No se pudo consultar Julia. Comprueba los parámetros y la conexión con Pluto.'
        console.error(error)
        if (partida) {
            for (const [selector, agente] of [[politica1,partida.j1],[politica2,partida.j2]]) {
                selector.selectedIndex = [...selector.options].findIndex(o => o.text === agente.nombre)
            }
        }
    } finally {
        raiz.inert = false
    }
}
formulario.oninput = validar
formulario.onsubmit = evento => {
    evento.preventDefault()
    resolver(true)
}
politica1.onchange = politica2.onchange = () => resolver(false)
buscar('#cambiar').onclick = () => {
    if (politica1.selectedIndex === politica2.selectedIndex) return
    const primero = politica1.selectedIndex
    politica1.selectedIndex = politica2.selectedIndex
    politica2.selectedIndex = primero
    resolver(false)
}

document.title = 'Electronic Mail Game'
iniciarPerspectivas()
iniciarSerie()
raiz.inert = true
for (let intento = 0; !window.MathJax?.tex2svg && intento < 300; intento++) {
    await new Promise(listo => setTimeout(listo, 50))
}
if (!window.MathJax?.tex2svg) {
    buscar('#secuencia').textContent = 'No se ha cargado MathJax. Recarga la página para volver a intentarlo.'
    return
}
await window.MathJax.startup.promise
for (const campo of raiz.querySelectorAll('[data-tex]')) campo.innerHTML = tex(campo.dataset.tex)
await resolver(true)
