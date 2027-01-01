import { useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../AdminDashboard/auth/auth'
import { homeFor } from '../AdminDashboard/auth/routes'
import Icon from '../AdminDashboard/components/Icons'
import { useTheme } from '../AdminDashboard/useTheme'
import InstructionManualModal from './InstructionManualModal'
import type { ManualTab } from './InstructionManualModal'
import './landing.css'

const GITHUB_RELEASES_PAGE =
  'https://github.com/Casterk017/Mobile-App-Development-Assignment-Group-12/releases'
const DEFAULT_APK_URL = `${GITHUB_RELEASES_PAGE}/latest/download/app-release.apk`

const APK_DOWNLOAD_URL =
  String(import.meta.env.VITE_APK_DOWNLOAD_URL ?? '').trim() || DEFAULT_APK_URL
const APK_VERSION =
  String(import.meta.env.VITE_APK_VERSION ?? '').trim() || 'Latest Release'

export default function LandingPage() {
  const { mode, toggle } = useTheme()
  const { profile, loading } = useAuth()
  const [manualTab, setManualTab] = useState<ManualTab | null>(null)
  const staffDestination = !loading && profile ? homeFor(profile.role) : '/login'
  const staffActionLabel = !loading && profile ? 'Open Dashboard' : 'Admin Sign In'

  return (
    <div className="landing-page">
      <header className="landing-header">
        <div className="landing-container landing-header-inner">
          <Link to="/" className="landing-brand">
            <span className="landing-brand-mark">
              <Icon name="shield" size={20} />
            </span>
            <div>
              <strong>CampusSafe</strong>
              <span>UTS Campus Safety</span>
            </div>
          </Link>

          <nav className="landing-nav" aria-label="Primary">
            <a href="#download" className="landing-nav-link">
              Download App
            </a>
            <button
              type="button"
              className="landing-nav-link landing-nav-btn"
              onClick={() => setManualTab('android')}
            >
              User Manual
            </button>
            <button
              type="button"
              className="icon-btn"
              onClick={toggle}
              aria-label={mode === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
              title={mode === 'dark' ? 'Light mode' : 'Dark mode'}
            >
              <Icon name={mode === 'dark' ? 'sun' : 'moon'} size={18} />
            </button>
            <Link to={staffDestination} className="btn btn-primary landing-header-cta">
              {staffActionLabel}
            </Link>
          </nav>
        </div>
      </header>

      <main className="landing-container landing-main">
        {/* Hero */}
        <section className="landing-hero">
          <div className="landing-hero-copy">
            <p className="landing-eyebrow">UNIVERSITY OF TECHNOLOGY SARAWAK</p>
            <h1>A safer UTS campus, together.</h1>
            <p className="landing-lead">
              Report campus safety, maintenance, cleanliness, and parking issues from your
              Android phone—connected directly to UTS department teams in real time.
            </p>
            <div className="landing-hero-actions">
              <a
                href={APK_DOWNLOAD_URL}
                className="btn btn-light landing-cta-btn"
                rel="noopener noreferrer"
              >
                <svg
                  width="18"
                  height="18"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  aria-hidden="true"
                >
                  <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
                  <polyline points="7 10 12 15 17 10" />
                  <line x1="12" y1="15" x2="12" y2="3" />
                </svg>
                Download Android APK
              </a>
              <Link to={staffDestination} className="btn landing-hero-secondary">
                {staffActionLabel}
              </Link>
            </div>
            <p className="landing-hero-note">
              <strong>Note:</strong> This web portal is strictly for Campus Admins &amp; Super
              Admin. Students sign up and submit reports inside the Android app.
            </p>
          </div>
        </section>

        {/* Dual Portal Cards */}
        <section id="download" className="landing-portals" aria-label="Choose your platform">
          <article className="card landing-portal-card landing-portal-featured">
            <div className="landing-portal-head">
              <span className="landing-badge">For UTS Students</span>
              <span className="landing-version-pill">{APK_VERSION} · Android 8.0+</span>
            </div>
            <h2>Download the CampusSafe Android App</h2>
            <p className="muted">
              Student sign-up, incident reporting, interactive campus map pins, community chat,
              and contribution rankings live exclusively in the Android mobile app.
            </p>

            <div className="landing-portal-actions">
              <a
                href={APK_DOWNLOAD_URL}
                className="btn btn-primary landing-cta-btn"
                rel="noopener noreferrer"
              >
                <svg
                  width="18"
                  height="18"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  aria-hidden="true"
                >
                  <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
                  <polyline points="7 10 12 15 17 10" />
                  <line x1="12" y1="15" x2="12" y2="3" />
                </svg>
                Download app-release.apk
              </a>
              <button
                type="button"
                className="btn btn-secondary landing-cta-btn"
                onClick={() => setManualTab('android')}
              >
                <Icon name="reports" size={16} />
                Instruction Manual
              </button>
              <a
                href={GITHUB_RELEASES_PAGE}
                target="_blank"
                rel="noopener noreferrer"
                className="link-btn"
              >
                View all releases on GitHub ↗
              </a>
            </div>

            <ol className="landing-steps">
              <li>
                <strong>Download the APK</strong> on your Android phone using the button above.
              </li>
              <li>
                <strong>Allow installation</strong> from your browser when Android prompts for
                permission, then install <code>app-release.apk</code>.
              </li>
              <li>
                <strong>Create your student account</strong> inside the app using your email to
                start reporting and earning contribution points.
              </li>
            </ol>
          </article>

          <article className="card landing-portal-card">
            <div className="landing-portal-head">
              <span className="landing-badge landing-badge-staff">Admin Only · Web Portal</span>
            </div>
            <h2>Campus Staff &amp; Super Admin Login</h2>
            <p className="muted">
              Manage incoming incident reports, update resolution timelines, monitor live campus
              chat, and oversee campus map pins and accounts.
            </p>

            <div className="landing-admin-notice" role="note">
              <Icon name="shield" size={18} />
              <span>
                <strong>Website access is restricted to administrators only.</strong> Student
                accounts cannot sign in here—please download the Android app to sign up or log
                in as a student.
              </span>
            </div>

            <ul className="landing-dept-list">
              <li>
                <strong>Facilities</strong> · Lighting, equipment &amp; door access
              </li>
              <li>
                <strong>Cleaner</strong> · Cleanliness &amp; campus environment
              </li>
              <li>
                <strong>Parking</strong> · Parking violations &amp; lane obstructions
              </li>
              <li>
                <strong>Security</strong> · Campus safety &amp; security threats
              </li>
            </ul>

            <div className="landing-portal-actions">
              <Link to={staffDestination} className="btn btn-primary btn-block">
                {staffActionLabel === 'Open Dashboard'
                  ? 'Open Admin Dashboard'
                  : 'Go to Admin Login'}
              </Link>
              <button
                type="button"
                className="link-btn"
                onClick={() => setManualTab('web')}
              >
                View Admin Portal Guide
              </button>
            </div>
          </article>
        </section>

        {/* Feature Highlights */}
        <section className="landing-features" aria-label="Platform capabilities">
          <div className="landing-section-head">
            <h2>Built for UTS Campus Operations</h2>
            <p className="muted">
              One synchronized platform connecting students on mobile with department teams on
              web.
            </p>
          </div>
          <div className="landing-feature-grid">
            <div className="card landing-feature-item">
              <span className="landing-feature-icon">
                <Icon name="map" size={20} />
              </span>
              <h3>Interactive UTS Map</h3>
              <p className="muted">
                19 preset UTS campus locations with privacy-safe pin summaries and expandable
                campus GPS bounds.
              </p>
            </div>
            <div className="card landing-feature-item">
              <span className="landing-feature-icon">
                <Icon name="reports" size={20} />
              </span>
              <h3>GPS-Verified Reports</h3>
              <p className="muted">
                Attach multiple photos, capture opt-in on-site GPS verification, and follow
                every status update in real time.
              </p>
            </div>
            <div className="card landing-feature-item">
              <span className="landing-feature-icon">
                <Icon name="trophy" size={20} />
              </span>
              <h3>Contribution Rankings</h3>
              <p className="muted">
                Verified resolved reports automatically award monthly and all-time community
                points—no spam farming.
              </p>
            </div>
            <div className="card landing-feature-item">
              <span className="landing-feature-icon">
                <Icon name="chat" size={20} />
              </span>
              <h3>Live Campus Chat</h3>
              <p className="muted">
                Join the Campus Safety Circle or message a specific department support team
                directly in real time.
              </p>
            </div>
          </div>
        </section>
      </main>

      <footer className="landing-footer">
        <div className="landing-container landing-footer-inner">
          <p className="muted">
            UTS Campus Safety &amp; Incident Reporting System · Mobile App Development Group 12
          </p>
          <div className="landing-footer-links">
            <a href="#download">Download App</a>
            <button
              type="button"
              className="landing-footer-btn"
              onClick={() => setManualTab('android')}
            >
              Instruction Manual
            </button>
            <Link to="/login">Admin Login</Link>
            <a href={GITHUB_RELEASES_PAGE} target="_blank" rel="noopener noreferrer">
              GitHub Releases
            </a>
          </div>
        </div>
      </footer>

      {manualTab && (
        <InstructionManualModal
          initialTab={manualTab}
          apkDownloadUrl={APK_DOWNLOAD_URL}
          onClose={() => setManualTab(null)}
        />
      )}
    </div>
  )
}
