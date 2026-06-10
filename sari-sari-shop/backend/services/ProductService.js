const Product = require('../models/Product');
const Store = require('../models/Store');
const { v4: uuidv4 } = require('uuid');
const { generateSlug } = require('../utils/helpers');

class ProductService {
    static async createProduct(productData, requestingUser) {
        const { store_id } = productData;
        
        // Verify store ownership
        const store = await Store.findById(store_id);
        if (!store || store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        // Generate slug if not provided
        if (!productData.slug && productData.name) {
            productData.slug = generateSlug(productData.name);
        }
        
        const newProduct = {
            id: uuidv4(),
            store_id,
            ...productData
        };
        
        const product = await Product.create(newProduct);
        return product;
    }
    
    static async getAllProducts(filters, pagination) {
        const storeId = filters.store_id || 'all';
        delete filters.store_id;
        
        const products = await Product.findByStoreId(storeId, filters, pagination);
        return products;
    }
    
    static async getProductById(id) {
        const product = await Product.findById(id);
        if (!product) {
            throw new Error('Product not found');
        }
        
        // Increment view count
        await Product.incrementViewCount(id);
        
        return product;
    }
    
    static async updateProduct(id, updateData, requestingUser) {
        const product = await Product.findById(id);
        
        if (!product) {
            throw new Error('Product not found');
        }
        
        // Verify ownership
        const store = await Store.findById(product.store_id);
        if (store.owner_id !== requestingUser.id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        // Update slug if name changed
        if (updateData.name && updateData.name !== product.name) {
            updateData.slug = generateSlug(updateData.name);
        }
        
        const updatedProduct = await Product.update(id, updateData);
        return updatedProduct;
    }
    
    static async deleteProduct(id, requestingUser) {
        const product = await Product.findById(id);
        
        if (!product) {
            throw new Error('Product not found');
        }
        
        const store = await Store.findById(product.store_id);
        if (store.owner_id !== requestingUser.id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        await Product.delete(id);
        return true;
    }
    
    static async updateStock(productId, quantityChange, requestingUser) {
        const product = await Product.findById(productId);
        
        if (!product) {
            throw new Error('Product not found');
        }
        
        const store = await Store.findById(product.store_id);
        if (store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        const updated = await Product.updateStock(productId, quantityChange);
        
        if (!updated) {
            throw new Error('Insufficient stock');
        }
        
        return updated;
    }
    
    static async getLowStock(storeId, requestingUser) {
        const store = await Store.findById(storeId);
        
        if (!store || store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        const lowStock = await Product.getLowStock(storeId);
        return lowStock;
    }
    
    static async searchProducts(searchQuery, filters, pagination) {
        const searchFilters = {
            search: searchQuery,
            ...filters,
            is_active: true
        };
        
        const products = await Product.findByStoreId('all', searchFilters, pagination);
        return products;
    }
    
    static async getStoreProducts(storeId, filters, pagination) {
        const store = await Store.findById(storeId);
        if (!store) {
            throw new Error('Store not found');
        }
        
        const products = await Product.findByStoreId(storeId, filters, pagination);
        return products;
    }
    
    static async addProductImages(productId, imageUrls, requestingUser) {
        const product = await Product.findById(productId);
        
        if (!product) {
            throw new Error('Product not found');
        }
        
        const store = await Store.findById(product.store_id);
        if (store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        const currentImages = product.images || [];
        const newImages = [...currentImages, ...imageUrls];
        
        const updatedProduct = await Product.update(productId, {
            images: newImages,
            thumbnail_url: product.thumbnail_url || imageUrls[0]
        });
        
        return updatedProduct;
    }
    
    static async removeProductImage(productId, imageUrl, requestingUser) {
        const product = await Product.findById(productId);
        
        if (!product) {
            throw new Error('Product not found');
        }
        
        const store = await Store.findById(product.store_id);
        if (store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        const currentImages = product.images || [];
        const newImages = currentImages.filter(img => img !== imageUrl);
        
        const updatedProduct = await Product.update(productId, { images: newImages });
        return updatedProduct;
    }
}

module.exports = ProductService;