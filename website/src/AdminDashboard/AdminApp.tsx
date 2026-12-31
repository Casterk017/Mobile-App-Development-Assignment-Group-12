// Entry point of the whole admin website: all pages (routes) are listed here.
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import AuthProvider from './auth/AuthProvider'
import ProtectedRoute from './auth/ProtectedRoute'
import AccountsPage from './pages/AccountsPage'
import AdminLayout from './pages/AdminLayout'
import ChatPage from './pages/ChatPage'
import Login from './pages/Login'
import MapPage from './pages/MapPage'
import OverviewSwitch from './pages/OverviewSwitch'
import ReportsPage from './pages/ReportsPage'
import ResetPassword from './pages/ResetPassword'
import LandingPage from '../Landing/LandingPage'

export default function AdminApp() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Routes>
          <Route path="/" element={<LandingPage />} />
          <Route path="/login" element={<Login />} />
          <Route path="/reset-password" element={<ResetPassword />} />

          {/* Regular (department) admins */}
          <Route
            path="/admin"
            element={
              <ProtectedRoute role="admin">
                <AdminLayout />
              </ProtectedRoute>
            }
          >
            <Route index element={<OverviewSwitch />} />
            <Route path="reports" element={<ReportsPage />} />
            <Route path="chat" element={<ChatPage />} />
          </Route>

          {/* Super Admin */}
          <Route
            path="/superadmin"
            element={
              <ProtectedRoute role="super_admin">
                <AdminLayout />
              </ProtectedRoute>
            }
          >
            <Route index element={<OverviewSwitch />} />
            <Route path="reports" element={<ReportsPage />} />
            <Route path="chat" element={<ChatPage />} />
            <Route path="accounts" element={<AccountsPage />} />
            <Route path="map" element={<MapPage />} />
          </Route>

          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </AuthProvider>
    </BrowserRouter>
  )
}
