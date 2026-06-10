const { query } = require('../config/database');
const { generateOrderNumber } = require('../utils/helpers');

class Order {
    static async create(orderData) {
        const { id, user_id, store_id, subtotal, shipping_fee, tax, discount, total_amount, notes, shipping_address, billing_address } = orderData;
        const order_number = generateOrderNumber();
        
        const result = await query(
            `INSERT INTO orders (id, order_number, user_id, store_id, subtotal, shipping_fee, tax, discount, total_amount, notes, shipping_address, billing_address)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
             RETURNING id, order_number, status, created_at`,
            [id, order_number, user_id, store_id, subtotal, shipping_fee, tax, discount, total_amount, notes, shipping_address, billing_address]
        );
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT o.*, u.first_name, u.last_name, u.email, s.store_name,
                    COUNT(oi.id) as item_count
             FROM orders o
             LEFT JOIN users u ON o.user_id = u.id
             LEFT JOIN stores s ON o.store_id = s.id
             LEFT JOIN order_items oi ON oi.order_id = o.id
             WHERE o.id = $1
             GROUP BY o.id, u.first_name, u.last_name, u.email, s.store_name`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByOrderNumber(orderNumber) {
        const result = await query(
            'SELECT * FROM orders WHERE order_number = $1',
            [orderNumber]
        );
        return result.rows[0];
    }
    
    static async findByUser(userId, filters = {}, pagination = {}) {
        let queryText = 'SELECT * FROM orders WHERE user_id = $1';
        const values = [userId];
        let paramCount = 2;
        
        if (filters.status) {
            queryText += ` AND status = $${paramCount}`;
            values.push(filters.status);
            paramCount++;
        }
        
        if (filters.payment_status) {
            queryText += ` AND payment_status = $${paramCount}`;
            values.push(filters.payment_status);
            paramCount++;
        }
        
        queryText += ` ORDER BY created_at DESC`;
        
        if (pagination.limit) {
            queryText += ` LIMIT $${paramCount}`;
            values.push(pagination.limit);
            paramCount++;
            
            if (pagination.offset) {
                queryText += ` OFFSET $${paramCount}`;
                values.push(pagination.offset);
            }
        }
        
        const result = await query(queryText, values);
        return result.rows;
    }
    
    static async findByStore(storeId, filters = {}, pagination = {}) {
        let queryText = `SELECT o.*, u.first_name, u.last_name, u.email
                         FROM orders o
                         LEFT JOIN users u ON o.user_id = u.id
                         WHERE o.store_id = $1`;
        const values = [storeId];
        let paramCount = 2;
        
        if (filters.status) {
            queryText += ` AND o.status = $${paramCount}`;
            values.push(filters.status);
            paramCount++;
        }
        
        if (filters.start_date) {
            queryText += ` AND o.created_at >= $${paramCount}`;
            values.push(filters.start_date);
            paramCount++;
        }
        
        if (filters.end_date) {
            queryText += ` AND o.created_at <= $${paramCount}`;
            values.push(filters.end_date);
            paramCount++;
        }
        
        queryText += ` ORDER BY o.created_at DESC`;
        
        if (pagination.limit) {
            queryText += ` LIMIT $${paramCount}`;
            values.push(pagination.limit);
            paramCount++;
            
            if (pagination.offset) {
                queryText += ` OFFSET $${paramCount}`;
                values.push(pagination.offset);
            }
        }
        
        const result = await query(queryText, values);
        return result.rows;
    }
    
    static async updateStatus(id, status, reason = null) {
        let queryText = 'UPDATE orders SET status = $1, updated_at = CURRENT_TIMESTAMP';
        const values = [status, id];
        let paramCount = 2;
        
        if (status === 'delivered') {
            queryText += ', delivered_at = CURRENT_TIMESTAMP';
        }
        
        if (status === 'cancelled' && reason) {
            queryText += `, cancelled_at = CURRENT_TIMESTAMP, cancelled_reason = $${paramCount}`;
            values.push(reason);
            paramCount++;
        }
        
        queryText += ` WHERE id = $${paramCount} RETURNING *`;
        
        const result = await query(queryText, values);
        return result.rows[0];
    }
    
    static async updatePaymentStatus(id, paymentStatus) {
        const result = await query(
            `UPDATE orders 
             SET payment_status = $1, updated_at = CURRENT_TIMESTAMP
             WHERE id = $2
             RETURNING *`,
            [paymentStatus, id]
        );
        return result.rows[0];
    }
    
    static async getSalesAnalytics(storeId, startDate, endDate) {
        const result = await query(
            `SELECT 
                COUNT(*) as total_orders,
                COALESCE(SUM(total_amount), 0) as total_sales,
                COALESCE(AVG(total_amount), 0) as average_order_value,
                COUNT(CASE WHEN status = 'cancelled' THEN 1 END) as cancelled_orders,
                DATE(created_at) as date
             FROM orders
             WHERE store_id = $1 
               AND created_at BETWEEN $2 AND $3
               AND status != 'cancelled'
             GROUP BY DATE(created_at)
             ORDER BY date DESC`,
            [storeId, startDate, endDate]
        );
        return result.rows;
    }
}

module.exports = Order;