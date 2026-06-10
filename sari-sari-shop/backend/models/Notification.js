const { query } = require('../config/database');

class Notification {
    static async create(notificationData) {
        const { id, user_id, type, title, message, data } = notificationData;
        
        const result = await query(
            `INSERT INTO notifications (id, user_id, type, title, message, data)
             VALUES ($1, $2, $3, $4, $5, $6)
             RETURNING *`,
            [id, user_id, type, title, message, data]
        );
        
        return result.rows[0];
    }
    
    static async findByUser(userId, filters = {}, pagination = {}) {
        let queryText = 'SELECT * FROM notifications WHERE user_id = $1';
        const values = [userId];
        let paramCount = 2;
        
        if (filters.is_read !== undefined) {
            queryText += ` AND is_read = $${paramCount}`;
            values.push(filters.is_read);
            paramCount++;
        }
        
        if (filters.type) {
            queryText += ` AND type = $${paramCount}`;
            values.push(filters.type);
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
    
    static async markAsRead(id, userId) {
        const result = await query(
            `UPDATE notifications 
             SET is_read = true, read_at = CURRENT_TIMESTAMP
             WHERE id = $1 AND user_id = $2
             RETURNING *`,
            [id, userId]
        );
        return result.rows[0];
    }
    
    static async markAllAsRead(userId) {
        const result = await query(
            `UPDATE notifications 
             SET is_read = true, read_at = CURRENT_TIMESTAMP
             WHERE user_id = $1 AND is_read = false
             RETURNING *`,
            [userId]
        );
        return result.rows;
    }
    
    static async getUnreadCount(userId) {
        const result = await query(
            'SELECT COUNT(*) FROM notifications WHERE user_id = $1 AND is_read = false',
            [userId]
        );
        return parseInt(result.rows[0].count);
    }
    
    static async delete(id, userId) {
        const result = await query(
            'DELETE FROM notifications WHERE id = $1 AND user_id = $2 RETURNING id',
            [id, userId]
        );
        return result.rows[0];
    }
    
    static async deleteOld(daysOld = 30) {
        const result = await query(
            'DELETE FROM notifications WHERE created_at < NOW() - INTERVAL \'$1 days\' RETURNING id',
            [daysOld]
        );
        return result.rowCount;
    }
}

module.exports = Notification;