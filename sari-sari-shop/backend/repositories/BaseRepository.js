const { query } = require('../config/database');

class BaseRepository {
    constructor(tableName) {
        this.tableName = tableName;
    }
    
    async findById(id) {
        const result = await query(
            `SELECT * FROM ${this.tableName} WHERE id = $1`,
            [id]
        );
        return result.rows[0];
    }
    
    async findAll(filters = {}, pagination = {}) {
        let queryText = `SELECT * FROM ${this.tableName} WHERE 1=1`;
        const values = [];
        let paramCount = 1;
        
        for (const [key, value] of Object.entries(filters)) {
            if (value !== undefined && value !== null) {
                queryText += ` AND ${key} = $${paramCount}`;
                values.push(value);
                paramCount++;
            }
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
    
    async create(data) {
        const keys = Object.keys(data);
        const values = Object.values(data);
        const placeholders = values.map((_, i) => `$${i + 1}`).join(', ');
        
        const result = await query(
            `INSERT INTO ${this.tableName} (${keys.join(', ')})
             VALUES (${placeholders})
             RETURNING *`,
            values
        );
        
        return result.rows[0];
    }
    
    async update(id, data) {
        const fields = [];
        const values = [];
        let paramCount = 1;
        
        for (const [key, value] of Object.entries(data)) {
            if (value !== undefined) {
                fields.push(`${key} = $${paramCount}`);
                values.push(value);
                paramCount++;
            }
        }
        
        if (fields.length === 0) return null;
        
        values.push(id);
        const result = await query(
            `UPDATE ${this.tableName} 
             SET ${fields.join(', ')}, updated_at = CURRENT_TIMESTAMP
             WHERE id = $${paramCount}
             RETURNING *`,
            values
        );
        
        return result.rows[0];
    }
    
    async delete(id) {
        const result = await query(
            `DELETE FROM ${this.tableName} WHERE id = $1 RETURNING id`,
            [id]
        );
        return result.rows[0];
    }
    
    async count(filters = {}) {
        let queryText = `SELECT COUNT(*) FROM ${this.tableName} WHERE 1=1`;
        const values = [];
        let paramCount = 1;
        
        for (const [key, value] of Object.entries(filters)) {
            if (value !== undefined && value !== null) {
                queryText += ` AND ${key} = $${paramCount}`;
                values.push(value);
                paramCount++;
            }
        }
        
        const result = await query(queryText, values);
        return parseInt(result.rows[0].count);
    }
}

module.exports = BaseRepository;