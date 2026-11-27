"""Sincroniza mensualmente la colección `actividades` en Firestore.

Fuentes públicas 100% sin API key (accesibles con `requests`):
  1. Películas en español (Chile): iTunes Search API (`itunes.apple.com`)
     (y opcionalmente TMDB si se define `TMDB_API_KEY` en variables de entorno).
  2. Videojuegos accesibles: Can I Play That? (WordPress REST API `wp-json`).
  3. Videojuegos gratuitos de navegador: FreeToGame API (`freetogame.com/api`).
  4. Actividades culturales en Chile: Wikipedia ES REST API (`es.wikipedia.org`).

Se ejecuta 1 vez al mes vía GitHub Actions (`.github/workflows/actualizar_actividades.yml`)
o manualmente con:
    FIREBASE_SERVICE_ACCOUNT='...' python actualizar_actividades.py
"""

from datetime import datetime, timezone
import html
import json
import os
import re
import time
import unicodedata

import firebase_admin
from firebase_admin import credentials, firestore
import requests

HEADERS = {
    "User-Agent": (
        "MiAutonomiaApp/1.0 (+https://github.com/ReneGG/Mi_Autonomia_Kirksaso)"
    )
}
MES_ACTUAL = datetime.now(timezone.utc).strftime("%Y-%m")

# Géneros de videojuegos que se excluyen para mantener un catálogo tranquilo y
# apto para todo público (sin violencia intensa ni apuestas).
GENEROS_JUEGOS_EXCLUIDOS = {
    "shooter",
    "battle royale",
    "fighting",
    "horror",
    "moba",
}

GENEROS_ES = {
    "strategy": "Estrategia",
    "card game": "Juego de cartas",
    "puzzle": "Rompecabezas",
    "sports": "Deportes",
    "racing": "Carreras",
    "social": "Social",
    "simulation": "Simulación",
    "adventure": "Aventura",
    "mmorpg": "Rol en línea",
    "mmo": "Multijugador",
    "fantasy": "Fantasía",
    "sci-fi": "Ciencia ficción",
    "casual": "Casual",
}


def traducir_a_espanol(texto: str, origen: str = "auto") -> str:
    """Traduce cualquier título o resumen al español sin requerir API key.

    Usa el endpoint público de Google Translate (`client=gtx`) y como respaldo
    la API pública gratuita de MyMemory. Si ambos fallan, devuelve el texto
    original limpio.
    """
    limpio = (texto or "").strip()
    if not limpio:
        return ""

    # 1) Intento principal: endpoint público de Google Translate (sin API key).
    try:
        resp = requests.get(
            "https://translate.googleapis.com/translate_a/single",
            params={
                "client": "gtx",
                "sl": origen,
                "tl": "es",
                "dt": "t",
                "q": limpio,
            },
            headers=HEADERS,
            timeout=10,
        )
        if resp.status_code == 200:
            data = resp.json()
            if isinstance(data, list) and data and isinstance(data[0], list):
                traducido = "".join(
                    parte[0]
                    for parte in data[0]
                    if isinstance(parte, list) and parte and parte[0]
                ).strip()
                if traducido:
                    time.sleep(0.2)
                    return traducido
    except Exception as exc:
        print(f"⚠️ Traductor principal falló: {exc}")

    # 2) Respaldo gratuito sin API key: MyMemory.
    try:
        par = f"{'en' if origen == 'auto' else origen}|es"
        resp = requests.get(
            "https://api.mymemory.translated.net/get",
            params={"q": limpio, "langpair": par},
            headers=HEADERS,
            timeout=10,
        )
        if resp.status_code == 200:
            traducido = (
                resp.json().get("responseData", {}).get("translatedText") or ""
            ).strip()
            if traducido:
                time.sleep(0.2)
                return traducido
    except Exception as exc:
        print(f"⚠️ Traductor de respaldo falló: {exc}")

    return limpio


def limpiar_html(texto: str, max_len: int = 180) -> str:
    """Elimina etiquetas HTML, decodifica entidades y acorta de forma limpia."""
    sin_tags = re.sub(r"<[^>]+>", " ", texto or "")
    limpio = html.unescape(sin_tags)
    limpio = re.sub(r"\s+", " ", limpio).strip()
    if len(limpio) <= max_len:
        return limpio
    recorte = limpio[:max_len].rsplit(" ", 1)[0].rstrip(".,;:")
    return f"{recorte}..."


def slugify(texto: str, max_len: int = 48) -> str:
    """Genera un ID estable para documentos de Firestore."""
    norm = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode()
    slug = re.sub(r"[^a-zA-Z0-9]+", "-", norm.lower()).strip("-")
    return slug[:max_len] or "item"


