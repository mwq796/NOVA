import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";

import { apiDownload, apiRequest, apiUpload } from "../api.js";
import Modal from "../components/ui/Modal.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime } from "../utils/format.js";

const STATUS_OPTIONS = ["", "draft", "pending", "published", "rejected"];
const CATEGORY_OPTIONS = ["Community", "Reading Culture", "Book Reviews", "Education"];
const ALLOWED_EXTENSIONS = [".doc", ".docx", ".pdf"];

function hasAllowedExtension(filename) {
  const lower = (filename || "").toLowerCase();
  return ALLOWED_EXTENSIONS.some((ext) => lower.endsWith(ext));
}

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

  // Create / upload article modal state
  const [createOpen, setCreateOpen] = useState(false);
  const [title, setTitle] = useState("");
  const [category, setCategory] = useState(CATEGORY_OPTIONS[0]);
  const [body, setBody] = useState("");
  const [file, setFile] = useState(null);
  const [creating, setCreating] = useState(false);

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

  function handleFileChange(event) {
    const picked = event.target.files?.[0] || null;
    if (!picked) {
      setFile(null);
      return;
    }
    if (!hasAllowedExtension(picked.name)) {
      showToast("Only .doc, .docx, and .pdf files are allowed.", "error");
      event.target.value = "";
      setFile(null);
      return;
    }
    setFile(picked);
  }

  async function handleCreateArticle(event) {
    event.preventDefault();
    if (!title.trim() || !body.trim()) {
      showToast("Title and body are required.", "error");
      return;
    }
    if (file && !hasAllowedExtension(file.name)) {
      showToast("Only .doc, .docx, and .pdf files are allowed.", "error");
      return;
    }

    setCreating(true);
    try {
      const created = await apiRequest("/articles", {
        method: "POST",
        body: JSON.stringify({
          title: title.trim(),
          category,
          body: body.trim(),
        }),
      });

      if (file) {
        const formData = new FormData();
        formData.append("file", file);
        await apiUpload(`/articles/${created.id}/attachment`, formData);
      }

      showToast("Article created.");
      setCreateOpen(false);
      setTitle("");
      setCategory(CATEGORY_OPTIONS[0]);
      setBody("");
      setFile(null);
      await loadArticles();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setCreating(false);
    }
  }

  async function handleDownloadAttachment(article) {
    try {
      const blob = await apiDownload(`/articles/${article.id}/attachment`);
      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = article.attachment_filename || `article-${article.id}`;
      document.body.appendChild(link);
      link.click();
      link.remove();
      URL.revokeObjectURL(url);
    } catch (err) {
      showToast(err.message, "error");
    }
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
          <div className="cell-note">
            {article.category}
            {article.attachment_filename ? ` • ${article.attachment_filename}` : ""}
          </div>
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
          <p>Preview every submission or upload a new article with a DOC, DOCX, or PDF file.</p>
        </div>
        <button type="button" className="btn-primary" onClick={() => setCreateOpen(true)}>
          New Article
        </button>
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

      {createOpen && (
        <Modal
          title="Upload New Article"
          onClose={() => {
            if (!creating) setCreateOpen(false);
          }}
          footer={
            <>
              <button type="button" className="btn-secondary" onClick={() => setCreateOpen(false)} disabled={creating}>
                Cancel
              </button>
              <button type="submit" form="create-article-form" className="btn-primary" disabled={creating}>
                {creating ? "Uploading..." : "Save Draft"}
              </button>
            </>
          }
        >
          <form id="create-article-form" onSubmit={handleCreateArticle} className="form-grid">
            <label>
              Title
              <input
                type="text"
                required
                maxLength={200}
                value={title}
                onChange={(event) => setTitle(event.target.value)}
                placeholder="Article title"
              />
            </label>
            <label>
              Category
              <select value={category} onChange={(event) => setCategory(event.target.value)}>
                {CATEGORY_OPTIONS.map((option) => (
                  <option key={option} value={option}>
                    {option}
                  </option>
                ))}
              </select>
            </label>
            <label>
              Body
              <textarea
                required
                value={body}
                onChange={(event) => setBody(event.target.value)}
                placeholder="Write the article content..."
                rows={5}
              />
            </label>
            <label>
              Attachment (optional — .doc, .docx, or .pdf only)
              <input
                type="file"
                accept=".doc,.docx,.pdf"
                onChange={handleFileChange}
              />
              {file && (
                <span className="cell-note">Selected: {file.name}</span>
              )}
            </label>
          </form>
        </Modal>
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

            {selected.attachment_filename && (
              <div style={{ margin: "1rem 0", display: "flex", alignItems: "center", gap: "0.75rem", flexWrap: "wrap" }}>
                <strong>Attachment:</strong>
                <span>{selected.attachment_filename}</span>
                <button
                  type="button"
                  className="btn-secondary btn-sm"
                  onClick={() => handleDownloadAttachment(selected)}
                >
                  Download
                </button>
              </div>
            )}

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
