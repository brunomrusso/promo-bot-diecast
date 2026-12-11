#!/usr/bin/env bash
# Só leitura: testa se a API oficial da Amazon (Creators API) devolve título, preço e foto.
# Lê AMAZON_CREATORS_ID / AMAZON_CREATORS_SECRET do .env. Nunca mostra as credenciais.
cd /home/ubuntu/promo-bot-carros
LINK="${1:-https://a.co/d/0fLcZpjh}"
./venv/bin/python - "$LINK" <<'PY'
import os, re, sys, requests
from dotenv import load_dotenv
load_dotenv("/home/ubuntu/promo-bot-carros/.env")
link = sys.argv[1]
cid = os.getenv("AMAZON_CREATORS_ID", "").strip()
sec = os.getenv("AMAZON_CREATORS_SECRET", "").strip()
tag = os.getenv("AMAZON_TAG", "").strip()
print("== credenciais no .env:", "ID ok" if cid else "ID FALTANDO", "|", "segredo ok" if sec else "segredo FALTANDO", "| tag:", tag or "FALTANDO")
if not (cid and sec and tag):
    print("   -> rode deploy\\configurar-amazon-api.cmd primeiro"); sys.exit()
UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36",
      "Accept-Language": "pt-BR,pt;q=0.9"}
# 1) descobre o ASIN do link (só segue o redirecionamento, não abre a página)
asin, cur = None, link
for _ in range(8):
    m = re.search(r"/(?:dp|gp/product|product)/([A-Z0-9]{10})", cur)
    if m: asin = m.group(1); break
    try:
        r = requests.get(cur, headers=UA, timeout=10, allow_redirects=False, stream=True); r.close()
    except Exception as e:
        print("   erro seguindo o link:", type(e).__name__); break
    if r.status_code in (301, 302, 303, 307, 308) and r.headers.get("Location"):
        cur = requests.compat.urljoin(cur, r.headers["Location"]); continue
    break
print("== 1) ASIN do link:", asin or "NÃO ENCONTRADO", "| link:", link)
if not asin: sys.exit()
# 2) confirma o bloqueio da leitura direta (1 acesso só)
try:
    r = requests.get(f"https://www.amazon.com.br/dp/{asin}", headers=UA, timeout=20)
    t = re.search(r"<title[^>]*>([^<]*)</title>", r.text)
    bloqueado = "captcha" in r.text.lower() or (t and t.group(1).strip() in ("Amazon.com.br", "Amazon.com"))
    print("== 2) leitura direta da página:", "BLOQUEADA pela Amazon (verificação anti-robô)" if bloqueado else "ok",
          "| HTTP", r.status_code, "|", (t.group(1).strip()[:70] if t else "sem título"))
except Exception as e:
    print("== 2) leitura direta: erro", type(e).__name__)
# 3) token da API
r = requests.post("https://api.amazon.com/auth/o2/token", timeout=20, json={
    "grant_type": "client_credentials", "client_id": cid, "client_secret": sec, "scope": "creatorsapi::default"})
tok = (r.json() if r.headers.get("content-type", "").startswith("application/json") else {}).get("access_token")
print("== 3) token da API:", "OK" if tok else f"FALHOU (HTTP {r.status_code})")
if not tok: sys.exit()
# 4) consulta o produto na API
r = requests.post("https://creatorsapi.amazon/catalog/v1/getItems", timeout=20,
    headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json", "x-marketplace": "www.amazon.com.br"},
    json={"itemIds": [asin], "itemIdType": "ASIN", "marketplace": "www.amazon.com.br", "partnerTag": tag,
          "languagesOfPreference": ["pt_BR"], "currencyOfPreference": "BRL",
          "resources": ["itemInfo.title", "images.primary.large", "offersV2.listings.price"]})
try: j = r.json()
except ValueError: j = {}
print("== 4) consulta do produto na API: HTTP", r.status_code)
if r.status_code != 200:
    e = (j.get("errors") or [j])[0] if isinstance(j, dict) else {}
    print("   erro:", (e.get("code") or e.get("__type") or e.get("type") or ""), (e.get("message") or e.get("Message") or "")[:200])
    sys.exit()
for it in (j.get("itemResults", {}).get("items") or []):
    money = (((it.get("offersV2") or {}).get("listings") or [{}])[0].get("price") or {}).get("money") or {}
    print("   >>> FUNCIONOU")
    print("   título:", ((it.get("itemInfo") or {}).get("title") or {}).get("displayValue"))
    print("   preço :", money.get("amount"), money.get("currency"))
    print("   foto  :", ((it.get("images") or {}).get("primary") or {}).get("large", {}).get("url"))
for e in (j.get("errors") or []):
    print("   aviso:", e.get("code"), (e.get("message") or "")[:150])
PY
