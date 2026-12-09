import { useEffect, useState } from "react";
import { apiRequest } from "../api.js";

const EMPTY_FORM = { title: "", description: "", location: "", starts_at: "" };

function toLocalInputValue(isoString) {
  if (!isoString) return "";
  const date = new Date(isoString);
  const offset = date.getTimezoneOffset() * 60000;
  return new Date(date.getTime() - offset).toISOString().slice(0, 16);
}

export default function EventsTab() {
  const [events, setEvents] = useState([]);
  const [form, setForm] = useState(EMPTY_FORM);
  const [editingId, setEditingId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [ticketCode, setTicketCode] = useState("");
  const [checkinMessage, setCheckinMessage] = useState("");
  const [checkinError, setCheckinError] = useState("");

  async function loadEvents() {
    setLoading(true);
    setError("");
    try {
      const data = await apiRequest("/events");
      setEvents(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadEvents();
  }, []);

  async function handleSubmit(e) {
    e.preventDefault();
    setError("");
    try {
      const payload = {
        ...form,
        starts_at: new Date(form.starts_at).toISOString(),
      };
      if (editingId) {
        await apiRequest(`/events/${editingId}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      } else {
        await apiRequest("/events", {
          method: "POST",
          body: JSON.stringify(payload),
        });
      }
      setForm(EMPTY_FORM);
      setEditingId(null);
      await loadEvents();
    } catch (err) {
      setError(err.message);
    }
  }

  function startEdit(ev) {
    setEditingId(ev.id);
    setForm({
      title: ev.title,
      description: ev.description,
      location: ev.location,
      starts_at: toLocalInputValue(ev.starts_at),
    });
  }

  async function handleDelete(id) {
    setError("");
    try {
      await apiRequest(`/events/${id}`, { method: "DELETE" });
      await loadEvents();
    } catch (err) {
      setError(err.message);
    }
  }

  async function handleCheckin(e) {
    e.preventDefault();
    setCheckinError("");
    setCheckinMessage("");
    try {
      const data = await apiRequest("/events/checkin", {
        method: "POST",
        body: JSON.stringify({ ticket_code: ticketCode.trim() }),
      });
      setCheckinMessage(`${data.attendee_name} checked in for ${data.event_title}.`);
      setTicketCode("");
      await loadEvents();
    } catch (err) {
      setCheckinError(err.message);
    }
  }

  return (
    <div style={{ display: "grid", gap: "1.25rem" }}>
      <div className="card">
        <div className="section-header">
          <h2>{editingId ? "Edit Event" : "New Event"}</h2>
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
              placeholder="Event title"
            />
          </label>
          <label>
            Description
            <textarea
              required
              value={form.description}
              onChange={(e) => setForm({ ...form, description: e.target.value })}
              placeholder="Event details..."
            />
          </label>
          <label>
            Location
            <input
              required
              value={form.location}
              onChange={(e) => setForm({ ...form, location: e.target.value })}
              placeholder="Library, cafe, or online link"
            />
          </label>
          <label>
            Date &amp; Time
            <input
              type="datetime-local"
              required
              value={form.starts_at}
              onChange={(e) => setForm({ ...form, starts_at: e.target.value })}
            />
          </label>
          <div>
            <button type="submit" className="btn-primary">
              {editingId ? "Save Changes" : "Create Event"}
            </button>
          </div>
        </form>
      </div>

      <div className="card">
        <div className="section-header">
          <h2>Ticket Check-In</h2>
        </div>
        {checkinError && <div className="error-box">{checkinError}</div>}
        {checkinMessage && <div className="success-box">{checkinMessage}</div>}
        <form onSubmit={handleCheckin} className="form-grid">
          <label>
            Ticket code
            <input
              required
              value={ticketCode}
              onChange={(e) => setTicketCode(e.target.value)}
              placeholder="Paste or scan the attendee ticket code"
            />
          </label>
          <div>
            <button type="submit" className="btn-primary">
              Check In
            </button>
          </div>
        </form>
      </div>

      <div className="card">
        <div className="section-header">
          <h2>Upcoming Events ({events.length})</h2>
          <button type="button" className="btn-secondary btn-sm" onClick={loadEvents}>
            Refresh
          </button>
        </div>

        {loading ? (
          <p>Loading events...</p>
        ) : events.length === 0 ? (
          <p>No upcoming events.</p>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Event</th>
                <th>Location &amp; Time</th>
                <th>Registrations</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {events.map((ev) => (
                <tr key={ev.id}>
                  <td>
                    <strong>{ev.title}</strong>
                    <div style={{ color: "#4b5563", marginTop: "0.2rem" }}>{ev.description}</div>
                  </td>
                  <td>
                    <div>{ev.location}</div>
                    <div style={{ color: "#6b7280", fontSize: "0.85rem" }}>
                      {new Date(ev.starts_at).toLocaleString()}
                    </div>
                  </td>
                  <td>
                    <strong>{ev.registration_count}</strong>
                    <div style={{ color: "#6b7280", fontSize: "0.85rem" }}>
                      {ev.checked_in_count ?? 0} checked in
                    </div>
                  </td>
                  <td>
                    <div className="actions">
                      <button
                        type="button"
                        className="btn-secondary btn-sm"
                        onClick={() => startEdit(ev)}
                      >
                        Edit
                      </button>
                      <button
                        type="button"
                        className="btn-danger btn-sm"
                        onClick={() => handleDelete(ev.id)}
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
