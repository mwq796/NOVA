import { useEffect, useState } from "react";

import { apiRequest } from "../api.js";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDateTime } from "../utils/format.js";

const PAGE_SIZE = 10;

export default function AuditPage() {
  const [action, setAction] = useState("");
  const [debouncedAction, setDebouncedAction] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState({ items: [], total: 0, page: 1, page_size: PAGE_SIZE });
  const [loading, setLoading] = useState(true);
  const { showToast } = useToast();

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedAction(action.trim());
      setPage(1);
    }, 350);
    return () => clearTimeout(timer);
  }, [action]);

  async function loadAudit() {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: String(PAGE_SIZE),
      });
      if (debouncedAction) params.set("action", debouncedAction);
      const result = await apiRequest(`/admin/audit?${params.toString()}`);
      setData(result);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadAudit();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [debouncedAction, page]);

  const columns = [
    {
      key: "created_at",
      header: "Time",
      render: (row) => formatDateTime(row.created_at),
    },
    {
      key: "actor_name",
      header: "Admin",
      render: (row) => (
        <div>
          <strong>{row.actor_name || "System"}</strong>
          {row.actor_email && <div className="cell-note">{row.actor_email}</div>}
        </div>
      ),
    },
    {
      key: "action",
      header: "Action",
      render: (row) => <code className="action-code">{row.action}</code>,
    },
    {
      key: "target_type",
      header: "Target",
      sortable: false,
      render: (row) => (
        <span>
          {row.target_type}
          {row.target_id ? ` #${row.target_id}` : ""}
        </span>
      ),
    },
    {
      key: "details",
      header: "Details",
      sortable: false,
      render: (row) => <span className="cell-note">{row.details}</span>,
    },
  ];

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Audit log</h1>
          <p>Every admin write is recorded here automatically.</p>
        </div>
      </div>

      <div className="toolbar">
        <input
          type="search"
          value={action}
          onChange={(event) => setAction(event.target.value)}
          placeholder="Filter by action, e.g. user.role_change"
          aria-label="Filter audit log by action"
        />
        <button
          type="button"
          className="btn-secondary"
          onClick={() => {
            setAction("");
            setDebouncedAction("");
            setPage(1);
          }}
        >
          Clear filter
        </button>
        <button type="button" className="btn-secondary" onClick={loadAudit}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading audit log..." />
      ) : (
        <div className="card">
          <Table
            columns={columns}
            rows={data.items}
            pageSize={PAGE_SIZE}
            serverSide
            page={data.page}
            total={data.total}
            onPageChange={setPage}
            emptyTitle="No audit rows found"
            emptyMessage="Try a different action filter."
          />
        </div>
      )}
    </div>
  );
}
