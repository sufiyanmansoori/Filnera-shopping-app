const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const sellerService = require('../../services/seller/seller.service');

const sellerController = {
  getProfile: asyncHandler(async (req, res) => {
    const item = await sellerService.getSeller(req.user.sub);
    return successResponse(
      res,
      200,
      { item: item ? item.toObject() : null },
      'Seller profile fetched'
    );
  }),

  register: asyncHandler(async (req, res) => {
    const item = await sellerService.registerSeller(req.user.sub, req.body);
    return successResponse(res, 201, { item }, 'Seller account created');
  }),

  getDashboard: asyncHandler(async (req, res) => {
    const stats = await sellerService.getDashboard(req.user.sub);
    return successResponse(res, 200, { stats }, 'Seller dashboard fetched');
  }),

  getProducts: asyncHandler(async (req, res) => {
    const items = await sellerService.getProducts(req.user.sub);
    return successResponse(res, 200, { items }, 'Seller products fetched');
  }),

  createProduct: asyncHandler(async (req, res) => {
    const item = await sellerService.createProduct(req.user.sub, req.body);
    return successResponse(res, 201, { item }, 'Product created');
  }),

  updateProduct: asyncHandler(async (req, res) => {
    const item = await sellerService.updateProduct(req.user.sub, req.params.id, req.body);
    if (!item) throw new AppError('Product not found.', 404);
    return successResponse(res, 200, { item }, 'Product updated');
  }),

  removeProduct: asyncHandler(async (req, res) => {
    const removed = await sellerService.removeProduct(req.user.sub, req.params.id);
    if (!removed) throw new AppError('Product not found.', 404);
    return successResponse(res, 200, { id: req.params.id }, 'Product removed');
  }),

  getOrders: asyncHandler(async (req, res) => {
    const items = await sellerService.getOrders(req.user.sub);
    return successResponse(res, 200, { items }, 'Seller orders fetched');
  }),

  getWallet: asyncHandler(async (req, res) => {
    const wallet = await sellerService.getWallet(req.user.sub);
    return successResponse(res, 200, wallet, 'Seller wallet fetched');
  }),

  updateOrderStatus: asyncHandler(async (req, res) => {
    const item = await sellerService.updateOrderStatus(req.user.sub, req.params.id, req.body);
    if (!item) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, { item }, 'Order status updated');
  }),

  updateProfile: asyncHandler(async (req, res) => {
    const item = await sellerService.updateProfile(req.user.sub, req.body);
    return successResponse(res, 200, { item }, 'Seller profile updated');
  }),
};

module.exports = sellerController;
