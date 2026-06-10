const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { query } = require('../config/database');
const { logger } = require('../utils/logger');
const { v4: uuidv4 } = require('uuid');

class AuthService {
    static async register(userData) {
        const { email, password, first_name, last_name, middle_name, phone_number, role } = userData;
        
        // Check if user exists
        const existingUser = await query(
            'SELECT id FROM users WHERE email = $1',
            [email]
        );
        
        if (existingUser.rows.length > 0) {
            throw new Error('Email already registered');
        }
        
        // Hash password
        const saltRounds = 10;
        const passwordHash = await bcrypt.hash(password, saltRounds);
        
        // Create user
        const result = await query(
            `INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, middle_name, role)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
             RETURNING id, email, first_name, last_name, role, created_at`,
            [uuidv4(), email, phone_number, passwordHash, first_name, last_name, middle_name, role || 'buyer']
        );
        
        const user = result.rows[0];
        
        // Generate tokens
        const accessToken = this.generateAccessToken(user.id);
        const refreshToken = this.generateRefreshToken(user.id);
        
        // Store refresh token
        await query(
            'UPDATE users SET refresh_token = $1 WHERE id = $2',
            [refreshToken, user.id]
        );
        
        return { user, accessToken, refreshToken };
    }
    
    static async login(email, password) {
        // Get user
        const result = await query(
            `SELECT id, email, password_hash, first_name, last_name, role, 
                    is_active, failed_login_attempts, locked_until
             FROM users WHERE email = $1`,
            [email]
        );
        
        if (result.rows.length === 0) {
            throw new Error('Invalid credentials');
        }
        
        const user = result.rows[0];
        
        // Check if account is locked
        if (user.locked_until && new Date(user.locked_until) > new Date()) {
            throw new Error('Account is locked. Please try again later');
        }
        
        // Verify password
        const isValidPassword = await bcrypt.compare(password, user.password_hash);
        
        if (!isValidPassword) {
            // Increment failed attempts
            await query(
                'UPDATE users SET failed_login_attempts = failed_login_attempts + 1 WHERE id = $1',
                [user.id]
            );
            throw new Error('Invalid credentials');
        }
        
        // Reset failed attempts and update last login
        await query(
            `UPDATE users 
             SET failed_login_attempts = 0, 
                 last_login = CURRENT_TIMESTAMP,
                 locked_until = NULL
             WHERE id = $1`,
            [user.id]
        );
        
        // Generate tokens
        const accessToken = this.generateAccessToken(user.id);
        const refreshToken = this.generateRefreshToken(user.id);
        
        // Store refresh token
        await query(
            'UPDATE users SET refresh_token = $1 WHERE id = $2',
            [refreshToken, user.id]
        );
        
        return {
            user: {
                id: user.id,
                email: user.email,
                first_name: user.first_name,
                last_name: user.last_name,
                role: user.role
            },
            accessToken,
            refreshToken
        };
    }
    
    static async refreshToken(refreshToken) {
        if (!refreshToken) {
            throw new Error('Refresh token required');
        }
        
        // Verify refresh token
        const decoded = jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
        
        // Check if token exists in database
        const result = await query(
            'SELECT id FROM users WHERE id = $1 AND refresh_token = $2',
            [decoded.userId, refreshToken]
        );
        
        if (result.rows.length === 0) {
            throw new Error('Invalid refresh token');
        }
        
        // Generate new tokens
        const newAccessToken = this.generateAccessToken(decoded.userId);
        const newRefreshToken = this.generateRefreshToken(decoded.userId);
        
        // Update refresh token in database
        await query(
            'UPDATE users SET refresh_token = $1 WHERE id = $2',
            [newRefreshToken, decoded.userId]
        );
        
        return {
            accessToken: newAccessToken,
            refreshToken: newRefreshToken
        };
    }
    
    static async logout(userId) {
        await query(
            'UPDATE users SET refresh_token = NULL WHERE id = $1',
            [userId]
        );
        return true;
    }
    
    static async forgotPassword(email) {
        const result = await query(
            'SELECT id FROM users WHERE email = $1',
            [email]
        );
        
        if (result.rows.length === 0) {
            throw new Error('User not found');
        }
        
        // Generate reset token
        const resetToken = jwt.sign(
            { userId: result.rows[0].id },
            process.env.JWT_SECRET,
            { expiresIn: '1h' }
        );
        
        // In production, send email here
        logger.info(`Password reset token for ${email}: ${resetToken}`);
        
        return { resetToken };
    }
    
    static async resetPassword(token, newPassword) {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        
        const passwordHash = await bcrypt.hash(newPassword, 10);
        
        await query(
            'UPDATE users SET password_hash = $1 WHERE id = $2',
            [passwordHash, decoded.userId]
        );
        
        return true;
    }
    
    static async changePassword(userId, currentPassword, newPassword) {
        // Get current password hash
        const result = await query(
            'SELECT password_hash FROM users WHERE id = $1',
            [userId]
        );
        
        const isValid = await bcrypt.compare(currentPassword, result.rows[0].password_hash);
        
        if (!isValid) {
            throw new Error('Current password is incorrect');
        }
        
        const newPasswordHash = await bcrypt.hash(newPassword, 10);
        
        await query(
            'UPDATE users SET password_hash = $1 WHERE id = $2',
            [newPasswordHash, userId]
        );
        
        return true;
    }
    
    static async verifyEmail(token) {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        
        await query(
            'UPDATE users SET email_verified = true WHERE id = $1',
            [decoded.userId]
        );
        
        return true;
    }
    
    static generateAccessToken(userId) {
        return jwt.sign(
            { userId },
            process.env.JWT_SECRET,
            { expiresIn: process.env.JWT_EXPIRES_IN || '15m' }
        );
    }
    
    static generateRefreshToken(userId) {
        return jwt.sign(
            { userId },
            process.env.JWT_REFRESH_SECRET,
            { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '7d' }
        );
    }
}

module.exports = AuthService;