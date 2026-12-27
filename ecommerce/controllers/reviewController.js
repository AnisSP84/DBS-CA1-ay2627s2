const reviewModel = require("../models/reviewModel");
const { toInt, handleError } = require("../utils/helpers");

// The member id always comes from the login token (req.user), never from the request body
const createReview = async (req, res) => {
  try {
    const { productId, rating, reviewText } = req.body;
    await reviewModel.createReview(req.user.id, toInt(productId), toInt(rating), reviewText);
    res.status(201).json({ success: true, message: "Review created successfully." });
  } catch (err) {
    handleError(err, res);
  }
};

const getMyReviews = async (req, res) => {
  try {
    const reviews = await reviewModel.getReviews(req.user.id);
    res.json({ success: true, reviews });
  } catch (err) {
    handleError(err, res);
  }
};

const updateReview = async (req, res) => {
  try {
    const { rating, reviewText } = req.body;
    await reviewModel.updateReview(toInt(req.params.id), req.user.id, toInt(rating), reviewText);
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    handleError(err, res);
  }
};

const deleteReview = async (req, res) => {
  try {
    await reviewModel.deleteReview(toInt(req.params.id), req.user.id);
    res.json({ success: true, message: "Review deleted successfully." });
  } catch (err) {
    handleError(err, res);
  }
};

module.exports = { createReview, getMyReviews, updateReview, deleteReview };
