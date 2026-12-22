const mongoose = require('mongoose');
const Product = require('../../models/Product.model');
const { products: fallbackProducts } = require('../../data/marketplaceCatalog');

const DEFAULT_PAGE_SIZE = 20;
const MAX_PAGE_SIZE = 100;

function parsePositiveInteger(value, fallback, maximum = Number.MAX_SAFE_INTEGER) {
  const parsed = Number.parseInt(value, 10);
  return Number.isInteger(parsed) && parsed > 0 ? Math.min(parsed, maximum) : fallback;
}

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function serializeProduct(product) {
  const source = typeof product.toObject === 'function' ? product.toObject() : product;
  const id = String(source._id || source.id || source.sku || '');
  const imageUrl = source.imageUrl || source.image_url || '';
  const price = Number(source.price) || 0;
  const compareAtPrice =
    Number(source.compareAtPrice || source.originalPrice || source.original_price) || price;
  const images =
    Array.isArray(source.images) && source.images.length
      ? source.images
      : imageUrl
        ? [imageUrl]
        : [];

  return {
    ...source,
    id,
    sku: source.sku || id,
    name: source.name || 'Product',
    description: source.description || '',
    price,
    compareAtPrice,
    originalPrice: compareAtPrice,
    category: source.category || '',
    brand: source.brand || 'Filnera',
    imageUrl,
    images,
    gallery: Array.isArray(source.gallery) && source.gallery.length ? source.gallery : images,
    features: Array.isArray(source.features) ? source.features : [],
    highlights: Array.isArray(source.highlights) ? source.highlights : [],
    specifications:
      source.specifications instanceof Map
        ? Object.fromEntries(source.specifications)
        : source.specifications || {},
    variants: Array.isArray(source.variants) ? source.variants : [],
    rating: Number(source.rating) || 0,
    reviewCount: Number(source.reviewCount) || 0,
    stock: Number(source.stock) || 0,
    isFeatured: Boolean(source.isFeatured),
    sellerName: source.sellerName || 'Filnera Store',
    tags: Array.isArray(source.tags) ? source.tags : [],
  };
}

function matchesFallback(product, query, category) {
  const searchableText = `${product.name} ${product.category} ${product.brand || ''}`;
  return (
    (!query || searchableText.toLowerCase().includes(query.toLowerCase())) &&
    (!category || product.category.toLowerCase() === category.toLowerCase())
  );
}

async function getProducts({
  query = '',
  category = '',
  page = 1,
  pageSize = DEFAULT_PAGE_SIZE,
} = {}) {
  const normalizedQuery = String(query).trim();
  const normalizedCategory = String(category).trim();
  const currentPage = parsePositiveInteger(page, 1);
  const limit = parsePositiveInteger(pageSize, DEFAULT_PAGE_SIZE, MAX_PAGE_SIZE);
  const offset = (currentPage - 1) * limit;
  const baseFilter = { isActive: { $ne: false } };

  if (normalizedQuery) {
    const expression = new RegExp(escapeRegex(normalizedQuery), 'i');
    baseFilter.$or = [
      { name: expression },
      { description: expression },
      { category: expression },
      { brand: expression },
      { tags: expression },
    ];
  }
  if (normalizedCategory) {
    baseFilter.category = new RegExp(`^${escapeRegex(normalizedCategory)}$`, 'i');
  }

  const catalogCount = await Product.countDocuments({ isActive: { $ne: false } });
  if (catalogCount === 0) {
    const items = fallbackProducts.filter((product) =>
      matchesFallback(product, normalizedQuery, normalizedCategory)
    );
    return {
      items: items.slice(offset, offset + limit).map(serializeProduct),
      total: items.length,
      page: currentPage,
      pageSize: limit,
    };
  }

  const [documents, total] = await Promise.all([
    Product.find(baseFilter)
      .sort({ isFeatured: -1, createdAt: -1, _id: 1 })
      .skip(offset)
      .limit(limit),
    Product.countDocuments(baseFilter),
  ]);

  return {
    items: documents.map(serializeProduct),
    total,
    page: currentPage,
    pageSize: limit,
  };
}

async function getProductById(id) {
  let product = null;
  if (mongoose.isObjectIdOrHexString(id)) {
    product = await Product.findOne({ _id: id, isActive: { $ne: false } });
  }
  if (!product) {
    product = await Product.findOne({ sku: id, isActive: { $ne: false } });
  }
  if (product) return serializeProduct(product);

  const fallback = fallbackProducts.find((item) => item.id === id);
  return fallback ? serializeProduct(fallback) : null;
}

module.exports = {
  getProducts,
  getProductById,
  serializeProduct,
};
