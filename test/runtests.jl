using Test

@testset "R01 · Entorno reproducible" begin
    @test VERSION == v"1.13.5"

    # Partimos de la carpeta de este archivo para localizar el proyecto.
    proyecto = joinpath(@__DIR__, "..", "Project.toml")
    @test samefile(Base.active_project(), proyecto)
end

# La validación incluye el experimento principal y el núcleo, sin ejecutar ni escribir datos.
include("../experimentos/validacion.jl")
include("../src/utilidad.jl")
include("../src/aprendizaje.jl")
include("../experimentos/mixtas.jl")
include("../experimentos/pagos.jl")
include("../experimentos/utilidad.jl")
include("../experimentos/aprendizaje.jl")
include("../demo/modelo.jl")

@testset "R02 · Reglas y pagos" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)

    @testset "Estado a" begin
        @test calcular_pagos(juego, a, A, A) == (1, 1)
        @test calcular_pagos(juego, a, A, B) == (0, -3)
        @test calcular_pagos(juego, a, B, A) == (-3, 0)
        @test calcular_pagos(juego, a, B, B) == (0, 0)
    end

    @testset "Estado b" begin
        @test calcular_pagos(juego, b, A, A) == (0, 0)
        @test calcular_pagos(juego, b, A, B) == (0, -3)
        @test calcular_pagos(juego, b, B, A) == (-3, 0)
        @test calcular_pagos(juego, b, B, B) == (1, 1)
    end

    @testset "Cambiar M y L conserva el orden de los jugadores" begin
        otro = Parametros(p=0.4, ε=0.1, M=2, L=5)
        @test calcular_pagos(otro, b, B, B) == (2, 2)
        @test calcular_pagos(otro, b, A, B) == (0, -5)
        @test calcular_pagos(otro, b, B, A) == (-5, 0)
    end

    @testset "Parámetros inválidos" begin
        for p in (-0.1, 0, 0.5, 0.6, NaN)
            @test_throws ArgumentError Parametros(p=p, ε=0.1, M=1, L=3)
        end
        for ε in (-0.1, 0, 1, 1.1, NaN)
            @test_throws ArgumentError Parametros(p=0.4, ε=ε, M=1, L=3)
        end
        for (M, L) in ((0, 3), (-1, 3), (1, 1), (2, 1), (1, Inf), (NaN, 3))
            @test_throws ArgumentError Parametros(p=0.4, ε=0.1, M=M, L=L)
        end
    end
end

@testset "R03 · Comunicación" begin
    @testset "Contadores de envíos" begin
        silencio = Traza(a)
        @test (silencio.estado, silencio.t1, silencio.t2) == (a, 0, 0)

        esperados = [(1, 0), (1, 1), (2, 1), (2, 2)]
        for intento in 1:4
            traza = Traza(b; perdida_en=intento)
            @test traza.estado == b
            @test (traza.t1, traza.t2) == esperados[intento]
        end
    end

    @testset "Pérdidas imposibles" begin
        @test_throws ArgumentError Traza(a; perdida_en=1)
        @test_throws ArgumentError Traza(b; perdida_en=0)
        @test_throws ArgumentError Traza(b; perdida_en=-1)
    end

    @testset "Partidas reproducibles" begin
        juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
        rng = MersenneTwister(2026)
        trazas = [generar_traza(rng, juego) for i in 1:20]

        # La primera partida es silenciosa y la segunda reproduce el ejemplo del plan.
        @test trazas[1] == Traza(a)
        @test trazas[2] == Traza(b; perdida_en=2)

        repeticion = MersenneTwister(2026)
        @test trazas == [generar_traza(repeticion, juego) for i in 1:20]
    end
end

@testset "R04 · Privacidad y simultaneidad" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
    silencio = Traza(a)
    primer_envio_perdido = Traza(b; perdida_en=1)
    respuesta_perdida = Traza(b; perdida_en=2)

    @testset "Información privada" begin
        @test fieldnames(ObservacionJ1) == (:estado, :envios)
        @test fieldnames(ObservacionJ2) == (:envios,)
        @test observar(silencio, J1) == ObservacionJ1(a, 0)
        @test observar(primer_envio_perdido, J1) == ObservacionJ1(b, 1)
        @test observar(silencio, J2) == ObservacionJ2(0)
        @test observar(primer_envio_perdido, J2) == observar(silencio, J2)

        # J1 ignora si llegó su primer correo. J2 ignora si llegó su respuesta.
        @test observar(respuesta_perdida, J1) == observar(primer_envio_perdido, J1)
        @test observar(respuesta_perdida, J2) == ObservacionJ2(1)
        @test observar(respuesta_perdida, J2) == observar(Traza(b; perdida_en=3), J2)
    end

    @testset "Decisiones simultáneas" begin
        # Solo para comprobar el orden de las llamadas. Las decisiones no leen el registro.
        orden = Jugador[]
        function prueba_j1(vista::ObservacionJ1, reglas::Parametros)
            push!(orden, J1)
            @test reglas == juego
            return vista.estado == b ? B : A
        end
        function prueba_j2(vista::ObservacionJ2, reglas::Parametros)
            push!(orden, J2)
            @test reglas == juego
            return isodd(vista.envios) ? B : A
        end

        sin_correo = jugar_partida(juego, silencio, prueba_j1, prueba_j2)
        empty!(orden)
        normal = jugar_partida(juego, primer_envio_perdido, prueba_j1, prueba_j2)
        @test orden == [J1, J2]
        @test normal.acciones[2] == sin_correo.acciones[2]
        @test normal.acciones == (B, A)
        @test normal.pagos == (-3, 0)

        empty!(orden)
        inverso = jugar_partida(juego, primer_envio_perdido, prueba_j1, prueba_j2; primero=J2)
        @test orden == [J2, J1]
        @test inverso == normal

        # Si el primer correo llega, J2 sí tiene información distinta.
        con_correo = jugar_partida(juego, respuesta_perdida, prueba_j1, prueba_j2)
        @test con_correo.acciones == (B, B)
        @test con_correo.pagos == (1, 1)
    end
