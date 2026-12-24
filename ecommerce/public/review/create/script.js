const form = document.getElementById("reviewForm");
const productInput = document.getElementById("productId");

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  // The products page stores the chosen product before sending the member here
  const selectedId = localStorage.getItem("selectedProductId");
  if (selectedId) {
    productInput.value = selectedId;
  }
  updateHeading();
});

productInput.addEventListener("input", updateHeading);

// Shows the product name while the product id is still the one chosen on the products page
function updateHeading() {
  const name = localStorage.getItem("selectedProductName");
  const sameProduct = productInput.value === localStorage.getItem("selectedProductId");
  document.getElementById("pageHeading").textContent =
    name && sameProduct ? `Create Review for ${name}` : "Create Review";
}

form.addEventListener("submit", async (e) => {
  e.preventDefault();
  const button = form.querySelector("button[type='submit']");
  button.disabled = true;

  try {
    const data = await apiRequest("/api/review/create", "POST", {
      productId: productInput.value,
      rating: document.getElementById("rating").value,
      reviewText: document.getElementById("reviewText").value,
    });

    if (data.success) {
      showMessage(data.message, "success");
      localStorage.removeItem("selectedProductId");
      localStorage.removeItem("selectedProductName");
      setTimeout(() => goTo("/review/retrieve/all"), 1200);
      return;
    }
    showMessage(data.message, "error");
  } catch (err) {
    showMessage("Cannot connect to the server. Please try again.", "error");
  }

  button.disabled = false;
});
