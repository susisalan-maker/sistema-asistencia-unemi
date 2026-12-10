import { supabase } from '../../lib/supabase'
import type { EstadoPersona } from './estadoHoy'

// «Hoy en vivo»: quiénes están en cada estado. Lo calcula la base (función `personas_hoy`, migración 0024) con el mismo
// criterio que `estado_hoy`, así los nombres siempre coinciden con los contadores. Es un complemento: si falla, los
// contadores siguen funcionando y solo faltan los nombres.

export interface PersonaHoy {
  estado: EstadoPersona
  nombre: string
  sede: string | null
  /** «08:00» */
  jornada_inicio: string
  /** Su última marcación de hoy (ISO) o null si todavía no marcó. */
  ultima_hora: string | null
}

const ESTADOS: EstadoPersona[] = ['en_jornada', 'en_almuerzo', 'salio', 'por_llegar', 'sin_ingreso']
const texto = (v: unknown): string | null => (typeof v === 'string' && v ? v : null)

/** Lo que devuelve la base, limpio: se descarta lo que no tenga un estado conocido. */
export function leerPersonasHoy(crudo: unknown): PersonaHoy[] {
  if (!Array.isArray(crudo)) return []
  return crudo.flatMap((x): PersonaHoy[] => {
    if (!x || typeof x !== 'object') return []
    const r = x as Record<string, unknown>
    const estado = ESTADOS.find((e) => e === r.estado)
    if (!estado) return []
    return [{ estado, nombre: texto(r.nombre) ?? 'Persona sin nombre', sede: texto(r.sede), jornada_inicio: texto(r.jornada_inicio) ?? '', ultima_hora: texto(r.ultima_hora) }]
  })
}

/** Agrupa a las personas por estado. */
export function agruparPorEstado(personas: PersonaHoy[]): Record<EstadoPersona, PersonaHoy[]> {
  const g: Record<EstadoPersona, PersonaHoy[]> = { en_jornada: [], en_almuerzo: [], salio: [], por_llegar: [], sin_ingreso: [] }
  for (const p of personas) g[p.estado].push(p)
  return g
}

/** Pide a la base quién está en cada estado hoy. Lanza un error si falla. */
export async function consultarPersonasHoy(): Promise<PersonaHoy[]> {
  const { data, error } = await supabase.rpc('personas_hoy')
  if (error) throw error
  return leerPersonasHoy(data)
}
