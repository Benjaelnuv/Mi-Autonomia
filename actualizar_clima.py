import os
import json
import requests
import firebase_admin
from firebase_admin import credentials, firestore
from datetime import datetime
from zoneinfo import ZoneInfo

# 1. Inicializar conexión con Firebase Admin SDK
cred_json = json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT"])
cred = credentials.Certificate(cred_json)
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)
db = firestore.client()

force_update = os.environ.get("FORCE_UPDATE", "false").lower() == "true"
local_hour = datetime.now(ZoneInfo("America/Santiago")).hour
if not force_update and local_hour not in (7, 19):
    print(
        f"Actualización omitida: hora local de Santiago {local_hour:02d}:00. "
        "Se esperaba 07:00 o 19:00."
    )
    raise SystemExit(0)

# 2. Lista completa de comunas de Santiago con sus coordenadas
comunas = [
    {"id": "cerrillos", "nombre": "Cerrillos", "lat": -33.5000, "lon": -70.7167},
    {"id": "cerro_navia", "nombre": "Cerro Navia", "lat": -33.4217, "lon": -70.7397},
    {"id": "conchali", "nombre": "Conchalí", "lat": -33.3833, "lon": -70.6833},
    {"id": "el_bosque", "nombre": "El Bosque", "lat": -33.5500, "lon": -70.6667},
    {"id": "estacion_central", "nombre": "Estación Central", "lat": -33.4500, "lon": -70.7000},
    {"id": "huechuraba", "nombre": "Huechuraba", "lat": -33.3667, "lon": -70.6333},
    {"id": "independencia", "nombre": "Independencia", "lat": -33.4167, "lon": -70.6667},
    {"id": "la_cisterna", "nombre": "La Cisterna", "lat": -33.5333, "lon": -70.6667},
    {"id": "la_florida", "nombre": "La Florida", "lat": -33.5167, "lon": -70.5833},
    {"id": "la_granja", "nombre": "La Granja", "lat": -33.5333, "lon": -70.6167},
    {"id": "la_pintana", "nombre": "La Pintana", "lat": -33.5833, "lon": -70.6333},
    {"id": "la_reina", "nombre": "La Reina", "lat": -33.4333, "lon": -70.5333},
    {"id": "las_condes", "nombre": "Las Condes", "lat": -33.4167, "lon": -70.5833},
    {"id": "lo_barnechea", "nombre": "Lo Barnechea", "lat": -33.3500, "lon": -70.5167},
    {"id": "lo_espejo", "nombre": "Lo Espejo", "lat": -33.5167, "lon": -70.6833},
    {"id": "lo_prado", "nombre": "Lo Prado", "lat": -33.4444, "lon": -70.7222},
    {"id": "macul", "nombre": "Macul", "lat": -33.4833, "lon": -70.6000},
    {"id": "maipu", "nombre": "Maipú", "lat": -33.5106, "lon": -70.7573},
    {"id": "nunoa", "nombre": "Ñuñoa", "lat": -33.4500, "lon": -70.6000},
    {"id": "pedro_aguirre_cerda", "nombre": "Pedro Aguirre Cerda", "lat": -33.4833, "lon": -70.6667},
    {"id": "penalolen", "nombre": "Peñalolén", "lat": -33.4833, "lon": -70.5500},
    {"id": "providencia", "nombre": "Providencia", "lat": -33.4333, "lon": -70.6167},
    {"id": "pudahuel", "nombre": "Pudahuel", "lat": -33.4400, "lon": -70.7600},
    {"id": "quilicura", "nombre": "Quilicura", "lat": -33.3667, "lon": -70.7333},
    {"id": "quinta_normal", "nombre": "Quinta Normal", "lat": -33.4333, "lon": -70.6833},
    {"id": "recoleta", "nombre": "Recoleta", "lat": -33.4000, "lon": -70.6333},
    {"id": "renca", "nombre": "Renca", "lat": -33.4000, "lon": -70.7167},
    {"id": "san_joaquin", "nombre": "San Joaquín", "lat": -33.5000, "lon": -70.6333},
    {"id": "san_miguel", "nombre": "San Miguel", "lat": -33.4833, "lon": -70.6500},
    {"id": "san_ramon", "nombre": "San Ramón", "lat": -33.5333, "lon": -70.6500},
    {"id": "santiago", "nombre": "Santiago", "lat": -33.4569, "lon": -70.6483},
    {"id": "vitacura", "nombre": "Vitacura", "lat": -33.3833, "lon": -70.5833},
    {"id": "puente_alto", "nombre": "Puente Alto", "lat": -33.6167, "lon": -70.5833},
    {"id": "san_bernardo", "nombre": "San Bernardo", "lat": -33.6000, "lon": -70.7000},
    {"id": "colina", "nombre": "Colina", "lat": -33.2000, "lon": -70.6833},
    {"id": "lampa", "nombre": "Lampa", "lat": -33.2833, "lon": -70.8833},
    {"id": "tiltil", "nombre": "Tiltil", "lat": -33.0833, "lon": -70.9333},
    {"id": "pirque", "nombre": "Pirque", "lat": -33.6333, "lon": -70.5667},
    {"id": "san_jose_de_maipo", "nombre": "San José de Maipo", "lat": -33.6333, "lon": -70.3500},
    {"id": "buin", "nombre": "Buin", "lat": -33.7333, "lon": -70.7500},
    {"id": "calera_de_tango", "nombre": "Calera de Tango", "lat": -33.6333, "lon": -70.7833},
    {"id": "paine", "nombre": "Paine", "lat": -33.8167, "lon": -70.7500},
    {"id": "alhue", "nombre": "Alhué", "lat": -34.0333, "lon": -71.1000},
    {"id": "curacavi", "nombre": "Curacaví", "lat": -33.4000, "lon": -71.1333},
    {"id": "maria_pinto", "nombre": "María Pinto", "lat": -33.5167, "lon": -71.1167},
    {"id": "melipilla", "nombre": "Melipilla", "lat": -33.6833, "lon": -71.2167},
    {"id": "san_pedro", "nombre": "San Pedro", "lat": -33.9000, "lon": -71.4667},
    {"id": "el_monte", "nombre": "El Monte", "lat": -33.6833, "lon": -70.9833},
    {"id": "isla_de_maipo", "nombre": "Isla de Maipo", "lat": -33.7500, "lon": -70.9000},
    {"id": "padre_hurtado", "nombre": "Padre Hurtado", "lat": -33.5667, "lon": -70.8167},
    {"id": "penaflor", "nombre": "Peñaflor", "lat": -33.6167, "lon": -70.9167},
    {"id": "talagante", "nombre": "Talagante", "lat": -33.6667, "lon": -70.9333},
]

