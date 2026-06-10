const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { ORDER_SELECT, ORDER_ITEM_SELECT } = require('../models/Order');
const Helpers = require('../utils/helpers');

class OrderRepository extends BaseRepository {
    constructor() {
        super('orders');
    }

    async findById(id) {
        const orderResult = await query(
            `SELECT ${ORDER_SELECT} FROM orders o WHERE o.id = $1 AND o.deleted_at IS NULL`,
            [id]
        );

        if (orderResult.rows.length === 0) return null;

        const itemsResult = await query(
            `SELECT ${ORDER_ITEM_SELECT} FROM order_items oi WHERE oi.order_id = $1`,
            [id]
        );

        return {
            ...orderResult.rows[0],
            items: itemsResult.rows,
        };
    }

    async findByOrderNumber(orderNumber) {
        const result = await query(
            `SELECT ${ORDER_SELECT} FROM orders o WHERE o.order_number = $1 AND o.deleted_at IS NULL`,
            [orderNumber]
        );
        return result.rows[0] || null;
    }

    async findByUserId(userId, page = 1, perPage = 20, status = null) {
        const offset = (page - 1) * perPage;
        const conditions = ['o.user_id = $1', 'o.deleted_at IS NULL'];
        const params = [userId];
        let paramIndex = 1;

        if (status) {
            paramIndex++;
            conditions.push(`o.status = $${paramIndex}`);
            params.push(status);
        }

        const whereClause = conditions.join(' AND ');

        const dataResult = await query(
            `SELECT ${ORDER_SELECT} FROM orders o WHERE ${whereClause} 
             ORDER BY o.created_at DESC LIMIT $${paramIndex + 1} OFFSET $${paramIndex + 2}`,
            [...params, perPage, offset]
        );

        const countResult = await query(
            `SELECT COUNT(*) FROM orders o WHERE ${whereClause}`,
            params
        );

        return { data: dataResult.rows, totalCount: parseInt(countResult.rows[0].count, 10) };
    }

    async findByStoreId(storeId, page = 1, perPage = 20, status = null) {
        const offset = (page - 1) * perPage;
        const conditions = ['o.store_id = $1', 'o.deleted_at IS NULL'];
        const params = [storeId];
        let paramIndex = 1;

        if (status) {
            paramIndex++;
            conditions.push(`o.status = $${paramIndex}`);
            params.push(status);
        }

        const whereClause = conditions.join(' AND ');

        const dataResult = await query(
            `SELECT ${ORDER_SELECT} FROM orders o WHERE ${whereClause} 
             ORDER BY o.created_at DESC LIMIT $${paramIndex + 1} OFFSET $${paramIndex + 2}`,
            [...params, perPage, offset]
        );

        const countResult = await query(
            `SELECT COUNT(*) FROM orders o WHERE ${whereClause}`,
            params
        );

        return { data: dataResult.rows, totalCount: parseInt(countResult.rows[0].count, 10) };
    }

    async createOrder(orderData, items) {
        return await this.transaction(async (client) => {
            // Create order
            const orderResult = await client.query(
                `INSERT INTO orders (id, order_number, user_id, store_id, status, subtotal, delivery_fee, 
                 discount_amount, total_amount, payment_method, payment_status, notes,
                 delivery_address, delivery_barangay, delivery_city, contact_phone, contact_name)
                 VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17)
                 RETURNING *`,
                [
                    orderData.id, orderData.order_number, orderData.user_id,
                    orderData.store_id, orderData.status || 'pending',
                    orderData.subtotal, orderData.delivery_fee || 0,
                    orderData.discount_amount || 0, orderData.total_amount,
                    orderData.payment_method, 'pending', orderData.notes,
                    orderData.delivery_address, orderData.delivery_barangay,
                    orderData.delivery_city, orderData.contact_phone, orderData.contact_name
                ]
            );

            // Create order items and update stock
            for (const item of items) {
                await client.query(
                    `INSERT INTO order_items (id, order_id, product_id, product_name, product_image, quantity, unit_price, subtotal)
                     VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
                    [
                        Helpers.generateUUID(), orderData.id, item.product_id,
                        item.product_name, item.product_image, item.quantity,
                        item.unit_price, item.subtotal
                    ]
                );

                // Deduct stock
                await client.query(
                    `UPDATE products SET stock_quantity = stock_quantity - $1 WHERE id = $2`,
                    [item.quantity, item.product_id]
                );
            }

            return orderResult.rows[0];
        });
    }

    async updateStatus(id, status, extraData = {}) {
        const updates = ['status = $1'];
        const params = [status];
        let paramIndex = 1;

        if (status === 'cancelled') {
            paramIndex++;
            updates.push(`cancelled_at = $${paramIndex}`);
            params.push(new Date().toISOString());

            if (extraData.cancellation_reason) {
                paramIndex++;
                updates.push(`cancellation_reason = $${paramIndex}`);
                params.push(extraData.cancellation_reason);
            }
        }

        if (status === 'delivered') {
            paramIndex++;
            updates.push(`completed_at = $${paramIndex}`);
            params.push(new Date().toISOString());
        }

        paramIndex++;
        params.push(id);

        const result = await query(
            `UPDATE orders SET ${updates.join(', ')} WHERE id = $${paramIndex} AND deleted_at IS NULL RETURNING *`,
            params
        );
        return result.rows[0] || null;
    }

    async getStoreSalesStats(storeId, startDate, endDate) {
        const result = await query(
            `SELECT 
                COUNT(*) as total_orders,
                COALESCE(SUM(total_amount), 0) as total_revenue,
                COALESCE(AVG(total_amount), 0) as average_order_value,
                COUNT(CASE WHEN status = 'delivered' THEN 1 END) as delivered_orders,
                COUNT(CASE WHEN status = 'cancelled' THEN 1 END) as cancelled_orders,
                COUNT(CASE WHEN status = 'pending' THEN 1 END) as pending_orders
             FROM orders 
             WHERE store_id = $1 AND created_at BETWEEN $2 AND $3 AND deleted_at IS NULL`,
            [storeId, startDate, endDate]
        );
        return result.rows[0];
    }

    async getBestSellingProducts(storeId, limit = 10) {
        const result = await query(
            `SELECT oi.product_id, oi.product_name, 
                    SUM(oi.quantity) as total_sold,
                    SUM(oi.subtotal) as total_revenue
             FROM order_items oi
             JOIN orders o ON o.id = oi.order_id AND o.deleted_at IS NULL
             WHERE o.store_id = $1 AND o.status = 'delivered'
             GROUP BY oi.product_id, oi.product_name
             ORDER BY total_sold DESC LIMIT $2`,
            [storeId, limit]
        );
        return result.rows;
    }
}

module.exports = new OrderRepository();