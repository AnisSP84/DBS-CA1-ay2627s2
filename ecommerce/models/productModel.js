const { query } = require("../config/database");
const commentModel = require("./commentModel");

const getAllProducts = async () => {
  const result = await query("SELECT * FROM public.product ORDER BY id");
  return result.rows;
};

const getProductById = async (id) => {
  const result = await query("SELECT * FROM public.product WHERE id = $1", [id]);
  return result.rows[0];
};

const getProductWithReviews = async (id) => {
  const product = await query("SELECT * FROM public.product WHERE id = $1", [id]);
  const reviews = await query(
    `SELECT r.id, r.member_id, r.rating, r.review_text, r.last_updated,
            m.username AS member_username
     FROM public.review r
     JOIN public.member m ON r.member_id = m.id
     WHERE r.product_id = $1
     ORDER BY r.last_updated DESC`,
    [id]
  );

  // Each review carries its comments as a flat list; replies point to their parent comment
  for (const review of reviews.rows) {
    review.comments = await commentModel.getComments(review.id);
  }

  return { product: product.rows[0], reviews: reviews.rows };
};

module.exports = { getAllProducts, getProductById, getProductWithReviews };