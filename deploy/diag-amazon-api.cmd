@echo off
setlocal
rem Testa a API oficial da Amazon no servidor (so leitura, nao muda nada). Nao mostra as credenciais.
set "KEY=C:\Users\bruno\Downloads\ssh-key-2026-11-05.key"
set "SERVER=ubuntu@187.41.122.7"
cd /d "%~dp0.."
set "LINK=%~1"
if "%LINK%"=="" set "LINK=https://a.co/d/0fLcZpjh"
scp -q -i "%KEY%" deploy\scripts\diag-amazon-api.sh %SERVER%:~/
ssh -i "%KEY%" %SERVER% "bash ~/diag-amazon-api.sh '%LINK%'"
echo.
echo Copie toda a saida acima e cole no Claude.
pause
