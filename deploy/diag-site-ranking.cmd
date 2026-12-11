@echo off
setlocal
rem Mostra por que o ranking/achadinhos do site nao estao atualizando (so leitura, nao muda nada).
set "KEY=C:\Users\bruno\Downloads\ssh-key-2026-11-05.key"
set "SERVER=ubuntu@187.41.122.7"
cd /d "%~dp0.."
scp -q -i "%KEY%" deploy\scripts\diag-site-ranking.sh %SERVER%:~/
ssh -i "%KEY%" %SERVER% "bash ~/diag-site-ranking.sh"
echo.
echo Copie toda a saida acima e cole no Claude.
pause
