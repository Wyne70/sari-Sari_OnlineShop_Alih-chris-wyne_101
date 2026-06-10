require('dotenv').config();
const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { v4: uuidv4 } = require('uuid');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');

const app = express();
const PORT = process.env.PORT || 3000;

// Security middleware
app.use(helmet());
app.use(cors({ origin: '*' }));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 100
});
app.use('/api', limiter);

// Database connection
const pool = new Pool({
  host: process.env.DB_HOST,
  port: process.env.DB_PORT,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
});

pool.connect((err) => {
  if (err) console.error('Database connection error:', err);
  else console.log('✅ Connected to PostgreSQL');
});

// Create tables
const initDatabase = async () => {
  const queries = [
    `CREATE TABLE IF NOT EXISTS users (
      id UUID PRIMARY KEY,
      email VARCHAR(255) UNIQUE NOT NULL,
      password_hash VARCHAR(255) NOT NULL,
      full_name VARCHAR(255) NOT NULL,
      phone_number VARCHAR(20),
      profile_image VARCHAR(500),
      role VARCHAR(50) NOT NULL CHECK (role IN ('owner', 'customer')),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS products (
      id UUID PRIMARY KEY,
      owner_id UUID REFERENCES users(id),
      name VARCHAR(255) NOT NULL,
      description TEXT,
      category VARCHAR(100),
      price DECIMAL(10,2) NOT NULL,
      stock INTEGER DEFAULT 0,
      image_url VARCHAR(500),
      status VARCHAR(50) DEFAULT 'draft',
      is_deleted BOOLEAN DEFAULT false,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS orders (
      id UUID PRIMARY KEY,
      order_number VARCHAR(50) UNIQUE,
      customer_id UUID REFERENCES users(id),
      total_price DECIMAL(10,2) NOT NULL,
      status VARCHAR(50) DEFAULT 'pending',
      shipping_address TEXT,
      payment_method VARCHAR(50),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS order_items (
      id UUID PRIMARY KEY,
      order_id UUID REFERENCES orders(id) ON DELETE CASCADE,
      product_id UUID REFERENCES products(id),
      quantity INTEGER NOT NULL,
      price DECIMAL(10,2) NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS cart_items (
      id UUID PRIMARY KEY,
      user_id UUID REFERENCES users(id) ON DELETE CASCADE,
      product_id UUID REFERENCES products(id),
      quantity INTEGER NOT NULL,
      price_at_time DECIMAL(10,2) NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS wishlist (
      id UUID PRIMARY KEY,
      user_id UUID REFERENCES users(id) ON DELETE CASCADE,
      product_id UUID REFERENCES products(id),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      UNIQUE(user_id, product_id)
    )`,
    `CREATE TABLE IF NOT EXISTS reviews (
      id UUID PRIMARY KEY,
      user_id UUID REFERENCES users(id),
      product_id UUID REFERENCES products(id),
      rating INTEGER CHECK (rating >= 1 AND rating <= 5),
      comment TEXT,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`
  ];
  
  for (const query of queries) {
    try {
      await pool.query(query);
    } catch (err) {
      console.log('Table exists or error:', err.message);
    }
  }
  console.log('✅ Database tables ready');
};

initDatabase();

// Image upload configuration
const uploadDir = process.env.UPLOAD_DIR;
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname);
    cb(null, `${Date.now()}-${uuidv4()}${ext}`);
  }
});

const fileFilter = (req, file, cb) => {
  const allowed = ['image/jpeg', 'image/png', 'image/jpg', 'image/webp'];
  if (allowed.includes(file.mimetype)) cb(null, true);
  else cb(new Error('Only images allowed'), false);
};

const upload = multer({ 
  storage, 
  limits: { fileSize: parseInt(process.env.MAX_FILE_SIZE) },
  fileFilter 
});

app.use('/uploads', express.static(uploadDir));

