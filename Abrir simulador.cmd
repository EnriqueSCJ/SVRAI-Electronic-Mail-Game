@echo off
setlocal
pushd "%~dp0"
where julia >nul 2>nul
if errorlevel 1 (
	echo No se encontro Julia en PATH. Instala Julia 1.13.5 y vuelve a intentarlo.
	pause
	popd
	exit /b 1
)
echo Abriendo Electronic Mail Game en el navegador...
echo La primera vez, Julia prepara el entorno de Pluto. Deja esta ventana abierta.
echo Para cerrar el servidor pulsa Ctrl+C.
julia --startup-file=no demo\iniciar.jl %*
if errorlevel 1 pause
popd
