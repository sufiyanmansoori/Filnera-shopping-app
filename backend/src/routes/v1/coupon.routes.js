const express = require('express');
const { couponController } = require('../../controllers');
const { authMiddleware } = require('../../middleware');
const router = express.Router();
router.get('/', couponController.getCoupons);
router.post('/validate', authMiddleware, couponController.applyCoupon);
router.post('/', authMiddleware, couponController.createCoupon);
module.exports = router;
