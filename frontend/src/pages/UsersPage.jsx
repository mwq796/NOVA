import { useEffect, useState } from "react";

import { apiRequest } from "../api.js";
import ConfirmDialog from "../components/ui/ConfirmDialog.jsx";
import Spinner from "../components/ui/Spinner.jsx";
import Table from "../components/ui/Table.jsx";
import { useToast } from "../components/ui/Toast.jsx";
import { formatDate } from "../utils/format.js";

const PAGE_SIZE = 10;

export default function UsersPage({ session }) {
  const [query, setQuery] = useState("");
  const [debouncedQuery, setDebouncedQuery] = useState("");
  const [role, setRole] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState({ items: [], total: 0, page: 1, page_size: PAGE_SIZE });
  const [loading, setLoading] = useState(true);
  const [pending, setPending] = useState(null);
  const [busy, setBusy] = useState(false);
  const { showToast } = useToast();

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedQuery(query.trim());
      setPage(1);
    }, 350);
    return () => clearTimeout(timer);
  }, [query]);

  async function loadUsers() {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: String(PAGE_SIZE),
      });
      if (debouncedQuery) params.set("q", debouncedQuery);
      if (role) params.set("role", role);

      const result = await apiRequest(`/admin/users?${params.toString()}`);
      setData(result);
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    loadUsers();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [debouncedQuery, role, page]);

  function askRoleChange(user, nextRole) {
    if (nextRole === user.role) return;
    setPending({ kind: "role", user, nextRole });
  }

  async function confirmPending() {
    if (!pending) return;
    setBusy(true);
    try {
      const { user } = pending;
      if (pending.kind === "role") {
        await apiRequest(`/admin/users/${user.id}`, {
          method: "PATCH",
          body: JSON.stringify({ role: pending.nextRole }),
        });
        showToast(`${user.full_name}'s role changed to ${pending.nextRole}.`);
      } else {
        const nextActive = !user.is_active;
        await apiRequest(`/admin/users/${user.id}`, {
          method: "PATCH",
          body: JSON.stringify({ is_active: nextActive }),
        });
        showToast(`${user.full_name} was ${nextActive ? "reactivated" : "deactivated"}.`);
      }
      setPending(null);
      await loadUsers();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setBusy(false);
    }
  }

  const columns = [
    {
      key: "full_name",
      header: "Name",
      render: (user) => <strong>{user.full_name}</strong>,
    },
    { key: "email", header: "Email" },
    {
      key: "role",
      header: "Role",
      render: (user) => {
        const isSelf = user.id === session.user.id;
        return (
          <select
            value={user.role}
            disabled={isSelf || busy}
            onChange={(event) => askRoleChange(user, event.target.value)}
            aria-label={`Role for ${user.full_name}`}
          >
            <option value="member">member</option>
            <option value="sparrow">sparrow</option>
            <option value="admin">admin</option>
          </select>
        );
      },
    },
    {
      key: "is_active",
      header: "Status",
      sortable: false,
      render: (user) => (
        <span className={`badge ${user.is_active ? "badge-approved" : "badge-rejected"}`}>
          {user.is_active ? "Active" : "Inactive"}
        </span>
      ),
    },
    {
      key: "created_at",
      header: "Joined",
      render: (user) => formatDate(user.created_at),
    },
    {
      key: "actions",
      header: "",
      sortable: false,
      render: (user) => {
        const isSelf = user.id === session.user.id;
        return (
          <button
            type="button"
            className={`btn-sm ${user.is_active ? "btn-danger" : "btn-success"}`}
            disabled={isSelf || busy}
            title={isSelf ? "You cannot change your own account" : undefined}
            onClick={() => setPending({ kind: "active", user })}
          >
            {user.is_active ? "Deactivate" : "Reactivate"}
          </button>
        );
      },
    },
  ];

  const pendingIsDeactivate = pending?.kind === "active" && pending.user.is_active;

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Users</h1>
          <p>Search, filter and manage member roles.</p>
        </div>
      </div>

      <div className="toolbar">
        <input
          type="search"
          value={query}
          onChange={(event) => setQuery(event.target.value)}
          placeholder="Search name or email..."
          aria-label="Search users"
        />
        <select
          value={role}
          onChange={(event) => {
            setRole(event.target.value);
            setPage(1);
          }}
          aria-label="Filter by role"
        >
          <option value="">All roles</option>
          <option value="member">member</option>
          <option value="sparrow">sparrow</option>
          <option value="admin">admin</option>
        </select>
        <button type="button" className="btn-secondary" onClick={loadUsers}>
          Refresh
        </button>
      </div>

      {loading ? (
        <Spinner label="Loading users..." />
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
            emptyTitle="No users found"
            emptyMessage="Try a different search or role filter."
          />
        </div>
      )}

      <ConfirmDialog
        open={Boolean(pending)}
        title={
          pending?.kind === "role"
            ? "Change this user's role?"
            : pendingIsDeactivate
              ? "Deactivate this user?"
              : "Reactivate this user?"
        }
        message={
          pending?.kind === "role"
            ? `Change ${pending.user.full_name} from ${pending.user.role} to ${pending.nextRole}?`
            : pendingIsDeactivate
              ? `${pending.user.full_name} will not be able to log in until reactivated.`
              : `${pending?.user.full_name} will be able to log in again.`
        }
        confirmLabel={pendingIsDeactivate ? "Deactivate" : "Confirm"}
        danger={pendingIsDeactivate}
        busy={busy}
        onConfirm={confirmPending}
        onCancel={() => setPending(null)}
      />
    </div>
  );
}
