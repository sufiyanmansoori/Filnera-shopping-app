const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const productService = require('../../services/product/product.service');

const getProducts = asyncHandler(async (req, res) => {
  const result = await productService.getProducts({
    query: req.query.search || req.query.q || '',
    category: req.query.category || '',
    page: req.query.page,
    pageSize: req.query.page_size || req.query.pageSize,
  });
  return successResponse(res, 200, result, 'Products fetched');
});

const getProductById = asyncHandler(async (req, res) => {
  const product = await productService.getProductById(req.params.id);
  if (!product) return successResponse(res, 404, null, 'Product not found');
  return successResponse(res, 200, product, 'Product details fetched');
});

module.exports = { getProducts, getProductById };
