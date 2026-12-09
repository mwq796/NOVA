import { useEffect, useMemo, useState } from "react";
import EmptyState from "./EmptyState.jsx";

// Reusable table with clickable column headers and pagination.
// Pass serverSide + page + total + onPageChange when the API paginates.
export default function Table({
  columns,
  rows,
  pageSize = 10,
  emptyTitle = "Nothing here yet",
  emptyMessage,
  serverSide = false,
  page = 1,
  total,
  onPageChange,
}) {
  const [sortKey, setSortKey] = useState(null);
  const [sortDir, setSortDir] = useState("asc");
  const [localPage, setLocalPage] = useState(1);

  useEffect(() => {
    if (!serverSide) setLocalPage(1);
  }, [rows.length, serverSide]);

  const sortedRows = useMemo(() => {
    if (!sortKey) return rows;
    const column = columns.find((item) => item.key === sortKey);
    const valueOf = (row) =>
      column && column.sortValue ? column.sortValue(row) : row[sortKey];

    return [...rows].sort((a, b) => {
      const left = valueOf(a);
      const right = valueOf(b);
      if (left === right) return 0;
      if (left === null || left === undefined) return 1;
      if (right === null || right === undefined) return -1;
      const result = String(left).localeCompare(String(right), undefined, {
        numeric: true,
        sensitivity: "base",
      });
      return sortDir === "asc" ? result : -result;
    });
  }, [rows, sortKey, sortDir, columns]);

  const totalRows = serverSide ? total || 0 : sortedRows.length;
  const totalPages = Math.max(1, Math.ceil(totalRows / pageSize));
  const currentPage = serverSide ? page : localPage;
  const firstIndex = serverSide ? (currentPage - 1) * pageSize : (currentPage - 1) * pageSize;
  const visibleRows = serverSide
    ? sortedRows
    : sortedRows.slice((currentPage - 1) * pageSize, currentPage * pageSize);

  function changePage(nextPage) {
    if (nextPage < 1 || nextPage > totalPages) return;
    if (serverSide) {
      onPageChange?.(nextPage);
    } else {
      setLocalPage(nextPage);
    }
  }

  function toggleSort(key) {
    if (sortKey === key) {
      setSortDir((direction) => (direction === "asc" ? "desc" : "asc"));
    } else {
      setSortKey(key);
      setSortDir("asc");
    }
  }

  if (!rows.length) {
    return <EmptyState title={emptyTitle} message={emptyMessage} />;
  }

  return (
    <div>
      <div className="table-wrap">
        <table>
          <thead>
            <tr>
              {columns.map((column) => (
                <th
                  key={column.key}
                  className={column.sortable === false ? "" : "sortable"}
                  aria-sort={
                    sortKey === column.key
                      ? sortDir === "asc"
                        ? "ascending"
                        : "descending"
                      : "none"
                  }
                  onClick={() => column.sortable !== false && toggleSort(column.key)}
                >
                  {column.header}
                  {sortKey === column.key && <span className="sort-arrow">{sortDir === "asc" ? " ▲" : " ▼"}</span>}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {visibleRows.map((row, index) => (
              <tr key={row.id ?? index}>
                {columns.map((column) => (
                  <td key={column.key}>
                    {column.render ? column.render(row) : row[column.key]}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="table-footer">
        <span>
          Showing {totalRows === 0 ? 0 : firstIndex + 1}–{Math.min(firstIndex + pageSize, totalRows)} of {totalRows}
        </span>
        <div className="pagination">
          <button type="button" className="btn-secondary btn-sm" onClick={() => changePage(currentPage - 1)} disabled={currentPage <= 1}>
            Previous
          </button>
          <span>
            Page {currentPage} of {totalPages}
          </span>
          <button type="button" className="btn-secondary btn-sm" onClick={() => changePage(currentPage + 1)} disabled={currentPage >= totalPages}>
            Next
          </button>
        </div>
      </div>
    </div>
  );
}
