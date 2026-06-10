const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { PAYMENT_SELECT } = require('../models/Payment');

class PaymentRepository extends BaseRepository {
    constructor() {
        super('payments');
    }

    async findById(id) {
        const result = await query(
            `SELECT ${PAYMENT_SELECT} FROM payments py WHERE py.id = $1`,
            [id]
        );
        return result.rows[0] || null;
    }

    async findByOrderId(orderId) {
        const result = await query(
            `SELECT ${PAYMENT_SELECT} FROM payments py WHERE py.order_id = $1 ORDER BY py.created_at DESC`,
            [orderId]
        );
        return result.rows;
    }

    async updateStatus(id, status, verifiedBy = null) {
        const updates = ['status = $1'];
        const params = [status];
        let paramIndex = 1;

        if (status === 'completed') {
            paramIndex++;
            updates.push(`paid_at = $${paramIndex}`);
            params.push(new Date().toISOString());

            paramIndex++;
            updates.push(`verified_at = $${paramIndex}`);
            params.push(new Date().toISOString());

            if (verifiedBy) {
                paramIndex++;
                updates.push(`verified_by = $${paramIndex}`);
                params.push(verifiedBy);
            }
        }

        paramIndex++;
        params.push(id);

        const result = await query(
            `UPDATE payments SET ${updates.join(', ')} WHERE id = $${paramIndex} RETURNING *`,
            params
        );
        return result.rows[0] || null;
    }
}

module.exports = new PaymentRepository();