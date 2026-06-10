const { query } = require('../config/database');
const { generateSlug } = require('../utils/helpers');

class User {
    static async create(userData) {
        const { id, email, phone_number, password_hash, first_name, last_name, middle_name, role, avatar_url } = userData;
        
        const result = await query(
            `INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, middle_name, role, avatar_url)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
             RETURNING id, email, first_name, last_name, role, created_at`,
            [id, email, phone_number, password_hash, first_name, last_name, middle_name, role, avatar_url]
        );
        
        return result.rows[0];
    }
    
    static async findById(id) {
        const result = await query(
            `SELECT id, email, phone_number, first_name, last_name, middle_name, role, 
                    avatar_url, is_active, email_verified, phone_verified, last_login, created_at, updated_at
             FROM users WHERE id = $1`,
            [id]
        );
        return result.rows[0];
    }
    
    static async findByEmail(email) {
        const result = await query(
            `SELECT * FROM users WHERE email = $1`,
            [email]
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
            `UPDATE users SET ${fields.join(', ')}, updated_at = CURRENT_TIMESTAMP
             WHERE id = $${paramCount}
             RETURNING id, email, first_name, last_name, role, updated_at`,
            values
        );
        
        return result.rows[0];
    }
    
    static async delete(id) {
        const result = await query(
            'DELETE FROM users WHERE id = $1 RETURNING id',
            [id]
        );
        return result.rows[0];
    }
    
    static async findAll(filters = {}, pagination = {}) {
        let queryText = 'SELECT id, email, first_name, last_name, role, is_active, created_at FROM users WHERE 1=1';
        const values = [];
        let paramCount = 1;
        
        if (filters.role) {
            queryText += ` AND role = $${paramCount}`;
            values.push(filters.role);
            paramCount++;
        }
        
        if (filters.is_active !== undefined) {
            queryText += ` AND is_active = $${paramCount}`;
            values.push(filters.is_active);
            paramCount++;
        }
        
        if (filters.search) {
            queryText += ` AND (first_name ILIKE $${paramCount} OR last_name ILIKE $${paramCount} OR email ILIKE $${paramCount})`;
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
    
    static async count(filters = {}) {
        let queryText = 'SELECT COUNT(*) FROM users WHERE 1=1';
        const values = [];
        let paramCount = 1;
        
        if (filters.role) {
            queryText += ` AND role = $${paramCount}`;
            values.push(filters.role);
            paramCount++;
        }
        
        if (filters.is_active !== undefined) {
            queryText += ` AND is_active = $${paramCount}`;
            values.push(filters.is_active);
            paramCount++;
        }
        
        const result = await query(queryText, values);
        return parseInt(result.rows[0].count);
    }
}

module.exports = User;