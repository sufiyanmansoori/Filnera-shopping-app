const express = require('express');
const { wishlistController } = require('../../controllers');
const { authMiddleware } = require('../../middleware');
const router = express.Router();
router.get('/', authMiddleware, wishlistController.getWishlist);
router.post('/', authMiddleware, wishlistController.addItem);
router.delete('/:productId', authMiddleware, wishlistController.removeItem);
module.exports = router;
