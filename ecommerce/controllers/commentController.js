const commentModel = require("../models/commentModel");
const { toInt, toNull, handleError } = require("../utils/helpers");

const createComment = async (req, res) => {
  try {
    const { reviewId, parentCommentId, commentText } = req.body;

    // No parent means a top-level comment.
    // A parent that is not a number is sent as 0, so the database reports it as not found.
    const hasParent = toNull(parentCommentId) !== null;
    const parentId = hasParent ? toInt(parentCommentId) || 0 : null;

    await commentModel.createComment(req.user.id, toInt(reviewId), parentId, commentText);
    res.status(201).json({ success: true, message: "Comment added successfully." });
  } catch (err) {
    handleError(err, res);
  }
};

const getComments = async (req, res) => {
  try {
    const comments = await commentModel.getComments(toInt(req.params.reviewId));
    res.json({ success: true, comments });
  } catch (err) {
    handleError(err, res);
  }
};

const deleteComment = async (req, res) => {
  try {
    await commentModel.deleteComment(toInt(req.params.id), req.user.id);
    res.json({ success: true, message: "Comment deleted successfully." });
  } catch (err) {
    handleError(err, res);
  }
};

module.exports = { createComment, getComments, deleteComment };
