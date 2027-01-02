import { useState } from 'react'
import Icon from '../AdminDashboard/components/Icons'
import { Modal } from '../AdminDashboard/components/Modal'

export type ManualTab = 'android' | 'web' | 'faq'

export default function InstructionManualModal({
  initialTab = 'android',
  apkDownloadUrl,
  onClose,
}: {
  initialTab?: ManualTab
  apkDownloadUrl: string
  onClose: () => void
}) {
  const [tab, setTab] = useState<ManualTab>(initialTab)

  return (
    <Modal
      title="CampusSafe Instruction Manual"
      subtitle="Step-by-step guide for UTS students on Android and campus staff on the Web Portal."
      onClose={onClose}
      width={760}
      footer={
        <>
          <a
            href={apkDownloadUrl}
            className="btn btn-primary btn-sm landing-cta-btn"
            rel="noopener noreferrer"
          >
            <svg
              width="16"
              height="16"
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
          <span className="spacer" />
          <button type="button" className="btn btn-secondary" onClick={onClose}>
            Close
          </button>
        </>
      }
    >
      <div className="tabs manual-tabs" role="tablist" aria-label="Instruction manual sections">
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'android'}
          className={tab === 'android' ? 'tab active' : 'tab'}
          onClick={() => setTab('android')}
        >
          Android Student App
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'web'}
          className={tab === 'web' ? 'tab active' : 'tab'}
          onClick={() => setTab('web')}
        >
          Web Admin Portal
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'faq'}
          className={tab === 'faq' ? 'tab active' : 'tab'}
          onClick={() => setTab('faq')}
        >
          FAQ &amp; Help
        </button>
      </div>

      {tab === 'android' && (
        <div className="manual-sections">
          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">1</span>
              <h3>Download &amp; Install the APK</h3>
            </div>
            <ol className="manual-list">
              <li>
                Tap <strong>Download app-release.apk</strong> on your Android phone (Android 8.0+).
              </li>
              <li>
                Open the downloaded <code>app-release.apk</code> file. When Android prompts for{' '}
                <strong>Install unknown apps</strong>, allow your browser and tap{' '}
                <strong>Install</strong>.
              </li>
              <li>
                Open <strong>CampusSafe</strong> and allow <strong>Location</strong> (optional, for
                GPS verification &amp; campus map) and <strong>Notifications</strong> (recommended
                on Android 13+ for live heads-up alerts).
              </li>
            </ol>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">2</span>
              <h3>Sign Up, Sign In &amp; Password Reset</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Student Sign Up:</strong> Create your account inside the Android app with
                your email, display name, public chat alias (shown in Community Chat and Rankings),
                and password (min 8 characters).
              </li>
              <li>
                <strong>Forgot Password:</strong> Tap <strong>Forgot Password</strong> on the sign-in
                screen and open the emailed link on your phone to launch CampusSafe directly on the{' '}
                <strong>Reset Password</strong> screen.
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">3</span>
              <h3>Home Dashboard, Interactive UTS Map &amp; Emergency Help</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Interactive Campus Map:</strong> Explore all 19 preset UTS campus pins. Tap
                any pin to view building photos, privacy-safe incident summaries, or start a quick
                report at that location.
              </li>
              <li>
                <strong>Emergency / Safety Help:</strong> Access campus safety contacts from Home or
                Settings with a confirmation prompt before opening your phone dialer.
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">4</span>
              <h3>Submitting Incident Reports (Online &amp; Offline)</h3>
            </div>
            <ul className="manual-list">
              <li>
                Choose a campus pin (or edit location details), pick an active category, and fill in
                a title and description.
              </li>
              <li>
                Attach multiple photos from your <strong>Camera</strong> or <strong>Gallery</strong>{' '}
                with pre-submission photo previews.
              </li>
              <li>
                Capture optional <strong>GPS Location</strong> to earn a{' '}
                <strong>GPS Verified On-Site</strong> badge when inside UTS bounds (off-campus and
                indoor reports are still accepted).
              </li>
              <li>
                <strong>Offline Outbox:</strong> If you have no internet connection, reports and
                photos are queued locally in SQLite and synced automatically when reconnected. You
                can inspect, retry, or discard queued drafts in <strong>My Reports</strong>.
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">5</span>
              <h3>Two-Mode Chat &amp; Live Notification Popups</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Campus Safety Circle (Community):</strong> Campus-wide group chat using
                privacy-safe aliases, with message flagging and sender blocking.
              </li>
              <li>
                <strong>Department Support:</strong> Start a private thread with{' '}
                <strong>Facilities</strong>, <strong>Cleaner</strong>, <strong>Parking</strong>, or{' '}
                <strong>Security</strong>. Unsent messages while offline queue automatically and send
                on reconnect.
              </li>
              <li>
                <strong>Live Popups:</strong> Receive floating in-app banners and Android OS
                heads-up alerts whenever an admin updates your report or sends a new chat reply
                (suppressed for whichever chat room you currently have open).
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">6</span>
              <h3>Rankings, Profile Picture, Languages &amp; Privacy</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Contribution Leaderboard:</strong> Verified resolved reports automatically
                award <strong>+20 points</strong>. View <strong>Monthly</strong> and{' '}
                <strong>All Time</strong> Top-20 podium rankings plus your exact personal rank.
              </li>
              <li>
                <strong>Profile &amp; Settings:</strong> Upload or remove your profile picture
                (JPG/PNG/WebP, max 5 MB), switch between <strong>English</strong>,{' '}
                <strong>Bahasa Melayu</strong>, and <strong>中文</strong>, and toggle Light/Dark
                mode.
              </li>
              <li>
                <strong>Shared-Device Privacy:</strong> Signing out automatically wipes your
                cached profile, reports, chat history, and queued photo drafts from the device.
              </li>
            </ul>
          </section>
        </div>
      )}

      {tab === 'web' && (
        <div className="manual-sections">
          <div className="manual-callout">
            <Icon name="shield" size={18} />
            <span>
              <strong>Administrators Only:</strong> The web portal at <code>/login</code> is
              strictly for Department Admins and the Super Admin. Students register and submit
              reports inside the Android app.
            </span>
          </div>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">1</span>
              <h3>Admin Sign In &amp; Pending-Approval Sign Up</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Existing Staff:</strong> Click <strong>Admin Sign In</strong> and enter your
                administrator email and password, or use <strong>Forgot password?</strong> to reset
                via email.
              </li>
              <li>
                <strong>New Admin Sign Up:</strong> Switch to the <strong>Admin Sign Up</strong> tab
                on <code>/login</code> and optionally pick your preferred department. Your account
                waits on the <strong>Waiting for department assignment</strong> screen until a Super
                Admin approves and assigns your department; click{' '}
                <strong>Check approval status</strong> once assigned.
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">2</span>
              <h3>Department Admin Portal (/admin)</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Overview:</strong> Track waiting, in-progress, resolved, and rejected
                reports for your department alongside the <strong>Admin ranking</strong> leaderboard
                (+10 points per resolved report).
              </li>
              <li>
                <strong>Reports:</strong> Filter by status, category, location, or search text; view
                GPS verification badges and private evidence photos; update status with staff notes.
              </li>
              <li>
                <strong>Chat:</strong> Reply to students in your department, start new student
                support chats, message the Super Admin privately, and participate in{' '}
                <strong>Campus Safety Circle</strong>.
              </li>
              <li>
                <strong>My Profile:</strong> Click your profile chip in the top-right bar to edit
                your name, chat alias, password, or upload/remove your profile picture (max 5 MB).
              </li>
            </ul>
          </section>

          <section className="manual-card">
            <div className="manual-card-head">
              <span className="manual-step-badge">3</span>
              <h3>Super Admin Portal (/superadmin)</h3>
            </div>
            <ul className="manual-list">
              <li>
                <strong>Categories &amp; Departments Manager:</strong> Click{' '}
                <strong>Categories &amp; departments</strong> on Overview to add, edit/rename,
                activate/deactivate, or safely delete unused report categories and admin departments.
              </li>
              <li>
                <strong>Accounts &amp; Live Pending Alerts:</strong> Receive instant Bell, Toast,
                Desktop, and sidebar badge alerts whenever a new admin signs up. Assign or change
                departments on Admin accounts, create admins directly, send password recovery
                emails, or delete accounts (roles remain permanently fixed).
              </li>
              <li>
                <strong>Interactive Campus Map:</strong> Add, edit, upload photos for, or delete
                preset campus pins and update UTS campus GPS bounds.
              </li>
              <li>
                <strong>System-Wide Moderation:</strong> Oversee reports across all departments;
                only the Super Admin can moderate and delete messages in both Community and
                student–admin support chats.
              </li>
            </ul>
          </section>
        </div>
      )}

      {tab === 'faq' && (
        <div className="manual-sections">
          <section className="manual-card">
            <h3>Android says &ldquo;App not installed&rdquo; or blocks the APK</h3>
            <p className="muted">
              Open your phone&apos;s Settings and allow <strong>Install unknown apps</strong> for
              the browser you used to download <code>app-release.apk</code>. If an older test build
              with a different signature is installed, uninstall it first and install the new APK.
            </p>
          </section>

          <section className="manual-card">
            <h3>I am not seeing notification popups on Android</h3>
            <p className="muted">
              Ensure <strong>Notifications</strong> are enabled for CampusSafe in Android App
              Settings (required on Android 13+). Note that live popups appear while the app is
              open/resumed and are intentionally suppressed for whichever chat room you currently
              have open.
            </p>
          </section>

          <section className="manual-card">
            <h3>Can students submit reports without internet or GPS?</h3>
            <p className="muted">
              Yes! GPS is optional (reports submitted inside UTS bounds receive a{' '}
              <strong>GPS Verified On-Site</strong> badge, but off-campus or indoor reports are
              never blocked). If you are offline, your report and photos are saved in the{' '}
              <strong>Offline Outbox</strong> and upload automatically when connectivity returns.
            </p>
          </section>

          <section className="manual-card">
            <h3>I signed up as an Admin, why can&apos;t I enter the dashboard yet?</h3>
            <p className="muted">
              For campus data security, newly registered admin accounts start unassigned. A{' '}
              <strong>Super Admin</strong> is notified automatically and must assign your department
              under <strong>Accounts</strong> before you can access reports and student chats. Once
              assigned, click <strong>Check approval status</strong> on the waiting screen.
            </p>
          </section>

          <section className="manual-card">
            <h3>Can students log in on this website?</h3>
            <p className="muted">
              No — the website portal is strictly for Campus Admins and the Super Admin. Students
              should download and use the <strong>CampusSafe Android App</strong>.
            </p>
          </section>
        </div>
      )}
    </Modal>
  )
}
