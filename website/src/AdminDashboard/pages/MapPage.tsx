import { EmptyState } from '../components/Ui'

// Placeholder: the Super Admin map tools are not finalised yet.
// Wrapper functions already available later: pinService.getPresetPins / createPresetPin /
// updatePresetPin / deletePresetPin / uploadPinImage / getCampusBounds / updateCampusBounds.
export default function MapPage() {
  return (
    <section className="card">
      <EmptyState
        icon="map"
        title="Map management is coming soon"
        text="Super Admins will add, edit and remove preset pins and adjust the campus boundary here."
      />
    </section>
  )
}
