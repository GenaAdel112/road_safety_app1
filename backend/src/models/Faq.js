const mongoose = require('mongoose');

// EXTENSION (not in ERD image): stores Help screen FAQ items in MongoDB
const faqSchema = new mongoose.Schema(
  {
    question: { type: String, required: true, trim: true, maxlength: 200 },
    answer: { type: String, required: true, trim: true, maxlength: 1000 },
    order: { type: Number, default: 0 },
  },
  { timestamps: true }
);

faqSchema.index({ order: 1 });

module.exports = mongoose.model('Faq', faqSchema);
