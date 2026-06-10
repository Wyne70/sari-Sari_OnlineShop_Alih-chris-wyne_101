const express = require('express');
const router = express.Router();
const CartController = require('../controllers/CartController');
const { authenticate } = require('../middleware/auth');

// All cart routes require authentication
router.use(authenticate);

// Get user's carts
router.get('/', CartController.getUserCarts);

// Get specific cart
router.get('/:cartId', CartController.getCartById);

// Add item to cart
router.post('/:cartId/items', CartController.addToCart);

// Update cart item quantity
router.put('/:cartId/items/:productId', CartController.updateCartItem);

// Remove item from cart
router.delete('/:cartId/items/:productId', CartController.removeFromCart);

// Clear cart
router.delete('/:cartId/clear', CartController.clearCart);

// Get cart summary
router.get('/:cartId/summary', CartController.getCartSummary);

module.exports = router;