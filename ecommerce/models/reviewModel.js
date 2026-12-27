const { query } = require("../config/database");

const createReview = async (memberId, productId, rating, reviewText) => {
  await query("CALL create_review($1, $2, $3, $4)", [memberId, productId, rating, reviewText]);
};

const updateReview = async (reviewId, memberId, rating, reviewText) => {
  await query("CALL update_review($1, $2, $3, $4)", [reviewId, memberId, rating, reviewText]);
};

const deleteReview = async (reviewId, memberId) => {
  await query("CALL delete_review($1, $2)", [reviewId, memberId]);
};

const getReviews = async (memberId) => {
  const result = await query("SELECT * FROM get_reviews($1)", [memberId]);
  return result.rows;
};

module.exports = { createReview, updateReview, deleteReview, getReviews };
