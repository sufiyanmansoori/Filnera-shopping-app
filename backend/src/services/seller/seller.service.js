const crypto = require('crypto');
const mongoose = require('mongoose');
const Seller = require('../../models/Seller.model');
const Product = require('../../models/Product.model');
const User = require('../../models/User.model');
const orderStore = require('../supabase/order-store.service');
const AppError = require('../../exceptions/AppError');

function serialize(document) {
  const value = typeof document.toObject === 'function' ? document.toObject() : document;
  return { ...value, id: String(value._id || value.id) };
}

function validateSellerInput(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Seller profile details are required.', 400);
  }
  const data = {
    shopName: String(input.shopName || '').trim(),
    displayName: String(input.displayName || '').trim(),
    phone: String(input.phone || '').trim(),
    description: String(input.description || '').trim(),
  };
  if (!data.shopName || !data.displayName || !data.phone) {
    throw new AppError('Shop name, contact name, and phone are required.', 400);
  }
  if (
    data.shopName.length > 100 ||
    data.displayName.length > 100 ||
    data.description.length > 1000 ||
    data.phone.length > 24
  ) {
    throw new AppError('Seller profile details exceed the allowed length.', 400);
  }
  if (data.phone.length < 7) {
    throw new AppError('Enter a valid contact phone number.', 400);
  }
  return data;
}

function validateProductInput(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Product details are required.', 400);
  }
  const name = String(input.name || '').trim();
  const description = String(input.description || '').trim();
  const category = String(input.category || '').trim();
  const imageUrl = String(input.imageUrl || '').trim();
  const price = Number(input.price);
  const stock = Number(input.stock);
  const compareAtPrice =
    input.compareAtPrice == null || input.compareAtPrice === ''
      ? price
      : Number(input.compareAtPrice);
  if (!name || !category) {
    throw new AppError('Product name and category are required.', 400);
  }
  if (
    name.length > 160 ||
    description.length > 5000 ||
    category.length > 100 ||
    imageUrl.length > 2048
  ) {
    throw new AppError('Product details exceed the allowed length.', 400);
  }
  if (
    !Number.isFinite(price) ||
    price <= 0 ||
    !Number.isInteger(stock) ||
    stock < 0 ||
    !Number.isFinite(compareAtPrice) ||
    compareAtPrice < price
  ) {
    throw new AppError('Enter a valid price, compare-at price, and stock.', 400);
  }
  if (imageUrl && !/^https:\/\//i.test(imageUrl)) {
    throw new AppError('Product image must use a secure HTTPS URL.', 400);
  }
  return {
    name,
    description,
    category,
    imageUrl,
    price,
    compareAtPrice,
    originalPrice: compareAtPrice,
    stock,
    images: imageUrl ? [imageUrl] : [],
    gallery: imageUrl ? [imageUrl] : [],
  };
}

async function getSeller(ownerId) {
  return Seller.findOne({ ownerId: String(ownerId), status: 'active' });
}

async function requireSeller(ownerId) {
  const seller = await getSeller(ownerId);
  if (!seller) throw new AppError('Create an active seller profile first.', 403);
  return seller;
}

async function registerSeller(ownerId, input) {
  const profile = validateSellerInput(input);
  const user = await User.findById(String(ownerId));
  if (!user) throw new AppError('Your account could not be found.', 404);
  const existing = await Seller.findOne({ ownerId: String(ownerId) });
  if (existing) {
    if (existing.status !== 'active') {
      throw new AppError('This seller profile is currently unavailable.', 403);
    }
    return serialize(existing);
  }

  let seller;
  try {
    seller = await Seller.create({
      ...profile,
      ownerId: String(ownerId),
      email: user.email || '',
      status: 'active',
    });
  } catch (error) {
    if (error.code !== 11000) throw error;
    const concurrentSeller = await Seller.findOne({ ownerId: String(ownerId) });
    if (!concurrentSeller || concurrentSeller.status !== 'active') throw error;
    seller = concurrentSeller;
  }
  if (!user.roles.includes('seller')) {
    user.roles.push('seller');
    await user.save();
  }
  return serialize(seller);
}