end

@testset "R05 · Agentes" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
    silencio = Traza(a)
    primero = Traza(b; perdida_en=1)
    segundo = Traza(b; perdida_en=2)
    tercero = Traza(b; perdida_en=3)

    @testset "Mundos compatibles desde cada perspectiva" begin
        @test mundos_compatibles(observar(silencio, J1)) == (silencio,)
        @test mundos_compatibles(observar(silencio, J2)) == (silencio, primero)
        @test mundos_compatibles(observar(segundo, J1)) == (primero, segundo)
        @test mundos_compatibles(observar(segundo, J2)) == (segundo, tercero)
        @test mundos_compatibles(ObservacionJ1(b, 10)) ==
              (Traza(b; perdida_en=19), Traza(b; perdida_en=20))
        @test mundos_compatibles(ObservacionJ2(10)) ==
              (Traza(b; perdida_en=20), Traza(b; perdida_en=21))
    end

    @testset "La respuesta se pierde en (b,1,1)" begin
        @test jugar_partida(juego, segundo, siempre_a, siempre_a) ==
              (acciones=(A, A), pagos=(0, 0))
        @test jugar_partida(juego, segundo, d0, d0) ==
              (acciones=(B, B), pagos=(1, 1))
        @test jugar_partida(juego, segundo, d1, d1) ==
              (acciones=(A, B), pagos=(0, -3))

        # J1 teme que J2 no haya recibido nada y aún considere posible a.
        fallo = contraejemplo_d1(observar(segundo, J1))
        @test fallo.mundo == primero
        @test fallo.vista_otro == ObservacionJ2(0)
        @test fallo.alternativa == silencio
        @test isnothing(contraejemplo_d1(observar(segundo, J2)))
    end

    @testset "Silencio, primer mensaje perdido y una confirmación más" begin
        for politica in (siempre_a, d0, d1)
            @test jugar_partida(juego, silencio, politica, politica).acciones == (A, A)
            @test jugar_partida(juego, segundo, politica, politica; primero=J2) ==
                  jugar_partida(juego, segundo, politica, politica)
        end
        @test jugar_partida(juego, primero, d0, d0).acciones == (B, A)
        @test jugar_partida(juego, primero, d1, d1).acciones == (A, A)
        @test jugar_partida(juego, tercero, d1, d1).acciones == (B, B)
    end
end

@testset "R06 · Primera comparación" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)

    @testset "Cuatro partidas que se pueden resolver a mano" begin
        trazas = [Traza(a), Traza(b; perdida_en=1), Traza(b; perdida_en=2), Traza(b; perdida_en=3)]
        @test resumir(evaluar_pareja(juego, trazas, siempre_a)) ==
              (acierto=0.25, desacuerdo=0.0, acuerdo_incorrecto=0.75, j1=0.25, j2=0.25, media=0.25)
        @test resumir(evaluar_pareja(juego, trazas, d0)) ==
              (acierto=0.75, desacuerdo=0.25, acuerdo_incorrecto=0.0, j1=0.0, j2=0.75, media=0.375)
        @test resumir(evaluar_pareja(juego, trazas, d1)) ==
              (acierto=0.5, desacuerdo=0.25, acuerdo_incorrecto=0.25, j1=0.5, j2=-0.25, media=0.125)
        @test_throws ArgumentError resumir([])
    end

    @testset "Control exacto de las predicciones" begin
        # De 100 casos en b, 10 pierden el correo, 9 la respuesta y 81 entregan ambos.
        # Para D0 y D1 todas las pérdidas a partir del tercer intento son equivalentes.
        casos_b = vcat(fill(Traza(b; perdida_en=1), 10),
                       fill(Traza(b; perdida_en=2), 9),
                       fill(Traza(b; perdida_en=3), 81))
        lote = vcat(fill(Traza(a), 150), casos_b)  # 100/250 = p
        for politica in (siempre_a, d0, d1)
            for solo_b in (false, true)
                trazas = solo_b ? casos_b : lote
                medido = resumir(evaluar_pareja(juego, trazas, politica))
                esperado = predecir(juego, politica; solo_b=solo_b)
                for campo in keys(medido)
                    @test medido[campo] ≈ esperado[campo]
                end
            end
        end
    end

    @testset "Pérdidas y reparto de penalizaciones en el piloto" begin
        rng = MersenneTwister(2026)
        trazas = [generar_traza(rng, juego) for i in 1:1000]
        # El total de envíos permite identificar el intento perdido sin consultar al agente.
        intentos = [t.t1 + t.t2 for t in trazas]
        @test count(==(0), intentos) == 571
        @test count(==(1), intentos) == 36
        @test count(==(2), intentos) == 44
        partidas_d0 = evaluar_pareja(juego, trazas, d0)
        partidas_d1 = evaluar_pareja(juego, trazas, d1)
        @test findall(p -> p.pagos == (-3, 0), partidas_d0) == findall(==(1), intentos)
        @test findall(p -> p.pagos == (0, -3), partidas_d1) == findall(==(2), intentos)
    end
