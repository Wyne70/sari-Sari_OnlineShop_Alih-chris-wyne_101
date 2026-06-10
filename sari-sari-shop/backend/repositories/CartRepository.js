const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { CART_SELECT, CART_ITEM_SELECT } = require('../models/Cart');

class CartRepository extends BaseRepository {
    constructor() {
        super('carts');
    }

    async findActiveCartByUserId(userId) {
        const result = await query(
            `SELECT ${CART_SELECT} FROM carts c WHERE c.user_id = $1 AND c.is_active = TRUE`,
            [userId]
        );
        return result.rows[0] || null;
    }

    async findCartWithItems(cartId) {
        const cartResult = await query(
            `SELECT ${CART_SELECT} FROM carts c WHERE c.id = $1`,
            [cartId]
        );

        if (cartResult.rows.length === 0) return null;

        const itemsResult = await query(
            `SELECT ${CART_ITEM_SELECT}, p.name as product_name, p.image_url as product_image, p.price as current_price
             FROM cart_items ci 
             JOIN products p ON p.id = ci.product_id AND p.deleted_at IS NULL
             WHERE ci.cart_id = $1`,
            [cartId]
        );

        return {
            ...cartResult.rows[0],
            items: itemsResult.rows,
        };
    }

    async createCart(userId, storeId) {
        const result = await query(
            `INSERT INTO carts (user_id, store_id) VALUES ($1, $2) RETURNING *`,
            [userId, storeId]
        );
        return result.rows[0];
    }

    async deactivateCart(cartId) {
        await query(
            `UPDATE carts SET is_active = FALSE WHERE id = $1`,
            [cartId]
        );
    }

    async addCartItem(cartId, productId, quantity, unitPrice, notes = null) {
        const result = await query(
            `INSERT INTO cart_items (cart_id, product_id, quantity, unit_price, notes) 
             VALUES ($1, $2, $3, $4, $5) 
             ON CONFLICT (cart_id, product_id) 
             DO UPDATE SET quantity = cart_items.quantity + $3, unit_price = $4, notes = $5, updated_at = NOW()
             RETURNING *`,
            [cartId, productId, quantity, unitPrice, notes]
        );
        return result.rows[0];
    }

    async updateCartItem(itemId, quantity, notes = null) {
        const result = await query(
            `UPDATE cart_items SET quantity = $1, notes = $2, updated_at = NOW() WHERE id = $3 RETURNING *`,
            [quantity, notes, itemId]
        );
        return result.rows[0] || null;
    }

    async removeCartItem(itemId) {
        const result = await query(
            `DELETE FROM cart_items WHERE id = $1 RETURNING id`,
            [itemId]
        );
        return result.rows[0] ? true : false;
    }

    async clearCart(cartId) {
        await query(
            `DELETE FROM cart_items WHERE cart_id = $1`,
            [cartId]
        );
    }

    async getCartTotal(cartId) {
        const result = await query(
            `SELECT COALESCE(SUM(subtotal), 0) as total FROM cart_items WHERE cart_id = $1`,
            [cartId]
        );
        return parseFloat(result.rows[0].total);
    }
}

module.exports = new CartRepository();