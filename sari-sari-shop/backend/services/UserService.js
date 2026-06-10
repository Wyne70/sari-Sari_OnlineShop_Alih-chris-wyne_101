const User = require('../models/User');
const Store = require('../models/Store');
const Order = require('../models/Order');
const bcrypt = require('bcrypt');

class UserService {
    static async getAllUsers(filters, pagination) {
        const users = await User.findAll(filters, pagination);
        const total = await User.count(filters);
        
        return { users, total };
    }
    
    static async getUserById(id) {
        const user = await User.findById(id);
        if (!user) {
            throw new Error('User not found');
        }
        return user;
    }
    
    static async updateUser(id, updateData, requestingUser) {
        // Check permissions
        if (requestingUser.id !== id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        // Remove sensitive fields
        delete updateData.password_hash;
        delete updateData.refresh_token;
        
        // Role changes only by admin
        if (updateData.role && requestingUser.role !== 'admin') {
            delete updateData.role;
        }
        
        const updatedUser = await User.update(id, updateData);
        
        if (!updatedUser) {
            throw new Error('User not found');
        }
        
        return updatedUser;
    }
    
    static async deleteUser(id, requestingUser) {
        if (requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const deleted = await User.delete(id);
        
        if (!deleted) {
            throw new Error('User not found');
        }
        
        return true;
    }
    
    static async getUserStores(userId) {
        const stores = await Store.findByOwnerId(userId);
        return stores;
    }
    
    static async getUserOrders(userId, pagination, requestingUser) {
        // Check permissions
        if (requestingUser.id !== userId && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const orders = await Order.findByUser(userId, {}, pagination);
        return orders;
    }
    
    static async updateProfile(userId, profileData) {
        const allowedUpdates = ['first_name', 'last_name', 'middle_name', 'phone_number', 'avatar_url'];
        const updateData = {};
        
        for (const field of allowedUpdates) {
            if (profileData[field] !== undefined) {
                updateData[field] = profileData[field];
            }
        }
        
        const updatedUser = await User.update(userId, updateData);
        return updatedUser;
    }
    
    static async changeUserRole(userId, newRole, requestingUser) {
        if (requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const allowedRoles = ['buyer', 'owner', 'admin'];
        if (!allowedRoles.includes(newRole)) {
            throw new Error('Invalid role');
        }
        
        const updatedUser = await User.update(userId, { role: newRole });
        return updatedUser;
    }
    
    static async toggleUserStatus(userId, requestingUser) {
        if (requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const user = await User.findById(userId);
        if (!user) {
            throw new Error('User not found');
        }
        
        const updatedUser = await User.update(userId, { is_active: !user.is_active });
        return updatedUser;
    }
}

module.exports = UserService;