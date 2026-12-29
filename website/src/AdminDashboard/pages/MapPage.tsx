// Super Admin map tools: see all preset pins, add / edit / delete a pin,
// and adjust the campus boundary. Uses Google Maps + the leader's pinService.
import { useEffect, useRef, useState } from 'react'
import type { ChangeEvent } from 'react'
import { pinService } from '../../Database'
import type { PresetPin } from '../../Database'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Chip, EmptyState, ErrorBox, Spinner } from '../components/Ui'
import { useAsync } from '../hooks/useAsync'
import { errorMessage } from '../format'
import { loadGoogleMaps, watchMapsAuthFailure } from '../maps'
import type { GMap, GMarker, GRectangle, GoogleMapsApi, LatLngLiteral } from '../maps'

const MAPS_KEY = String(import.meta.env.VITE_MAPS_API_KEY ?? '').trim()

function slugify(text: string): string {
  const slug = text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
  return slug || 'pin'
}

function uniqueId(blockName: string, existing: PresetPin[]): string {
  const taken = new Set(existing.map((p) => p.id))
  const base = slugify(blockName)
  let id = base
  for (let n = 2; taken.has(id); n += 1) id = `${base}-${n}`
  return id
}

type FormTarget = { kind: 'create'; position: LatLngLiteral } | { kind: 'edit'; pin: PresetPin }

function PinFormDialog({
  target,
  allPins,
  onClose,
  onSaved,
}: {
  target: FormTarget
  allPins: PresetPin[]
  onClose: () => void
  onSaved: (pinId: string) => void
}) {
  const editing = target.kind === 'edit' ? target.pin : null
  const [blockName, setBlockName] = useState(editing?.blockName ?? '')
  const [sectionTitle, setSectionTitle] = useState(editing?.sectionTitle ?? '')
  const [description, setDescription] = useState(editing?.description ?? '')
  const [lat, setLat] = useState(String(editing?.lat ?? (target.kind === 'create' ? target.position.lat.toFixed(6) : '')))
  const [lng, setLng] = useState(String(editing?.lng ?? (target.kind === 'create' ? target.position.lng.toFixed(6) : '')))
  const [images, setImages] = useState<string[]>(editing?.imageUrls ?? [])
  const [pinId] = useState(() => editing?.id ?? '')
  const [uploading, setUploading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const finalId = editing ? editing.id : pinId || uniqueId(blockName, allPins)

  const onFiles = async (e: ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files ?? [])
    e.target.value = ''
    if (files.length === 0) return
    if (!blockName.trim() && !editing) {
      setError('Please type the block name first, then add photos.')
      return
    }
    setUploading(true)
    setError(null)
    try {
      const urls: string[] = []
      for (const file of files) urls.push(await pinService.uploadPinImage(file, finalId))
      setImages((list) => [...list, ...urls])
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setUploading(false)
    }
  }

  const save = async () => {
    const latNum = Number(lat)
    const lngNum = Number(lng)
    if (!blockName.trim() || !sectionTitle.trim()) {
      setError('Block name and section title are required.')
      return
    }
    if (!Number.isFinite(latNum) || latNum < -90 || latNum > 90 || !Number.isFinite(lngNum) || lngNum < -180 || lngNum > 180) {
      setError('Latitude must be between -90 and 90, and longitude between -180 and 180.')
      return
    }
    setSaving(true)
    setError(null)
    try {
      if (editing) {
        await pinService.updatePresetPin(editing.id, {
          blockName,
          sectionTitle,
          description,
          lat: latNum,
          lng: lngNum,
          imageUrls: images,
        })
        onSaved(editing.id)
      } else {
        const created = await pinService.createPresetPin({
          id: finalId,
          blockName,
          sectionTitle,
          description,
          lat: latNum,
          lng: lngNum,
          imageUrls: images,
        })
        onSaved(created.id)
      }
    } catch (err) {
      setError(errorMessage(err))
      setSaving(false)
    }
  }

  return (
    <Modal
      title={editing ? 'Edit pin' : 'New pin'}
      subtitle={editing ? `ID: ${editing.id}` : `ID will be: ${finalId}`}
      onClose={saving ? () => undefined : onClose}
      width={540}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={saving}>
            Cancel
          </button>
          <button type="button" className="btn btn-primary" onClick={() => void save()} disabled={saving || uploading}>
            {saving ? 'Saving…' : 'Save pin'}
          </button>
        </>
      }
    >
      <label className="field">
        <span>Block name</span>
        <input value={blockName} onChange={(e) => setBlockName(e.target.value)} maxLength={80} placeholder="e.g. Block A" />
      </label>
      <label className="field">
        <span>Section title</span>
        <input value={sectionTitle} onChange={(e) => setSectionTitle(e.target.value)} maxLength={80} placeholder="e.g. Academic Resource Centre" />
      </label>
      <label className="field">
        <span>Description</span>
        <textarea rows={3} value={description} onChange={(e) => setDescription(e.target.value)} maxLength={500} />
      </label>
      <div className="map-coords">
        <label className="field">
          <span>Latitude</span>
          <input value={lat} onChange={(e) => setLat(e.target.value)} inputMode="decimal" />
        </label>
        <label className="field">
          <span>Longitude</span>
          <input value={lng} onChange={(e) => setLng(e.target.value)} inputMode="decimal" />
        </label>
      </div>

      <div className="field">
        <span>Photos</span>
        {images.length > 0 && (
          <ul className="pin-photos">
            {images.map((url) => (
              <li key={url}>
                <img src={url} alt="" loading="lazy" />
                <button type="button" className="icon-btn" aria-label="Remove photo" onClick={() => setImages((list) => list.filter((u) => u !== url))}>
                  <Icon name="close" size={14} />
                </button>
              </li>
            ))}
          </ul>
        )}
        <label className="btn btn-secondary btn-sm file-btn">
          <Icon name="image" size={16} /> {uploading ? 'Uploading…' : 'Add photos'}
          <input type="file" accept="image/*" multiple hidden disabled={uploading} onChange={(e) => void onFiles(e)} />
        </label>
      </div>

      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
    </Modal>
  )
}

