// Simple fetch wrapper for the NOVA FastAPI backend (proxied via /api)

const TOKEN_KEY = "nova_admin_token";
const USER_KEY = "nova_admin_user";

// Token kept in memory for the current tab, and mirrored to localStorage so a
// refresh keeps the session. Any 401 clears both and returns to the login page.
let memoryToken = null;
let memoryUser = null;
let unauthorizedHandler = null;

function makeError(message, status) {
  const error = new Error(message);
  error.status = status;
  return error;
}

function notifyUnauthorized() {
  if (unauthorizedHandler) {
    unauthorizedHandler();
  } else {
    window.dispatchEvent(new Event("nova:unauthorized"));
  }
}

function handleUnauthorized() {
  clearSession();
  notifyUnauthorized();
}

export function setUnauthorizedHandler(handler) {
  unauthorizedHandler = handler;
}

export function getToken() {
  return memoryToken || localStorage.getItem(TOKEN_KEY);
}

export function getSavedSession() {
  const token = getToken();
  const rawUser = memoryUser ? JSON.stringify(memoryUser) : localStorage.getItem(USER_KEY);
  if (!token || !rawUser) return null;
  try {
    return { token, user: JSON.parse(rawUser) };
  } catch {
    return null;
  }
}

export function saveSession(token, user) {
  memoryToken = token;
  memoryUser = user;
  localStorage.setItem(TOKEN_KEY, token);
  localStorage.setItem(USER_KEY, JSON.stringify(user));
}

export function clearSession() {
  memoryToken = null;
  memoryUser = null;
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(USER_KEY);
}

export async function apiRequest(path, options = {}) {
  const token = getToken();
  const headers = {
    "Content-Type": "application/json",
    ...(options.headers || {}),
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const response = await fetch(`/api${path}`, {
    ...options,
    headers,
  });

  const data = await response.json().catch(() => ({}));

  if (response.status === 401 && !path.startsWith("/auth/")) {
    handleUnauthorized();
    throw makeError("Your session expired. Please log in again.", 401);
  }
  if (!response.ok) {
    throw makeError(data.detail || `Request failed (${response.status})`, response.status);
  }
  return data;
}

// Download a file (for example the attendee CSV) with the auth header, then
// return the blob so the caller can save it with a temporary object URL.
export async function apiDownload(path) {
  const token = getToken();
  const headers = token ? { Authorization: `Bearer ${token}` } : {};

  const response = await fetch(`/api${path}`, { headers });

  if (response.status === 401) {
    handleUnauthorized();
    throw makeError("Your session expired. Please log in again.", 401);
  }
  if (!response.ok) {
    const data = await response.json().catch(() => ({}));
    throw makeError(data.detail || `Download failed (${response.status})`, response.status);
  }
  return response.blob();
}

// Upload a multipart/form-data request (e.g., article .doc/.docx/.pdf attachment).
// Do NOT set Content-Type manually so the browser adds the multipart boundary.
export async function apiUpload(path, formData) {
  const token = getToken();
  const headers = token ? { Authorization: `Bearer ${token}` } : {};

  const response = await fetch(`/api${path}`, {
    method: "POST",
    headers,
    body: formData,
  });

  const data = await response.json().catch(() => ({}));

  if (response.status === 401 && !path.startsWith("/auth/")) {
    handleUnauthorized();
    throw makeError("Your session expired. Please log in again.", 401);
  }
  if (!response.ok) {
    throw makeError(data.detail || `Upload failed (${response.status})`, response.status);
  }
  return data;
}
