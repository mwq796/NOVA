import { useEffect, useState } from "react";
import { apiRequest } from "../api.js";

export default function SparrowsTab() {
  const [applications, setApplications] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  async function loadApplications() {
    setLoading(true);
    setError("");
    try {
      const data = await apiRequest("/sparrows/applications");
      setApplications(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadApplications();
  }, []);

  async function decide(id, action) {
    setError("");
    try {
      await apiRequest(`/sparrows/applications/${id}/${action}`, { method: "POST" });
      await loadApplications();
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <div className="card">
      <div className="section-header">
        <h2>Sparrow Applications ({applications.length})</h2>
        <button type="button" className="btn-secondary btn-sm" onClick={loadApplications}>
          Refresh
        </button>
      </div>

      {error && <div className="error-box">{error}</div>}

      {loading ? (
        <p>Loading applications...</p>
      ) : applications.length === 0 ? (
        <p>No sparrow applications yet.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Applicant</th>
              <th>City</th>
              <th>Motivation</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {applications.map((app) => (
              <tr key={app.id}>
                <td>
                  <strong>{app.applicant_name || `User #${app.user_id}`}</strong>
                  <div style={{ color: "#6b7280", fontSize: "0.85rem" }}>
                    {app.applicant_email}
                  </div>
                </td>
                <td>{app.city}</td>
                <td>{app.motivation}</td>
                <td>
                  <span
                    className={`badge ${
                      app.status === "approved"
                        ? "badge-approved"
                        : app.status === "rejected"
                        ? "badge-rejected"
                        : ""
                    }`}
                  >
                    {app.status}
                  </span>
                </td>
                <td>
                  {app.status === "pending" ? (
                    <div className="actions">
                      <button
                        type="button"
                        className="btn-success btn-sm"
                        onClick={() => decide(app.id, "approve")}
                      >
                        Approve
                      </button>
                      <button
                        type="button"
                        className="btn-danger btn-sm"
                        onClick={() => decide(app.id, "reject")}
                      >
                        Reject
                      </button>
                    </div>
                  ) : (
                    <span style={{ color: "#6b7280", fontSize: "0.85rem" }}>Reviewed</span>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  );
}