print(f"Iniciando actualización para {len(comunas)} comunas...")

def recomendacion_clima(prob_lluvia, temp_max, temp_min):
    if prob_lluvia > 45:
        return (
            "Ponte polera manga larga, pantalón largo, chaqueta impermeable "
            "cerrada y zapatos cerrados. Lleva un paraguas en tu mano o mochila."
        )
    if temp_max >= 29:
        return (
            "Ponte polera manga corta, pantalón corto o liviano y zapatillas. "
            "Usa gorro para el sol, ponte bloqueador en cara y brazos, y lleva "
            "botella con agua."
        )
    if temp_min <= 5:
        return (
            "Ponte polera manga larga, polerón o chaleco encima y parka o "
            "chaqueta gruesa cerrada. Usa pantalón largo, calcetines gruesos, "
            "zapatos cerrados y bufanda en el cuello."
        )
    if temp_min <= 12:
        return (
            "Ponte polera, pantalón largo y zapatillas cerradas. Sal con "
            "polerón o chaqueta puesta en la mañana y guárdala en tu mochila "
            "si sale el sol en la tarde."
        )
    return (
        "Ponte polera y pantalón cómodo con zapatillas. Lleva un polerón o "
        "chaqueta liviana en tu mochila para ponértela si refresca en la tarde."
    )


# Open-Meteo permite enviar todas las coordenadas en una sola solicitud.
# Así evitamos que las solicitudes consecutivas se agoten por tiempo.
latitudes = ",".join(str(c["lat"]) for c in comunas)
longitudes = ",".join(str(c["lon"]) for c in comunas)
url = (
    "https://api.open-meteo.com/v1/forecast"
    f"?latitude={latitudes}&longitude={longitudes}"
    "&daily=temperature_2m_max,temperature_2m_min,"
    "precipitation_probability_max"
    "&timezone=America%2FSantiago&forecast_days=7"
)

try:
    response = requests.get(url, timeout=30)
    response.raise_for_status()
    respuestas = response.json()
    if not isinstance(respuestas, list) or len(respuestas) != len(comunas):
        raise ValueError(
            "La API no devolvió un resultado para cada comuna."
        )
except Exception as error:
    raise RuntimeError(
        f"No se pudo obtener el pronóstico de las comunas: {error}"
    ) from error

# Usamos un Batch para guardar todos los documentos juntos de forma ultra rápida
batch = db.batch()
actualizadas = 0
errores = []

for c, respuesta in zip(comunas, respuestas):
    try:
        daily = respuesta["daily"]
        pronostico = []
        for i, fecha in enumerate(daily["time"]):
            temp_max = daily["temperature_2m_max"][i]
            temp_min = daily["temperature_2m_min"][i]
            prob_lluvia = daily["precipitation_probability_max"][i]
            if None in (temp_max, temp_min, prob_lluvia, fecha):
                raise ValueError("La API devolvió datos incompletos.")

            mensaje = "Día agradable y templado."
            if prob_lluvia > 45:
                mensaje = "Probabilidad de precipitaciones. Lleva paraguas."
            elif temp_max >= 29:
                mensaje = "Día muy caluroso. Mantente hidratado."
            elif temp_min <= 5:
                mensaje = "Mañana muy fría. Abrígate bien."

            pronostico.append({
                "fecha": fecha,
                "prob_lluvia": prob_lluvia,
                "temp_max": temp_max,
                "temp_min": temp_min,
                "mensaje": mensaje,
                "recomendacion": recomendacion_clima(
                    prob_lluvia, temp_max, temp_min
                ),
            })

        hoy = pronostico[0]

        doc_data = {
            "comuna": c["nombre"],
            "fecha": hoy["fecha"],
            "prob_lluvia": hoy["prob_lluvia"],
            "temp_max": hoy["temp_max"],
            "temp_min": hoy["temp_min"],
            "mensaje": hoy["mensaje"],
            "pronostico": pronostico,
            "actualizado": firestore.SERVER_TIMESTAMP,
        }

        # Agregamos al lote de escritura
        doc_ref = db.collection("clima").document(c["id"])
        batch.set(doc_ref, doc_data)
        actualizadas += 1

    except Exception as e:
        print(f"⚠️ Error al obtener clima de {c['nombre']}: {e}")
        errores.append(c["id"])

# 3. Guardar todas las comunas en Firestore en una sola operación
if actualizadas:
    batch.commit()

if errores:
    raise RuntimeError(
        f"Fallaron {len(errores)} comunas: {', '.join(errores)}"
    )

print(f"🎉 ¡Éxito! Se actualizaron {actualizadas} comunas en Firestore.")
