const express = require('express');
const { reviewController } = require('../../controllers');
const { authMiddleware } = require('../../middleware');
const router = express.Router();
router.get('/:productId', reviewController.getReviews);
router.post('/:productId', authMiddleware, reviewController.createReview);
module.exports = router;
