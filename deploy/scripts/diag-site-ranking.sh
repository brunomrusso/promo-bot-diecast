#!/usr/bin/env bash
# Só leitura: por que o ranking e os achadinhos do site não estão atualizando.
cd /home/ubuntu/promo-bot-carros
echo "== serviço do bot:"; systemctl is-active promobot; systemctl show promobot -p ActiveEnterTimestamp --value
echo "== data/hora do servidor:"; TZ=America/Sao_Paulo date
./venv/bin/python - <<'PY'
import json
from core import db, site_ranking as S
from scrapers.ml_coupons import ml_available
print("== modo do ranking (teste = só prévia, não publica):", S.mode())
print("== agenda:", json.dumps(S.get_agenda(), ensure_ascii=False)[:400])
print("== horários já rodados (últimos 8):", (db.get_setting(S.DONE_KEY, []) or [])[-8:])
print("== falhas seguidas:", db.get_setting(getattr(S, "FAIL_KEY", "x"), 0))
print("== sessão do ML disponível:", ml_available())
s = db.get_system_state()
for k in ("site_ranking", "ml_session", "site_export"):
    if k in s:
        v = s[k]["value"]
        if k == "site_ranking":
            v = {x: v.get(x) for x in ("status","origem","publicar","publicado","inicio","fim","etapa","erro","contagem","antes","plano_b","pulados","achadinhos") if x in v}
        print(f"== {k} (em {s[k]['updated_at']}):", json.dumps(v, ensure_ascii=False)[:1500])
PY
echo "== log do ranking (últimos 4 dias):"
sudo journalctl -u promobot --since "-4 days" --no-pager | grep -iE "ranking|site|unsafe|blocked|captcha|ftp|publica" | tail -30