end

@testset "R07 · Profundidad configurable" begin
    juego = Parametros(p=0.4, ε=0.10, M=1, L=3)
    otro_canal = Parametros(p=0.4, ε=0.40, M=1, L=3)
    respuesta_perdida = Traza(b; perdida_en=2)
    respuesta_entregada = Traza(b; perdida_en=3)
    vista_j2 = observar(respuesta_perdida, J2)
    @test_throws ArgumentError politica_epistemica(-1)
    @test_throws ArgumentError contraejemplo(vista_j2, -1)

    @testset "Control con las decisiones del MVP" begin
        trazas = [Traza(a), Traza(b; perdida_en=1), respuesta_perdida, respuesta_entregada]
        for (d, referencia) in ((0, d0), (1, d1))
            politica = politica_epistemica(d)
            @test evaluar_pareja(juego, trazas, politica) == evaluar_pareja(juego, trazas, referencia)
            # Comprobación independiente con las acciones esperadas de cada pareja.
            esperadas = d == 0 ? [(A,A), (B,A), (B,B), (B,B)] : [(A,A), (A,A), (A,B), (B,B)]
            for (traza, acciones) in zip(trazas, esperadas)
                @test jugar_partida(juego, traza, politica, politica).acciones == acciones
            end
        end
    end

    @testset "La misma información de J2 admite dos desenlaces" begin
        @test observar(respuesta_entregada, J2) == vista_j2
        @test isnothing(contraejemplo(vista_j2, 1))
        @test contraejemplo(vista_j2, 2) == [respuesta_perdida, Traza(b; perdida_en=1), Traza(a)]
        politica = politica_epistemica(2)
        @test jugar_partida(juego, respuesta_perdida, politica, politica) ==
              (acciones=(A, A), pagos=(0, 0))
        @test jugar_partida(juego, respuesta_entregada, politica, politica) ==
              (acciones=(B, A), pagos=(-3, 0))
    end

    @testset "Cambiar la fiabilidad conservando la observación" begin
        for d in 0:4
            politica = politica_epistemica(d)
            for traza in (respuesta_perdida, respuesta_entregada, Traza(b; perdida_en=6))
                @test jugar_partida(juego, traza, politica, politica) ==
                      jugar_partida(otro_canal, traza, politica, politica)
            end
            # Con d entregas discrepan. Una entrega más permite que ambos elijan B.
            desacuerdo = Traza(b; perdida_en=d + 1)
            acierto = Traza(b; perdida_en=d + 2)
            @test jugar_partida(juego, desacuerdo, politica, politica).acciones ==
                  (iseven(d) ? (B, A) : (A, B))
            @test jugar_partida(juego, acierto, politica, politica).acciones == (B, B)
        end
    end
end

