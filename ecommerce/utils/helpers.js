// Returns a whole number, or null if the value is missing or not a whole number
const toInt = (value) => {
  const number = Number(value);
  if (value === undefined || value === null || value === "" || !Number.isInteger(number)) {
    return null;
  }
  return number;
};

// Treats an empty form value as "no value"
const toNull = (value) => {
  if (value === undefined || value === null || value === "") {
    return null;
  }
  return value;
};

// Errors raised by the stored procedures (SQLSTATE P0001) are validation messages for the user
const handleError = (err, res) => {
  if (err.code === "P0001") {
    return res.status(400).json({ success: false, message: err.message });
  }
  // Date text the database cannot read, e.g. startDate=abc
  if (err.code === "22007" || err.code === "22008") {
    return res.status(400).json({ success: false, message: "Invalid date." });
  }
  console.error(err);
  res.status(500).json({ success: false, message: "Server error." });
};

module.exports = { toInt, toNull, handleError };
