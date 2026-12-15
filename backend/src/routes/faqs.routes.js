const router = require('express').Router();
const { Faq } = require('../models');
const { asyncHandler } = require('../utils/http');

// GET /api/faqs  (public)
router.get('/', asyncHandler(async (req, res) => {
  const faqs = await Faq.find().sort({ order: 1, createdAt: 1 }).lean();
  res.json({ faqs });
}));

module.exports = router;