@testset "R08 · Experimento principal" begin
    @testset "Tamaño y repetición de los lotes" begin
        @test length(PERDIDAS) * LOTES * TAMANO == 180_000
        semillas = [semilla_lote(p, i) for p in PERDIDAS for i in 1:LOTES]
        @test length(unique(semillas)) == 180
        @test isempty(intersect(semillas, 100 .* PERDIDAS))
        @test rango_lote(2, 1_000) == 1_001:2_000
        @test rango_lote(2, 3_000) == 3_001:6_000
        juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
        semilla = semilla_lote(10, 2)
        grande = generar_lote(juego, semilla, 10_000)
        for n in (1_000, 3_000)
            @test generar_lote(juego, semilla, n) == grande[1:n]
        end
    end

    @testset "Datos de las figuras en porcentajes y puntos de utilidad" begin
        lotes = [(acierto=x, media=0.5, j1=x, j2=1-x) for x in repeat([0.0, 1.0], 15)]
        fila = estimar_curvas(10, 2, lotes)
        @test fila.perdida_pct == 10 && fila.d == 2
        @test fila.acierto_pct == 50
        @test fila.j1 == fila.j2 == fila.media == 0.5
        @test fila.margen_media == 0
        @test fila.margen_pct ≈ 100*fila.margen_j1
        @test fila.margen_j1 ≈ 2.045229642 / (2*sqrt(29))
    end

    @testset "A quién beneficia cambiar de acción" begin
        juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
        trazas = [Traza(a), Traza(b; perdida_en=2), Traza(b; perdida_en=3)]
        antes = evaluar_pareja(juego, trazas, d1)
        despues = evaluar_pareja(juego, trazas, politica_epistemica(2))
        j1 = cambios_agente(antes, despues, 1)
        j2 = cambios_agente(antes, despues, 2)

        # J2 evita perder 3 una vez y deja de ganar 1 otra vez.
        @test j2.de_B_a_A == 2
        @test j2.de_A_a_B == j2.ambos == 0
        @test j2.evita_penalizacion == j2.pierde_premio == 1
        @test j2.tasa_cambio == 2/3
        @test j2.delta_si_cambia == 1
        @test j2.delta_total == 2/3
        @test ismissing(j2.delta_si_solo_otro)
        # J1 conserva su acción y pasa de +1 a −3 en la tercera partida.
        @test j1.solo_otro == 2
        @test j1.delta_si_solo_otro == -2
        @test j1.delta_total == -4/3
        @test ismissing(j1.delta_si_cambia)
        @test cambios_pareja(antes, despues) ==
              (n=3, desacuerdos_evitados=1, desacuerdos_nuevos=1, aciertos_perdidos=1, aciertos_ganados=0)
        @test cambios_agente(despues, antes, 2).de_A_a_B == 2
        @test_throws ArgumentError cambios_agente(antes, despues[1:2], 1)
        @test_throws ArgumentError cambios_pareja(antes, despues[1:2])
        @test_throws ArgumentError cambios_agente(antes, despues, 3)
        @test_throws ArgumentError cambios_pareja(antes, reverse(despues))
        # Las dos últimas partidas están en b, pero se perdió un envío diferente.
        desordenadas = despues[[1, 3, 2]]
        @test_throws ArgumentError cambios_agente(antes, desordenadas, 2)
        @test_throws ArgumentError cambios_pareja(antes, desordenadas)
    end

    @testset "Dos pérdidas consecutivas explican el cambio de cada nivel" begin
        juego = juego_del_canal(10)
        trazas = [Traza(b; perdida_en=n) for n in 1:6]
        for d in 0:3
            antes = evaluar_pareja(juego, trazas, politica_epistemica(d))
            despues = evaluar_pareja(juego, trazas, politica_epistemica(d + 1))
            rol = iseven(d) ? 1 : 2
            otro = 3 - rol
            # Si falla el envío d+1, se evita la penalización. Si falla el siguiente,
            # se pierde el premio y el compañero pasa de ganar 1 a perder 3.
            cambios = findall(i -> antes[i].acciones != despues[i].acciones, eachindex(trazas))
            @test cambios == [d + 1, d + 2]
            @test all(antes[i].acciones[otro] == despues[i].acciones[otro] for i in cambios)
            @test [despues[i].pagos[rol] - antes[i].pagos[rol] for i in cambios] == [3, -1]
            @test [despues[i].pagos[otro] - antes[i].pagos[otro] for i in cambios] == [0, -4]
        end
    end

    @testset "El intervalo utiliza diferencias dentro de cada lote" begin
        base = collect(1:30)
        @test intervalo_pareado(base, base .+ 2) == (delta=2.0, inferior=2.0, superior=2.0)
        # Quince diferencias −1 y quince +1 producen media cero y error estándar 1/√29.
        ic = intervalo_pareado(base, base .+ repeat([-1, 1], 15))
        @test ic.delta == 0
        @test ic.superior ≈ 2.045229642 / sqrt(29)
        @test ic.inferior ≈ -ic.superior
        @test_throws ArgumentError intervalo_pareado(base, base[1:29])
    end
end

@testset "Premio y penalización sobre las mismas partidas" begin
    @test Set(PAGOS) == Set([(2, 3), (1, 3), (1, 5), (1, 10)])
    base = juego_del_canal(20)
    trazas = [Traza(a); [Traza(b; perdida_en=i) for i in 1:6]]
    for (M, L) in PAGOS
        juego = Parametros(p=base.p, ε=base.ε, M=M, L=L)
        for d in NIVELES
            politica = politica_del_nivel(d)
            antes = evaluar_pareja(base, trazas, politica)
            ahora = evaluar_pareja(juego, trazas, politica)
            @test comprobar_decisiones(antes, ahora) === nothing
            @test ahora[1].pagos == (M, M)
            if isnothing(d)
                @test all(p -> p.pagos == (0, 0), ahora[2:end])
            else
                @test ahora[d+2].pagos == (iseven(d) ? (-L, 0) : (0, -L))
                @test ahora[d+3].pagos == (M, M)
            end
        end

        # En b, si se pierden los envíos 1, 2 y 6, D0 da BA, BB, BB y D4 da AA, AA, BB.
        muestra = trazas[[2, 3, 7]]
        con_d0 = evaluar_pareja(juego, muestra, d0)
        con_d4 = evaluar_pareja(juego, muestra, politica_del_nivel(4))
        @test_throws ErrorException comprobar_decisiones(con_d0, con_d4)
        lotes0 = fill(resumir(con_d0), LOTES)
        lotes4 = fill(resumir(con_d4), LOTES)
        cambio = contraste_pagos(juego, lotes0, lotes4)
        @test cambio.d0 ≈ (2M - L/2)/3
        @test cambio.d4 ≈ M/3
        @test cambio.delta ≈ (L/2 - M)/3
        @test cambio.inferior ≈ cambio.delta ≈ cambio.superior
        @test cambio.teoria ≈ (0.8^4 - 1) * (0.8M - 0.1L)
    end
