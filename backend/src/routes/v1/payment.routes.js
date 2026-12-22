const express = require('express');
const { paymentController } = require('../../controllers');
const { authMiddleware } = require('../../middleware');
const router = express.Router();
router.get('/config', paymentController.getConfig);
router.post('/checkout', authMiddleware, paymentController.createCheckout);
router.post('/verify', authMiddleware, paymentController.verifyCheckout);
module.exports = router;
