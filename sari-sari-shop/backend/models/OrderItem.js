const { query } = require('../config/database');

class OrderItem {
    static async create(orderId, productId, productName, productSku, quantity, priceAtTime) {
        const totalPrice = quantity * priceAtTime;
        
        const result = await query(
            `INSERT INTO order_items (order_id, product_id, product_name, product_sku, quantity, price_at_time, total_price)
             VALUES ($1, $2, $3, $4, $5, $6, $7)
             RETURNING *`,
            [orderId, productId, productName, productSku, quantity, priceAtTime, totalPrice]
        );
        
        return result.rows[0];
    }
    
    static async findByOrder(orderId) {
        const result = await query(
            `SELECT oi.*, p.thumbnail_url
             FROM order_items oi
             LEFT JOIN products p ON oi.product_id = p.id
             WHERE oi.order_id = $1
             ORDER BY oi.created_at DESC`,
            [orderId]
        );
        return result.rows;
    }
    
    static async getTotalItemsByProduct(productId) {
        const result = await query(
            `SELECT COALESCE(SUM(quantity), 0) as total_sold
             FROM order_items oi
             JOIN orders o ON o.id = oi.order_id
             WHERE oi.product_id = $1 AND o.status = 'delivered'`,
            [productId]
        );
        return parseInt(result.rows[0].total_sold);
    }
}

module.exports = OrderItem;