end

@testset "R09 · Validación y coste" begin
    juego = Parametros(p=0.4, ε=0.5, M=1, L=3)
    # En 32 casos en b, la mitad pierde el primer envío, un cuarto el segundo, etc.
    # D0 a D4 se comportan igual para todas las pérdidas a partir del sexto intento.
    casos = [Traza(b; perdida_en=n) for (n, peso) in enumerate((16, 8, 4, 2, 1, 1)) for _ in 1:peso]
    lote = vcat(fill(Traza(a), 48), casos)
    vistas = [(observar(t, J1), observar(t, J2)) for t in casos]

    @testset "Los seis resultados coinciden con la teoría en un lote exacto" begin
        @test_throws ArgumentError predecir(juego, -1)
        @test_throws ArgumentError predecir(juego, :desconocida)
        for d in 0:4
            politica = politica_epistemica(d)
            for solo_b in (false, true)
                trazas = solo_b ? casos : lote
                partidas = evaluar_pareja(juego, trazas, politica)
                @test all(p.acciones == acciones_previstas(t, d) for (p, t) in zip(partidas, trazas))
                medido = resumir(partidas)
                esperado = predecir(juego, d; solo_b)
                @test all(isapprox(medido[k], esperado[k]; atol=1e-14) for k in keys(medido))
            end
        end
        @test acciones_previstas(Traza(b; perdida_en=50), nothing) == (A, A)
        @test acciones_previstas(Traza(b; perdida_en=5), 4) == (B, A)
        @test acciones_previstas(Traza(b; perdida_en=4), 3) == (A, B)
        @test acciones_previstas(Traza(b; perdida_en=6), 4) == (B, B)
    end

    @testset "Dos primeros correos perdidos de cinco producen el empate al 40 %" begin
        canal = Parametros(p=0.4, ε=0.4, M=1, L=3)
        cinco = [Traza(b; perdida_en=n) for n in (1, 1, 2, 3, 4)]
        @test resumir(evaluar_pareja(canal, cinco, d0)).media ==
              resumir(evaluar_pareja(canal, cinco, siempre_a)).media == 0
        for d in 0:4
            esperado = predecir(canal, d; solo_b=true)
            @test isapprox(esperado.media, 0; atol=1e-14)
            @test (esperado.j1 < 0) == iseven(d)
        end
        @test !comparar(0.0, zeros(30)).variable
        @test comparar(0.0, repeat([-1, 1], 15)).cubre
        @test !comparar(1.0, zeros(30)).cubre
    end

    @testset "Visitas con y sin salida anticipada" begin
        @test contar_visitas(juego, vistas, nothing).visitas == 0
        @test contar_visitas(juego, vistas, 0).visitas == 0
        for d in 1:4
            medidas = contar_visitas(juego, vistas, d)
            @test medidas.decisiones == 64
            @test medidas.visitas_A == d + 1
            @test medidas.visitas_B == (6, 14, 30, 62)[d]
            @test medidas.visitas == predecir_visitas(juego, d)
            acciones = Vector{Tuple{Accion,Accion}}(undef, length(vistas))
            decidir_lote!(acciones, politica_epistemica(d), vistas, juego)
            @test acciones == [acciones_previstas(t, d) for t in casos]
            @test medidas.elige_B == sum(count(==(B), par) for par in acciones)
            @test all((accion == B) == isnothing(contraejemplo(vista, d))
                      for (par, vs) in zip(acciones, vistas) for (accion, vista) in zip(par, vs))
        end
    end
end

