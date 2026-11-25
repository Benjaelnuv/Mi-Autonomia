import os
import json
from datetime import datetime
import requests
import firebase_admin
from firebase_admin import credentials, firestore

# 1. Conexión a Firebase
cred_json = json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT"])
cred = credentials.Certificate(cred_json)
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)
db = firestore.client()

anio_actual = datetime.now().year
headers = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
}

feriados_data = []

# 2. Intentar consultar la API oficial de Gobierno Digital
try:
    url_gob = f"https://apis.digital.gob.cl/fl/feriados/{anio_actual}"
    res = requests.get(url_gob, headers=headers, timeout=10)
    if res.status_code == 200 and isinstance(res.json(), list):
        for item in res.json():
            feriados_data.append({
                "fecha": item["fecha"],
                "titulo": item["nombre"]
            })
        print(f"✅ Obtenidos {len(feriados_data)} feriados desde apis.digital.gob.cl")
except Exception as e:
    print(f"⚠️ Falló API de Gobierno Digital: {e}")

# 3. Si no hay datos, intentar con devschile
if not feriados_data:
    try:
        url_devs = f"https://feriados.devschile.cl/api/holidays/{anio_actual}"
        res = requests.get(url_devs, headers=headers, timeout=10)
        data = res.json()
        lista = data if isinstance(data, list) else data.get("data", [])
        for item in lista:
            if isinstance(item, dict):
                feriados_data.append({
                    "fecha": item.get("date") or item.get("fecha"),
                    "titulo": item.get("title") or item.get("nombre")
                })
        print(f"✅ Obtenidos {len(feriados_data)} feriados desde devschile")
    except Exception as e:
        print(f"⚠️ Falló devschile: {e}")

# 4. Respaldo oficial garantizado (por si internet o las APIs están caídas)
if not feriados_data:
    print("ℹ️ Usando calendario oficial legal de Chile como respaldo...")
    feriados_data = [
        {"fecha": f"{anio_actual}-01-01", "titulo": "Año Nuevo"},
        {"fecha": f"{anio_actual}-04-03", "titulo": "Viernes Santo"},
        {"fecha": f"{anio_actual}-04-04", "titulo": "Sábado Santo"},
        {"fecha": f"{anio_actual}-05-01", "titulo": "Día Nacional del Trabajo"},
        {"fecha": f"{anio_actual}-05-21", "titulo": "Día de las Glorias Navales"},
        {"fecha": f"{anio_actual}-06-20", "titulo": "Día Nacional de los Pueblos Indígenas"},
        {"fecha": f"{anio_actual}-06-29", "titulo": "San Pedro y San Pablo"},
        {"fecha": f"{anio_actual}-07-16", "titulo": "Día de la Virgen del Carmen"},
        {"fecha": f"{anio_actual}-08-15", "titulo": "Asunción de la Virgen"},
        {"fecha": f"{anio_actual}-09-18", "titulo": "Fiestas Patrias"},
        {"fecha": f"{anio_actual}-09-19", "titulo": "Día de las Glorias del Ejército"},
        {"fecha": f"{anio_actual}-10-12", "titulo": "Encuentro de Dos Mundos"},
        {"fecha": f"{anio_actual}-10-31", "titulo": "Día de las Iglesias Evangélicas"},
        {"fecha": f"{anio_actual}-11-01", "titulo": "Día de Todos los Santos"},
        {"fecha": f"{anio_actual}-12-08", "titulo": "Inmaculada Concepción"},
        {"fecha": f"{anio_actual}-12-25", "titulo": "Navidad"}
    ]

# 5. Guardar en Firestore con la estructura exacta acordada
batch = db.batch()
guardados = 0

for item in feriados_data:
    fecha_str = item["fecha"]
    titulo = item["titulo"]
    fecha_dt = datetime.strptime(fecha_str, "%Y-%m-%d")

    doc_data = {
        "titulo": titulo,
        "fecha": fecha_dt,
        "tipo": "feriado",
        "pictograma": "celebration"
    }

    doc_ref = db.collection("eventos_globales").document(fecha_str)
    batch.set(doc_ref, doc_data)
    guardados += 1

batch.commit()
print(f"🎉 ¡Éxito total! Se sincronizaron {guardados} feriados oficiales en eventos_globales.")
