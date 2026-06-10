const Payment = require('../models/Payment');
const Order = require('../models/Order');
const { v4: uuidv4 } = require('uuid');

class PaymentService {
    static async createPayment(paymentData) {
        const { order_id, user_id, payment_method, amount } = paymentData;
        
        // Validate order
        const order = await Order.findById(order_id);
        if (!order) {
            throw new Error('Order not found');
        }
        
        if (order.payment_status === 'paid') {
            throw new Error('Order already paid');
        }
        
        if (amount !== order.total_amount) {
            throw new Error('Payment amount does not match order total');
        }
        
        const newPayment = {
            id: uuidv4(),
            order_id,
            user_id,
            payment_method,
            amount,
            payment_reference: paymentData.payment_reference,
            payment_data: paymentData.payment_data || {}
        };
        
        const payment = await Payment.create(newPayment);
        
        return payment;
    }
    
    static async getPaymentById(paymentId, userId, userRole) {
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        // Check permissions
        const order = await Order.findById(payment.order_id);
        if (payment.user_id !== userId && order.store_id !== userId && userRole !== 'admin') {
            throw new Error('Access denied');
        }
        
        return payment;
    }
    
    static async getOrderPayments(orderId, userId, userRole) {
        const order = await Order.findById(orderId);
        
        if (!order) {
            throw new Error('Order not found');
        }
        
        // Check permissions
        if (order.user_id !== userId && userRole !== 'admin') {
            throw new Error('Access denied');
        }
        
        const payments = await Payment.findByOrder(orderId);
        return payments;
    }
    
    static async completePayment(paymentId, transactionData) {
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        if (payment.status !== 'pending') {
            throw new Error('Payment already processed');
        }
        
        const completedPayment = await Payment.completePayment(paymentId, transactionData);
        
        // Update order payment status
        await Order.updatePaymentStatus(payment.order_id, 'paid');
        
        return completedPayment;
    }
    
    static async refundPayment(paymentId, userId, userRole, refundReason = null) {
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        const order = await Order.findById(payment.order_id);
        
        // Check permissions
        if (userRole !== 'admin') {
            throw new Error('Access denied');
        }
        
        if (payment.status !== 'completed') {
            throw new Error('Only completed payments can be refunded');
        }
        
        const refundedPayment = await Payment.updateStatus(paymentId, 'refunded');
        
        // Update order status and payment status
        await Order.updateStatus(order.id, 'refunded', refundReason);
        await Order.updatePaymentStatus(order.id, 'refunded');
        
        return refundedPayment;
    }
    
    static async getUserPayments(userId, pagination) {
        // This would need a method in Payment model to get by user_id
        const payments = await Payment.findByUserId(userId, pagination);
        return payments;
    }
    
    static async processGCashPayment(paymentId, mobileNumber) {
        // Mock GCash payment processing
        // In production, integrate with GCash API
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        // Simulate API call
        const transactionId = `GCASH_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
        
        return {
            success: true,
            transaction_id: transactionId,
            reference_number: transactionId
        };
    }
    
    static async processPayMayaPayment(paymentId, cardDetails) {
        // Mock PayMaya payment processing
        // In production, integrate with PayMaya API
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        const transactionId = `PAYMAYA_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
        
        return {
            success: true,
            transaction_id: transactionId,
            auth_code: transactionId
        };
    }
    
    static async processBankTransfer(paymentId, bankDetails) {
        // Handle bank transfer confirmation
        const payment = await Payment.findById(paymentId);
        
        if (!payment) {
            throw new Error('Payment not found');
        }
        
        // Mark as pending for manual verification
        await Payment.updateStatus(paymentId, 'pending');
        
        return {
            success: true,
            message: 'Payment pending verification',
            reference_number: payment.payment_reference
        };
    }
}

module.exports = PaymentService;