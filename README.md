# Coordinación multiagente en el Electronic Mail Game

En este proyecto se ha estudiado cómo afecta la comunicación imperfecta a la coordinación y a las decisiones de dos agentes. En la memoria se presentan el modelo, las políticas evaluadas y los resultados.

[Memoria en PDF](memoria.pdf) · [Simulador](#simulador) · [Pruebas y reproducción](#pruebas-y-reproducción)

## Requisitos

- Se requiere instalar Julia **1.13.5** por separado y dejarla disponible como `julia` en la terminal. No se incluye ni se instala automáticamente. Puede descargarse desde [la página oficial](https://julialang.org/downloads/); la versión instalada se comprueba con `julia --version`.
- Para las pruebas y los experimentos solo se usan bibliotecas estándar de Julia. La primera vez que se inicia el simulador, Pluto instala sus dependencias; para ello se necesita conexión a internet.
- Para recompilar la memoria o las figuras se necesita [Tectonic](https://tectonic-typesetting.github.io/).

El entorno principal está fijado en `Project.toml` y `Manifest.toml`. El simulador tiene un entorno independiente en `demo/`.

## Pruebas y reproducción

Desde la carpeta del proyecto, se ejecutan:

```powershell
julia --startup-file=no --project=. test/runtests.jl
julia --startup-file=no --project=. test/reproduccion.jl
```

Con la primera orden se ejecutan las pruebas. Con la segunda se reproducen los experimentos en una carpeta temporal y se comparan los 22 CSV generados con los resultados incluidos, sin sustituir los archivos de referencia.

Para regenerar los datos manualmente, se recomienda trabajar en una copia del proyecto, porque estos programas sustituyen los CSV de sus respectivas carpetas:

```powershell
julia --startup-file=no --project=. experimentos/principal.jl
julia --startup-file=no --project=. experimentos/robustez.jl
julia --startup-file=no --project=. --threads=1 experimentos/validacion.jl
julia --startup-file=no --project=. experimentos/mixtas.jl
julia --startup-file=no --project=. experimentos/pagos.jl
julia --startup-file=no --project=. experimentos/utilidad.jl
julia --startup-file=no --project=. experimentos/aprendizaje.jl
```

Los resultados tabulares se guardan en `resultados/`; las semillas y los parámetros utilizados constan en los CSV.

## Simulador

Desde la carpeta del proyecto, el simulador se inicia con:

```powershell
julia --startup-file=no demo/iniciar.jl
```

En Windows también se puede abrir `Abrir simulador.cmd`. La primera vez, Pluto descarga sus dependencias. Mientras se usa el simulador, debe mantenerse abierta la terminal; para cerrar el servidor, se pulsa `Ctrl+C`.

## Memoria y figuras

La memoria en PDF está incluida. Para recompilarla desde la carpeta del proyecto, se ejecuta:

```powershell
tectonic memoria.tex
```

Para regenerar las figuras, desde `figuras/` se ejecutan estos comandos en orden:

```powershell
tectonic coordinacion.tex
tectonic roles.tex
tectonic pagos.tex
tectonic coste.tex
tectonic muestra.tex
```

Las figuras se generan a partir de los CSV de `resultados/`.

## Contenido

- `src/`: reglas del juego, observaciones y políticas de los agentes.
- `experimentos/`: programas de análisis y generación de resultados.
- `resultados/`: CSV de referencia.
- `test/`: pruebas y comprobación de reproducibilidad.
- `demo/`: simulador interactivo y su entorno de Julia.
- `figuras/`: fuentes de figuras y archivos utilizados por la memoria.
