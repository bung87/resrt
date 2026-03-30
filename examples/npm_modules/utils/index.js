// Utility library
exports.formatDate = function(date) {
  return date.toISOString();
};

exports.capitalize = function(str) {
  return str.charAt(0).toUpperCase() + str.slice(1);
};

exports.randomInt = function(min, max) {
  return Math.floor(Math.random() * (max - min + 1)) + min;
};
