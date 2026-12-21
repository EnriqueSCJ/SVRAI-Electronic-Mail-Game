# Los experimentos escriben tablas sencillas, sin comas dentro de los campos.
function comparar_csv(referencia, nuevo)
    original = readlines(referencia)
    copia = readlines(nuevo)
    length(original) == length(copia) || error("Distinto número de filas en $nuevo")
    original[1] == copia[1] || error("Cabecera distinta en $nuevo")

    columnas = split(original[1], ',')
    tiempos = ("mediana_ns", "q1_ns", "q3_ns", "ns")
    for fila in 2:length(original)
        antes = split(original[fila], ',')
        ahora = split(copia[fila], ',')
        length(antes) == length(ahora) == length(columnas) ||
            error("Fila incompleta en $nuevo, línea $fila")
        for (i, nombre) in enumerate(columnas)
            if nombre in tiempos
                for (ruta, valor) in ((referencia, antes[i]), (nuevo, ahora[i]))
                    ns = tryparse(Float64, valor)
                    if isnothing(ns) || !isfinite(ns) || ns < 0
                        error("Tiempo inválido en $ruta, línea $fila, columna $nombre")
                    end
                end
            elseif antes[i] != ahora[i]
                error("$nuevo, línea $fila, $nombre: se esperaba $(antes[i]) y se obtuvo $(ahora[i])")
            end
        end
    end
end

function comprobar_reproduccion(copia)
    proyecto = dirname(@__DIR__)
    for nombre in ("Project.toml", "Manifest.toml", "src", "experimentos")
        cp(joinpath(proyecto, nombre), joinpath(copia, nombre))
    end

    # Cada programa arranca en su propia sesión, igual que desde la terminal.
    for programa in ("principal", "robustez", "validacion", "mixtas", "pagos", "utilidad", "aprendizaje")
        println("Ejecutando $programa.jl…")
        script = joinpath("experimentos", "$programa.jl")
        orden = `$(Base.julia_cmd()) --startup-file=no --project=. --threads=1 $script`
        run(pipeline(Cmd(orden; dir=copia); stdout=devnull))
    end

    total = 0
    for serie in ("r08", "r09", "r10", "pagos", "utilidad", "aprendizaje")
        carpeta = joinpath("resultados", serie)
        for archivo in readdir(joinpath(copia, carpeta))
            endswith(archivo, ".csv") || continue
            ruta = joinpath(carpeta, archivo)
            comparar_csv(joinpath(proyecto, ruta), joinpath(copia, ruta))
            total += 1
        end
    end
    total == 22 || error("Se esperaban 22 CSV y se generaron $total")
    # Los lotes de referencia en b deben coincidir, incluidas las semillas y los pagos por rol.
    resultados = joinpath(copia, "resultados")
    principal = readlines(joinpath(resultados, "r08", "lotes.csv"))
    pagos = readlines(joinpath(resultados, "pagos", "lotes.csv"))
    function es_referencia(fila)
        _, _, premio, penalizacion, grupo = split(fila, ',')
        return grupo == "b" && parse(Float64, premio) == 1 && parse(Float64, penalizacion) == 3
    end
    referencia = filter(es_referencia, pagos)
    esperados = filter(es_referencia, principal)
    length(esperados) == 1080 && referencia == esperados ||
        error("El escenario M=1, L=3 no reproduce los lotes del experimento principal")
    println("Los $total CSV coinciden salvo los tiempos de ejecución.")
end

mktempdir(comprobar_reproduccion)
