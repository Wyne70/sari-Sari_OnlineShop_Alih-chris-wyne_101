const express = require('express');
const router = express.Router();
const OrderController = require('../controllers/OrderController');
const { authenticate, authorize } = require('../middleware/auth');
const { USER_ROLES } = require('../config/constants');

// All order routes require authentication
router.use(authenticate);

// Create order
router.post('/', OrderController.createOrder);

// Get user's orders
router.get('/my-orders', OrderController.getMyOrders);

// Get order by ID
router.get('/:id', OrderController.getOrderById);

// Get order by order number
router.get('/number/:orderNumber', OrderController.getOrderByNumber);

// Update order status (owner/admin)
router.patch('/:id/status',
    authorize(USER_ROLES.OWNER, USER_ROLES.ADMIN),
    OrderController.updateOrderStatus
);

// Cancel order
router.post('/:id/cancel', OrderController.cancelOrder);

// Get store orders (owner)
router.get('/store/:storeId',
    authorize(USER_ROLES.OWNER),
    OrderController.getStoreOrders
);

// Get order analytics (owner)
router.get('/analytics/:storeId',
    authorize(USER_ROLES.OWNER),
    OrderController.getOrderAnalytics
);

module.exports = router;