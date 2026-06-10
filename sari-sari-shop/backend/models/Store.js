const { query } = require('../config/database');
const { generateSlug } = require('../utils/helpers');

class Store {
    static async create(storeData) {
        const { id, owner_id, store_name, description, address, barangay, city, province, zip_code, phone_number, email, logo_url } = storeData;
        const store_slug = generateSlug(store_name);
        
        const result = await query(
            `INSERT INTO stores (id, owner_id, store_name, store_slug, description, address, barangay, city, province, zip_code, phone_number, email, logo_url)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
             RETURNING id, store_name, store_slug, created_at`,
            [id, owner_id, store_name, store_slug, description, address, barangay, city, province, zip_code, phone_number, email, logo_url]
        );
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT s.*, u.first_name as owner_first_name, u.last_name as owner_last_name, u.email as owner_email
             FROM stores s
             LEFT JOIN users u ON s.owner_id = u.id
             WHERE s.id = $1`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByOwnerId(ownerId) {
        const result = await query(
            'SELECT * FROM stores WHERE owner_id = $1 ORDER BY created_at DESC',
            [ownerId]
        );
        return result.rows;
    }
    
    static async findBySlug(slug) {
        const result = await query(
            'SELECT * FROM stores WHERE store_slug = $1',
            [slug]
        );
        return result.rows[0];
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
            `UPDATE stores SET ${fields.join(', ')}, updated_at = CURRENT_TIMESTAMP
             WHERE id = $${paramCount}
             RETURNING *`,
            values
        );
        
        return result.rows[0];
    }
    
    static async delete(id) {
        const result = await query(
            'DELETE FROM stores WHERE id = $1 RETURNING id',
            [id]
        );
        return result.rows[0];
    }
    
    static async findAll(filters = {}, pagination = {}) {
        let queryText = `SELECT s.*, COUNT(DISTINCT p.id) as product_count,
                        (SELECT COUNT(*) FROM orders o WHERE o.store_id = s.id AND o.status = 'delivered') as total_orders
                         FROM stores s
                         LEFT JOIN products p ON p.store_id = s.id
                         WHERE 1=1`;
        const values = [];
        let paramCount = 1;
        
        if (filters.is_open !== undefined) {
            queryText += ` AND s.is_open = $${paramCount}`;
            values.push(filters.is_open);
            paramCount++;
        }
        
        if (filters.city) {
            queryText += ` AND s.city ILIKE $${paramCount}`;
            values.push(`%${filters.city}%`);
            paramCount++;
        }
        
        if (filters.search) {
            queryText += ` AND (s.store_name ILIKE $${paramCount} OR s.description ILIKE $${paramCount})`;
            values.push(`%${filters.search}%`);
            paramCount++;
        }
        
        queryText += ` GROUP BY s.id ORDER BY s.created_at DESC`;
        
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
    
    static async updateRating(storeId) {
        const result = await query(
            `UPDATE stores 
             SET rating = (
                 SELECT COALESCE(AVG(rating), 0)
                 FROM products
                 WHERE store_id = $1 AND rating > 0
             )
             WHERE id = $1
             RETURNING rating`,
            [storeId]
        );
        return result.rows[0];
    }
}

module.exports = Store;