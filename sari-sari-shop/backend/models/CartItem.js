const { query } = require('../config/database');

class CartItem {
    static async add(cartId, productId, quantity, priceAtTime) {
        const totalPrice = quantity * priceAtTime;
        
        const result = await query(
            `INSERT INTO cart_items (cart_id, product_id, quantity, price_at_time, total_price)
             VALUES ($1, $2, $3, $4, $5)
             ON CONFLICT (cart_id, product_id) 
             DO UPDATE SET quantity = cart_items.quantity + $3, 
                           total_price = (cart_items.quantity + $3) * $4,
                           updated_at = CURRENT_TIMESTAMP
             RETURNING *`,
            [cartId, productId, quantity, priceAtTime, totalPrice]
        );
        
        return result.rows[0];
    }
    
    static async updateQuantity(cartId, productId, quantity) {
        const result = await query(
            `UPDATE cart_items 
             SET quantity = $1, 
                 total_price = $1 * price_at_time,
                 updated_at = CURRENT_TIMESTAMP
             WHERE cart_id = $2 AND product_id = $3
             RETURNING *`,
            [quantity, cartId, productId]
        );
        return result.rows[0];
    }
    
    static async remove(cartId, productId) {
        const result = await query(
            'DELETE FROM cart_items WHERE cart_id = $1 AND product_id = $2 RETURNING id',
            [cartId, productId]
        );
        return result.rows[0];
    }
    
    static async findByCart(cartId) {
        const result = await query(
            `SELECT ci.*, p.name as product_name, p.thumbnail_url, p.slug, p.store_id
             FROM cart_items ci
             LEFT JOIN products p ON ci.product_id = p.id
             WHERE ci.cart_id = $1
             ORDER BY ci.created_at DESC`,
            [cartId]
        );
        return result.rows;
    }
    
    static async getItem(cartId, productId) {
        const result = await query(
            'SELECT * FROM cart_items WHERE cart_id = $1 AND product_id = $2',
            [cartId, productId]
        );
        return result.rows[0];
    }
}

module.exports = CartItem;