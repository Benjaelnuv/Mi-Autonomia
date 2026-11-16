import os
import json
import requests
from datetime import datetime
import firebase_admin
from firebase_admin import credentials, firestore

# 1. Conexión a Firebase
cred_json = json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT"])
cred = credentials.Certificate(cred_json)
# Si ya se inicializó en el mismo proceso se omite, sino:
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)
db = firestore.client()

# 2. Consultar feriados del año a la API de devschile
anio_actual = datetime.now().year
url = f"https://feriados.devschile.cl/api/holidays/{anio_actual}"

try:
    response = requests.get(url, timeout=10).json()
    feriados = response.get("data", response) if isinstance(response, dict) else response

    batch = db.batch()
    total = 0

    for f in feriados:
        fecha_str = f["date"]  # Ej: "2026-01-01"
        fecha_dt = datetime.strptime(fecha_str, "%Y-%m-%d")

        doc_data = {
            "titulo": f["title"],
            "fecha": fecha_dt, # Firestore lo guarda automáticamente como Timestamp
            "tipo": "feriado",
            "pictograma": "celebration"
        }

        # Usamos la fecha como ID del documento (ej: '2026-01-01') para no duplicar feriados
        doc_ref = db.collection("eventos_globales").document(fecha_str)
        batch.set(doc_ref, doc_data)
        total += 1

    batch.commit()
    print(f"🎉 ¡Éxito! Se sincronizaron {total} feriados oficiales de Chile en eventos_globales.")

except Exception as e:
    print(f"❌ Error al consultar la API de feriados: {e}")
