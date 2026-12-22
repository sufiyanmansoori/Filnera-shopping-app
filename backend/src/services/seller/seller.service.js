const crypto = require('crypto');
const mongoose = require('mongoose');
const Seller = require('../../models/Seller.model');
const Product = require('../../models/Product.model');
const User = require('../../models/User.model');
const orderStore = require('../supabase/order-store.service');
const sellerWalletStore = require('../supabase/seller-wallet-store.service');
const orderService = require('../order/order.service');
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
    gstNumber: String(input.gstNumber || '')
      .trim()
      .toUpperCase(),
    returnPolicy: String(input.returnPolicy || '').trim(),
    pickupAddress: String(input.pickupAddress || '').trim(),
  };
  if (!data.shopName || !data.displayName || !data.phone) {
    throw new AppError('Shop name, contact name, and phone are required.', 400);
  }
  if (
    data.shopName.length > 100 ||
    data.displayName.length > 100 ||
    data.description.length > 1000 ||
    data.phone.length > 24 ||
    data.gstNumber.length > 20 ||
    data.returnPolicy.length > 2000 ||
    data.pickupAddress.length > 500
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
  const rawImages = input.images === undefined ? [] : input.images;
  const brand = String(input.brand || '').trim();
  const price = Number(input.price);
  const stock = Number(input.stock);
  const highlights = input.highlights === undefined ? [] : input.highlights;
  const specifications = input.specifications === undefined ? {} : input.specifications;
  const variants = input.variants === undefined ? [] : input.variants;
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
    imageUrl.length > 2048 ||
    brand.length > 100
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
  if (!Array.isArray(rawImages) || rawImages.length > 10) {
    throw new AppError('Add no more than 10 product images.', 400);
  }
  const images = rawImages.map((url) => String(url || '').trim());
  if (images.some((url) => url.length > 2048 || !/^https:\/\//i.test(url))) {
    throw new AppError('Product images must use secure HTTPS URLs.', 400);
  }
  const primaryImageUrl = imageUrl || images[0] || '';
  if (primaryImageUrl && !/^https:\/\//i.test(primaryImageUrl)) {
    throw new AppError('Product image must use a secure HTTPS URL.', 400);
  }
  if (
    !Array.isArray(highlights) ||
    highlights.length > 20 ||
    highlights.some((item) => typeof item !== 'string' || item.trim().length > 160)
  ) {
    throw new AppError('Product highlights must be up to 20 short text items.', 400);
  }
  if (
    !specifications ||
    typeof specifications !== 'object' ||
    Array.isArray(specifications) ||
    Object.keys(specifications).length > 50 ||
    Object.entries(specifications).some(
      ([key, value]) =>
        !key.trim() || key.length > 100 || typeof value !== 'string' || value.length > 500
    )
  ) {
    throw new AppError('Product specifications contain invalid key/value data.', 400);
  }
  if (!Array.isArray(variants) || variants.length > 100) {
    throw new AppError('A product can have up to 100 variants.', 400);
  }
  const variantSkus = new Set();
  const cleanVariants = variants.map((variant) => {
    const sku = String(variant?.sku || '')
      .trim()
      .toUpperCase();
    const size = String(variant?.size || '').trim();
    const color = String(variant?.color || '').trim();
    const variantPrice =
      variant?.price == null || variant.price === '' ? price : Number(variant.price);
    const variantStock = Number(variant?.stock);
    const variantImage = String(variant?.imageUrl || '').trim();
    if (
      (!sku && !size && !color) ||
      sku.length > 80 ||
      size.length > 60 ||
      color.length > 60 ||
      !Number.isFinite(variantPrice) ||
      variantPrice <= 0 ||
      !Number.isInteger(variantStock) ||
      variantStock < 0 ||
      (variantImage && !/^https:\/\//i.test(variantImage))
    ) {
      throw new AppError('A product variant has invalid SKU, price, stock or image data.', 400);
    }
    if (sku && variantSkus.has(sku)) {
      throw new AppError('Variant SKUs must be unique within a product.', 400);
    }
    if (sku) variantSkus.add(sku);
    return {
      sku,
      size,
      color,
      price: variantPrice,
      stock: variantStock,
      imageUrl: variantImage,
    };
  });
  return {
    name,
    description,
    category,
    brand,
    imageUrl: primaryImageUrl,
    price,
    compareAtPrice,
    originalPrice: compareAtPrice,
    stock,
    images: images.length ? images : primaryImageUrl ? [primaryImageUrl] : [],
    gallery: images.length ? images : primaryImageUrl ? [primaryImageUrl] : [],
    highlights: highlights.map((item) => item.trim()),
    specifications,
    variants: cleanVariants,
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
    totalOrders: orders.length,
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
  const productInput = validateProductInput(input);
  const product = await Product.create({
    ...productInput,
    sku: `SELL-${crypto.randomBytes(6).toString('hex').toUpperCase()}`,
    sellerId: String(seller._id),
    sellerName: seller.shopName,
    brand: productInput.brand || seller.shopName,
    isActive: true,
    isFeatured: false,
  });
  return serialize(product);
}

async function updateProduct(ownerId, productId, input) {
  const seller = await requireSeller(ownerId);
  if (!mongoose.isObjectIdOrHexString(productId)) return null;
  const productInput = validateProductInput(input);
  if (!productInput.brand) productInput.brand = seller.shopName;
  const product = await Product.findOneAndUpdate(
    { _id: productId, sellerId: String(seller._id) },
    { $set: productInput },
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

async function updateOrderStatus(ownerId, orderId, input) {
  const status = String(input?.status || '').trim();
  const trackingCode = String(input?.trackingCode || '').trim();
  if (!['packed', 'shipped'].includes(status)) {
    throw new AppError('Seller status must be packed or shipped.', 400);
  }
  if (trackingCode.length > 80) {
    throw new AppError('Carrier tracking ID must be 80 characters or fewer.', 400);
  }
  if (status === 'shipped' && !trackingCode) {
    throw new AppError('Enter the carrier tracking ID before shipping.', 400);
  }

  const seller = await requireSeller(ownerId);
  const order = await orderService.getOrderById(ownerId, orderId, true);
  if (!order) throw new AppError('Order not found.', 404);
  const sellerId = String(seller._id);
  const sellerItems = order.items.filter((item) => item.sellerId === sellerId);
  if (!sellerItems.length) throw new AppError('This order has no products from your shop.', 404);
  if (sellerItems.length !== order.items.length) {
    throw new AppError(
      'This order contains products from multiple sellers and must be coordinated by Filnera support.',
      409
    );
  }
  const allowedCurrentStatuses = status === 'packed' ? ['confirmed', 'processing'] : ['packed'];
  if (!allowedCurrentStatuses.includes(order.status)) {
    throw new AppError(
      `Order must be ${status === 'packed' ? 'confirmed or processing' : 'packed'} before it can be ${status}.`,
      409
    );
  }

  return orderService.updateOrderStatus(orderId, status, {
    message:
      status === 'shipped'
        ? `Shipped by seller. Carrier tracking ID: ${trackingCode}`
        : 'Packed by seller.',
  });
}

async function getWallet(ownerId) {
  await requireSeller(ownerId);
  const user = await User.findById(String(ownerId));
  const supabaseId = user?.supabaseId;
  if (!orderStore.UUID_PATTERN.test(supabaseId || '')) {
    throw new AppError(
      'Link your seller account to Supabase before viewing wallet transactions.',
      409
    );
  }

  const [summaryResponse, transactionResponse] = await Promise.all([
    sellerWalletStore.getBalanceSummary(supabaseId),
    sellerWalletStore.getTransactions(supabaseId),
  ]);
  const summary = Array.isArray(summaryResponse) ? summaryResponse[0] : summaryResponse;
  if (!summary || typeof summary !== 'object' || !Array.isArray(transactionResponse)) {
    throw new AppError('Seller wallet storage returned an invalid response.', 502);
  }

  const toAmount = (value, field) => {
    const amount = Number(value);
    if (!Number.isFinite(amount)) {
      throw new AppError(`Seller wallet ${field} is invalid.`, 502);
    }
    return Number(amount.toFixed(2));
  };
  const transactions = transactionResponse.map((transaction) => {
    if (
      !transaction ||
      typeof transaction !== 'object' ||
      !['credit', 'debit', 'withdrawal'].includes(transaction.type) ||
      !['pending', 'cleared', 'failed', 'reversed'].includes(transaction.status)
    ) {
      throw new AppError('Seller wallet storage returned an invalid transaction.', 502);
    }
    return {
      id: String(transaction.id),
      amount: toAmount(transaction.amount, 'transaction amount'),
      type: transaction.type,
      status: transaction.status,
      description: String(transaction.description || ''),
      createdAt: transaction.created_at,
    };
  });

  return {
    summary: {
      totalEarnings: toAmount(summary.total_earnings, 'total earnings'),
      availableBalance: toAmount(summary.available_balance, 'available balance'),
      pendingClearance: toAmount(summary.pending_clearance, 'pending clearance'),
    },
    transactions,
  };
}

async function updateProfile(ownerId, input) {
  const seller = await requireSeller(ownerId);
  const profile = validateSellerInput(input);
  Object.assign(seller, profile);
  await seller.save();
  await Product.updateMany(
    { sellerId: String(seller._id) },
    { $set: { sellerName: profile.shopName } }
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
  getWallet,
  updateOrderStatus,
  updateProfile,
  validateProductInput,
};
