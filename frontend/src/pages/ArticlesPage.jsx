import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";

import { apiRequest } from "../api.js";
import Modal from "../components/ui/Modal.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime } from "../utils/format.js";

const STATUS_OPTIONS = ["", "draft", "pending", "published", "rejected"];

function StatusBadge({ status }) {
  return <span className={`badge badge-${status}`}>{status}</span>;
}

export default function ArticlesPage() {
  const [searchParams, setSearchParams] = useSearchParams();
  const status = searchParams.get("status") || "";
  const [articles, setArticles] = useState([]);
  const [loading, setLoading] = useState(true);
  const [selected, setSelected] = useState(null);
  const [rejectReason, setRejectReason] = useState("");
  const [busy, setBusy] = useState(false);
  const { showToast } = useToast();

  async function loadArticles() {
    setLoading(true);
    try {
      const params = new URLSearchParams();
      if (status) params.set("status", status);
      const query = params.toString();
      const data = await apiRequest(`/admin/articles${query ? `?${query}` : ""}`);
      setArticles(data);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadArticles();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [status]);

  function changeStatus(nextStatus) {
    if (nextStatus) {
      setSearchParams({ status: nextStatus });
    } else {
      setSearchParams({});
    }
  }

  function openPreview(article) {
    setSelected(article);
    setRejectReason("");
  }

  async function review(action) {
    if (!selected) return;
    if (action === "reject" && !rejectReason.trim()) {
      showToast("Add a short reason before rejecting.", "error");
      return;
    }

    setBusy(true);
    try {
      await apiRequest(`/articles/${selected.id}/${action}`, {
        method: "POST",
        body: action === "reject" ? JSON.stringify({ reason: rejectReason.trim() }) : undefined,
      });
      showToast(action === "approve" ? "Article approved and published." : "Article rejected.");
      setSelected(null);
      setRejectReason("");
      await loadArticles();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  const columns = [
    {
      key: "title",
      header: "Article",
      render: (article) => (
        <div>
          <strong>{article.title}</strong>
          <div className="cell-note">{article.category}</div>
        </div>
      ),
    },
    {
      key: "author_name",
      header: "Author",
      render: (article) => article.author_name || `User #${article.author_id}`,
    },
    {
      key: "status",
      header: "Status",
      render: (article) => <StatusBadge status={article.status} />,
    },
    {
      key: "created_at",
      header: "Submitted",
      render: (article) => formatDateTime(article.created_at),
    },
    {
      key: "actions",
      header: "",
      sortable: false,
      render: (article) => (
        <button type="button" className="btn-secondary btn-sm" onClick={() => openPreview(article)}>
          {article.status === "pending" ? "Review" : "Preview"}
        </button>
      ),
    },
  ];

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Articles</h1>
          <p>Preview every submission before publishing or rejecting it.</p>
        </div>
      </div>

      <div className="toolbar">
        <select value={status} onChange={(event) => changeStatus(event.target.value)} aria-label="Filter by article status">
          {STATUS_OPTIONS.map((option) => (
            <option key={option || "all"} value={option}>
              {option ? option : "All statuses"}
            </option>
          ))}
        </select>
        <button type="button" className="btn-secondary" onClick={loadArticles}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading articles..." />
      ) : (
        <div className="card">
          <Table
            columns={columns}
            rows={articles}
            emptyTitle="No articles found"
            emptyMessage="Try a different status filter."
          />
        </div>
      )}

      {selected && (
        <Modal
          title={selected.title}
          onClose={() => setSelected(null)}
          wide
          footer={
            selected.status === "pending" ? (
              <>
                <button type="button" className="btn-secondary" onClick={() => setSelected(null)} disabled={busy}>
                  Close
                </button>
                <button type="button" className="btn-danger" onClick={() => review("reject")} disabled={busy}>
                  {busy ? "Working..." : "Reject"}
                </button>
                <button type="button" className="btn-success" onClick={() => review("approve")} disabled={busy}>
                  {busy ? "Working..." : "Approve"}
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
                <strong>Author</strong>
                {selected.author_name || `User #${selected.author_id}`}
              </span>
              <span>
                <strong>Category</strong>
                {selected.category}
              </span>
              <span>
                <strong>Status</strong>
                <StatusBadge status={selected.status} />
              </span>
              <span>
                <strong>Submitted</strong>
                {formatDateTime(selected.created_at)}
              </span>
            </div>

            {selected.reject_reason && (
              <div className="error-box">
                <strong>Rejection reason:</strong> {selected.reject_reason}
              </div>
            )}

            <div className="article-body">{selected.body}</div>

            {selected.status === "pending" && (
              <label className="reject-field">
                Rejection reason (required to reject)
                <textarea
                  value={rejectReason}
                  onChange={(event) => setRejectReason(event.target.value)}
                  placeholder="Explain briefly why this article cannot be published."
                  maxLength={500}
                />
              </label>
            )}
          </div>
        </Modal>
      )}
    </div>
  );
}
