const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const addressService = require('../../services/user/address.service');

const addressController = {
  getAddresses: asyncHandler(async (req, res) => {
    const items = await addressService.getAddresses(req.user.sub);
    return successResponse(res, 200, { items }, 'Addresses fetched');
  }),

  createAddress: asyncHandler(async (req, res) => {
    const item = await addressService.createAddress(req.user.sub, req.body);
    return successResponse(res, 201, { item }, 'Address saved');
  }),

  updateAddress: asyncHandler(async (req, res) => {
    const item = await addressService.updateAddress(
      req.user.sub,
      req.params.id,
      req.body,
    );
    return successResponse(res, 200, { item }, 'Address updated');
  }),

  setDefaultAddress: asyncHandler(async (req, res) => {
    const item = await addressService.setDefaultAddress(
      req.user.sub,
      req.params.id,
    );
    return successResponse(res, 200, { item }, 'Default address updated');
  }),

  removeAddress: asyncHandler(async (req, res) => {
    const items = await addressService.removeAddress(
      req.user.sub,
      req.params.id,
    );
    return successResponse(res, 200, { items }, 'Address removed');
  }),
};

module.exports = addressController;
