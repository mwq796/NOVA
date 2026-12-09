import { useEffect, useState } from "react";
import { apiRequest } from "../api.js";

export default function ArticleReviewTab() {
  const [articles, setArticles] = useState([]);
  const [reasons, setReasons] = useState({});
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  async function loadPending() {
    setLoading(true);
    setError("");
    try {
      const data = await apiRequest("/articles/pending");
      setArticles(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadPending();
  }, []);

  async function approve(id) {
    setError("");
    try {
      await apiRequest(`/articles/${id}/approve`, { method: "POST" });
      await loadPending();
    } catch (err) {
      setError(err.message);
    }
  }

  async function reject(id) {
    const reason = (reasons[id] || "").trim();
    if (!reason) {
      setError("Please enter a rejection reason before rejecting.");
      return;
    }
    setError("");
    try {
      await apiRequest(`/articles/${id}/reject`, {
        method: "POST",
        body: JSON.stringify({ reason }),
      });
      await loadPending();
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <div className="card">
      <div className="section-header">
        <h2>Pending Articles ({articles.length})</h2>
        <button type="button" className="btn-secondary btn-sm" onClick={loadPending}>
          Refresh
        </button>
      </div>

      {error && <div className="error-box">{error}</div>}

      {loading ? (
        <p>Loading pending articles...</p>
      ) : articles.length === 0 ? (
        <p>No pending articles to review.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Article</th>
              <th>Author &amp; Category</th>
              <th>Review Action</th>
            </tr>
          </thead>
          <tbody>
            {articles.map((art) => (
              <tr key={art.id}>
                <td>
                  <strong>{art.title}</strong>
                  <div style={{ color: "#4b5563", marginTop: "0.25rem" }}>{art.body}</div>
                </td>
                <td>
                  <div>{art.author_name || `User #${art.author_id}`}</div>
                  <span className="badge" style={{ marginTop: "0.25rem" }}>
                    {art.category}
                  </span>
                </td>
                <td style={{ minWidth: "240px" }}>
                  <div className="actions" style={{ marginBottom: "0.5rem" }}>
                    <button
                      type="button"
                      className="btn-success btn-sm"
                      onClick={() => approve(art.id)}
                    >
                      Approve
                    </button>
                    <button
                      type="button"
                      className="btn-danger btn-sm"
                      onClick={() => reject(art.id)}
                    >
                      Reject
                    </button>
                  </div>
                  <input
                    placeholder="Rejection reason..."
                    value={reasons[art.id] || ""}
                    onChange={(e) =>
                      setReasons({ ...reasons, [art.id]: e.target.value })
                    }
                    style={{ width: "100%" }}
                  />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  );
}
