### A Pluto.jl notebook ###
# v1.1.1

using Markdown
using InteractiveUtils

# ╔═╡ b14bc516-c4b6-4f2e-aa6f-164e27139b3e
begin
    import Pkg
    Pkg.activate(@__DIR__)
    using PlutoUI, HypertextLiteral
    using AbstractPlutoDingetjes.Display: with_js_link
    include("../src/juego.jl")
    include("../src/conocimiento.jl")
    include("../src/agentes.jl")
    include("../src/utilidad.jl")
    include("../src/partida.jl")
    include("../src/aprendizaje.jl")
    include("../experimentos/muestras.jl")
    include("modelo.jl")
    include("vista.jl")
    nothing
end

# ╔═╡ d88c4085-7526-454c-833f-327ed474c1d5
panel(consultar_demo)

# ╔═╡ Cell order:
# ╟─b14bc516-c4b6-4f2e-aa6f-164e27139b3e
# ╟─d88c4085-7526-454c-833f-327ed474c1d5