export default function MapPage() {
  const [version, setVersion] = useState(0)
  const pins = useAsync(() => pinService.getPresetPins(), [version])
  const bounds = useAsync(() => pinService.getCampusBounds(), [version])

  const [api, setApi] = useState<GoogleMapsApi | null>(null)
  const [mapError, setMapError] = useState<string | null>(null)
  const [keyRejected, setKeyRejected] = useState(false)

  const [mode, setMode] = useState<'view' | 'add' | 'bounds'>('view')
  const [search, setSearch] = useState('')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [form, setForm] = useState<FormTarget | null>(null)
  const [toDelete, setToDelete] = useState<PresetPin | null>(null)
  const [boundsError, setBoundsError] = useState<string | null>(null)
  const [savingBounds, setSavingBounds] = useState(false)

  const containerRef = useRef<HTMLDivElement>(null)
  const mapRef = useRef<GMap | null>(null)
  const rectRef = useRef<GRectangle | null>(null)
  const markersRef = useRef<GMarker[]>([])
  const modeRef = useRef(mode)
  const clickRef = useRef<(position: LatLngLiteral) => void>(() => undefined)

  useEffect(() => {
    modeRef.current = mode
    clickRef.current = (position) => {
      setForm({ kind: 'create', position })
      setMode('view')
    }
  }, [mode])

  // 1) Load the Google Maps script.
  useEffect(() => {
    if (!MAPS_KEY) return
    let cancelled = false
    const stopWatching = watchMapsAuthFailure(() => setKeyRejected(true))
    loadGoogleMaps(MAPS_KEY).then(
      (loaded) => {
        if (!cancelled) setApi(loaded)
      },
      (err: unknown) => {
        if (!cancelled) setMapError(errorMessage(err))
      },
    )
    return () => {
      cancelled = true
      stopWatching()
    }
  }, [])

  const haveBounds = Boolean(bounds.data)

  // 2) Create the map (once the script and the campus boundary are ready).
  useEffect(() => {
    const element = containerRef.current
    const campus = bounds.data
    if (!api || !element || !campus || mapRef.current) return
    const map = new api.Map(element, {
      center: { lat: (campus.minLat + campus.maxLat) / 2, lng: (campus.minLng + campus.maxLng) / 2 },
      zoom: 17,
      mapTypeControl: true,
      streetViewControl: false,
      fullscreenControl: true,
    })
    map.fitBounds({ north: campus.maxLat, south: campus.minLat, east: campus.maxLng, west: campus.minLng })
    map.addListener('click', (event) => {
      if (modeRef.current !== 'add' || !event.latLng) return
      clickRef.current({ lat: event.latLng.lat(), lng: event.latLng.lng() })
    })
    rectRef.current = new api.Rectangle({
      map,
      bounds: { north: campus.maxLat, south: campus.minLat, east: campus.maxLng, west: campus.minLng },
      strokeColor: '#3f7c68',
      strokeOpacity: 0.9,
      strokeWeight: 2,
      fillColor: '#3f7c68',
      fillOpacity: 0.07,
      clickable: false,
      editable: false,
    })
    mapRef.current = map
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, haveBounds])

  // 3) Keep the pin markers in step with the data.
  useEffect(() => {
    const map = mapRef.current
    if (!api || !map || !pins.data) return
    for (const marker of markersRef.current) marker.setMap(null)
    markersRef.current = pins.data.map((pin) => {
      const marker = new api.Marker({ map, position: { lat: pin.lat, lng: pin.lng }, title: `${pin.blockName} · ${pin.sectionTitle}` })
      marker.addListener('click', () => setSelectedId(pin.id))
      return marker
    })
  }, [api, pins.data, haveBounds])

  // 4) Show the saved boundary again after a reload / cancel.
  useEffect(() => {
    const campus = bounds.data
    if (campus && rectRef.current) {
      rectRef.current.setBounds({ north: campus.maxLat, south: campus.minLat, east: campus.maxLng, west: campus.minLng })
    }
  }, [bounds.data])

  // 5) The boundary rectangle can only be dragged in "bounds" mode.
  useEffect(() => {
    rectRef.current?.setEditable(mode === 'bounds')
  }, [mode, haveBounds])

  const selectPin = (pin: PresetPin) => {
    setSelectedId(pin.id)
    mapRef.current?.panTo({ lat: pin.lat, lng: pin.lng })
    mapRef.current?.setZoom(19)
  }

  const saveBounds = async () => {
    const rect = rectRef.current?.getBounds()
    if (!rect) return
    setSavingBounds(true)
    setBoundsError(null)
    try {
      await pinService.updateCampusBounds({
        minLat: rect.getSouthWest().lat(),
        maxLat: rect.getNorthEast().lat(),
        minLng: rect.getSouthWest().lng(),
        maxLng: rect.getNorthEast().lng(),
      })
      setMode('view')
      setVersion((v) => v + 1)
    } catch (err) {
      setBoundsError(errorMessage(err))
    } finally {
      setSavingBounds(false)
    }
  }

  const cancelBounds = () => {
    const campus = bounds.data
    if (campus && rectRef.current) {
      rectRef.current.setBounds({ north: campus.maxLat, south: campus.minLat, east: campus.maxLng, west: campus.minLng })
    }
    setBoundsError(null)
    setMode('view')
  }

  if (!MAPS_KEY) {
    return (
      <section className="card">
        <EmptyState
          icon="map"
          title="Map key not found"
          text="Add VITE_MAPS_API_KEY=your-key to website/.env, save it, then stop and start npm run dev again."
        />
      </section>
    )
  }

  const q = search.trim().toLowerCase()
  const visible = (pins.data ?? []).filter(
    (p) => !q || p.blockName.toLowerCase().includes(q) || p.sectionTitle.toLowerCase().includes(q) || p.id.toLowerCase().includes(q),
  )
  const loadError = pins.error ?? bounds.error ?? mapError
  const ready = Boolean(api && pins.data && bounds.data)

  return (
    <div className="map-page">
      <section className="card map-toolbar">
        <div>
          <h2>Campus map</h2>
          <p className="muted">
            {pins.data ? `${pins.data.length} preset pin${pins.data.length === 1 ? '' : 's'}` : 'Loading pins…'} · the green box is the campus
            boundary used to check report locations.
          </p>
        </div>
        <div className="map-actions">
          {mode === 'bounds' ? (
            <>
              <button type="button" className="btn btn-secondary" onClick={cancelBounds} disabled={savingBounds}>
                Cancel
              </button>
              <button type="button" className="btn btn-primary" onClick={() => void saveBounds()} disabled={savingBounds}>
                {savingBounds ? 'Saving…' : 'Save boundary'}
              </button>
            </>
          ) : (
            <>
              <button type="button" className={mode === 'add' ? 'btn btn-primary' : 'btn btn-secondary'} onClick={() => setMode(mode === 'add' ? 'view' : 'add')} disabled={!ready}>
                <Icon name="plus" size={16} /> {mode === 'add' ? 'Click on the map…' : 'Add pin'}
              </button>
              <button type="button" className="btn btn-secondary" onClick={() => setMode('bounds')} disabled={!ready}>
                Edit campus boundary
              </button>
            </>
          )}
        </div>
      </section>

      {mode === 'add' && <p className="form-ok">Click the spot on the map where the new pin should go.</p>}
      {mode === 'bounds' && <p className="form-ok">Drag the corners or sides of the green box, then press Save boundary.</p>}
      {boundsError && (
        <p className="form-error" role="alert">
          {boundsError}
        </p>
      )}
      {keyRejected && (
        <p className="form-error" role="alert">
          Google rejected the map key. In Google Cloud, make sure “Maps JavaScript API” is enabled, billing is on, and the key allows
          http://localhost:5173/* (and your Vercel address later).
        </p>
      )}

      {loadError ? (
        <ErrorBox message={loadError} onRetry={() => setVersion((v) => v + 1)} />
      ) : (
        <div className="map-layout">
          <aside className="card map-side">
            <label className="search">
              <Icon name="search" size={18} />
              <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search pins…" aria-label="Search pins" />
            </label>
            {!pins.data ? (
              <Spinner />
            ) : visible.length === 0 ? (
              <p className="muted center-text">{q ? 'No pins match.' : 'No pins yet. Press “Add pin”.'}</p>
            ) : (
              <ul className="pin-list">
                {visible.map((pin) => (
                  <li key={pin.id} className={pin.id === selectedId ? 'pin-item active' : 'pin-item'}>
                    <button type="button" className="pin-main" onClick={() => selectPin(pin)}>
                      {pin.imageUrls[0] ? <img src={pin.imageUrls[0]} alt="" loading="lazy" /> : <span className="pin-thumb"><Icon name="map" size={18} /></span>}
                      <span>
                        <strong>{pin.blockName}</strong>
                        <small>{pin.sectionTitle}</small>
                      </span>
                    </button>
                    {pin.id === selectedId && (
                      <div className="pin-detail">
                        {pin.description && <p>{pin.description}</p>}
                        <small className="muted">
                          {pin.lat.toFixed(6)}, {pin.lng.toFixed(6)} · {pin.imageUrls.length} photo{pin.imageUrls.length === 1 ? '' : 's'}
                        </small>
                        <div className="pin-actions">
                          <button type="button" className="btn btn-secondary btn-sm" onClick={() => setForm({ kind: 'edit', pin })}>
                            Edit
                          </button>
                          <button type="button" className="btn btn-danger-ghost btn-sm" onClick={() => setToDelete(pin)}>
                            <Icon name="trash" size={14} /> Delete
                          </button>
                        </div>
                      </div>
                    )}
                  </li>
                ))}
              </ul>
            )}
            {bounds.data && (
              <div className="bounds-facts">
                <Chip>Campus boundary</Chip>
                <small>
                  Lat {bounds.data.minLat.toFixed(5)} to {bounds.data.maxLat.toFixed(5)}
                  <br />
                  Lng {bounds.data.minLng.toFixed(5)} to {bounds.data.maxLng.toFixed(5)}
                </small>
              </div>
            )}
          </aside>

          <div className="card map-box">
            <div ref={containerRef} className="map-canvas" />
            {!ready && (
              <div className="map-overlay">
                <Spinner label="Loading map…" />
              </div>
            )}
          </div>
        </div>
      )}

      {form && (
        <PinFormDialog
          key={form.kind === 'edit' ? form.pin.id : 'new'}
          target={form}
          allPins={pins.data ?? []}
          onClose={() => setForm(null)}
          onSaved={(id) => {
            setForm(null)
            setSelectedId(id)
            setVersion((v) => v + 1)
          }}
        />
      )}

      {toDelete && (
        <ConfirmDialog
          title="Delete this pin?"
          danger
          confirmLabel="Delete pin"
          message={
            <>
              <p>
                <strong>{toDelete.blockName}</strong> · {toDelete.sectionTitle}
              </p>
              <p className="muted">Students will no longer see it as a preset location. Old reports keep their saved location.</p>
            </>
          }
          onCancel={() => setToDelete(null)}
          onConfirm={async () => {
            await pinService.deletePresetPin(toDelete.id)
            setToDelete(null)
            setSelectedId(null)
            setVersion((v) => v + 1)
          }}
        />
      )}
    </div>
  )
}
