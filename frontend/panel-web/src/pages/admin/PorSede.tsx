import type { EstadoHoy } from './estadoHoy'
import { panel } from './PiezasReporte'

/**
 * «Por sede»: cuántas personas están en jornada en cada sede frente a las que deben marcar hoy.
 * Vive junto a «Requiere atención» para que las dos columnas del Dashboard queden parejas. No sale si nadie debe marcar hoy.
 */
export function PorSede({ estado }: { estado: EstadoHoy | null }) {
  if (!estado || estado.esperadas === 0 || estado.por_sede.length === 0) return null
  return (
    <section aria-label="Por sede" className={`${panel} px-5 pb-3 pt-4`}>
      <h3 className="flex items-center gap-2.5 text-[15px] font-extrabold text-marino after:h-px after:flex-1 after:bg-borde-suave">Por sede</h3>
      <ul className="mt-1">
        {estado.por_sede.map((s) => {
          const pct = s.esperadas > 0 ? Math.round((s.presentes / s.esperadas) * 100) : 0
          return (
            <li key={s.sede_id} className="grid grid-cols-[minmax(0,1fr)_3rem_auto] items-center gap-x-3.5 gap-y-1 py-2 text-[13px] font-bold sm:grid-cols-[7.5rem_minmax(0,1fr)_3rem_7rem]">
              <span className="truncate font-extrabold text-marino" title={s.sede}>{s.sede}</span>
              <span role="img" aria-label={`${s.presentes} de ${s.esperadas} en jornada`} className="order-last col-span-3 h-2 overflow-hidden rounded-full bg-lienzo sm:order-none sm:col-span-1">
                <span className="block h-full rounded-full bg-ok" style={{ width: `${pct}%` }} />
              </span>
              <span className="text-right font-extrabold text-marino">{s.presentes}/{s.esperadas}</span>
              <span className={`text-xs ${s.sin_ingreso > 0 ? 'font-extrabold text-error' : 'font-semibold text-texto-suave'}`}>
                {s.sin_ingreso > 0 ? `${s.sin_ingreso} sin ingreso` : 'Sin pendientes'}
              </span>
            </li>
          )
        })}
      </ul>
    </section>
  )
}
