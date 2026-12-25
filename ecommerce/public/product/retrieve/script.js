let allProducts = [];
let currentReviews = [];
const myId = String(localStorage.getItem("memberId"));

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  // /product/retrieve?id=5 shows one product with its reviews and comments
  const productId = new URLSearchParams(window.location.search).get("id");
  document.getElementById("productDetail").addEventListener("click", handleDetailClick);
  if (productId) {
    loadProductDetail(productId);
  } else {
    loadProducts();
  }
});

// =============================================================
// Comments
// =============================================================

// One click listener for every comment button, using their data-action attribute
function handleDetailClick(event) {
  const button = event.target.closest("[data-action]");
  if (!button) return;

  const reviewId = Number(button.dataset.reviewId);
  const commentId = Number(button.dataset.commentId);

  if (button.dataset.action === "add-comment") createComment(reviewId, null, button);
  else if (button.dataset.action === "reply") createComment(reviewId, commentId, button);
  else if (button.dataset.action === "toggle-reply") toggleReplyForm(commentId);
  else if (button.dataset.action === "delete") deleteComment(commentId);
}

// Adds a top-level comment to a review, or a reply when parentCommentId is given.
// The database decides whether the member is allowed to.
async function createComment(reviewId, parentCommentId = null, button = null) {
  const textBox = document.getElementById(
    parentCommentId ? `replyText-${parentCommentId}` : `commentText-${reviewId}`
  );
  if (button) button.disabled = true;

  try {
    const data = await apiRequest("/api/comment/create", "POST", {
      reviewId,
      parentCommentId,
      commentText: textBox.value,
    });

    if (data.success) {
      if (!parentCommentId) textBox.value = "";
      await refreshComments(reviewId);
      showCommentMessage(reviewId, data.message, "success");
    } else {
      showCommentMessage(reviewId, data.message, "error");
    }
  } catch (err) {
    showCommentMessage(reviewId, "Cannot connect to the server. Please try again.", "error");
  }

  if (button) button.disabled = false;
}

// Deletes one of the member's own comments. Replies to it are deleted by the database.
async function deleteComment(commentId) {
  const review = findReviewByComment(commentId);
  if (!review) return;
  if (!confirm("Delete this comment and all replies to it?")) return;

  try {
    const data = await apiRequest(`/api/comment/delete/${commentId}`, "DELETE");

    if (data.success) {
      await refreshComments(review.id);
      showCommentMessage(review.id, data.message, "success");
    } else {
      showCommentMessage(review.id, data.message, "error");
    }
  } catch (err) {
    showCommentMessage(review.id, "Cannot connect to the server. Please try again.", "error");
  }
}

function findReviewByComment(commentId) {
  return currentReviews.find((r) => r.comments.some((c) => c.commentId === commentId));
}

// Loads the latest comments of one review and redraws only that review's thread
async function refreshComments(reviewId) {
  const review = currentReviews.find((r) => r.id === reviewId);
  const data = await apiRequest(`/api/comment/retrieve/${reviewId}`);
  if (!data.success) {
    showCommentMessage(reviewId, data.message, "error");
    return;
  }
  review.comments = data.comments;
  document.getElementById(`commentThread-${reviewId}`).innerHTML = renderThread(review);
  document.getElementById(`commentCount-${reviewId}`).textContent = review.comments.length;
}

function showCommentMessage(reviewId, text, type) {
  const el = document.getElementById(`commentMessage-${reviewId}`);
  el.textContent = text;
  el.className = `message ${type}`;
  setTimeout(() => {
    if (el.textContent === text) el.className = "message hidden";
  }, 4000);
}

function toggleReplyForm(commentId) {
  const form = document.getElementById(`replyForm-${commentId}`);
  form.classList.toggle("hidden");
  if (!form.classList.contains("hidden")) {
    document.getElementById(`replyText-${commentId}`).focus();
  }
}

// =============================================================
// Single product view
// =============================================================

async function loadProductDetail(id) {
  document.getElementById("productListView").classList.add("hidden");
  document.getElementById("productDetail").classList.remove("hidden");
  document.getElementById("pageTitle").textContent = "Product Details";
  document.getElementById("pageSubtitle").textContent = "Reviews and comments from our members";

  if (!/^\d+$/.test(id)) {
    showMessage("Product not found.", "error");
    return;
  }

  try {
    const data = await apiRequest(`/api/product/retrieve/${id}`);
    if (!data.success) {
      showMessage(data.message, "error");
      return;
    }
    currentReviews = data.reviews;
    renderProductDetail(data.product);
    renderReviews();
  } catch (err) {
    showMessage("Failed to load the product. Please try again.", "error");
  }
}

