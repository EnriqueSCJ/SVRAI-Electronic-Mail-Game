import Pkg
Pkg.activate(@__DIR__)
Pkg.instantiate()

import Pluto
Pluto.run(
    notebook=joinpath(@__DIR__, "simulador.jl"),
    host="127.0.0.1",
    launch_browser=!("--sin-navegador" in ARGS),
    disable_writing_notebook_files=true,
    dismiss_update_notification=true,
    enable_ai_editor_features=false
)
