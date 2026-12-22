const mongoose = require('mongoose');

const productSchema = new mongoose.Schema({
  sku: { type: String, trim: true, unique: true, sparse: true },
  name: { type: String, required: true, trim: true, index: true },
  description: { type: String, default: '' },
  price: { type: Number, required: true, min: 0 },
  compareAtPrice: { type: Number, min: 0, default: 0 },
  originalPrice: { type: Number, min: 0, default: 0 },
  category: { type: String, required: true, trim: true, index: true },
  brand: { type: String, default: 'Filnera', trim: true },
  imageUrl: { type: String, default: '' },
  images: { type: [String], default: [] },
  gallery: { type: [String], default: [] },
  features: { type: [String], default: [] },
  rating: { type: Number, min: 0, max: 5, default: 0 },
  reviewCount: { type: Number, min: 0, default: 0 },
  stock: { type: Number, min: 0, default: 0 },
  isFeatured: { type: Boolean, default: false },
  sellerName: { type: String, default: 'Filnera Store' },
  sellerId: { type: String, default: '', index: true },
  tags: { type: [String], default: [] },
  isActive: { type: Boolean, default: true, index: true },
}, { timestamps: true });

productSchema.index({ name: 'text', description: 'text', brand: 'text' });

module.exports = productSchema;
