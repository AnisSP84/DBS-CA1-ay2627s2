document.addEventListener("DOMContentLoaded", loadReviews);

async function loadReviews() {
  if (!requireLogin()) return;

  try {
    const data = await apiRequest("/api/review/retrieve/all");
    if (data.success) {
      renderReviews(data.reviews);
    } else {
      showMessage(data.message, "error");
      document.getElementById("reviewCount").textContent = "";
    }
  } catch (err) {
    showMessage("Cannot connect to the server. Please try again.", "error");
    document.getElementById("reviewCount").textContent = "";
  }
}

function renderReviews(reviews) {
  const list = document.getElementById("reviewList");
  document.getElementById("reviewCount").textContent =
    `You have written ${reviews.length} review${reviews.length !== 1 ? "s" : ""}.`;

  if (reviews.length === 0) {
    list.innerHTML = `
      <div class="empty-state">
        <p>You have not written any reviews yet.</p>
        <a href="/product/retrieve" class="btn btn-primary">Browse Products</a>
      </div>`;
    return;
  }

  list.innerHTML = reviews.map((r) => `
    <article class="review-card">
      <h2 class="review-title">Review ID: ${r.reviewId}</h2>
      <p><span class="review-label">Product Name:</span> ${escapeHtml(r.productName)}</p>
      <p><span class="review-label">Rating:</span> ${renderStars(r.rating)}</p>
      <p><span class="review-label">Review Text:</span> ${escapeHtml(r.reviewText)}</p>
      <p class="review-date">Last Updated: ${formatDateTime(r.lastUpdated)}</p>
      <div class="review-actions">
        <a href="/review/update?id=${r.reviewId}" class="btn btn-secondary">Update</a>
        <a href="/review/delete?id=${r.reviewId}" class="btn btn-danger">Delete</a>
      </div>
    </article>`).join("");
}
