const form = document.getElementById("updateForm");
const idInput = document.getElementById("reviewId");
const ratingInput = document.getElementById("rating");
const textInput = document.getElementById("reviewText");

document.addEventListener("DOMContentLoaded", async () => {
  if (!requireLogin()) return;

  // My Reviews sends the review id in the address, e.g. /review/update?id=6
  const id = new URLSearchParams(window.location.search).get("id");
  if (id) {
    idInput.value = id;
    idInput.readOnly = true;
    await loadCurrentReview(id);
  }
});

// Fills in the current rating and text so the member only changes what they want
async function loadCurrentReview(id) {
  try {
    const data = await apiRequest("/api/review/retrieve/all");
    if (!data.success) return;

    const review = data.reviews.find((r) => String(r.reviewId) === id);
    if (review) {
      ratingInput.value = String(review.rating);
      textInput.value = review.reviewText;
    }
  } catch (err) {
    // The form still works without the current values
  }
}

form.addEventListener("submit", async (e) => {
  e.preventDefault();
  const button = form.querySelector("button[type='submit']");
  button.disabled = true;

  // An empty id is sent as 0 so the database reports "Review not found."
  const id = idInput.value.trim() || "0";

  try {
    const data = await apiRequest(`/api/review/update/${encodeURIComponent(id)}`, "PUT", {
      rating: ratingInput.value,
      reviewText: textInput.value,
    });

    if (data.success) {
      showMessage(data.message, "success");
      setTimeout(() => goTo("/review/retrieve/all"), 1200);
      return;
    }
    showMessage(data.message, "error");
  } catch (err) {
    showMessage("Cannot connect to the server. Please try again.", "error");
  }

  button.disabled = false;
});
