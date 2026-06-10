const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { NOTIFICATION_SELECT } = require('../models/Notification');

class NotificationRepository extends BaseRepository {
    constructor() {
        super('notifications');
    }

    async findByUserId(userId, page = 1, perPage = 20) {
        const offset = (page - 1) * perPage;

        const dataResult = await query(
            `SELECT ${NOTIFICATION_SELECT} FROM notifications n 
             WHERE n.user_id = $1 ORDER BY n.created_at DESC LIMIT $2 OFFSET $3`,
            [userId, perPage, offset]
        );

        const countResult = await query(
            `SELECT COUNT(*) FROM notifications WHERE user_id = $1`,
            [userId]
        );

        return { data: dataResult.rows, totalCount: parseInt(countResult.rows[0].count, 10) };
    }

    async findUnreadCount(userId) {
        const result = await query(
            `SELECT COUNT(*) FROM notifications WHERE user_id = $1 AND is_read = FALSE`,
            [userId]
        );
        return parseInt(result.rows[0].count, 10);
    }

    async markAsRead(notificationId) {
        const result = await query(
            `UPDATE notifications SET is_read = TRUE, read_at = NOW() WHERE id = $1 RETURNING *`,
            [notificationId]
        );
        return result.rows[0] || null;
    }

    async markAllAsRead(userId) {
        await query(
            `UPDATE notifications SET is_read = TRUE, read_at = NOW() WHERE user_id = $1 AND is_read = FALSE`,
            [userId]
        );
    }

    async createNotification(userId, type, title, message, data = {}) {
        const result = await query(
            `INSERT INTO notifications (user_id, type, title, message, data) VALUES ($1, $2, $3, $4, $5) RETURNING *`,
            [userId, type, title, message, JSON.stringify(data)]
        );
        return result.rows[0];
    }
}

module.exports = new NotificationRepository();