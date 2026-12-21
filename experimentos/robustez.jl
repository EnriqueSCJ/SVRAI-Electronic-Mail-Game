include("principal.jl")

"""Repite el diseño con muestras anidadas sin sobrescribir las tablas principales."""
function comprobar_robustez(destino)
    filas = NamedTuple[]
    for tamano in (TAMANO, 3_000, 10_000)
        # Cada lote empieza con su semilla original. Al ampliarlo conserva todas sus trazas.
        tablas = simular_experimento(tamano)
        for f in tablas.contrastes
            datos = only(r for r in tablas.resumen if r.epsilon == f.epsilon &&
                         r.grupo == f.grupo && r.politica == f.desde)
            # De D3 a D4 se pierde el acierto justo cuando falla el quinto envío.
            paso = only(r for r in tablas.parejas if r.epsilon == f.epsilon &&
                        r.grupo == f.grupo && r.desde == "D3" && r.hasta == "D4")
            push!(filas, (; tamano_lote=tamano, n_grupo=datos.n, aciertos_perdidos_D3_D4=paso.aciertos_perdidos, f...))
        end
    end
    mkpath(destino)
    guardar_csv(joinpath(destino, "robustez.csv"), filas)
    println("Contrastes para los tres tamaños guardados en robustez.csv")
end

if abspath(PROGRAM_FILE) == @__FILE__
    comprobar_robustez(joinpath(@__DIR__, "..", "resultados", "r08"))
end
