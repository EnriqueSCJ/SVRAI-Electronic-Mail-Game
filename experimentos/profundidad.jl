include("../src/juego.jl")
include("../src/conocimiento.jl")
include("../src/agentes.jl")
include("../src/partida.jl")

# J2 ve un envío en ambos casos. Solo J1 distingue si su ordenador envió otro correo.
casos = [Traza(b; perdida_en=2), Traza(b; perdida_en=3)]

for ε in (0.10, 0.40)
    juego = Parametros(p=0.4, ε=ε, M=1, L=3)
    println("\nProbabilidad de pérdida ε = $ε")
    for traza in casos
        println("\n$traza  |  ", observar(traza, J1), "  |  ", observar(traza, J2))
        for d in 0:2
            politica = politica_epistemica(d)
            resultado = jugar_partida(juego, traza, politica, politica)
            println("D$d  Acciones ", resultado.acciones, "  Pagos ", resultado.pagos)
        end
    end
end

vista_j2 = observar(casos[1], J2)
println("\nPor qué J2 descarta B en D2 en ambos casos")
println(join(contraejemplo(vista_j2, 2), " → "))
