const BaseRepository = require('./BaseRepository');

class UserRepository extends BaseRepository {
    constructor() {
        super('users');
    }
    
    async findByEmail(email) {
        const result = await this.constructor.query(
            'SELECT * FROM users WHERE email = $1',
            [email]
        );
        return result.rows[0];
    }
    
    async findByRole(role, pagination = {}) {
        return this.findAll({ role }, pagination);
    }
    
    async updateLastLogin(id) {
        const result = await this.constructor.query(
            'UPDATE users SET last_login = CURRENT_TIMESTAMP WHERE id = $1 RETURNING *',
            [id]
        );
        return result.rows[0];
    }
    
    async updateRefreshToken(id, refreshToken) {
        const result = await this.constructor.query(
            'UPDATE users SET refresh_token = $1 WHERE id = $2 RETURNING *',
            [refreshToken, id]
        );
        return result.rows[0];
    }
}

module.exports = new UserRepository();