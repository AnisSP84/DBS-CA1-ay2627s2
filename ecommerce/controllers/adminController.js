const adminModel = require("../models/adminModel");
const { toNull, handleError } = require("../utils/helpers");

const getSaleOrderSummary = async (req, res) => {
  try {
    const { startDate, endDate, productType, gender, status, ageGroup, groupBy, sortBy } = req.query;

    // Empty filters mean "no filter"; the database validates the values
    const filters = {
      startDate: toNull(startDate),
      endDate: toNull(endDate),
      productType: toNull(productType),
      gender: toNull(gender),
      status: toNull(status),
      ageGroup: toNull(ageGroup),
      groupBy: toNull(groupBy) || "none",
      sortBy: toNull(sortBy) || "order_date",
    };

    const data = await adminModel.getSaleOrderSummary(filters);

    // Same filters grouped into one row for the stat cards
    const totalRows = await adminModel.getSaleOrderSummary({ ...filters, groupBy: "all" });

    res.json({ success: true, data, totals: totalRows[0] || null });
  } catch (err) {
    handleError(err, res);
  }
};

module.exports = { getSaleOrderSummary };
