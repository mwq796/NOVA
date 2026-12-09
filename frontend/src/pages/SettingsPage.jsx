import { useState } from "react";

import { apiRequest } from "../api.js";
import Modal from "../components/ui/Modal.jsx";
import { useToast } from "../components/ui/Toast.jsx";

export default function SettingsPage({ session }) {
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showPasswordForm, setShowPasswordForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const { showToast } = useToast();

  function closePasswordForm() {
    setCurrentPassword("");
    setNewPassword("");
    setConfirmPassword("");
    setShowPasswordForm(false);
  }

  async function handleChangePassword(event) {
    event.preventDefault();
    if (newPassword.length < 8) {
      showToast("New password must be at least 8 characters.", "error");
      return;
    }
    if (newPassword !== confirmPassword) {
      showToast("New password and confirmation do not match.", "error");
      return;
    }

    setSaving(true);
    try {
      await apiRequest("/auth/change-password", {
        method: "POST",
        body: JSON.stringify({
          current_password: currentPassword,
          new_password: newPassword,
        }),
      });
      showToast("Password changed.");
      closePasswordForm();
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div>
      <div className="page-heading">
        <div className="page-heading-copy">
          <p className="page-kicker">Admin</p>
          <h1>Settings</h1>
          <p>Your admin account and password.</p>
        </div>
        <button type="button" className="btn-primary" onClick={() => setShowPasswordForm(true)}>
          Change password
        </button>
      </div>

      <div className="settings-grid">
        <section className="card">
          <h2>Account</h2>
          <div className="detail-grid settings-details">
            <span>
              <strong>Name</strong>
              {session.user.full_name}
            </span>
            <span>
              <strong>Email</strong>
              {session.user.email}
            </span>
            <span>
              <strong>Role</strong>
              <span className="badge badge-approved">{session.user.role}</span>
            </span>
            {session.user.city && (
              <span>
                <strong>City</strong>
                {session.user.city}
              </span>
            )}
          </div>
        </section>

        <section className="card">
          <h2>Password</h2>
          <p className="card-note">Use a strong password with at least 8 characters.</p>
          <button type="button" className="btn-secondary" onClick={() => setShowPasswordForm(true)}>
            Change password
          </button>
        </section>
      </div>

      {showPasswordForm && (
        <Modal
          title="Change password"
          onClose={closePasswordForm}
          footer={
            <>
              <button type="button" className="btn-secondary" onClick={closePasswordForm} disabled={saving}>
                Cancel
              </button>
              <button type="submit" form="password-form" className="btn-primary" disabled={saving}>
                {saving ? "Saving..." : "Change password"}
              </button>
            </>
          }
        >
          <form id="password-form" className="form-grid" onSubmit={handleChangePassword}>
            <label>
              Current password
              <input
                type="password"
                required
                value={currentPassword}
                onChange={(event) => setCurrentPassword(event.target.value)}
                autoComplete="current-password"
              />
            </label>
            <label>
              New password
              <input
                type="password"
                required
                minLength={8}
                value={newPassword}
                onChange={(event) => setNewPassword(event.target.value)}
                autoComplete="new-password"
              />
            </label>
            <label>
              Confirm new password
              <input
                type="password"
                required
                minLength={8}
                value={confirmPassword}
                onChange={(event) => setConfirmPassword(event.target.value)}
                autoComplete="new-password"
              />
            </label>
          </form>
        </Modal>
      )}
    </div>
  );
}
