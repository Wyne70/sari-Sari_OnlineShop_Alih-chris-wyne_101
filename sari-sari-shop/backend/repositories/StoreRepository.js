const BaseRepository = require('./BaseRepository');
const { query } = require('../database/connection');
const { STORE_SELECT } = require('../models/Store');

class StoreRepository extends BaseRepository {
    constructor() {
        super('stores');
    }

    async findById(id) {
        const result = await query(
            `SELECT ${STORE_SELECT} FROM stores s WHERE s.id = $1 AND s.deleted_at IS NULL`,
            [id]
        );
        return result.rows[0] || null;
    }

    async findByOwnerId(ownerId) {
        const result = await query(
            `SELECT ${STORE_SELECT} FROM stores s WHERE s.owner_id = $1 AND s.deleted_at IS NULL ORDER BY s.created_at DESC`,
            [ownerId]
        );
        return result.rows;
    }

    async search(searchTerm, page = 1, perPage = 20) {
        const offset = (page - 1) * perPage;
        const pattern = `%${searchTerm}%`;

        const dataResult = await query(
            `SELECT ${STORE_SELECT} FROM stores s 
             WHERE (s.name ILIKE $1 OR s.city ILIKE $1 OR s.barangay ILIKE $1) 
             AND s.deleted_at IS NULL AND s.is_active = TRUE
             ORDER BY s.rating DESC, s.created_at DESC LIMIT $2 OFFSET $3`,
            [pattern, perPage, offset]
        );

        const countResult = await query(
            `SELECT COUNT(*) FROM stores 
             WHERE (name ILIKE $1 OR city ILIKE $1 OR barangay ILIKE $1) 
             AND deleted_at IS NULL AND is_active = TRUE`,
            [pattern]
        );

        return { data: dataResult.rows, totalCount: parseInt(countResult.rows[0].count, 10) };
    }

    async findNearby(latitude, longitude, radiusKm = 5, page = 1, perPage = 20) {
        const offset = (page - 1) * perPage;
        const earthRadiusKm = 6371;

        const dataResult = await query(
            `SELECT ${STORE_SELECT},
             (${earthRadiusKm} * acos(
                cos(radians($1)) * cos(radians(s.latitude)) * 
                cos(radians(s.longitude) - radians($2)) + 
                sin(radians($1)) * sin(radians(s.latitude))
             )) AS distance
             FROM stores s 
             WHERE s.latitude IS NOT NULL AND s.is_active = TRUE AND s.deleted_at IS NULL
             HAVING distance <= $3
             ORDER BY distance ASC LIMIT $4 OFFSET $5`,
            [latitude, longitude, radiusKm, perPage, offset]
        );

        return { data: dataResult.rows, totalCount: dataResult.rows.length };
    }
}

module.exports = new StoreRepository();