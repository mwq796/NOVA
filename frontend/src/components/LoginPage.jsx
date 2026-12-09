import { useState } from "react";
import { apiRequest, saveSession } from "../api.js";

export default function LoginPage({ onLoggedIn }) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");
    setBusy(true);
    try {
      const data = await apiRequest("/auth/login", {
        method: "POST",
        body: JSON.stringify({ email, password }),
      });

      if (data.role !== "admin") {
        setError("Admin access required. Please log in with an admin account.");
        return;
      }

      saveSession(data.access_token, data.user);
      onLoggedIn({ token: data.access_token, user: data.user });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="login-wrapper">
      <div className="card login-card">
        <div className="login-brand">
          <img src="/nova-logo.jpg" alt="NOVA — Education Empowers a Nation" />
          <p>Admin Portal</p>
        </div>
        <div className="login-body">
          {error && <div className="error-box">{error}</div>}

          <form onSubmit={handleSubmit} className="form-grid" style={{ marginBottom: 0 }}>
            <label>
              Email
              <input
                type="email"
                required
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                placeholder="admin@nova.test"
              />
            </label>
            <label>
              Password
              <input
                type="password"
                required
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                placeholder="••••••••"
              />
            </label>
            <button type="submit" className="btn-primary" disabled={busy}>
              {busy ? "Signing in..." : "Sign In"}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
