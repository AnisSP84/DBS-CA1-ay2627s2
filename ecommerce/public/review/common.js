// Shared helpers for the review pages

function getToken() {
  return localStorage.getItem("token");
}

function goTo(url) {
  window.location.href = url;
}

// Sends the member to the login page if they are not logged in
function requireLogin() {
  if (!getToken()) {
    goTo("/auth/login");
    return false;
  }
  document.getElementById("navUsername").textContent = localStorage.getItem("username") || "User";
  return true;
}

function logout() {
  localStorage.clear();
  goTo("/auth/login");
}

// Calls the API with the login token and returns the JSON response
async function apiRequest(url, method = "GET", body = null) {
  const options = { method, headers: { Authorization: `Bearer ${getToken()}` } };
  if (body) {
    options.headers["Content-Type"] = "application/json";
    options.body = JSON.stringify(body);
  }
  const res = await fetch(url, options);

  // The token is missing, invalid or expired
  if (res.status === 401 || res.status === 403) {
    logout();
    return { success: false, message: "Your session has expired. Please log in again." };
  }

  try {
    return await res.json();
  } catch (err) {
    return { success: false, message: "Unexpected response from the server." };
  }
}

function showMessage(text, type) {
  const el = document.getElementById("message");
  el.textContent = text;
  el.className = `message ${type}`;
}

// Stops review text from being treated as HTML
function escapeHtml(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function renderStars(rating) {
  const filled = "★".repeat(rating);
  const empty = "☆".repeat(5 - rating);
  return `<span class="stars">${filled}<span class="stars-empty">${empty}</span></span>`;
}

function formatDateTime(value) {
  const date = new Date(value);
  return isNaN(date) ? "-" : date.toLocaleString();
}
