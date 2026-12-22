const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const orderService = require('../../services/order/order.service');

function isAdmin(req) {
  return Array.isArray(req.user.roles) && req.user.roles.includes('admin');
}

const orderController = {
  getOrders: asyncHandler(async (req, res) => {
    const orders = await orderService.getOrders(req.user.sub, {
      status: req.query.status,
      admin: isAdmin(req),
    });
    return successResponse(res, 200, { items: orders }, 'Orders fetched');
  }),

  createOrder: asyncHandler(async (req, res) => {
    const result = await orderService.createOrder(req.user.sub, req.body);
    return successResponse(res, 201, result, 'Order confirmed');
  }),

  getOrderById: asyncHandler(async (req, res) => {
    const order = await orderService.getOrderById(req.user.sub, req.params.id, isAdmin(req));
    if (!order) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, order, 'Order details fetched');
  }),

  retryNotifications: asyncHandler(async (req, res) => {
    const order = await orderService.retryOrderNotifications(
      req.user.sub,
      req.params.id,
      isAdmin(req)
    );
    if (!order) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, order, 'Order notifications retried');
  }),

  getTracking: asyncHandler(async (req, res) => {
    const tracking = await orderService.getOrderTracking(req.user.sub, req.params.id, isAdmin(req));
    if (!tracking) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, tracking, 'Order tracking fetched');
  }),

  updateStatus: asyncHandler(async (req, res) => {
    if (!isAdmin(req)) throw new AppError('Admin access required.', 403);
    const order = await orderService.updateOrderStatus(req.params.id, req.body.status, {
      message: req.body.message,
      location: req.body.location,
    });
    if (!order) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, order, 'Order status updated');
  }),
};

module.exports = orderController;
