// Basic instructions are provided to guide students.
// Students are required to implement any additional code deem necessary
// for their app to work.

// What the table is currently showing: "none" for order lines, or the grouping used
let currentGroupBy = "none";

const DETAIL_HEADERS = [
  "Order ID", "Order Date", "Customer Name", "Gender", "Product Name",
  "Category", "Qty", "Unit Price", "Total Amount", "Status",
];

const GROUP_LABELS = {
  product: "Product",
  category: "Category",
  member: "Customer",
  gender: "Gender",
  age_group: "Age Group",
  status: "Order Status",
};

document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;

  // Set default date range: last 6 months to today
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

function formatDisplayDate(value) {
  const date = new Date(value);
  if (isNaN(date)) return "-";
  return date.toLocaleDateString("en-GB", { day: "2-digit", month: "short", year: "numeric" });
}

function formatMoney(value) {
  const amount = Number(value || 0);
  return "S$" + amount.toLocaleString("en-SG", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

function escapeHtml(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

// Reads the filters, asks the server for the summary and shows the table and stat cards.
// All filtering, sorting and grouping is done by the database function.
async function loadSummary() {
  const token = localStorage.getItem("token");
  const messageEl = document.getElementById("message");
  const searchBtn = document.querySelector(".btn-search");
  const groupBy = document.getElementById("groupBy").value;

  const params = new URLSearchParams({
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    productType: document.getElementById("productCategory").value,
    gender: document.getElementById("genderFilter").value,
    status: document.getElementById("statusFilter").value,
    ageGroup: document.getElementById("ageGroupFilter").value,
    groupBy,
    sortBy: document.getElementById("sortBy").value,
  });

  messageEl.className = "message hidden";
  searchBtn.disabled = true;
  showLoading(groupBy);

  try {
    const res = await fetch(`/api/admin/dashboard/salesOrderSummary?${params}`, {
      headers: { Authorization: `Bearer ${token}` },
    });

    // Not logged in, session expired, or not an admin
    if (res.status === 401 || res.status === 403) {
      logout();
      return;
    }

    const data = await res.json();

    if (data.success) {
      currentGroupBy = groupBy;
      renderTable(data.data);
      updateStatCards(data.totals);
    } else {
      clearTable();
      showMessage(messageEl, data.message, "error");
    }
  } catch (err) {
    clearTable();
    showMessage(messageEl, "Cannot connect to the server. Please try again.", "error");
  }

  searchBtn.disabled = false;
}

// Shows order lines (10 columns) or grouped results (7 columns) depending on currentGroupBy
function renderTable(rows) {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  const grouped = currentGroupBy !== "none";
  const columns = setTableHead(currentGroupBy);

  const unit = grouped ? "group" : "record";
  countEl.textContent = `${rows.length} ${unit}${rows.length !== 1 ? "s" : ""} found`;

  if (rows.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="${columns}" class="table-placeholder">
          <div class="placeholder-content">
            <div class="placeholder-icon">🔍</div>
            <p>No records match your filters.</p>
          </div>
        </td>
      </tr>`;
    return;
  }

  tbody.innerHTML = rows.map(grouped ? groupedRow : orderLineRow).join("");
}

function orderLineRow(r) {
  const gender = r.gender === "M" ? "Male" : r.gender === "F" ? "Female" : "-";
  return `
    <tr>
      <td>#${r.orderId}</td>
      <td>${formatDisplayDate(r.orderDate)}</td>
      <td>${escapeHtml(r.customerName)}</td>
      <td>${gender}</td>
      <td>${escapeHtml(r.productName)}</td>
      <td><span class="category-badge">${escapeHtml(r.category)}</span></td>
      <td>${Number(r.quantity)}</td>
      <td>${formatMoney(r.unitPrice)}</td>
      <td><strong>${formatMoney(r.totalAmount)}</strong></td>
      <td><span class="status-badge status-${escapeHtml(String(r.status).toLowerCase())}">${escapeHtml(r.status)}</span></td>
    </tr>`;
}

function groupedRow(r) {
  return `
    <tr>
      <td><strong>${escapeHtml(r.groupLabel)}</strong></td>
      <td>${Number(r.orderCount)}</td>
      <td>${Number(r.customerCount)}</td>
      <td>${Number(r.quantity)}</td>
      <td><strong>${formatMoney(r.totalAmount)}</strong></td>
      <td>${formatMoney(r.avgOrderValue)}</td>
      <td>${formatDisplayDate(r.orderDate)}</td>
    </tr>`;
}

// Draws the column headings for the chosen view and returns how many columns there are
function setTableHead(groupBy) {
  const headers = groupBy === "none"
    ? DETAIL_HEADERS
    : [GROUP_LABELS[groupBy], "Orders", "Customers", "Quantity", "Total Amount", "Avg Order Value", "Latest Order"];

  document.getElementById("summaryTableHead").innerHTML =
    `<tr>${headers.map((h) => `<th>${h}</th>`).join("")}</tr>`;
  return headers.length;
}

function showLoading(groupBy) {
  const columns = setTableHead(groupBy);
  document.getElementById("summaryTableBody").innerHTML =
    `<tr class="loading-row"><td colspan="${columns}"><div class="loading-cell"></div></td></tr>`;
}

// Shows the totals worked out by the database for the same filters.
// totals is null when no orders match, so the cards show zero.
function updateStatCards(totals) {
  const t = totals || {};
  document.getElementById("statTotalOrders").textContent = Number(t.orderCount || 0);
  document.getElementById("statTotalRevenue").textContent = formatMoney(t.totalAmount);
  document.getElementById("statTotalCustomers").textContent = Number(t.customerCount || 0);
  document.getElementById("statAvgOrder").textContent = formatMoney(t.avgOrderValue);
}

function clearTable() {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  currentGroupBy = "none";
  const columns = setTableHead("none");
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="${columns}" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>Use the filters above and click <strong>Search</strong> to load data.</p>
        </div>
      </td>
    </tr>`;

  // Reset stat cards
  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "order_date";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("ageGroupFilter").value = "";
  document.getElementById("groupBy").value = "none";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// Makes one CSV cell safe: quotes text with commas or quotes, and stops spreadsheets
// from running text that starts with = + - @ as a formula
function csvCell(text) {
  let value = String(text);
  if (/^[=+\-@]/.test(value)) value = "'" + value;
  return /[",\r\n]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

// Reads the table on screen (headings and rows) and returns it as CSV text, or null if there is no data
function buildCSV() {
  const table = document.getElementById("summaryTable");
  const bodyRows = [...table.querySelectorAll("tbody tr")]
    .filter((tr) => !tr.querySelector(".table-placeholder") && !tr.classList.contains("loading-row"));
  if (bodyRows.length === 0) return null;

  const cellText = (cell) => cell.textContent.replace(/\s+/g, " ").trim();
  const lines = [[...table.querySelectorAll("thead th")].map(cellText)]
    .concat(bodyRows.map((tr) => [...tr.cells].map(cellText)));

  return lines.map((line) => line.map(csvCell).join(",")).join("\r\n");
}

function exportCSV() {
  const csv = buildCSV();
  if (csv === null) {
    showMessage(document.getElementById("message"), "Nothing to export. Run a search first.", "error");
    return;
  }

  // The leading BOM lets Excel read the file as UTF-8
  const blob = new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = `sales_order_summary_${formatDate(new Date())}.csv`;
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
