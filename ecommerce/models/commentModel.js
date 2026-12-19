const { query } = require("../config/database");

// A null parentCommentId creates a top-level comment
const createComment = async (memberId, reviewId, parentCommentId, commentText) => {
  await query("CALL create_comment($1, $2, $3, $4)", [memberId, reviewId, parentCommentId, commentText]);
};

const getComments = async (reviewId) => {
  const result = await query("SELECT * FROM get_comments($1)", [reviewId]);
  return result.rows;
};

const deleteComment = async (commentId, memberId) => {
  await query("CALL delete_comment($1, $2)", [commentId, memberId]);
};

module.exports = { createComment, getComments, deleteComment };
