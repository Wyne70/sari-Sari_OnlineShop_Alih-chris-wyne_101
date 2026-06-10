const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { PRODUCT_SELECT } = require('../models/Product');

class ProductRepository extends BaseRepository {
    constructor() {
        super('products');
    }

    async findById(id) {
        const result = await query(
            `SELECT ${PRODUCT_SELECT} FROM products p WHERE p.id = $1 AND p.deleted_at IS NULL`,
            [id]
        );
        return result.rows[0] || null;
    }

    async findByStoreId(storeId, page = 1, perPage = 20, filters = {}) {
        const offset = (page - 1) * perPage;
        const conditions = ['p.store_id = $1', 'p.deleted_at IS NULL'];
        const params = [storeId];
        let paramIndex = 1;

        if (filters.category_id) {
            paramIndex++;
            conditions.push(`p.category_id = $${paramIndex}`);
            params.push(filters.category_id);
        }

        if (filters.is_active !== undefined) {
            paramIndex++;
            conditions.push(`p.is_active = $${paramIndex}`);
            params.push(filters.is_active);
        } else {
            conditions.push(`p.is_active = TRUE`);
        }

        if (filters.is_featured) {
            paramIndex++;
            conditions.push(`p.is_featured = $${paramIndex}`);
            params.push(true);
        }

        if (filters.min_price !== undefined) {
            paramIndex++;
            conditions.push(`p.price >= $${paramIndex}`);
            params.push(filters.min_price);
        }

        if (filters.max_price !== undefined) {
            paramIndex++;
            conditions.push(`p.price <= $${paramIndex}`);
            params.push(filters.max_price);
        }

        if (filters.search) {
            paramIndex++;
            conditions.push(`p.name ILIKE $${paramIndex}`);
            params.push(`%${filters.search}%`);
        }

        const whereClause = conditions.join(' AND ');

        const dataResult = await query(
            `SELECT ${PRODUCT_SELECT} FROM products p WHERE ${whereClause} 
             ORDER BY p.is_featured DESC, p.created_at DESC LIMIT $${paramIndex + 1} OFFSET $${paramIndex + 2}`,
            [...params, perPage, offset]
        );

        const countResult = await query(
            `SELECT COUNT(*) FROM products p WHERE ${whereClause}`,
            params
        );

        return { data: dataResult.rows, totalCount: parseInt(countResult.rows[0].count, 10) };
    }

    async findLowStock(storeId) {
        const result = await query(
            `SELECT ${PRODUCT_SELECT} FROM products p 
             WHERE p.store_id = $1 AND p.stock_quantity <= p.low_stock_threshold 
             AND p.is_active = TRUE AND p.deleted_at IS NULL
             ORDER BY p.stock_quantity ASC`,
            [storeId]
        );
        return result.rows;
    }

    async updateStock(id, quantityChange) {
        const result = await query(
            `UPDATE products SET stock_quantity = stock_quantity + $1 WHERE id = $2 AND deleted_at IS NULL RETURNING *`,
            [quantityChange, id]
        );
        return result.rows[0] || null;
    }
}

module.exports = new ProductRepository();