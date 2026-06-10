const { query } = require('../config/database');

class Payment {
    static async create(paymentData) {
        const { id, order_id, user_id, payment_method, payment_reference, amount, payment_data, receipt_url } = paymentData;
        
        const result = await query(
            `INSERT INTO payments (id, order_id, user_id, payment_method, payment_reference, amount, payment_data, receipt_url)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
             RETURNING *`,
            [id, order_id, user_id, payment_method, payment_reference, amount, payment_data, receipt_url]
        );
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT p.*, o.order_number
             FROM payments p
             LEFT JOIN orders o ON p.order_id = o.id
             WHERE p.id = $1`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByOrder(orderId) {
        const result = await query(
            'SELECT * FROM payments WHERE order_id = $1 ORDER BY created_at DESC',
            [orderId]
        );
        return result.rows;
    }
    
    static async updateStatus(id, status) {
        const result = await query(
            `UPDATE payments 
             SET status = $1, 
                 paid_at = CASE WHEN $1 = 'completed' THEN CURRENT_TIMESTAMP ELSE paid_at END,
                 refunded_at = CASE WHEN $1 = 'refunded' THEN CURRENT_TIMESTAMP ELSE refunded_at END,
                 updated_at = CURRENT_TIMESTAMP
             WHERE id = $2
             RETURNING *`,
            [status, id]
        );
        return result.rows[0];
    }
    
    static async completePayment(paymentId, transactionData) {
        const result = await query(
            `UPDATE payments 
             SET status = 'completed',
                 paid_at = CURRENT_TIMESTAMP,
                 payment_data = payment_data || $1
             WHERE id = $2
             RETURNING *`,
            [transactionData, paymentId]
        );
        return result.rows[0];
    }
}

module.exports = Payment;