@echo off
setlocal
rem Grava o ID e o segredo da API da Amazon (Creators API) no .env do servidor.
rem Voce digita aqui; os valores vao direto para o servidor e nao aparecem na tela depois.
set "KEY=C:\Users\bruno\Downloads\ssh-key-2026-11-05.key"
set "SERVER=ubuntu@187.41.122.7"
echo Cole o Credential ID da API para Creators (Associados Amazon) e tecle Enter:
set /p "AMZID="
echo Cole o Secret e tecle Enter:
set /p "AMZSEC="
cls
if "%AMZID%"=="" goto vazio
if "%AMZSEC%"=="" goto vazio
ssh -i "%KEY%" %SERVER% "cd /home/ubuntu/promo-bot-carros && cp .env .env.bak-amazon && sed -i '/^AMAZON_CREATORS_ID=/d;/^AMAZON_CREATORS_SECRET=/d' .env && printf 'AMAZON_CREATORS_ID=%%s\nAMAZON_CREATORS_SECRET=%%s\n' '%AMZID%' '%AMZSEC%' >> .env && chmod 600 .env && echo CREDENCIAIS GRAVADAS NO SERVIDOR."
set "AMZID=" & set "AMZSEC="
echo.
echo Agora rode deploy\diag-amazon-api.cmd para testar.
pause
exit /b
:vazio
echo Nada foi gravado (campo vazio).
pause
