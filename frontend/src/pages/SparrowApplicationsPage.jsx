import { useEffect, useState } from "react";

import { apiRequest } from "../api.js";
import ConfirmDialog from "../components/ui/ConfirmDialog.jsx";
import Modal from "../components/ui/Modal.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime } from "../utils/format.js";

function StatusBadge({ status }) {
  return <span className={`badge badge-${status}`}>{status}</span>;
}

export default function SparrowApplicationsPage() {
  const [applications, setApplications] = useState([]);
  const [loading, setLoading] = useState(true);
  const [selected, setSelected] = useState(null);
  const [note, setNote] = useState("");
  const [decision, setDecision] = useState(null);
  const [busy, setBusy] = useState(false);
  const { showToast } = useToast();

  async function loadApplications() {
    setLoading(true);
    try {
      const data = await apiRequest("/sparrows/applications?limit=20");
      setApplications(data);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadApplications();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  function openApplication(application) {
    setSelected(application);
    setNote(application.reviewer_note || "");
  }

  async function confirmDecision() {
    if (!selected || !decision) return;
    setBusy(true);
    try {
      await apiRequest(`/sparrows/applications/${selected.id}/${decision}`, {
        method: "POST",
        body: JSON.stringify({ reviewer_note: note.trim() || null }),
      });
      showToast(decision === "approve" ? "Application approved." : "Application rejected.");
      setDecision(null);
      setSelected(null);
      setNote("");
      await loadApplications();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  const columns = [
    {
      key: "applicant_name",
      header: "Applicant",
      render: (application) => (
        <div>
          <strong>{application.applicant_name || `User #${application.user_id}`}</strong>
          <div className="cell-note">{application.applicant_email}</div>
        </div>
      ),
    },
    { key: "city", header: "City" },
    {
      key: "status",
      header: "Status",
      render: (application) => <StatusBadge status={application.status} />,
    },
    {
      key: "created_at",
      header: "Applied",
      render: (application) => formatDateTime(application.created_at),
    },
    {
      key: "actions",
      header: "",
      sortable: false,
      render: (application) => (
        <button type="button" className="btn-secondary btn-sm" onClick={() => openApplication(application)}>
          View details
        </button>
      ),
    },
  ];

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Sparrow applications</h1>
          <p>Read the full application before approving or rejecting it.</p>
        </div>
      </div>

      <div className="toolbar">
        <span className="toolbar-note">Latest 20 applications.</span>
        <button type="button" className="btn-secondary" onClick={loadApplications}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading applications..." />
      ) : (
        <div className="card">
          <Table
            columns={columns}
            rows={applications}
            emptyTitle="No applications yet"
            emptyMessage="New member applications will appear here."
          />
        </div>
      )}

      {selected && (
        <Modal
          title="Sparrow application"
          onClose={() => setSelected(null)}
          wide
          footer={
            selected.status === "pending" ? (
              <>
                <button type="button" className="btn-secondary" onClick={() => setSelected(null)} disabled={busy}>
                  Close
                </button>
                <button type="button" className="btn-danger" onClick={() => setDecision("reject")} disabled={busy}>
                  Reject
                </button>
                <button type="button" className="btn-success" onClick={() => setDecision("approve")} disabled={busy}>
                  Approve
                </button>
              </>
            ) : (
              <button type="button" className="btn-secondary" onClick={() => setSelected(null)}>
                Close
              </button>
            )
          }
        >
          <div>
            <div className="detail-grid">
              <span>
                <strong>Applicant</strong>
                {selected.applicant_name || `User #${selected.user_id}`}
              </span>
              <span>
                <strong>Email</strong>
                {selected.applicant_email}
              </span>
              <span>
                <strong>City</strong>
                {selected.city}
              </span>
              <span>
                <strong>Status</strong>
                <StatusBadge status={selected.status} />
              </span>
              <span>
                <strong>Applied</strong>
                {formatDateTime(selected.created_at)}
              </span>
            </div>

            <div className="detail-block">
              <strong>Motivation</strong>
              <p className="article-body">{selected.motivation}</p>
            </div>

            {selected.status === "pending" ? (
              <label className="reject-field">
                Reviewer note (optional)
                <textarea
                  value={note}
                  onChange={(event) => setNote(event.target.value)}
                  placeholder="Add a short note for the applicant or the audit trail."
                  maxLength={500}
                />
              </label>
            ) : (
              selected.reviewer_note && (
                <div className="detail-block">
                  <strong>Reviewer note</strong>
                  <p>{selected.reviewer_note}</p>
                </div>
              )
            )}
          </div>
        </Modal>
      )}

      <ConfirmDialog
        open={Boolean(decision)}
        title={decision === "approve" ? "Approve this application?" : "Reject this application?"}
        message={
          decision === "approve"
            ? `${selected?.applicant_name || "This member"} will be upgraded to the sparrow role.`
            : `${selected?.applicant_name || "This member"} will stay a member and see the rejected status.`
        }
        confirmLabel={decision === "approve" ? "Approve" : "Reject"}
        danger={decision === "reject"}
        busy={busy}
        onConfirm={confirmDecision}
        onCancel={() => setDecision(null)}
      />
    </div>
  );
}
