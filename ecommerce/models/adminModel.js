const { query } = require("../config/database");

const getSaleOrderSummary = async (filters) => {
  const { startDate, endDate, productType, gender, status, ageGroup, groupBy, sortBy } = filters;
  const result = await query(
    "SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8)",
    [startDate, endDate, productType, gender, status, ageGroup, groupBy, sortBy]
  );
  return result.rows;
};

module.exports = { getSaleOrderSummary };
