import { useEffect, useState } from "react";

import { apiDownload, apiRequest } from "../api.js";
import ConfirmDialog from "../components/ui/ConfirmDialog.jsx";
import Modal from "../components/ui/Modal.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime, toLocalInputValue } from "../utils/format.js";

const emptyForm = {
  title: "",
  description: "",
  location: "",
  starts_at: "",
};

export default function EventsPage() {
  const [events, setEvents] = useState([]);
  const [loading, setLoading] = useState(true);
  const [form, setForm] = useState(emptyForm);
  const [editingId, setEditingId] = useState(null);
  const [showForm, setShowForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const [pendingDelete, setPendingDelete] = useState(null);
  const [busy, setBusy] = useState(false);
  const [attendeesEvent, setAttendeesEvent] = useState(null);
  const [attendees, setAttendees] = useState([]);
  const [attendeesLoading, setAttendeesLoading] = useState(false);
  const { showToast } = useToast();

  async function loadEvents() {
    setLoading(true);
    try {
      const data = await apiRequest("/events?limit=20");
      setEvents(data);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadEvents();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  function openCreate() {
    setEditingId(null);
    setForm(emptyForm);
    setShowForm(true);
  }

  function startEdit(item) {
    setEditingId(item.id);
    setForm({
      title: item.title,
      description: item.description,
      location: item.location,
      starts_at: toLocalInputValue(item.starts_at),
    });
    setShowForm(true);
  }

  function closeForm() {
    setEditingId(null);
    setForm(emptyForm);
    setShowForm(false);
  }

  async function handleSubmit(event) {
    event.preventDefault();
    setSaving(true);
    try {
      const body = JSON.stringify({
        title: form.title.trim(),
        description: form.description.trim(),
        location: form.location.trim(),
        starts_at: new Date(form.starts_at).toISOString(),
      });

      if (editingId) {
        await apiRequest(`/events/${editingId}`, { method: "PATCH", body });
        showToast("Event updated.");
      } else {
        await apiRequest("/events", { method: "POST", body });
        showToast("Event created.");
      }

      closeForm();
      await loadEvents();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setSaving(false);
    }
  }

  async function openAttendees(item) {
    setAttendeesEvent(item);
    setAttendees([]);
    setAttendeesLoading(true);
    try {
      const data = await apiRequest(`/admin/events/${item.id}/registrations`);
      setAttendees(data);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setAttendeesLoading(false);
    }
  }

  async function exportCsv(item) {
    setBusy(true);
    try {
      const blob = await apiDownload(`/admin/events/${item.id}/registrations.csv`);
      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = `event-${item.id}-registrations.csv`;
      document.body.appendChild(link);
      link.click();
      link.remove();
      URL.revokeObjectURL(url);
      showToast("Attendee CSV downloaded.");
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  async function confirmDelete() {
    if (!pendingDelete) return;
    setBusy(true);
    try {
      await apiRequest(`/events/${pendingDelete.id}`, { method: "DELETE" });
      showToast("Event deleted.");
      setPendingDelete(null);
      if (editingId === pendingDelete.id) closeForm();
      if (attendeesEvent?.id === pendingDelete.id) setAttendeesEvent(null);
      await loadEvents();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  const columns = [
    {
      key: "title",
      header: "Event",
      render: (item) => (
        <div>
          <strong>{item.title}</strong>
          <div className="cell-note">{item.location}</div>
        </div>
      ),
    },
    {
      key: "starts_at",
      header: "Starts",
      render: (item) => formatDateTime(item.starts_at),
    },
    {
      key: "registration_count",
      header: "Registered",
    },
    {
      key: "checked_in_count",
      header: "Checked in",
    },
    {
      key: "actions",
      header: "",
      sortable: false,
      render: (item) => (
        <div className="row-actions">
          <button type="button" className="btn-secondary btn-sm" onClick={() => openAttendees(item)} disabled={busy}>
            Attendees
          </button>
          <button type="button" className="btn-secondary btn-sm" onClick={() => exportCsv(item)} disabled={busy}>
            CSV
          </button>
          <button type="button" className="btn-secondary btn-sm" onClick={() => startEdit(item)} disabled={busy}>
            Edit
          </button>
          <button type="button" className="btn-danger btn-sm" onClick={() => setPendingDelete(item)} disabled={busy}>
            Delete
          </button>
        </div>
      ),
    },
  ];

  const attendeeColumns = [
    { key: "full_name", header: "Name" },
    { key: "email", header: "Email" },
    { key: "role", header: "Role" },
    {
      key: "registered_at",
      header: "Registered",
      render: (row) => formatDateTime(row.registered_at),
    },
    {
      key: "checked_in_at",
      header: "Checked in",
      render: (row) =>
        row.checked_in_at ? (
          <span className="badge badge-approved">{formatDateTime(row.checked_in_at)}</span>
        ) : (
          <span className="badge">Not yet</span>
        ),
    },
  ];

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Events</h1>
          <p>Create events, inspect attendees and export CSV files.</p>
        </div>
        <button type="button" className="btn-primary" onClick={openCreate}>
          + New event
        </button>
      </div>

      {showForm && (
        <Modal
          title={editingId ? "Edit event" : "New event"}
          onClose={closeForm}
          footer={
            <>
              <button type="button" className="btn-secondary" onClick={closeForm} disabled={saving}>
                Cancel
              </button>
              <button type="submit" form="event-form" className="btn-primary" disabled={saving}>
                {saving ? "Saving..." : editingId ? "Save changes" : "Create event"}
              </button>
            </>
          }
        >
          <form id="event-form" className="form-grid" onSubmit={handleSubmit}>
            <label>
              Title
              <input
                type="text"
                required
                maxLength={200}
                value={form.title}
                onChange={(event) => setForm({ ...form, title: event.target.value })}
              />
            </label>
            <label>
              Description
              <textarea
                required
                value={form.description}
                onChange={(event) => setForm({ ...form, description: event.target.value })}
              />
            </label>
            <div className="form-row">
              <label>
                Location
                <input
                  type="text"
                  required
                  maxLength={255}
                  value={form.location}
                  onChange={(event) => setForm({ ...form, location: event.target.value })}
                />
              </label>
              <label>
                Starts at
                <input
                  type="datetime-local"
                  required
                  value={form.starts_at}
                  onChange={(event) => setForm({ ...form, starts_at: event.target.value })}
                />
              </label>
            </div>
          </form>
        </Modal>
      )}

      <div className="toolbar">
        <span className="toolbar-note">Showing upcoming events (latest 20).</span>
        <button type="button" className="btn-secondary" onClick={loadEvents}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading events..." />
      ) : (
        <div className="card">
          <Table
            columns={columns}
            rows={events}
            emptyTitle="No upcoming events"
            emptyMessage="Create one with the button above to get started."
          />
        </div>
      )}

      {attendeesEvent && (
        <Modal
          title={`Attendees — ${attendeesEvent.title}`}
          onClose={() => setAttendeesEvent(null)}
          wide
        >
          {attendeesLoading ? (
            <Spinner label="Loading attendees..." />
          ) : (
            <Table
              columns={attendeeColumns}
              rows={attendees}
              pageSize={8}
              emptyTitle="No registrations yet"
              emptyMessage="Attendees will appear here after they RSVP."
            />
          )}
        </Modal>
      )}

      <ConfirmDialog
        open={Boolean(pendingDelete)}
        title="Delete this event?"
        message={pendingDelete ? `"${pendingDelete.title}" and its registrations will be removed permanently.` : ""}
        confirmLabel="Delete"
        danger
        busy={busy}
        onConfirm={confirmDelete}
        onCancel={() => setPendingDelete(null)}
      />
    </div>
  );
}