async function getDashboard(ownerId) {
  const seller = await requireSeller(ownerId);
  const sellerId = String(seller._id);
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  const [totalProducts, orders] = await Promise.all([
    Product.countDocuments({ sellerId, isActive: { $ne: false } }),
    orderStore.getSellerOrders(sellerId, 1000),
  ]);
  const activeOrders = orders.filter((order) => order.status !== 'cancelled');
  const items = activeOrders.flatMap((order) => order.order_items || []);
  const grossOrderValue = items.reduce(
    (sum, item) => sum + Number(item.unit_price) * Number(item.quantity),
    0
  );
  const todayOrderValue = activeOrders
    .filter((order) => new Date(order.created_at) >= today)
    .flatMap((order) => order.order_items || [])
    .reduce((sum, item) => sum + Number(item.unit_price) * Number(item.quantity), 0);
  const pendingOrders = orders.filter((order) =>
    ['confirmed', 'processing', 'packed'].includes(order.status)
  ).length;
  return {
    totalProducts,
    grossOrderValue,
    todayOrderValue,
    pendingOrders,
  };
}

async function getProducts(ownerId) {
  const seller = await requireSeller(ownerId);
  const products = await Product.find({ sellerId: String(seller._id) })
    .sort({ createdAt: -1 })
    .limit(200);
  return products.map(serialize);
}

async function createProduct(ownerId, input) {
  const seller = await requireSeller(ownerId);
  const product = await Product.create({
    ...validateProductInput(input),
    sku: `SELL-${crypto.randomBytes(6).toString('hex').toUpperCase()}`,
    sellerId: String(seller._id),
    sellerName: seller.shopName,
    brand: seller.shopName,
    isActive: true,
    isFeatured: false,
  });
  return serialize(product);
}

async function updateProduct(ownerId, productId, input) {
  const seller = await requireSeller(ownerId);
  if (!mongoose.isObjectIdOrHexString(productId)) return null;
  const product = await Product.findOneAndUpdate(
    { _id: productId, sellerId: String(seller._id) },
    { $set: validateProductInput(input) },
    { new: true, runValidators: true }
  );
  return product ? serialize(product) : null;
}

async function removeProduct(ownerId, productId) {
  const seller = await requireSeller(ownerId);
  if (!mongoose.isObjectIdOrHexString(productId)) return false;
  const product = await Product.findOneAndUpdate(
    { _id: productId, sellerId: String(seller._id) },
    { $set: { isActive: false } },
    { new: true }
  );
  return Boolean(product);
}

async function getOrders(ownerId) {
  const seller = await requireSeller(ownerId);
  const sellerId = String(seller._id);
  const orders = await orderStore.getSellerOrders(sellerId);
  return orders.map((order) => {
    const items = (order.order_items || [])
      .filter((item) => item.seller_id === sellerId)
      .map((item) => ({
        ...item,
        productId: item.product_id,
        productName: item.product_name,
        productImage: item.product_image,
        unitPrice: Number(item.unit_price),
        sellerId: item.seller_id,
      }));
    const subtotal = items.reduce((sum, item) => sum + item.unitPrice * item.quantity, 0);
    return {
      id: String(order.id),
      orderNumber: order.order_number,
      status: order.status,
      createdAt: order.created_at,
      estimatedDelivery: order.estimated_delivery,
      trackingCode: order.tracking_code,
      shippingAddress: order.shipping_address,
      statusHistory: order.status_history || [],
      items,
      subtotal,
      total: subtotal,
    };
  });
}

async function updateProfile(ownerId, input) {
  const seller = await requireSeller(ownerId);
  const profile = validateSellerInput(input);
  Object.assign(seller, profile);
  await seller.save();
  await Product.updateMany(
    { sellerId: String(seller._id) },
    { $set: { sellerName: profile.shopName, brand: profile.shopName } }
  );
  return serialize(seller);
}

module.exports = {
  getSeller,
  registerSeller,
  getDashboard,
  getProducts,
  createProduct,
  updateProduct,
  removeProduct,
  getOrders,
  updateProfile,
  validateProductInput,
};