@testset "R10 · Parejas mixtas" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
    trazas = [Traza(b; perdida_en=n) for n in 1:4]
    cruces = cruzar_politicas(juego, trazas)
    antes = cruces[(0, 2)]
    despues = cruces[(2, 0)]

    @testset "Intercambiar los roles sin cambiar la traza" begin
        @test length(cruces) == 9
        @test [p.acciones for p in antes] == [(B,A), (B,A), (B,A), (B,B)]
        @test [p.acciones for p in despues] == [(A,A), (A,B), (B,B), (B,B)]
        # Si se pierde el segundo envío, D0 sigue perdiendo 3 aunque cambie de rol.
        @test antes[2].pagos == (-3, 0)
        @test despues[2].pagos == (0, -3)
        # Si se pierde el tercero, el intercambio permite que ambos acierten.
        @test antes[3].pagos == (-3, 0)
        @test despues[3].pagos == (1, 1)
    end

    @testset "Seguir al mismo agente al calcular el cambio de pago" begin
        # Repetir un caso conocido en los 30 lotes permite comprobar a mano el intervalo.
        for n in (2, 3)
            original = resumir([antes[n]])
            invertida = resumir([despues[n]])
            cambios = efecto_intercambio(fill(original, LOTES), fill(invertida, LOTES))
            if n == 2
                @test cambios.pago_menor_profundidad.delta == 0
                @test cambios.pago_mayor_profundidad.delta == 0
            else
                @test cambios.pago_menor_profundidad.delta == 4
                @test cambios.pago_mayor_profundidad.delta == 1
                @test cambios.media == (delta=2.5, inferior=2.5, superior=2.5)
                @test cambios.acierto.delta == 1
                @test cambios.desacuerdo.delta == -1
            end
        end
    end

    @testset "Decisiones de los nueve cruces a partir de los contadores" begin
        casos = [Traza(a), trazas..., Traza(b; perdida_en=5), Traza(b; perdida_en=100)]
        parejas = cruzar_politicas(juego, casos)
        # Tabla deducida a mano para D0, D1 y D2. Solo se usa en las pruebas.
        minimo_j1 = (1, 2, 2)
        minimo_j2 = (1, 1, 2)
        for ((nivel_j1, nivel_j2), partidas) in parejas
            for (traza, partida) in zip(casos, partidas)
                accion_j1 = traza.t1 >= minimo_j1[nivel_j1 + 1] ? B : A
                accion_j2 = traza.t2 >= minimo_j2[nivel_j2 + 1] ? B : A
                @test partida.acciones == (accion_j1, accion_j2)
            end
        end
        for nivel in 0:2
            politica = politica_epistemica(nivel)
            @test parejas[(nivel, nivel)] == evaluar_pareja(juego, casos, politica)
            @test parejas[(1, nivel)] == parejas[(2, nivel)]
            @test parejas[(nivel, 0)] == parejas[(nivel, 1)]
        end
    end
end

@testset "Agente de utilidad esperada" begin
    base = juego_del_canal(10)
    premio_doble = Parametros(p=0.4, ε=0.1, M=2, L=3)
    penalizacion_alta = Parametros(p=0.4, ε=0.1, M=1, L=5)

    @testset "Información privada" begin
        sin_correo = valorar_acciones(ObservacionJ2(0), base)
        # Si J2 no envió nada, la probabilidad de a es 0,6 / (0,6 + 0,04).
        @test sin_correo.utilidad_a ≈ 15/16
        @test sin_correo.probabilidad_b ≈ 1/48
        # Con probabilidad 1/48 hubo un correo perdido y J1 juega B en b.
        @test sin_correo.utilidad_b ≈ 1/48 - 3 * 47/48
        @test sin_correo.accion == A
        @test utilidad_esperada(ObservacionJ1(a, 0), base) == A
        @test valorar_acciones(ObservacionJ1(b, 1), base).probabilidad_b ≈ 6/19
        @test utilidad_esperada(ObservacionJ2(50_000), base) == B
        @test utilidad_esperada(ObservacionJ1(b, 50_000), base) == B
    end

    @testset "Misma observación, distintos pagos o canal" begin
        vista = ObservacionJ2(1)
        # J1 elige B con una de las tres reglas si falla la respuesta y con todas si llega.
        original = valorar_acciones(vista, base)
        doble = valorar_acciones(vista, premio_doble)
        @test original.probabilidad_b ≈ 37/57
        @test original.probabilidad_b == doble.probabilidad_b
        @test original.utilidad_a == doble.utilidad_a == 0
        @test original.utilidad_b ≈ -23/57
        @test doble.utilidad_b ≈ 14/57
        @test original.accion == A && doble.accion == B
        for (perdida, accion) in ((0.3, B), (1/3, A), (0.4, A))
            juego = Parametros(p=0.4, ε=perdida, M=2, L=3)
            @test utilidad_esperada(vista, juego) == accion
        end
        @test utilidad_esperada(ObservacionJ1(b, 2), base) == B
        @test utilidad_esperada(ObservacionJ1(b, 2), penalizacion_alta) == A
    end

    @testset "Independencia de la política real y del orden de decisión" begin
        for traza in (Traza(b; perdida_en=2), Traza(b; perdida_en=3))
            for otro in (siempre_a, d0, d1, politica_epistemica(2), utilidad_esperada)
                partida = jugar_partida(premio_doble, traza, otro, utilidad_esperada)
                @test partida.acciones[2] == B
                @test partida == jugar_partida(premio_doble, traza, otro, utilidad_esperada; primero=J2)
            end
        end
    end

    @testset "El compañero pesa un tercio dentro de cada lote" begin
        muestra = [Traza(b; perdida_en=2), Traza(b; perdida_en=3)]
        filas = NamedTuple[]
        for nivel in 0:2
            medidas = comparar_con_d2(premio_doble, muestra, J2, politica_epistemica(nivel))
            @test medidas.de_A_a_B == 2 && medidas.de_B_a_A == 0
            @test medidas.pago_d2 == 0
            @test medidas.pago_ue == (nivel == 0 ? 2 : -0.5)
            for lote in 1:LOTES
                push!(filas, (; lote, medidas...))
            end
        end
        @test resumen_utilidad(filas).delta ≈ 1/3
    end