def obtener_peliculas_itunes() -> list[dict]:
    """Películas familiares/animación en español de Chile sin API key."""
    resultados: list[dict] = []
    vistos: set[str] = set()
    for termino in ("animacion", "familia"):
        try:
            resp = requests.get(
                "https://itunes.apple.com/search",
                params={
                    "term": termino,
                    "country": "CL",
                    "entity": "movie",
                    "limit": 6,
                },
                headers=HEADERS,
                timeout=12,
            )
            if resp.status_code != 200:
                continue
            for item in resp.json().get("results", []):
                titulo = (item.get("trackName") or "").strip()
                if not titulo or titulo.lower() in vistos:
                    continue
                vistos.add(titulo.lower())
                ms = item.get("trackTimeMillis") or 0
                duracion = max(60, int(ms // 60000)) if ms else 95
                genero = (item.get("primaryGenreName") or "Familiar").strip()
                sinopsis_cruda = limpiar_html(
                    item.get("shortDescription")
                    or item.get("longDescription")
                    or f"Película de {genero} para ver tranquilo en casa."
                )
                sinopsis = traducir_a_espanol(sinopsis_cruda, origen="auto")
                resultados.append(
                    {
                        "id": f"pelicula-{slugify(titulo)}",
                        "titulo": titulo,
                        "descripcion": sinopsis,
                        "categoria": "peliculas",
                        "costo": "bajo",
                        "duracion_min": duracion,
                        "fuente": "iTunes Chile",
                        "enlace_url": item.get("trackViewUrl") or "",
                        "imagen_url": item.get("artworkUrl100") or "",
                        "verificada": True,
                        "actualizado": MES_ACTUAL,
                    }
                )
                if len(resultados) >= 6:
                    return resultados
        except Exception as exc:
            print(f"⚠️ Error consultando iTunes ({termino}): {exc}")
    return resultados


def obtener_peliculas_tmdb(api_key: str) -> list[dict]:
    """Opcional: películas familiares en español desde TMDB si hay API key."""
    resultados: list[dict] = []
    try:
        resp = requests.get(
            "https://api.themoviedb.org/3/discover/movie",
            params={
                "api_key": api_key,
                "language": "es-CL",
                "sort_by": "popularity.desc",
                "with_genres": "16,10751",  # Animación y Familia
                "include_adult": "false",
                "page": 1,
            },
            headers=HEADERS,
            timeout=12,
        )
        if resp.status_code != 200:
            return resultados
        for item in resp.json().get("results", [])[:6]:
            titulo = (item.get("title") or "").strip()
            if not titulo:
                continue
            sinopsis = limpiar_html(
                item.get("overview")
                or "Película familiar recomendada para ver a tu ritmo."
            )
            poster = item.get("poster_path")
            resultados.append(
                {
                    "id": f"pelicula-tmdb-{item.get('id')}",
                    "titulo": titulo,
                    "descripcion": sinopsis,
                    "categoria": "peliculas",
                    "costo": "bajo",
                    "duracion_min": 100,
                    "fuente": "TMDB",
                    "enlace_url": f"https://www.themoviedb.org/movie/{item.get('id')}",
                    "imagen_url": (
                        f"https://image.tmdb.org/t/p/w342{poster}" if poster else ""
                    ),
                    "verificada": True,
                    "actualizado": MES_ACTUAL,
                }
            )
    except Exception as exc:
        print(f"⚠️ Error consultando TMDB: {exc}")
    return resultados


def obtener_juegos_can_i_play_that() -> list[dict]:
    """Reseñas de videojuegos accesibles desde Can I Play That? (WordPress API)."""
    resultados: list[dict] = []
    try:
        resp = requests.get(
            "https://caniplaythat.com/wp-json/wp/v2/posts",
            params={"per_page": 6, "_fields": "id,title,excerpt,link"},
            headers=HEADERS,
            timeout=12,
        )
        if resp.status_code != 200:
            return resultados
        for post in resp.json():
            titulo_en = limpiar_html(
                post.get("title", {}).get("rendered", ""), 90
            )
            if not titulo_en:
                continue
            resumen_en = limpiar_html(
                post.get("excerpt", {}).get("rendered", ""), 160
            )
            titulo_es = traducir_a_espanol(titulo_en, origen="en")
            resumen_es = traducir_a_espanol(resumen_en, origen="en")
            resultados.append(
                {
                    "id": f"cipt-{post.get('id')}",
                    "titulo": titulo_es,
                    "descripcion": (
                        f"Guía de accesibilidad (Can I Play That?): {resumen_es}"
                    ),
                    "categoria": "videojuegos",
                    "costo": "bajo",
                    "duracion_min": 45,
                    "fuente": "Can I Play That?",
                    "enlace_url": post.get("link") or "",
                    "imagen_url": "",
                    "verificada": True,
                    "actualizado": MES_ACTUAL,
                }
            )
    except Exception as exc:
        print(f"⚠️ Error consultando Can I Play That?: {exc}")
    return resultados


def obtener_juegos_freetogame() -> list[dict]:
    """Videojuegos gratuitos tranquilos de navegador desde FreeToGame (sin key)."""
    resultados: list[dict] = []
    try:
        resp = requests.get(
            "https://www.freetogame.com/api/games",
            params={"platform": "browser", "sort-by": "popularity"},
            headers=HEADERS,
            timeout=12,
        )
        if resp.status_code != 200:
            return resultados
        for game in resp.json():
            genero = (game.get("genre") or "").strip()
            if genero.lower() in GENEROS_JUEGOS_EXCLUIDOS:
                continue
            titulo = (game.get("title") or "").strip()
            if not titulo:
                continue
            desc_en = limpiar_html(
                game.get("short_description")
                or f"Juego gratuito de {genero} para jugar en navegador."
            )
            genero_es = GENEROS_ES.get(
                genero.lower(), traducir_a_espanol(genero, origen="en")
            )
            desc_es = traducir_a_espanol(desc_en, origen="en")
            resultados.append(
                {
                    "id": f"juego-ftg-{game.get('id')}",
                    "titulo": titulo,
                    "descripcion": f"Juego gratuito ({genero_es}): {desc_es}",
                    "categoria": "videojuegos",
                    "costo": "gratis",
                    "duracion_min": 30,
                    "fuente": "FreeToGame",
                    "enlace_url": game.get("game_url") or "",
                    "imagen_url": game.get("thumbnail") or "",
                    "verificada": True,
                    "actualizado": MES_ACTUAL,
                }
            )
            if len(resultados) >= 5:
                break
    except Exception as exc:
        print(f"⚠️ Error consultando FreeToGame: {exc}")
    return resultados


def obtener_actividades_wikipedia() -> list[dict]:
    """Actividades culturales tranquilas en Chile desde Wikipedia ES (sin key)."""
    articulos = [
        ("Museo_Nacional_de_Bellas_Artes_(Chile)", "exterior", 60),
        ("Biblioteca_de_Santiago", "interior", 45),
        ("Parque_Bicentenario_(Santiago)", "exterior", 60),
        ("Centro_Cultural_Palacio_de_La_Moneda", "interior", 60),
    ]
    resultados: list[dict] = []
    for slug, categoria, duracion in articulos:
        try:
            resp = requests.get(
                f"https://es.wikipedia.org/api/rest_v1/page/summary/{slug}",
                headers=HEADERS,
                timeout=10,
            )
            if resp.status_code != 200:
                continue
            data = resp.json()
            titulo = (data.get("title") or "").strip()
            extracto = limpiar_html(data.get("extract") or "", 170)
            if not titulo or not extracto:
                continue
            resultados.append(
                {
                    "id": f"actividad-{slugify(titulo)}",
                    "titulo": titulo,
                    "descripcion": extracto,
                    "categoria": categoria,
                    "costo": "gratis",
                    "duracion_min": duracion,
                    "fuente": "Wikipedia ES",
                    "enlace_url": (
                        data.get("content_urls", {})
                        .get("desktop", {})
                        .get("page", "")
                    ),
                    "imagen_url": (data.get("thumbnail") or {}).get("source", ""),
                    "verificada": True,
                    "actualizado": MES_ACTUAL,
                }
            )
        except Exception as exc:
            print(f"⚠️ Error consultando Wikipedia ({slug}): {exc}")
    return resultados


def main() -> None:
    cred_raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT")
    if not cred_raw:
        raise RuntimeError(
            "Falta la variable de entorno FIREBASE_SERVICE_ACCOUNT."
        )

    cred = credentials.Certificate(json.loads(cred_raw))
    if not firebase_admin._apps:
        firebase_admin.initialize_app(cred)
    db = firestore.client()

    tmdb_key = os.environ.get("TMDB_API_KEY", "").strip()
    peliculas = (
        obtener_peliculas_tmdb(tmdb_key)
        if tmdb_key
        else obtener_peliculas_itunes()
    )
    juegos_accesibles = obtener_juegos_can_i_play_that()
    juegos_gratis = obtener_juegos_freetogame()
    actividades = obtener_actividades_wikipedia()

    todos = peliculas + juegos_accesibles + juegos_gratis + actividades
    if not todos:
        print("⚠️ No se obtuvieron registros nuevos; se mantiene el catálogo actual.")
        return

    batch = db.batch()
    for item in todos:
        doc_id = item.pop("id")
        doc_ref = db.collection("actividades").document(doc_id)
        batch.set(doc_ref, item, merge=True)
    batch.commit()

    print(
        f"🎉 Catálogo mensual actualizado en `actividades` ({MES_ACTUAL}): "
        f"{len(peliculas)} películas, {len(juegos_accesibles)} Can I Play That?, "
        f"{len(juegos_gratis)} FreeToGame, {len(actividades)} actividades."
    )


if __name__ == "__main__":
    main()
