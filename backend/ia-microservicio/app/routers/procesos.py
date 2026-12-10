"""Procesos periódicos. No son para personas: los llama un programador con un secreto compartido."""
import hmac
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Header, HTTPException

from app.auth import get_supabase
from app.config import Settings, get_settings
from app.procesos import ejecutar_ausencias
from app.supabase_client import SupabaseClient, SupabaseError

router = APIRouter(prefix="/procesos", tags=["procesos"])


def get_ahora() -> datetime:
    return datetime.now(timezone.utc)


def _gracia_min(fila: dict, respaldo: int) -> int:
    """Gracia que fijó el administrador (`configuracion.ausencias_gracia_min`); si falta o no es válida, la del servidor.
    0 es un valor válido (se revisa apenas termina la jornada), por eso no se usa `or`."""
    try:
        minutos = int(fila.get("ausencias_gracia_min"))
    except (TypeError, ValueError):
        return respaldo
    return minutos if minutos >= 0 else respaldo


@router.post("/ausencias")
async def ausencias(
    x_proceso_secreto: str | None = Header(default=None),
    sb: SupabaseClient = Depends(get_supabase),
    cfg: Settings = Depends(get_settings),
    ahora: datetime = Depends(get_ahora),
):
    """Genera las anomalías `sin_ingreso`, `sin_salida` y `sin_regreso_almuerzo` de las jornadas ya terminadas y
    pasa a `sin_justificar` las que vencieron. Se puede repetir sin duplicar nada."""
    if not cfg.procesos_secreto:
        raise HTTPException(503, "Los procesos periódicos están apagados: falta PROCESOS_SECRETO en el servidor")
    if not x_proceso_secreto or not hmac.compare_digest(x_proceso_secreto, cfg.procesos_secreto):
        raise HTTPException(401, "Secreto inválido")
    try:
        try:
            fila = await sb.configuracion()
        except SupabaseError:
            fila = {}   # si no se puede leer la configuración, el proceso sigue con la gracia del servidor
        gracia = _gracia_min(fila or {}, cfg.ausencias_gracia_min)
        return await ejecutar_ausencias(sb, ahora, gracia, cfg.ausencias_dias_atras)
    except SupabaseError as e:
        raise HTTPException(502, f"No se pudo completar el proceso: {e.message}")