// ==================== MIDDLEWARE ====================
const authenticate = async (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token provided' });
  }
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const result = await pool.query('SELECT id, email, role, full_name, profile_image FROM users WHERE id = $1', [decoded.userId]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'User not found' });
    }
    req.user = result.rows[0];
    next();
  } catch (error) {
    return res.status(401).json({ success: false, error: 'Invalid token' });
  }
};

const authorizeOwner = (req, res, next) => {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ success: false, error: 'Owner access required' });
  }
  next();
};

// ==================== AUTH ROUTES ====================
app.post('/api/auth/register', async (req, res) => {
  const { fullName, email, phoneNumber, password, role } = req.body;
  
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    const hashedPassword = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [userId, email, hashedPassword, fullName, phoneNumber, role]
    );
    
    const token = jwt.sign(
      { userId, email, role },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );
    
    res.status(201).json({
      success: true,
      data: {
        token,
        user: { id: userId, email, full_name: fullName, role, phone_number: phoneNumber }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  
  try {
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const user = result.rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign(
      { userId: user.id, email: user.email, role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );
    
    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user.id,
          email: user.email,
          full_name: user.full_name,
          role: user.role,
          phone_number: user.phone_number,
          profile_image: user.profile_image
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/auth/me', authenticate, async (req, res) => {
  res.json({ success: true, data: { user: req.user } });
});

app.put('/api/auth/profile', authenticate, upload.single('profile_image'), async (req, res) => {
  try {
    const { fullName, phoneNumber } = req.body;
    let profileImage = req.file ? `/uploads/${req.file.filename}` : null;
    
    let query = 'UPDATE users SET full_name = $1, phone_number = $2, updated_at = NOW()';
    let params = [fullName, phoneNumber];
    
    if (profileImage) {
      query += ', profile_image = $3';
      params.push(profileImage);
      params.push(req.user.id);
    } else {
      params.push(req.user.id);
    }
    
    query += ' WHERE id = $' + params.length;
    await pool.query(query, params);
    
    res.json({ success: true, message: 'Profile updated' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/change-password', authenticate, async (req, res) => {
  const { currentPassword, newPassword } = req.body;
  
  try {
    const result = await pool.query('SELECT password_hash FROM users WHERE id = $1', [req.user.id]);
    const valid = await bcrypt.compare(currentPassword, result.rows[0].password_hash);
    
    if (!valid) {
      return res.status(400).json({ success: false, error: 'Current password is incorrect' });
    }
    
    const newHash = await bcrypt.hash(newPassword, 10);
    await pool.query('UPDATE users SET password_hash = $1, updated_at = NOW() WHERE id = $2', [newHash, req.user.id]);
    
    res.json({ success: true, message: 'Password changed successfully' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== PRODUCT ROUTES ====================

// Get published products (customers)
app.get('/api/products', async (req, res) => {
  try {
    const { category, search, sort } = req.query;
    let query = `SELECT p.*, u.full_name as owner_name 
                 FROM products p 
                 JOIN users u ON p.owner_id = u.id 
                 WHERE p.status = 'published' AND p.is_deleted = false AND p.stock > 0`;
    let params = [];
    
    if (category && category !== 'all') {
      query += ` AND p.category = $${params.length + 1}`;
      params.push(category);
    }
    
    if (search) {
      query += ` AND (p.name ILIKE $${params.length + 1} OR p.description ILIKE $${params.length + 1})`;
      params.push(`%${search}%`);
    }
    
    if (sort === 'price_asc') query += ' ORDER BY p.price ASC';
    else if (sort === 'price_desc') query += ' ORDER BY p.price DESC';
    else if (sort === 'newest') query += ' ORDER BY p.created_at DESC';
    else query += ' ORDER BY p.created_at DESC';
    
    const result = await pool.query(query, params);
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/products/:id', async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT p.*, u.full_name as owner_name, 
        (SELECT AVG(rating) FROM reviews WHERE product_id = p.id) as avg_rating,
        (SELECT COUNT(*) FROM reviews WHERE product_id = p.id) as review_count
       FROM products p 
       JOIN users u ON p.owner_id = u.id 
       WHERE p.id = $1 AND p.status = 'published' AND p.is_deleted = false`,
      [req.params.id]
    );
    
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, error: 'Product not found' });
    }
    
    res.json({ success: true, data: result.rows[0] });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Owner product management
app.get('/api/owner/products', authenticate, authorizeOwner, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT * FROM products WHERE owner_id = $1 AND is_deleted = false ORDER BY created_at DESC',
      [req.user.id]
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/owner/products', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, category, price, stock, status } = req.body;
    
    if (!name || !price) {
      return res.status(400).json({ success: false, error: 'Name and price are required' });
    }
    
    const productId = uuidv4();
    const imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
    const productStatus = status || 'draft';
    
    await pool.query(
      `INSERT INTO products (id, owner_id, name, description, category, price, stock, image_url, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
      [productId, req.user.id, name, description, category, price, stock || 0, imageUrl, productStatus]
    );
    
    const result = await pool.query('SELECT * FROM products WHERE id = $1', [productId]);
    res.status(201).json({ success: true, message: 'Product created', data: result.rows[0] });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.put('/api/owner/products/:id', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, category, price, stock, status } = req.body;
    let imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
    
    let query = `UPDATE products SET name = $1, description = $2, category = $3, price = $4, 
                 stock = $5, status = $6, updated_at = NOW()`;
    let params = [name, description, category, price, stock, status];
    
    if (imageUrl) {
      query += `, image_url = $${params.length + 1}`;
      params.push(imageUrl);
    }
    
    query += ` WHERE id = $${params.length + 1} AND owner_id = $${params.length + 2}`;
    params.push(req.params.id, req.user.id);
    
    await pool.query(query, params);
    res.json({ success: true, message: 'Product updated' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.patch('/api/owner/products/:id/status', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { status } = req.body;
    await pool.query(
      'UPDATE products SET status = $1, updated_at = NOW() WHERE id = $2 AND owner_id = $3',
      [status, req.params.id, req.user.id]
    );
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.delete('/api/owner/products/:id', authenticate, authorizeOwner, async (req, res) => {
  try {
    await pool.query(
      'UPDATE products SET is_deleted = true, updated_at = NOW() WHERE id = $1 AND owner_id = $2',
      [req.params.id, req.user.id]
    );
    res.json({ success: true, message: 'Product deleted' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== CART ROUTES ====================
app.get('/api/cart', authenticate, async (req, res) => {
  try {
    const items = await pool.query(
      `SELECT ci.*, p.name, p.price, p.image_url, p.stock as available_stock
       FROM cart_items ci
       JOIN products p ON ci.product_id = p.id
       WHERE ci.user_id = $1 AND p.is_deleted = false AND p.status = 'published'`,
      [req.user.id]
    );
    res.json({ success: true, data: items.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/cart', authenticate, async (req, res) => {
  const { product_id, quantity } = req.body;
  
  try {
    const product = await pool.query('SELECT price, stock FROM products WHERE id = $1', [product_id]);
    if (product.rows.length === 0) {
      return res.status(404).json({ success: false, error: 'Product not found' });
    }
    
    if (product.rows[0].stock < quantity) {
      return res.status(400).json({ success: false, error: 'Insufficient stock' });
    }
    
    const existing = await pool.query(
      'SELECT id, quantity FROM cart_items WHERE user_id = $1 AND product_id = $2',
      [req.user.id, product_id]
    );
    
    if (existing.rows.length > 0) {
      const newQuantity = existing.rows[0].quantity + quantity;
      await pool.query(
        'UPDATE cart_items SET quantity = $1 WHERE id = $2',
        [newQuantity, existing.rows[0].id]
      );
    } else {
      const itemId = uuidv4();
      await pool.query(
        `INSERT INTO cart_items (id, user_id, product_id, quantity, price_at_time)
         VALUES ($1, $2, $3, $4, $5)`,
        [itemId, req.user.id, product_id, quantity, product.rows[0].price]
      );
    }
    
    res.json({ success: true, message: 'Added to cart' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.put('/api/cart/:item_id', authenticate, async (req, res) => {
  const { quantity } = req.body;
  
  try {
    if (quantity <= 0) {
      await pool.query('DELETE FROM cart_items WHERE id = $1 AND user_id = $2', [req.params.item_id, req.user.id]);
    } else {
      await pool.query(
        'UPDATE cart_items SET quantity = $1 WHERE id = $2 AND user_id = $3',
        [quantity, req.params.item_id, req.user.id]
      );
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.delete('/api/cart/:item_id', authenticate, async (req, res) => {
  try {
    await pool.query('DELETE FROM cart_items WHERE id = $1 AND user_id = $2', [req.params.item_id, req.user.id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== WISHLIST ROUTES ====================
app.get('/api/wishlist', authenticate, async (req, res) => {
  try {
    const items = await pool.query(
      `SELECT w.*, p.name, p.price, p.image_url, p.stock
       FROM wishlist w
       JOIN products p ON w.product_id = p.id
       WHERE w.user_id = $1 AND p.is_deleted = false`,
      [req.user.id]
    );
    res.json({ success: true, data: items.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/wishlist', authenticate, async (req, res) => {
  const { product_id } = req.body;
  
  try {
    await pool.query(
      'INSERT INTO wishlist (id, user_id, product_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING',
      [uuidv4(), req.user.id, product_id]
    );
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.delete('/api/wishlist/:product_id', authenticate, async (req, res) => {
  try {
    await pool.query('DELETE FROM wishlist WHERE user_id = $1 AND product_id = $2', [req.user.id, req.params.product_id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== ORDER ROUTES ====================
app.post('/api/orders', authenticate, async (req, res) => {
  const { items, shipping_address, payment_method, total_price } = req.body;
  
  try {
    const orderId = uuidv4();
    const orderNumber = 'ORD-' + Date.now();
    
    await pool.query(
      `INSERT INTO orders (id, order_number, customer_id, total_price, shipping_address, payment_method, status)
       VALUES ($1, $2, $3, $4, $5, $6, 'pending')`,
      [orderId, orderNumber, req.user.id, total_price, shipping_address, payment_method]
    );
    
    for (const item of items) {
      await pool.query(
        `INSERT INTO order_items (id, order_id, product_id, quantity, price)
         VALUES ($1, $2, $3, $4, $5)`,
        [uuidv4(), orderId, item['product_id'], item['quantity'], item['price']]
      );
      
      await pool.query(
        'UPDATE products SET stock = stock - $1 WHERE id = $2',
        [item['quantity'], item['product_id']]
      );
    }
    
    await pool.query('DELETE FROM cart_items WHERE user_id = $1', [req.user.id]);
    
    res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/orders/me', authenticate, async (req, res) => {
  try {
    const orders = await pool.query(
      `SELECT o.*, 
        (SELECT json_agg(json_build_object('id', oi.id, 'product_name', p.name, 'quantity', oi.quantity, 'price', oi.price))
         FROM order_items oi JOIN products p ON oi.product_id = p.id WHERE oi.order_id = o.id) as items
       FROM orders o
       WHERE o.customer_id = $1
       ORDER BY o.created_at DESC`,
      [req.user.id]
    );
    res.json({ success: true, data: orders.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Owner order management
app.get('/api/owner/orders', authenticate, authorizeOwner, async (req, res) => {
  try {
    const orders = await pool.query(
      `SELECT o.*, u.full_name as customer_name, u.email as customer_email
       FROM orders o
       JOIN users u ON o.customer_id = u.id
       ORDER BY o.created_at DESC`
    );
    res.json({ success: true, data: orders.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.put('/api/owner/orders/:id/status', authenticate, authorizeOwner, async (req, res) => {
  const { status } = req.body;
  
  try {
    await pool.query(
      'UPDATE orders SET status = $1, updated_at = NOW() WHERE id = $2',
      [status, req.params.id]
    );
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== CUSTOMER MANAGEMENT ====================
app.get('/api/owner/customers', authenticate, authorizeOwner, async (req, res) => {
  try {
    const customers = await pool.query(
      `SELECT id, full_name, email, phone_number, profile_image, created_at
       FROM users WHERE role = 'customer'
       ORDER BY created_at DESC`
    );
    res.json({ success: true, data: customers.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/owner/customers/:id/orders', authenticate, authorizeOwner, async (req, res) => {
  try {
    const orders = await pool.query(
      `SELECT * FROM orders WHERE customer_id = $1 ORDER BY created_at DESC`,
      [req.params.id]
    );
    res.json({ success: true, data: orders.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== DASHBOARD STATS ====================
app.get('/api/owner/stats', authenticate, authorizeOwner, async (req, res) => {
  try {
    const products = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND is_deleted = false', [req.user.id]);
    const published = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND status = \'published\' AND is_deleted = false', [req.user.id]);
    const orders = await pool.query('SELECT COUNT(*) FROM orders');
    const customers = await pool.query('SELECT COUNT(*) FROM users WHERE role = \'customer\'');
    const revenue = await pool.query('SELECT COALESCE(SUM(total_price), 0) FROM orders WHERE status = \'delivered\'');
    const lowStock = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND stock < 10 AND is_deleted = false', [req.user.id]);
    
    res.json({
      success: true,
      data: {
        totalProducts: parseInt(products.rows[0].count),
        publishedProducts: parseInt(published.rows[0].count),
        totalOrders: parseInt(orders.rows[0].count),
        totalCustomers: parseInt(customers.rows[0].count),
        totalRevenue: parseFloat(revenue.rows[0].coalesce),
        lowStockCount: parseInt(lowStock.rows[0].count)
      }
    });
  } catch (error) {
    res.json({ success: true, data: {
      totalProducts: 0, publishedProducts: 0, totalOrders: 0,
      totalCustomers: 0, totalRevenue: 0, lowStockCount: 0
    }});
  }
});

// ==================== REVIEWS ====================
app.post('/api/reviews', authenticate, async (req, res) => {
  const { product_id, rating, comment } = req.body;
  
  try {
    const hasPurchased = await pool.query(
      `SELECT 1 FROM order_items oi 
       JOIN orders o ON oi.order_id = o.id 
       WHERE o.customer_id = $1 AND oi.product_id = $2 AND o.status = 'delivered'`,
      [req.user.id, product_id]
    );
    
    if (hasPurchased.rows.length === 0) {
      return res.status(403).json({ success: false, error: 'You can only review products you have purchased' });
    }
    
    await pool.query(
      `INSERT INTO reviews (id, user_id, product_id, rating, comment)
       VALUES ($1, $2, $3, $4, $5)`,
      [uuidv4(), req.user.id, product_id, rating, comment]
    );
    
    res.json({ success: true, message: 'Review submitted' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/products/:id/reviews', async (req, res) => {
  try {
    const reviews = await pool.query(
      `SELECT r.*, u.full_name, u.profile_image
       FROM reviews r
       JOIN users u ON r.user_id = u.id
       WHERE r.product_id = $1
       ORDER BY r.created_at DESC`,
      [req.params.id]
    );
    res.json({ success: true, data: reviews.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== HEALTH CHECK ====================
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ SariSari Shop Server Running`);
  console.log(`📍 http://localhost:${PORT}`);
  console.log(`🔐 JWT Authentication Active`);
  console.log(`📸 Image Upload Enabled\n`);
});
