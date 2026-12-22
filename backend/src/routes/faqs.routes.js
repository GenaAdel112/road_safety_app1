const router = require('express').Router();
const { Faq } = require('../models');
const { asyncHandler } = require('../utils/http');
const cache = require('../utils/cache');

const FAQS_CACHE_KEY = 'faqs:public';
const FAQS_TTL_MS = 5 * 60 * 1000;

// GET /api/faqs  (public, cached for 5 minutes)
router.get('/', asyncHandler(async (req, res) => {
  res.setHeader('Cache-Control', 'public, max-age=300');
  const cached = cache.get(FAQS_CACHE_KEY);
  if (cached) return res.json({ faqs: cached });

  const faqs = await Faq.find().sort({ order: 1, createdAt: 1 }).lean();
  cache.set(FAQS_CACHE_KEY, faqs, FAQS_TTL_MS);
  res.json({ faqs });
}));

module.exports = router;
