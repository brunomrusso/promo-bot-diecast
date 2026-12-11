"""O que aparece no site: lojas desligadas em "Lojas habilitadas" e categorias ocultas no painel
saem do products.json e do achadinhos.json na hora de publicar (os dados continuam no bot)."""
import config
from core import db

SETTING = "site_categorias_ocultas"
LOJAS_SITE = ("mercadolivre", "amazon")


def categorias_ocultas():
    return set(db.get_setting(SETTING, []) or [])


def salvar_categorias_ocultas(ids):
    db.set_setting(SETTING, sorted(set(ids)))


def lojas_ocultas():
    ativas = set(config.load_enabled_stores())
    return {l for l in LOJAS_SITE if l not in ativas}


def _escondido(item, lojas, cats):
    return item.get("loja", "mercadolivre") in lojas or (item.get("categoria") in cats if item.get("categoria") else False)


def filtrar_produtos(prod):
    lojas, cats = lojas_ocultas(), categorias_ocultas()
    if not (lojas or cats) or not isinstance(prod, dict):
        return prod
    return dict(prod, produtos=[p for p in prod.get("produtos", []) if not _escondido(p, lojas, cats)])


def filtrar_achadinhos(ach):
    lojas, cats = lojas_ocultas(), categorias_ocultas()
    if not (lojas or cats) or not isinstance(ach, dict):
        return ach
    return dict(ach, itens=[i for i in ach.get("itens", []) if not _escondido(i, lojas, cats)])
