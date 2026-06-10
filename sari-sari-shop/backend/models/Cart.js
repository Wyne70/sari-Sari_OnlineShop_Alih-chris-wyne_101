const { query } = require('../config/database');

class Cart {
    static async createOrGet(userId, storeId) {
        let result = await query(
            `SELECT * FROM carts WHERE user_id = $1 AND store_id = $2`,
            [userId, storeId]
        );
        
        if (result.rows.length === 0) {
            result = await query(
                `INSERT INTO carts (user_id, store_id)
                 VALUES ($1, $2)
                 RETURNING *`,
                [userId, storeId]
            );
        }
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT c.*, s.store_name, COUNT(ci.id) as item_count
             FROM carts c
             LEFT JOIN stores s ON c.store_id = s.id
             LEFT JOIN cart_items ci ON ci.cart_id = c.id
             WHERE c.id = $1
             GROUP BY c.id, s.store_name`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByUser(userId) {
        const result = await query(
            `SELECT c.*, s.store_name, s.store_slug,
                    COUNT(ci.id) as item_count,
                    COALESCE(SUM(ci.total_price), 0) as total
             FROM carts c
             LEFT JOIN stores s ON c.store_id = s.id
             LEFT JOIN cart_items ci ON ci.cart_id = c.id
             WHERE c.user_id = $1
             GROUP BY c.id, s.store_name, s.store_slug
             ORDER BY c.created_at DESC`,
            [userId]
        );
        return result.rows;
    }
    
    static async updateTotals(cartId) {
        const result = await query(
            `UPDATE carts 
             SET total_items = (
                 SELECT COALESCE(SUM(quantity), 0)
                 FROM cart_items
                 WHERE cart_id = $1
             ),
             total_amount = (
                 SELECT COALESCE(SUM(total_price), 0)
                 FROM cart_items
                 WHERE cart_id = $1
             ),
             updated_at = CURRENT_TIMESTAMP
             WHERE id = $1
             RETURNING total_items, total_amount`,
            [cartId]
        );
        return result.rows[0];
    }
    
    static async clearCart(cartId) {
        await query('DELETE FROM cart_items WHERE cart_id = $1', [cartId]);
        const result = await query(
            'UPDATE carts SET total_items = 0, total_amount = 0 WHERE id = $1 RETURNING id',
            [cartId]
        );
        return result.rows[0];
    }
    
    static async delete(id) {
        await query('DELETE FROM cart_items WHERE cart_id = $1', [id]);
        const result = await query('DELETE FROM carts WHERE id = $1 RETURNING id', [id]);
        return result.rows[0];
    }
}

module.exports = Cart;