function renderProductDetail(p) {
  document.getElementById("productDetail").innerHTML = `
    <a href="/product/retrieve" class="back-link">← All Products</a>

    <div class="detail-card">
      <div class="table-scroll">
        <table class="detail-table">
          <thead>
            <tr>
              <th>Name</th><th>Description</th><th>Unit Price</th><th>Country</th>
              <th>Product Type</th><th>Image</th><th>Manufactured On</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td>${escapeHtml(p.name)}</td>
              <td>${escapeHtml(p.description || "No description available.")}</td>
              <td>S$${parseFloat(p.unitPrice).toFixed(2)}</td>
              <td>${escapeHtml(p.country || "N/A")}</td>
              <td>${escapeHtml(p.productType || "Bottle")}</td>
              <td class="detail-image">🍶</td>
              <td>${formatDateTime(p.manufacturedOn)}</td>
            </tr>
          </tbody>
        </table>
      </div>
      <button class="btn-review btn-inline" id="writeReviewBtn">✍️ Write a Review</button>
    </div>

    <h2 class="reviews-heading">Reviews For This Product</h2>
    <div id="reviewList"></div>`;

  document.getElementById("writeReviewBtn").addEventListener("click", () => {
    goToReview(p.id, encodeURIComponent(p.name));
  });
}

function renderReviews() {
  const list = document.getElementById("reviewList");
  if (currentReviews.length === 0) {
    list.innerHTML = `<div class="empty-reviews">No reviews yet for this product.</div>`;
    return;
  }
  list.innerHTML = currentReviews.map(renderReview).join("");
}

function renderReview(r) {
  const isMine = String(r.memberId) === myId;

  // The review author cannot start a thread on their own review
  const newCommentForm = isMine
    ? `<p class="comment-note">You cannot comment on your own review, but you can reply to other members' comments.</p>`
    : `<div class="new-comment">
         <textarea id="commentText-${r.id}" rows="2" placeholder="Write a comment..."></textarea>
         <button class="btn-comment" data-action="add-comment" data-review-id="${r.id}">Add Comment</button>
       </div>`;

  return `
    <article class="review-block">
      <div class="review-head">
        <span>Member Username: <strong>${escapeHtml(r.memberUsername)}</strong></span>
        ${isMine ? '<span class="badge badge-you">Your review</span>' : ""}
      </div>
      <div class="review-line">Rating: ${renderStars(r.rating)}</div>
      <p class="review-line">Review Text: ${escapeHtml(r.reviewText)}</p>
      <p class="review-date">Last Updated: ${formatDateTime(r.lastUpdated)}</p>

      <div class="comments-section">
        <h3 class="comments-heading">Comments (<span id="commentCount-${r.id}">${r.comments.length}</span>)</h3>
        <div id="commentMessage-${r.id}" class="message hidden"></div>
        <div id="commentThread-${r.id}">${renderThread(r)}</div>
        ${newCommentForm}
      </div>
    </article>`;
}

// Turns the flat comment list into a tree. Parents come before their replies, so one pass is enough.
function buildCommentTree(comments) {
  const byId = new Map();
  const roots = [];
  comments.forEach((c) => byId.set(c.commentId, { ...c, replies: [] }));
  byId.forEach((c) => {
    const parent = c.parentCommentId ? byId.get(c.parentCommentId) : null;
    (parent ? parent.replies : roots).push(c);
  });
  return roots;
}

function renderThread(review) {
  if (review.comments.length === 0) {
    return `<p class="no-comments">No comments yet.</p>`;
  }
  return buildCommentTree(review.comments).map((c) => renderComment(c, review, 0)).join("");
}

function renderComment(c, review, depth) {
  const isMine = String(c.memberId) === myId;
  const writtenByReviewAuthor = c.memberId === review.memberId;
  const viewerIsReviewAuthor = String(review.memberId) === myId;

  // The review author may only reply to other members' comments
  const canReply = !(viewerIsReviewAuthor && isMine);

  // Very deep threads stop indenting so they stay readable
  const repliesClass = depth >= 4 ? "replies flat" : "replies";

  return `
    <div class="comment" id="comment-${c.commentId}">
      <div class="comment-head">
        <strong>${escapeHtml(c.username)}</strong>
        ${writtenByReviewAuthor ? '<span class="badge badge-author">Review author</span>' : ""}
        ${isMine ? '<span class="badge badge-you">You</span>' : ""}
        <span class="comment-time">${formatDateTime(c.createdAt)}</span>
      </div>
      <p class="comment-text">${escapeHtml(c.commentText)}</p>
      <div class="comment-actions">
        ${canReply ? `<button class="link-btn" data-action="toggle-reply" data-comment-id="${c.commentId}">Reply</button>` : ""}
        ${isMine ? `<button class="link-btn danger" data-action="delete" data-comment-id="${c.commentId}">Delete</button>` : ""}
      </div>
      <div class="reply-form hidden" id="replyForm-${c.commentId}">
        <textarea id="replyText-${c.commentId}" rows="2" placeholder="Write a reply..."></textarea>
        <div class="reply-buttons">
          <button class="btn-comment" data-action="reply" data-review-id="${review.id}" data-comment-id="${c.commentId}">Post Reply</button>
          <button class="link-btn" data-action="toggle-reply" data-comment-id="${c.commentId}">Cancel</button>
        </div>
      </div>
      <div class="${repliesClass}">
        ${c.replies.map((r) => renderComment(r, review, depth + 1)).join("")}
      </div>
    </div>`;
}

// =============================================================
// Product list
// =============================================================

async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <div class="card-actions">
            <a class="btn-view" href="/product/retrieve?id=${p.id}">💬 View Reviews</a>
            <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
              ✍️ Write a Review
            </button>
          </div>
        </div>
      </div>`;
  }).join("");
}

function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName) {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  goTo("/review/create");
}

function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}
