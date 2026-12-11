"""Banco de imagens do Bruno: fotos próprias para trocar a foto do anúncio (WhatsApp/Telegram).

- As fotos chegam já reduzidas pelo navegador (JPEG até 1280 px, sem dados de GPS/EXIF).
- Ficam em banco_imagens/ (fora do código: envios e reinícios não apagam) e são servidas em
  <painel>/banco/<arquivo> sem login, porque o Telegram e o WhatsApp precisam baixar a foto.
- Sugestão: compara as palavras do título do anúncio com as etiquetas da foto (números e códigos
  como 1182, R34, 911 pesam mais; marca pesa pouco). Foto ligada à mini monitorada vem primeiro.
"""
import re
import secrets
import unicodedata
from pathlib import Path

import config
from core import db

PASTA = Path(__file__).resolve().parent.parent / "banco_imagens"
MAX_BYTES = 5 * 1024 * 1024
NOME_OK = re.compile(r"^[a-f0-9]{24}\.(jpg|png|webp)$")
MARCAS = {"hot", "wheels", "mini", "gt", "minigt", "kaido", "house", "tarmac", "works", "pop", "race", "matchbox",
          "mattel", "disney", "pixar", "cars", "lego", "funko", "blokees", "premium", "car", "culture", "collector"}
STOP = {"de", "da", "do", "das", "dos", "com", "para", "por", "em", "e", "o", "a", "os", "as", "um", "uma", "the",
        "and", "miniatura", "miniaturas", "carrinho", "carro", "colecionavel", "colecao", "escala", "original",
        "novo", "nova", "lacrado", "edicao", "ideal", "adultos", "fas", "metalica", "pintura", "1", "64", "164"}


def _conn():
    conn = db._conn()
    conn.execute("CREATE TABLE IF NOT EXISTS image_bank (id INTEGER PRIMARY KEY AUTOINCREMENT, "
                 "arquivo TEXT UNIQUE NOT NULL, tags TEXT NOT NULL DEFAULT '', monitored_item_id INTEGER, "
                 "created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
    return conn


def painel_url():
    return (config.DASHBOARD_URL or "https://painel.russodiecast.online").rstrip("/")


def url_publica(arquivo):
    return f"{painel_url()}/banco/{arquivo}"


def arquivo_da_url(url):
    """Se a URL é de uma foto do banco, devolve o caminho local; senão None."""
    prefixo = painel_url() + "/banco/"
    if not isinstance(url, str) or not url.startswith(prefixo):
        return None
    nome = url[len(prefixo):].split("?")[0]
    caminho = PASTA / nome
    return caminho if NOME_OK.match(nome) and caminho.is_file() else None


def tokens(texto):
    t = unicodedata.normalize("NFD", str(texto or "").lower())
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    t = re.sub(r"1\s*[:/]\s*64", " ", t)  # escala 1:64 / 1/64 não ajuda a diferenciar
    out = [w for w in re.findall(r"[a-z0-9]+", t) if w not in STOP and (len(w) > 1 or w.isdigit())]
    for w in list(out):  # "er34" também casa com "r34" (códigos de chassi aparecem com prefixos diferentes)
        m = re.match(r"^[a-z]{2,}(\d+)$", w)
        if m:
            out.append(w[-(len(m.group(1)) + 1):])
    return out


def _peso(w):
    if any(ch.isdigit() for ch in w):
        return 5
    return 1 if w in MARCAS else 3


def _tipo(data):
    if data[:3] == b"\xff\xd8\xff":
        return "jpg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    return None


def _linha(r):
    d = dict(r)
    d["url"] = url_publica(d["arquivo"])
    return d


def salvar(data: bytes, tags="", monitored_item_id=None):
    if not data or len(data) > MAX_BYTES:
        raise ValueError("A foto precisa ter até 5 MB.")
    ext = _tipo(data)
    if not ext:
        raise ValueError("Formato não aceito: use JPG, PNG ou WEBP.")
    PASTA.mkdir(parents=True, exist_ok=True)
    nome = f"{secrets.token_hex(12)}.{ext}"
    (PASTA / nome).write_bytes(data)
    with _conn() as conn:
        cur = conn.execute("INSERT INTO image_bank(arquivo,tags,monitored_item_id) VALUES(?,?,?)",
                           (nome, str(tags or "").strip()[:300], monitored_item_id or None))
        return _linha(conn.execute("SELECT * FROM image_bank WHERE id=?", (cur.lastrowid,)).fetchone())


def listar(busca=""):
    with _conn() as conn:
        rows = [_linha(r) for r in conn.execute("SELECT * FROM image_bank ORDER BY id DESC")]
    if busca:
        q = set(tokens(busca))
        rows = [r for r in rows if q & set(tokens(r["tags"]))]
    return rows


def atualizar(img_id, tags=None, monitored_item_id=None):
    with _conn() as conn:
        if tags is not None:
            conn.execute("UPDATE image_bank SET tags=? WHERE id=?", (str(tags).strip()[:300], img_id))
        if monitored_item_id is not None:
            conn.execute("UPDATE image_bank SET monitored_item_id=? WHERE id=?", (monitored_item_id or None, img_id))


def remover(img_id):
    with _conn() as conn:
        r = conn.execute("SELECT arquivo FROM image_bank WHERE id=?", (img_id,)).fetchone()
        if not r:
            return False
        conn.execute("DELETE FROM image_bank WHERE id=?", (img_id,))
    if NOME_OK.match(r["arquivo"]):
        (PASTA / r["arquivo"]).unlink(missing_ok=True)
    return True


def pontuar(titulo, tags):
    t = set(tokens(titulo))
    return sum(_peso(w) for w in set(tokens(tags)) if w in t)


def sugerir(titulo, mini_id=None, limite=12):
    """Fotos que mais combinam com o título (e as ligadas à mini, primeiro)."""
    out = []
    for r in listar():
        s = pontuar(titulo, r["tags"])
        if mini_id and r.get("monitored_item_id") == int(mini_id):
            s += 100
        if s >= 3:
            out.append(dict(r, score=s))
    out.sort(key=lambda r: (-r["score"], -r["id"]))
    return out[:limite]


def imagem_da_mini(item_id):
    if not item_id:
        return None
    try:
        with _conn() as conn:
            r = conn.execute("SELECT arquivo FROM image_bank WHERE monitored_item_id=? ORDER BY id DESC LIMIT 1",
                             (item_id,)).fetchone()
    except Exception:
        return None
    return url_publica(r["arquivo"]) if r else None
