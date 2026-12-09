import { useEffect, useState } from "react";
import { apiRequest } from "../api.js";

const EMPTY_FORM = { title: "", body: "", audience: "everyone", is_pinned: false };

export default function AnnouncementsTab() {
  const [items, setItems] = useState([]);
  const [form, setForm] = useState(EMPTY_FORM);
  const [editingId, setEditingId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  async function loadAnnouncements() {
    setLoading(true);
    setError("");
    try {
      const data = await apiRequest("/announcements");
      setItems(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadAnnouncements();
  }, []);

  async function handleSubmit(e) {
    e.preventDefault();
    setError("");
    try {
      if (editingId) {
        await apiRequest(`/announcements/${editingId}`, {
          method: "PATCH",
          body: JSON.stringify(form),
        });
      } else {
        await apiRequest("/announcements", {
          method: "POST",
          body: JSON.stringify(form),
        });
      }
      setForm(EMPTY_FORM);
      setEditingId(null);
      await loadAnnouncements();
    } catch (err) {
      setError(err.message);
    }
  }

  function startEdit(item) {
    setEditingId(item.id);
    setForm({
      title: item.title,
      body: item.body,
      audience: item.audience,
      is_pinned: item.is_pinned,
    });
  }

  async function togglePin(item) {
    setError("");
    try {
      await apiRequest(`/announcements/${item.id}`, {
        method: "PATCH",
        body: JSON.stringify({ is_pinned: !item.is_pinned }),
      });
      await loadAnnouncements();
    } catch (err) {
      setError(err.message);
    }
  }

  async function handleDelete(id) {
    setError("");
    try {
      await apiRequest(`/announcements/${id}`, { method: "DELETE" });
      await loadAnnouncements();
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <div style={{ display: "grid", gap: "1.25rem" }}>
      <div className="card">
        <div className="section-header">
          <h2>{editingId ? "Edit Announcement" : "New Announcement"}</h2>
          {editingId && (
            <button
              type="button"
              className="btn-secondary btn-sm"
              onClick={() => {
                setEditingId(null);
                setForm(EMPTY_FORM);
              }}
            >
              Cancel Edit
            </button>
          )}
        </div>

        {error && <div className="error-box">{error}</div>}

        <form onSubmit={handleSubmit} className="form-grid">
          <label>
            Title
            <input
              required
              value={form.title}
              onChange={(e) => setForm({ ...form, title: e.target.value })}
              placeholder="Announcement title"
            />
          </label>
          <label>
            Body
            <textarea
              required
              value={form.body}
              onChange={(e) => setForm({ ...form, body: e.target.value })}
              placeholder="Write the announcement details..."
            />
          </label>
          <label>
            Audience
            <select
              value={form.audience}
              onChange={(e) => setForm({ ...form, audience: e.target.value })}
            >
              <option value="everyone">Everyone</option>
              <option value="sparrow">Sparrow only</option>
            </select>
          </label>
          <label className="inline">
            <input
              type="checkbox"
              checked={form.is_pinned}
              onChange={(e) => setForm({ ...form, is_pinned: e.target.checked })}
            />
            Pin to top of feed
          </label>
          <div>
            <button type="submit" className="btn-primary">
              {editingId ? "Save Changes" : "Publish Announcement"}
            </button>
          </div>
        </form>
      </div>

      <div className="card">
        <div className="section-header">
          <h2>Announcements ({items.length})</h2>
          <button type="button" className="btn-secondary btn-sm" onClick={loadAnnouncements}>
            Refresh
          </button>
        </div>

        {loading ? (
          <p>Loading announcements...</p>
        ) : items.length === 0 ? (
          <p>No announcements yet.</p>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Title</th>
                <th>Audience</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {items.map((item) => (
                <tr key={item.id}>
                  <td>
                    <strong>{item.title}</strong>
                    <div style={{ color: "#4b5563", marginTop: "0.2rem" }}>{item.body}</div>
                  </td>
                  <td>
                    <span className={`badge ${item.audience === "sparrow" ? "badge-sparrow" : ""}`}>
                      {item.audience}
                    </span>
                  </td>
                  <td>
                    {item.is_pinned && <span className="badge badge-pinned">Pinned</span>}
                  </td>
                  <td>
                    <div className="actions">
                      <button
                        type="button"
                        className="btn-secondary btn-sm"
                        onClick={() => togglePin(item)}
                      >
                        {item.is_pinned ? "Unpin" : "Pin"}
                      </button>
                      <button
                        type="button"
                        className="btn-secondary btn-sm"
                        onClick={() => startEdit(item)}
                      >
                        Edit
                      </button>
                      <button
                        type="button"
                        className="btn-danger btn-sm"
                        onClick={() => handleDelete(item.id)}
                      >
                        Delete
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  );
}
