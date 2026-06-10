const Product = require('../models/Product');
const Store = require('../models/Store');
const { sendResponse } = require('../utils/response');
const { getPaginationParams } = require('../utils/pagination');
const { logger } = require('../utils/logger');
const { v4: uuidv4 } = require('uuid');
const path = require('path');
const fs = require('fs').promises;

class ProductController {
    static async createProduct(req, res, next) {
        try {
            const { store_id } = req.body;
            
            // Verify store ownership
            const store = await Store.findById(store_id);
            if (!store || store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const productData = {
                id: uuidv4(),
                store_id,
                ...req.body
            };
            
            // Handle images if uploaded
            if (req.files && req.files.length > 0) {
                productData.images = req.files.map(f => `/uploads/${f.filename}`);
                productData.thumbnail_url = productData.images[0];
            }
            
            const product = await Product.create(productData);
            
            sendResponse(res, 201, product, 'Product created successfully');
        } catch (error) {
            logger.error('Create product error:', error);
            next(error);
        }
    }
    
    static async getAllProducts(req, res, next) {
        try {
            const { page, limit } = getPaginationParams(req.query);
            const { category, min_price, max_price, search, store_id } = req.query;
            
            const filters = { category, min_price, max_price, search, is_active: true };
            if (store_id) filters.store_id = store_id;
            
            const products = await Product.findByStoreId(store_id || 'all', filters, { limit, offset: (page - 1) * limit });
            
            sendResponse(res, 200, {
                products,
                pagination: { page, limit }
            }, 'Products retrieved successfully');
        } catch (error) {
            logger.error('Get all products error:', error);
            next(error);
        }
    }
    
    static async getProductById(req, res, next) {
        try {
            const { id } = req.params;
            const product = await Product.findById(id);
            
            if (!product) {
                return sendResponse(res, 404, null, 'Product not found');
            }
            
            // Increment view count
            await Product.incrementViewCount(id);
            
            sendResponse(res, 200, product, 'Product retrieved successfully');
        } catch (error) {
            logger.error('Get product by ID error:', error);
            next(error);
        }
    }
    
    static async updateProduct(req, res, next) {
        try {
            const { id } = req.params;
            const product = await Product.findById(id);
            
            if (!product) {
                return sendResponse(res, 404, null, 'Product not found');
            }
            
            // Verify ownership
            const store = await Store.findById(product.store_id);
            if (store.owner_id !== req.user.id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const updateData = req.body;
            
            // Handle new images
            if (req.files && req.files.length > 0) {
                const newImages = req.files.map(f => `/uploads/${f.filename}`);
                const existingImages = product.images || [];
                updateData.images = [...existingImages, ...newImages];
                if (!updateData.thumbnail_url && newImages[0]) {
                    updateData.thumbnail_url = newImages[0];
                }
            }
            
            const updatedProduct = await Product.update(id, updateData);
            
            sendResponse(res, 200, updatedProduct, 'Product updated successfully');
        } catch (error) {
            logger.error('Update product error:', error);
            next(error);
        }
    }
    
    static async deleteProduct(req, res, next) {
        try {
            const { id } = req.params;
            const product = await Product.findById(id);
            
            if (!product) {
                return sendResponse(res, 404, null, 'Product not found');
            }
            
            const store = await Store.findById(product.store_id);
            if (store.owner_id !== req.user.id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            await Product.delete(id);
            
            sendResponse(res, 200, null, 'Product deleted successfully');
        } catch (error) {
            logger.error('Delete product error:', error);
            next(error);
        }
    }
    
    static async updateStock(req, res, next) {
        try {
            const { id } = req.params;
            const { quantity_change } = req.body;
            
            const product = await Product.findById(id);
            if (!product) {
                return sendResponse(res, 404, null, 'Product not found');
            }
            
            const store = await Store.findById(product.store_id);
            if (store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const updated = await Product.updateStock(id, quantity_change);
            
            if (!updated) {
                return sendResponse(res, 400, null, 'Insufficient stock');
            }
            
            sendResponse(res, 200, updated, 'Stock updated successfully');
        } catch (error) {
            logger.error('Update stock error:', error);
            next(error);
        }
    }
    
    static async getLowStock(req, res, next) {
        try {
            const { storeId } = req.params;
            const store = await Store.findById(storeId);
            
            if (!store || store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const lowStock = await Product.getLowStock(storeId);
            
            sendResponse(res, 200, lowStock, 'Low stock products retrieved successfully');
        } catch (error) {
            logger.error('Get low stock error:', error);
            next(error);
        }
    }
    
    static async searchProducts(req, res, next) {
        try {
            const { q, category, min_price, max_price } = req.query;
            const { page, limit } = getPaginationParams(req.query);
            
            const filters = { search: q, category, min_price, max_price, is_active: true };
            const products = await Product.findByStoreId('all', filters, { limit, offset: (page - 1) * limit });
            
            sendResponse(res, 200, {
                products,
                pagination: { page, limit }
            }, 'Search results retrieved successfully');
        } catch (error) {
            logger.error('Search products error:', error);
            next(error);
        }
    }
    
    static async getCategories(req, res, next) {
        try {
            // This would ideally query distinct categories
            // For now, return a static list or query from DB
            sendResponse(res, 200, {
                categories: ['Groceries', 'Canned Goods', 'Rice', 'Beverages', 'Snacks', 'Personal Care', 'Household']
            }, 'Categories retrieved successfully');
        } catch (error) {
            logger.error('Get categories error:', error);
            next(error);
        }
    }
    
    static async uploadProductImage(req, res, next) {
        try {
            const { id } = req.params;
            
            if (!req.file) {
                return sendResponse(res, 400, null, 'No image uploaded');
            }
            
            const product = await Product.findById(id);
            if (!product) {
                return sendResponse(res, 404, null, 'Product not found');
            }
            
            const store = await Store.findById(product.store_id);
            if (store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const imageUrl = `/uploads/${req.file.filename}`;
            const images = product.images || [];
            images.push(imageUrl);
            
            await Product.update(id, { images, thumbnail_url: product.thumbnail_url || imageUrl });
            
            sendResponse(res, 200, { image_url: imageUrl }, 'Image uploaded successfully');
        } catch (error) {
            logger.error('Upload product image error:', error);
            next(error);
        }
    }
}

module.exports = ProductController;