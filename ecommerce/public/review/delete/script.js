const form = document.getElementById("deleteForm");
const idInput = document.getElementById("reviewId");

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  // My Reviews sends the review id in the address, e.g. /review/delete?id=6
  const id = new URLSearchParams(window.location.search).get("id");
  if (id) {
    idInput.value = id;
    idInput.readOnly = true;
  }
});

form.addEventListener("submit", async (e) => {
  e.preventDefault();

  if (!confirm("Delete this review and all of its comments?")) return;

  const button = form.querySelector("button[type='submit']");
  button.disabled = true;

  // An empty id is sent as 0 so the database reports "Review not found."
  const id = idInput.value.trim() || "0";

  try {
    const data = await apiRequest(`/api/review/delete/${encodeURIComponent(id)}`, "DELETE");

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
