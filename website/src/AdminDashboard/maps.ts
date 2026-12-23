// Loads the Google Maps JavaScript API once, and describes the small part of it
// that the Map page uses (so we do not need any extra npm package).

export interface MapsLatLng {
  lat(): number
  lng(): number
}
export interface MapsClickEvent {
  latLng: MapsLatLng | null
}
export interface MapsListener {
  remove(): void
}
export interface LatLngLiteral {
  lat: number
  lng: number
}
export interface LatLngBoundsLiteral {
  north: number
  south: number
  east: number
  west: number
}
export interface MapsBounds {
  getNorthEast(): MapsLatLng
  getSouthWest(): MapsLatLng
}
export interface GMap {
  panTo(position: LatLngLiteral): void
  setZoom(zoom: number): void
  fitBounds(bounds: LatLngBoundsLiteral): void
  addListener(eventName: 'click', handler: (event: MapsClickEvent) => void): MapsListener
}
export interface GMarker {
  setMap(map: GMap | null): void
  addListener(eventName: 'click', handler: () => void): MapsListener
}
export interface GRectangle {
  setMap(map: GMap | null): void
  setBounds(bounds: LatLngBoundsLiteral): void
  getBounds(): MapsBounds | undefined
  setEditable(editable: boolean): void
}
export interface GoogleMapsApi {
  Map: new (element: HTMLElement, options: Record<string, unknown>) => GMap
  Marker: new (options: Record<string, unknown>) => GMarker
  Rectangle: new (options: Record<string, unknown>) => GRectangle
}

type MapsWindow = Window & {
  google?: { maps?: GoogleMapsApi }
  gm_authFailure?: () => void
  __campusMapsReady?: () => void
}

const authListeners = new Set<() => void>()

/** Called when Google refuses the key (wrong key, API not enabled, address not allowed...). */
export function watchMapsAuthFailure(listener: () => void): () => void {
  authListeners.add(listener)
  return () => {
    authListeners.delete(listener)
  }
}

let loading: Promise<GoogleMapsApi> | null = null

export function loadGoogleMaps(apiKey: string): Promise<GoogleMapsApi> {
  if (loading) return loading
  const w = window as MapsWindow

  loading = new Promise<GoogleMapsApi>((resolve, reject) => {
    if (w.google?.maps?.Map) {
      resolve(w.google.maps)
      return
    }
    w.gm_authFailure = () => authListeners.forEach((listener) => listener())
    w.__campusMapsReady = () => {
      if (w.google?.maps) resolve(w.google.maps)
      else reject(new Error('Google Maps loaded but is not available.'))
    }
    const script = document.createElement('script')
    script.src = `https://maps.googleapis.com/maps/api/js?key=${encodeURIComponent(apiKey)}&callback=__campusMapsReady&v=weekly`
    script.async = true
    script.onerror = () => reject(new Error('Could not load Google Maps. Check your internet connection.'))
    document.head.appendChild(script)
  })

  loading.catch(() => {
    loading = null
  })
  return loading
}