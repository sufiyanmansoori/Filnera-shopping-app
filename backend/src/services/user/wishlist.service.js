const Wishlist = require('../../models/Wishlist.model');
const productService = require('../product/product.service');

async function getWishlist(userId) {
  const wishlist = await Wishlist.findOne({ userId }).lean();
  const ids = wishlist?.productIds || [];
  const products = await Promise.all(ids.map((id) => productService.getProductById(id)));
  return products.filter(Boolean);
}

async function addItem(userId, productId) {
  const product = await productService.getProductById(productId);
  if (!product) return null;

  const wishlist = await Wishlist.findOneAndUpdate(
    { userId },
    { $addToSet: { productIds: productId } },
    { new: true, upsert: true, setDefaultsOnInsert: true }
  ).lean();
  return { wishlist, product };
}

async function removeItem(userId, productId) {
  const wishlist = await Wishlist.findOneAndUpdate(
    { userId },
    { $pull: { productIds: productId } },
    { new: true }
  ).lean();
  return wishlist || { userId, productIds: [] };
}

module.exports = { getWishlist, addItem, removeItem };