end

@testset "Aprendizaje con un compañero fijo" begin
    premio = Parametros(p=0.4, ε=0.1, M=2, L=3)
    base = juego_del_canal(10)
    respuesta = ObservacionJ2(1)
    confirmacion = ObservacionJ1(b, 2)

    @testset "El pago propio como única información nueva" begin
        agente = Aprendiz()
        @test agente(respuesta, premio) == B
        @test agente.creencias == CREENCIAS_INICIALES
        # Con D0 se cobra siempre el premio. Con D1 o D2, con probabilidad 9/19.
        aprender!(agente, respuesta, premio, B, 2)
        @test collect(agente.creencias) ≈ [19/37, 9/37, 9/37]
        aprender!(agente, respuesta, premio, B, 2)
        @test agente.creencias[1] ≈ 19^2 / (19^2 + 2*9^2)
        aprender!(agente, respuesta, premio, B, -3)
        @test agente.creencias == (0.0, 0.5, 0.5)
        @test agente(respuesta, premio) == A
        @test aprender!(agente, respuesta, premio, A, 0) == (0.0, 0.5, 0.5)
        @test_throws ArgumentError aprender!(agente, respuesta, premio, A, 2)
        @test agente.creencias == (0.0, 0.5, 0.5)

        agente = Aprendiz()
        @test agente(confirmacion, base) == B
        aprender!(agente, confirmacion, base, B, 1)
        @test collect(agente.creencias) ≈ [19/47, 19/47, 9/47]
        aprender!(agente, confirmacion, base, B, -3)
        @test agente.creencias == (0.0, 0.0, 1.0)
        @test agente(confirmacion, base) == A
        for pago in (0, 1)
            @test aprender!(Aprendiz(), ObservacionJ2(0), base, A, pago) == CREENCIAS_INICIALES
        end
    end

    @testset "Mismas observaciones y pagos, mismo aprendizaje" begin
        segunda = Traza(b; perdida_en=2)
        tercera = Traza(b; perdida_en=3)
        trazas = [segunda, tercera, segunda]
        d2 = politica_epistemica(2)
        serie = jugar_serie(premio, trazas, J2, d1)
        @test serie == jugar_serie(premio, trazas, J2, d2)
        @test serie[1].accion == serie[1].accion_ue == B
        @test serie[1].pago == -3
        @test serie[2].accion == A && serie[2].accion_ue == B
        @test serie[2].pago == 0 && serie[2].pago_ue == 2
        @test serie[3].pago == 0 && serie[3].pago_ue == -3
        @test jugar_serie(premio, [segunda], J2, d1) == serie[1:1]
        @test jugar_serie(premio, [segunda], J2, d0) == jugar_serie(premio, [tercera], J2, d1)
        @test jugar_serie(base, trazas, J1, d0) == jugar_serie(base, trazas, J1, d1)
        @test all(r -> r.creencias == CREENCIAS_INICIALES, jugar_serie(base, trazas, J2, d1))
        @test medir_serie(serie, J2, 1, 3).cambios == 2
        @test medir_serie(serie, J2, 1, 3).peso == 1
        @test peso_conducta(CREENCIAS_INICIALES, J1, 0) == 2/3
        @test peso_conducta(CREENCIAS_INICIALES, J1, 2) == 1/3
    end

    @testset "Serie en el simulador" begin
        demo = consultar_serie((2, 1, 10, 1, 1))
        @test demo.semilla == 101001
        @test length(demo.rondas) == 1000
        @test demo.inicial == collect(CREENCIAS_INICIALES)
        @test demo.rondas == consultar_serie((2, 2, 10, 1, 1)).rondas
        @test findfirst(r -> r.creencias != demo.inicial, demo.rondas) == 3
        @test findfirst(r -> r.accion != r.accion_ue, demo.rondas) == 19
        @test demo.rondas[end].creencias == [0, 0.5, 0.5]
        @test all(r -> r.creencias == demo.inicial, consultar_serie((2, 1, 10, 2, 1)).rondas)
        @test_throws ArgumentError consultar_serie((1, 3, 10, 1, 1))
        @test_throws ArgumentError consultar_serie((2, 1, 10, 1, 0))
    end
end

