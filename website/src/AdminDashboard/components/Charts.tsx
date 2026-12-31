// Simple charts drawn with plain SVG / CSS (no chart library needed).
import type { ReactNode } from 'react'

export interface Segment {
  label: string
  value: number
  /** any CSS colour, e.g. "var(--st-resolved)" */
  color: string
}

export function DonutChart({
  segments,
  centerLabel,
  size = 168,
}: {
  segments: Segment[]
  centerLabel: string
  size?: number
}) {
  const total = segments.reduce((sum, s) => sum + s.value, 0)
  const stroke = 20
  const radius = (size - stroke) / 2
  const circumference = 2 * Math.PI * radius
  let offset = 0

  return (
    <div className="donut">
      <svg
        width={size}
        height={size}
        viewBox={`0 0 ${size} ${size}`}
        role="img"
        aria-label={`${centerLabel}: ${segments.map((s) => `${s.label} ${s.value}`).join(', ')}`}
      >
        <circle cx={size / 2} cy={size / 2} r={radius} fill="none" stroke="var(--outline)" strokeWidth={stroke} />
        {total > 0 &&
          segments.map((s) => {
            const length = (s.value / total) * circumference
            const circle = (
              <circle
                key={s.label}
                cx={size / 2}
                cy={size / 2}
                r={radius}
                fill="none"
                stroke={s.color}
                strokeWidth={stroke}
                strokeDasharray={`${length} ${circumference - length}`}
                strokeDashoffset={-offset}
                transform={`rotate(-90 ${size / 2} ${size / 2})`}
              />
            )
            offset += length
            return s.value > 0 ? circle : null
          })}
        <text x="50%" y="48%" textAnchor="middle" className="donut-total">
          {total}
        </text>
        <text x="50%" y="62%" textAnchor="middle" className="donut-label">
          {centerLabel}
        </text>
      </svg>
      <ul className="legend">
        {segments.map((s) => (
          <li key={s.label}>
            <span className="legend-dot" style={{ background: s.color }} />
            <span>{s.label}</span>
            <strong>{s.value}</strong>
          </li>
        ))}
      </ul>
    </div>
  )
}

export function StackedBar({ segments }: { segments: Segment[] }) {
  const total = segments.reduce((sum, s) => sum + s.value, 0)
  return (
    <div>
      <div className="stackbar" role="img" aria-label={segments.map((s) => `${s.label} ${s.value}`).join(', ')}>
        {total === 0 ? (
          <span className="stackbar-empty" />
        ) : (
          segments
            .filter((s) => s.value > 0)
            .map((s) => (
              <span
                key={s.label}
                style={{ width: `${(s.value / total) * 100}%`, background: s.color }}
                title={`${s.label}: ${s.value}`}
              />
            ))
        )}
      </div>
      <ul className="legend legend-row">
        {segments.map((s) => (
          <li key={s.label}>
            <span className="legend-dot" style={{ background: s.color }} />
            <span>{s.label}</span>
            <strong>{s.value}</strong>
          </li>
        ))}
      </ul>
    </div>
  )
}

export interface BarItem {
  label: ReactNode
  value: number
  /** shown darker on top of the bar, e.g. "resolved" part of "total" */
  secondary?: number
  note?: string
}

export function BarList({
  items,
  primaryName,
  secondaryName,
}: {
  items: BarItem[]
  primaryName: string
  secondaryName?: string
}) {
  const max = Math.max(1, ...items.map((i) => i.value))
  return (
    <div>
      <ul className="bars">
        {items.map((item, index) => (
          <li key={index}>
            <div className="bars-head">
              <span>{item.label}</span>
              <span className="bars-num">
                {item.secondary !== undefined ? `${item.secondary} / ${item.value}` : item.value}
              </span>
            </div>
            <div className="bars-track">
              <span className="bars-fill" style={{ width: `${(item.value / max) * 100}%` }}>
                {item.secondary !== undefined && (
                  <span
                    className="bars-fill-2"
                    style={{ width: item.value ? `${(item.secondary / item.value) * 100}%` : '0%' }}
                  />
                )}
              </span>
            </div>
            {item.note && <p className="bars-note">{item.note}</p>}
          </li>
        ))}
      </ul>
      <ul className="legend legend-row">
        <li>
          <span className="legend-dot" style={{ background: 'var(--mint-strong)' }} />
          <span>{primaryName}</span>
        </li>
        {secondaryName && (
          <li>
            <span className="legend-dot" style={{ background: 'var(--primary)' }} />
            <span>{secondaryName}</span>
          </li>
        )}
      </ul>
    </div>
  )
}
