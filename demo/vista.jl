function panel(consulta)
    estilos = read(joinpath(@__DIR__, "estilo.css"), String)
    controles = read(joinpath(@__DIR__, "controles.js"), String)
    vistas = read(joinpath(@__DIR__, "perspectivas.js"), String)
    aprendizaje = read(joinpath(@__DIR__, "aprendizaje.js"), String)
    @htl("""
    <div id="correo" lang="es">
      $(HTML("<style>" * estilos * "</style>"))
      <div class="cabecera">
        <h1>Electronic Mail Game</h1>
        <nav aria-label="Perspectiva">
          <button data-vista="0" aria-pressed="true">Simulador</button>
          <button data-vista="1" aria-pressed="false">Vista Jugador 1</button>
          <button data-vista="2" aria-pressed="false">Vista Jugador 2</button>
          <button data-vista="3" aria-pressed="false">Aprendizaje</button>
        </nav>
      </div>
      <div class="pagina" id="individual">
        <aside>
          <form id="configuracion">
            <h2>Partida</h2>
            <div class="modos">
              <label><input type="radio" name="modo" value="manual"> Manual</label>
              <label><input type="radio" name="modo" value="aleatoria" checked> Aleatoria</label>
            </div>
            <div id="manual" hidden>
              <label>Estado
                <select name="estado"><option>a</option><option selected>b</option></select>
              </label>
              <label>Envío perdido <input type="number" name="intento" value="3" min="1" disabled required></label>
            </div>
            <h2 class="separador">Parámetros</h2>
            <label><span><i data-tex="p"></i> Probabilidad de <i>b</i></span>
              <input type="number" name="p" min="0.1" max="0.4" step="0.1" value="0.4" required>
            </label>
            <label><span><i data-tex="\\varepsilon"></i> Pérdida por envío</span>
              <input type="number" name="perdida" min="0.1" max="0.9" step="0.1" value="0.1" required>
            </label>
            <label><span><i data-tex="M"></i> Premio</span>
              <input type="number" name="premio" min="0" step="any" value="1" required>
            </label>
            <label><span><i data-tex="L"></i> Penalización</span>
              <input type="number" name="penalizacion" min="0" step="any" value="3" required>
            </label>
            <button type="submit" class="principal">Generar partida</button>
            <p id="pendiente" hidden>Cambios pendientes de aplicar.</p>
          </form>
          <div id="publico" hidden></div>
          <div id="politicas">
            <h2 class="separador">Políticas</h2>
            <label>Jugador 1 $(PlutoUI.Select(POLITICAS_DEMO; default="D0"))</label>
            <label>Jugador 2 $(PlutoUI.Select(POLITICAS_DEMO; default="D0"))</label>
            <p id="notaUE" hidden>UE elige la acción de mayor utilidad esperada. Supone que D0, D1 y D2 son igual de probables para el compañero.</p>
            <button id="cambiar"><span aria-hidden="true">⇄</span> Intercambiar políticas</button>
          </div>
          <p id="aviso" role="alert"></p>
        </aside>
        <div class="estudio">
          <section id="comunicacion">
            <div class="linea">
              <h2>Comunicación</h2>
              <span id="estadoReal"></span>
            </div>
            <div id="secuencia"><p role="status">Calculando la partida en Julia…</p></div>
            <div class="transporte">
              <button id="inicio" title="Volver al inicio" aria-label="Volver al inicio">↺</button>
              <button id="anterior" title="Envío anterior" aria-label="Envío anterior">‹</button>
              <button id="reproducir">Reproducir</button>
              <button id="siguiente" title="Envío siguiente" aria-label="Envío siguiente">›</button>
              <input id="paso" aria-label="Envíos realizados" type="range" min="0" step="1">
              <span id="progreso"></span>
            </div>
          </section>
          <section id="registro" hidden>
            <div class="linea"><h2 id="tituloLocal"></h2><span id="politicaLocal"></span></div>
            <ol id="sucesos" aria-live="polite"></ol>
            <div class="navegacionLocal">
              <button id="reiniciarLocal" title="Volver al inicio" aria-label="Volver al inicio">↺</button>
              <button id="anteriorLocal">Anterior</button>
              <button id="reproducirLocal">Reproducir</button>
              <button id="siguienteLocal">Siguiente</button>
              <button id="decisionLocal">Ir a la decisión</button>
            </div>
          </section>
          <section id="razonamiento"></section>
          <section id="resultado" aria-live="polite"></section>
        </div>
      </div>
      <div class="pagina" id="aprendizaje" hidden>
        <aside>
          <h2>Partidas repetidas</h2>
          <form id="serie">
            <label>Aprendiz <select><option value="1">Jugador 1</option><option value="2" selected>Jugador 2</option></select></label>
            <label>Compañero fijo <select><option value="0">D0</option><option value="1" selected>D1</option><option value="2">D2</option></select></label>
            <label>Pérdida por envío <select>
              $([@htl("<option value=$(e) selected=$(e == 10)>$(e) %</option>") for e in PERDIDAS])
            </select></label>
            <label>Premio y penalización <select>
              $([@htl("<option value=$(i)>$(m) y $(l)</option>") for (i,(m,l)) in enumerate(PAGOS)])
            </select></label>
            <label>Lote <select>$([@htl("<option>$(i)</option>") for i in 1:LOTES])</select></label>
          </form>
          <p id="semilla"></p>
          <p>Al cambiar un parámetro comienza otra serie. Cada lote contiene 1.000 partidas con la misma pareja.</p>
        </aside>
        <div class="estudio">
          <p id="avisoSerie" role="status"></p>
          <div id="recorridoSerie" hidden>
            <div class="linea"><h2>Creencias sobre el compañero</h2><span id="numeroRonda"></span></div>
            <p>El aprendiz desconoce la política del compañero. Después de cada partida revisa sus probabilidades a partir de su propio pago.</p>
            <div id="avanceSerie">
              <button id="inicioSerie" aria-label="Volver al inicio">↺</button>
              <button id="atrasSerie" aria-label="Partida anterior">‹</button>
              <button id="otraRonda" aria-label="Partida siguiente">›</button>
              <input id="ronda" type="range" min="0" max="1000" value="0" aria-label="Partidas jugadas">
              <button id="cambioSerie">Siguiente actualización</button>
            </div>
            <table><thead><tr><th>Probabilidad</th><th>D0</th><th>D1</th><th>D2</th></tr></thead>
              <tbody id="creencias"></tbody>
            </table>
            <p id="explicacionSerie" aria-live="polite"></p>
            <h2 class="separador">Comparación con UE</h2>
            <p>UE asigna siempre un tercio a cada política. Ambos agentes juegan por separado las mismas partidas.</p>
            <div id="balanceSerie"></div>
            <button id="diferenciaSerie">Primera decisión distinta</button>
          </div>
        </div>
      </div>
      <script>
        const consultar = $(with_js_link(consulta))
        const consultarSerie = $(with_js_link(consultar_serie))
        const consultarObservacion = $(with_js_link(observacion_local))
        const raiz = currentScript.parentElement
        $(HypertextLiteral.JavaScript(vistas))
        $(HypertextLiteral.JavaScript(aprendizaje))
        $(HypertextLiteral.JavaScript(controles))
      </script>
    </div>
    """)
end
