module.exports = function errorHandler(err, req, res, next) { // eslint-disable-line no-unused-vars
  if (err.name === 'ValidationError' && err.errors) {
    const fields = Object.fromEntries(Object.entries(err.errors).map(([k, e]) => [k, e.message]));
    return res.status(400).json({ error: { message: 'Validation failed', fields } });
  }
  if (err.name === 'CastError') {
    return res.status(400).json({ error: { message: `Invalid value for ${err.path}`, fields: { [err.path]: 'Invalid value' } } });
  }
  if (err.code === 11000) {
    const field = Object.keys(err.keyPattern || {})[0] || 'field';
    return res.status(409).json({ error: { message: `${field} already exists`, fields: { [field]: 'Already in use' } } });
  }
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: { message: 'Malformed JSON body' } });
  }
  const status = err.status || 500;
  if (status === 500) console.error(err);
  res.status(status).json({
    error: {
      message: status === 500 ? 'Internal server error' : err.message,
      ...(err.code && { code: err.code }),
      ...(err.fields && { fields: err.fields }),
    },
  });
};
