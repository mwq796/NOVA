import { useEffect, useState } from "react";

import { apiRequest } from "../api.js";
import ConfirmDialog from "../components/ui/ConfirmDialog.jsx";
import Modal from "../components/ui/Modal.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime } from "../utils/format.js";

const emptyForm = {
  title: "",
  body: "",
  audience: "everyone",
  is_pinned: false,
};

export default function AnnouncementsPage() {
  const [items, setItems] = useState([]);
  const [query, setQuery] = useState("");
  const [debouncedQuery, setDebouncedQuery] = useState("");
  const [loading, setLoading] = useState(true);
  const [form, setForm] = useState(emptyForm);
  const [editingId, setEditingId] = useState(null);
  const [showForm, setShowForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const [pendingDelete, setPendingDelete] = useState(null);
  const [busy, setBusy] = useState(false);
  const { showToast } = useToast();

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedQuery(query.trim()), 350);
    return () => clearTimeout(timer);
  }, [query]);

  async function loadAnnouncements() {
    setLoading(true);
    try {
      const params = new URLSearchParams({ limit: "20" });
      if (debouncedQuery) params.set("q", debouncedQuery);
      const data = await apiRequest(`/announcements?${params.toString()}`);
      setItems(data);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadAnnouncements();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [debouncedQuery]);

  function openCreate() {
    setEditingId(null);
    setForm(emptyForm);
    setShowForm(true);
  }

  function startEdit(item) {
    setEditingId(item.id);
    setForm({
      title: item.title,
      body: item.body,
      audience: item.audience,
      is_pinned: item.is_pinned,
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
        body: form.body.trim(),
        audience: form.audience,
        is_pinned: form.is_pinned,
      });

      if (editingId) {
        await apiRequest(`/announcements/${editingId}`, { method: "PATCH", body });
        showToast("Announcement updated.");
      } else {
        await apiRequest("/announcements", { method: "POST", body });
        showToast("Announcement created.");
      }

      closeForm();
      await loadAnnouncements();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setSaving(false);
    }
  }

  async function togglePin(item) {
    setBusy(true);
    try {
      await apiRequest(`/announcements/${item.id}`, {
        method: "PATCH",
        body: JSON.stringify({ is_pinned: !item.is_pinned }),
      });
      showToast(item.is_pinned ? "Announcement unpinned." : "Announcement pinned.");
      await loadAnnouncements();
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
      await apiRequest(`/announcements/${pendingDelete.id}`, { method: "DELETE" });
      showToast("Announcement deleted.");
      setPendingDelete(null);
      if (editingId === pendingDelete.id) closeForm();
      await loadAnnouncements();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  const columns = [
    {
      key: "title",
      header: "Announcement",
      render: (item) => (
        <div>
          <strong>{item.title}</strong>
          {item.is_pinned && <span className="badge badge-pinned cell-badge">Pinned</span>}
          <div className="cell-note">{item.body}</div>
        </div>
      ),
    },
    {
      key: "audience",
      header: "Audience",
      render: (item) => (
        <span className={`badge ${item.audience === "sparrow" ? "badge-sparrow" : ""}`}>
          {item.audience}
        </span>
      ),
    },
    {
      key: "created_at",
      header: "Created",
      render: (item) => formatDateTime(item.created_at),
    },
    {
      key: "actions",
      header: "",
      sortable: false,
      render: (item) => (
        <div className="row-actions">
          <button type="button" className="btn-secondary btn-sm" onClick={() => startEdit(item)} disabled={busy}>
            Edit
          </button>
          <button type="button" className="btn-secondary btn-sm" onClick={() => togglePin(item)} disabled={busy}>
            {item.is_pinned ? "Unpin" : "Pin"}
          </button>
          <button type="button" className="btn-danger btn-sm" onClick={() => setPendingDelete(item)} disabled={busy}>
            Delete
          </button>
        </div>
      ),
    },
  ];

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Announcements</h1>
          <p>Create, edit, pin and target announcements.</p>
        </div>
        <button type="button" className="btn-primary" onClick={openCreate}>
          + New announcement
        </button>
      </div>

      {showForm && (
        <Modal
          title={editingId ? "Edit announcement" : "New announcement"}
          onClose={closeForm}
          footer={
            <>
              <button type="button" className="btn-secondary" onClick={closeForm} disabled={saving}>
                Cancel
              </button>
              <button type="submit" form="announcement-form" className="btn-primary" disabled={saving}>
                {saving ? "Saving..." : editingId ? "Save changes" : "Create announcement"}
              </button>
            </>
          }
        >
          <form id="announcement-form" className="form-grid" onSubmit={handleSubmit}>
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
              Body
              <textarea
                required
                value={form.body}
                onChange={(event) => setForm({ ...form, body: event.target.value })}
              />
            </label>
            <div className="form-row">
              <label>
                Audience
                <select
                  value={form.audience}
                  onChange={(event) => setForm({ ...form, audience: event.target.value })}
                >
                  <option value="everyone">everyone</option>
                  <option value="sparrow">sparrow</option>
                </select>
              </label>
              <label className="inline checkbox-label">
                <input
                  type="checkbox"
                  checked={form.is_pinned}
                  onChange={(event) => setForm({ ...form, is_pinned: event.target.checked })}
                />
                Pin to top
              </label>
            </div>
          </form>
        </Modal>
      )}

      <div className="toolbar">
        <input
          type="search"
          value={query}
          onChange={(event) => setQuery(event.target.value)}
          placeholder="Search announcements..."
          aria-label="Search announcements"
        />
        <button type="button" className="btn-secondary" onClick={loadAnnouncements}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading announcements..." />
      ) : (
        <div className="card">
          <Table
            columns={columns}
            rows={items}
            emptyTitle="No announcements found"
            emptyMessage="Create one with the button above or try a different search."
          />
        </div>
      )}

      <ConfirmDialog
        open={Boolean(pendingDelete)}
        title="Delete this announcement?"
        message={pendingDelete ? `"${pendingDelete.title}" will be removed permanently.` : ""}
        confirmLabel="Delete"
        danger
        busy={busy}
        onConfirm={confirmDelete}
        onCancel={() => setPendingDelete(null)}
      />
    </div>
  );
}
