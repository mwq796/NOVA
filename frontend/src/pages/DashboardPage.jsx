import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import {
  Bar,
  BarChart,
  CartesianGrid,
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

import { apiRequest } from "../api.js";
import EmptyState from "../components/ui/EmptyState.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import { useToast } from "../components/ui/Toast.jsx";

function StatCard({ label, value, detail, to }) {
  return (
    <div className="stat-card">
      <span className="stat-label">{label}</span>
      <strong className="stat-value">{value}</strong>
      {detail && <small>{detail}</small>}
      {to && (
        <Link to={to} className="stat-link">
          Review →
        </Link>
      )}
    </div>
  );
}

export default function DashboardPage() {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const { showToast } = useToast();

  async function loadStats() {
    setLoading(true);
    setError("");
    try {
      const data = await apiRequest("/admin/stats");
      setStats(data);
    } catch (err) {
      setError(err.message);
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadStats();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  if (loading) return <Spinner label="Loading dashboard..." />;

  if (error || !stats) {
    return (
      <EmptyState
        title="Could not load the dashboard"
        message={error}
        action={
          <button type="button" className="btn-primary" onClick={loadStats}>
            Try again
          </button>
        }
      />
    );
  }

  const totalUsers =
    stats.users_by_role.member + stats.users_by_role.sparrow + stats.users_by_role.admin;

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Dashboard</h1>
          <p>Live counts from the NOVA database.</p>
        </div>
      </div>

      <div className="stat-grid">
        <StatCard
          label="Users"
          value={totalUsers}
          detail={`${stats.users_by_role.member} members · ${stats.users_by_role.sparrow} sparrows · ${stats.users_by_role.admin} admins`}
        />
        <StatCard label="Announcements" value={stats.total_announcements} />
        <StatCard label="Events" value={stats.total_events} />
        <StatCard label="Registrations" value={stats.total_registrations} />
        <StatCard
          label="Pending articles"
          value={stats.pending_articles}
          to="/articles?status=pending"
        />
        <StatCard
          label="Pending applications"
          value={stats.pending_sparrow_applications}
          to="/sparrow-applications"
        />
      </div>

      <div className="chart-grid">
        <section className="card chart-card">
          <h2>Registrations per event</h2>
          {stats.registrations_per_event.length === 0 ? (
            <EmptyState title="No event registrations yet" />
          ) : (
            <ResponsiveContainer width="100%" height={300}>
              <BarChart data={stats.registrations_per_event} margin={{ top: 10, right: 10, bottom: 55, left: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="#e6e2d8" />
                <XAxis
                  dataKey="title"
                  interval={0}
                  angle={-18}
                  textAnchor="end"
                  height={70}
                  tick={{ fontSize: 11 }}
                  tickFormatter={(value) => (value.length > 18 ? `${value.slice(0, 18)}…` : value)}
                />
                <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                <Tooltip />
                <Bar dataKey="registrations" fill="#1b232b" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          )}
        </section>

        <section className="card chart-card">
          <h2>New signups — last 14 days</h2>
          {stats.signups_last_14_days.length === 0 ? (
            <EmptyState title="No signup data yet" />
          ) : (
            <ResponsiveContainer width="100%" height={300}>
              <LineChart data={stats.signups_last_14_days} margin={{ top: 10, right: 15, bottom: 10, left: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="#e6e2d8" />
                <XAxis dataKey="date" tick={{ fontSize: 11 }} tickFormatter={(value) => value.slice(5)} />
                <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                <Tooltip />
                <Line type="monotone" dataKey="count" stroke="#c5a267" strokeWidth={2} dot={{ r: 3 }} />
              </LineChart>
            </ResponsiveContainer>
          )}
        </section>
      </div>
    </div>
  );
}
