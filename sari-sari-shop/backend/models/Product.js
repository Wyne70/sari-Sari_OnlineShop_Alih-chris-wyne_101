const { query } = require('../config/database');
const { generateSlug } = require('../utils/helpers');

class Product {
    static async create(productData) {
        const { id, store_id, name, description, category, sub_category, barcode, sku, price, original_price, cost, quantity, min_stock_level, unit, weight, weight_unit, images, thumbnail_url } = productData;
        const slug = generateSlug(name);
        
        const result = await query(
            `INSERT INTO products (id, store_id, name, slug, description, category, sub_category, barcode, sku, 
                                   price, original_price, cost, quantity, min_stock_level, unit, weight, weight_unit, images, thumbnail_url)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19)
             RETURNING id, name, slug, price, quantity, created_at`,
            [id, store_id, name, slug, description, category, sub_category, barcode, sku, 
             price, original_price, cost, quantity, min_stock_level, unit, weight, weight_unit, images, thumbnail_url]
        );
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT p.*, s.store_name, s.owner_id
             FROM products p
             LEFT JOIN stores s ON p.store_id = s.id
             WHERE p.id = $1`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByStoreId(storeId, filters = {}, pagination = {}) {
        let queryText = 'SELECT * FROM products WHERE store_id = $1';
        const values = [storeId];
        let paramCount = 2;
        
        if (filters.category) {
            queryText += ` AND category = $${paramCount}`;
            values.push(filters.category);
            paramCount++;
        }
        
        if (filters.is_active !== undefined) {
            queryText += ` AND is_active = $${paramCount}`;
            values.push(filters.is_active);
            paramCount++;
        }
        
        if (filters.min_price) {
            queryText += ` AND price >= $${paramCount}`;
            values.push(filters.min_price);
            paramCount++;
        }
        
        if (filters.max_price) {
            queryText += ` AND price <= $${paramCount}`;
            values.push(filters.max_price);
            paramCount++;
        }
        
        if (filters.search) {
            queryText += ` AND (name ILIKE $${paramCount} OR description ILIKE $${paramCount} OR barcode ILIKE $${paramCount})`;
            values.push(`%${filters.search}%`);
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
    
    static async update(id, updateData) {
        const fields = [];
        const values = [];
        let paramCount = 1;
        
        for (const [key, value] of Object.entries(updateData)) {
            if (value !== undefined) {
                fields.push(`${key} = $${paramCount}`);
                values.push(value);
                paramCount++;
            }
        }
        
        if (fields.length === 0) return null;
        
        values.push(id);
        const result = await query(
            `UPDATE products SET ${fields.join(', ')}, updated_at = CURRENT_TIMESTAMP
             WHERE id = $${paramCount}
             RETURNING *`,
            values
        );
        
        return result.rows[0];
    }
    
    static async updateStock(id, quantityChange) {
        const result = await query(
            `UPDATE products 
             SET quantity = quantity + $1, updated_at = CURRENT_TIMESTAMP
             WHERE id = $2 AND quantity + $1 >= 0
             RETURNING id, quantity`,
            [quantityChange, id]
        );
        return result.rows[0];
    }
    
    static async delete(id) {
        const result = await query(
            'DELETE FROM products WHERE id = $1 RETURNING id',
            [id]
        );
        return result.rows[0];
    }
    
    static async getLowStock(storeId, threshold = 10) {
        const result = await query(
            `SELECT * FROM products 
             WHERE store_id = $1 AND quantity <= min_stock_level AND quantity <= $2
             ORDER BY quantity ASC`,
            [storeId, threshold]
        );
        return result.rows;
    }
    
    static async incrementViewCount(id) {
        await query(
            'UPDATE products SET views_count = views_count + 1 WHERE id = $1',
            [id]
        );
    }
    
    static async getBestSelling(storeId, limit = 10) {
        const result = await query(
            `SELECT p.*, COALESCE(SUM(oi.quantity), 0) as total_sold
             FROM products p
             LEFT JOIN order_items oi ON oi.product_id = p.id
             LEFT JOIN orders o ON o.id = oi.order_id AND o.status = 'delivered'
             WHERE p.store_id = $1
             GROUP BY p.id
             ORDER BY total_sold DESC
             LIMIT $2`,
            [storeId, limit]
        );
        return result.rows;
    }
}

module.exports = Product;