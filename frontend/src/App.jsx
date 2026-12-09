import { useEffect, useState } from "react";
import { Navigate, Route, Routes, useNavigate } from "react-router-dom";

import { clearSession, getSavedSession, setUnauthorizedHandler } from "./api.js";
import AdminLayout from "./components/AdminLayout.jsx";
import LoginPage from "./components/LoginPage.jsx";
import { ToastProvider, useToast } from "./components/ui/Toast.jsx";
import AnnouncementsPage from "./pages/AnnouncementsPage.jsx";
import ArticlesPage from "./pages/ArticlesPage.jsx";
import AuditPage from "./pages/AuditPage.jsx";
import DashboardPage from "./pages/DashboardPage.jsx";
import EventsPage from "./pages/EventsPage.jsx";
import SettingsPage from "./pages/SettingsPage.jsx";
import SparrowApplicationsPage from "./pages/SparrowApplicationsPage.jsx";
import UsersPage from "./pages/UsersPage.jsx";

function AccessDenied({ session, onLogout }) {
  return (
    <div className="login-wrapper">
      <div className="card login-card">
        <div className="login-brand">
          <img src="/nova-logo.jpg" alt="NOVA" />
          <p>Admin Portal</p>
        </div>
        <div className="login-body">
          <div className="error-box">
            This portal is for admins only. You are signed in as {session.user.full_name} ({session.user.role}).
          </div>
          <button type="button" className="btn-primary" onClick={onLogout}>
            Back to Login
          </button>
        </div>
      </div>
    </div>
  );
}

function AppInner() {
  const [session, setSession] = useState(() => getSavedSession());
  const navigate = useNavigate();
  const { showToast } = useToast();

  useEffect(() => {
    setUnauthorizedHandler(() => {
      setSession(null);
      showToast("Your session expired. Please log in again.", "error");
      navigate("/login", { replace: true });
    });
    return () => setUnauthorizedHandler(null);
  }, [navigate, showToast]);

  function handleLoggedIn(nextSession) {
    setSession(nextSession);
    navigate("/dashboard", { replace: true });
  }

  function handleLogout() {
    clearSession();
    setSession(null);
    navigate("/login", { replace: true });
  }

  if (!session) {
    return <LoginPage onLoggedIn={handleLoggedIn} />;
  }

  if (session.user.role !== "admin") {
    return <AccessDenied session={session} onLogout={handleLogout} />;
  }

  return (
    <Routes>
      <Route element={<AdminLayout session={session} onLogout={handleLogout} />}>
        <Route path="/dashboard" element={<DashboardPage />} />
        <Route path="/users" element={<UsersPage session={session} />} />
        <Route path="/announcements" element={<AnnouncementsPage />} />
        <Route path="/events" element={<EventsPage />} />
        <Route path="/articles" element={<ArticlesPage />} />
        <Route path="/sparrow-applications" element={<SparrowApplicationsPage />} />
        <Route path="/audit" element={<AuditPage />} />
        <Route path="/settings" element={<SettingsPage session={session} />} />
        <Route path="*" element={<Navigate to="/dashboard" replace />} />
      </Route>
    </Routes>
  );
}

export default function App() {
  return (
    <ToastProvider>
      <AppInner />
    </ToastProvider>
  );
}
