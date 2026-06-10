const express = require('express');
const router = express.Router();
const PaymentController = require('../controllers/PaymentController');
const { authenticate, authorize } = require('../middleware/auth');
const { USER_ROLES } = require('../config/constants');

// All payment routes require authentication
router.use(authenticate);

// Create payment
router.post('/', PaymentController.createPayment);

// Get payment by ID
router.get('/:id', PaymentController.getPaymentById);

// Get order payments
router.get('/order/:orderId', PaymentController.getOrderPayments);

// Complete payment
router.post('/:id/complete', PaymentController.completePayment);

// Refund payment (owner/admin)
router.post('/:id/refund',
    authorize(USER_ROLES.OWNER, USER_ROLES.ADMIN),
    PaymentController.refundPayment
);

// Get user payments
router.get('/user/my-payments', PaymentController.getMyPayments);

module.exports = router;