@testset "R11 · Simulador" begin
    juego = Parametros(p=0.4, ε=0.1, M=1, L=3)
    trazas = [Traza(a), [Traza(b; perdida_en=n) for n in 1:7]..., Traza(b; perdida_en=500)]

    @testset "Observaciones anteriores a la decisión" begin
        inicio = observacion_local((2, nothing, 0))
        @test isempty(inicio.certeza)
        @test inicio.mundos == ["(a,0,0)", "(b,1,0)", "(b,1,1)"]
        @test inicio.mas
        correo = observacion_local((2, nothing, 1))
        respuesta = observacion_local((2, nothing, 2))
        @test correo.envios == 0 && respuesta.envios == 1
        @test correo.certeza == respuesta.certeza == "K_{2}(K_{1}(b))"
        @test correo.mundos == respuesta.mundos == ["(b,1,1)", "(b,2,1)", "(b,2,2)"]
        @test !hasproperty(respuesta, :accion)

        silencio = observacion_local((1, "a", 0))
        @test silencio.mundos == ["(a,0,0)"] && !silencio.mas
        @test silencio.certeza == "K_1(a)"
        @test observacion_local((1, "b", 0)).certeza == "K_{1}(b)"
        @test observacion_local((1, "b", 1)).certeza == "K_{1}(b)"
        @test observacion_local((1, "b", 2)).certeza == "K_{1}(K_{2}(K_{1}(b)))"
        @test condicion_latex(2, 4) == "K_{2}(K_{1}(K_{2}(K_{1}(K_{2}(b)))))"
        @test_throws ArgumentError observacion_local((1, "b", -1))

        # Tras un envío aún caben intercambios más largos. Al decidir solo quedan
        # los dos finales que producen exactamente el contador observado.
        for n in (1, 2, 3, 10, 250)
            j1 = observacion_local((1, "b", 2*n - 1))
            j2 = observacion_local((2, nothing, 2*n))
            @test j1.envios == j2.envios == n
            @test j1.mundos[1:2] == mundo_latex.(collect(mundos_compatibles(ObservacionJ1(b, n))))
            @test j2.mundos[1:2] == mundo_latex.(collect(mundos_compatibles(ObservacionJ2(n))))
        end
    end

    @testset "Las dos vistas privadas respetan los mundos indistinguibles" begin
        for nombre in POLITICAS_DEMO
            silencio = resolver_demo(juego, Traza(a), "D1", nombre)
            primera = resolver_demo(juego, Traza(b; perdida_en=1), "D2", nombre)
            @test silencio.j2 == primera.j2
            @test isnothing(silencio.j2.estado)
            perdida = resolver_demo(juego, Traza(b; perdida_en=2), nombre, nombre)
            entrega = resolver_demo(juego, Traza(b; perdida_en=3), nombre, nombre)
            @test perdida.j2 == entrega.j2
            cuarta = resolver_demo(juego, Traza(b; perdida_en=4), nombre, "D4")
            @test entrega.j1 == cuarta.j1
        end
    end

    @testset "Concordancia con la terminal para todas las parejas" begin
        politicas = [siempre_a, d0, d1, politica_epistemica(2), politica_epistemica(3), politica_epistemica(4), utilidad_esperada]
        for (i, nombre1) in enumerate(POLITICAS_DEMO), (j, nombre2) in enumerate(POLITICAS_DEMO)
            for traza in trazas
                demo = resolver_demo(juego, traza, nombre1, nombre2)
                referencia = jugar_partida(juego, traza, politicas[i], politicas[j])
                @test (demo.j1.accion, demo.j2.accion) == string.(referencia.acciones)
                @test demo.pagos == collect(referencia.pagos)
            end
        end
    end

    @testset "Explicación de UE en Pluto" begin
        demo = consultar_demo(("manual", 0.4, 0.1, 2, 3, 2, "D0", "UE"))
        @test isnothing(demo.j1.estimacion)
        @test all(x -> x isa Float64, values(demo.j2.estimacion))
        @test demo.j2.estimacion.probabilidad_b ≈ 37/57
        @test demo.j2.estimacion.utilidad_b ≈ 14/57
        @test demo.j2.accion == "B"
        @test demo.j2.visitas > 0
    end

    @testset "Traza de R10 y explicación de la decisión" begin
        antes = consultar_demo(("manual", 0.4, 0.1, 1, 3, 3, "D0", "D2"))
        despues = consultar_demo(("manual", 0.4, 0.1, 1, 3, 3, "D2", "D0"))
        @test antes.desenlace == "Desacuerdo"
        @test antes.pagos == [-3, 0]
        @test antes.j2.condicion == "K_{2}(K_{1}(K_{2}(b)))"
        @test antes.j2.cadena == ["(b,1,1)", "(b,1,0)", "(a,0,0)"]
        @test antes.j2.visitas == 3
        @test despues.j1.visitas == 14
        @test despues.pagos == [1, 1]
        @test despues.desenlace == "Coordinación correcta"
        @test isempty(despues.j1.cadena)
        @test antes.j1.mundos == despues.j1.mundos
        @test antes.j2.mundos == despues.j2.mundos
        @test consultar_demo(("manual", 0.4, 0.1, 1, 3, 1, "D2", "D2")).desenlace == "Acuerdo incorrecto"
        @test_throws ArgumentError consultar_demo(("manual", 0.4, 0.1, 1, 1, 3, "D0", "D2"))
        @test_throws ArgumentError resolver_demo(juego, Traza(a), "D5", "D1")
    end
end
