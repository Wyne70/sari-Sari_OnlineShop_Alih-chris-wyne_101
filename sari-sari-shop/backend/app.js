const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const sqlite3 = require('sqlite3').verbose();
const { v4: uuidv4 } = require('uuid');
const path = require('path');

const app = express();
const PORT = 3000;

// Initialize SQLite database
const db = new sqlite3.Database('./sari_sari.db');

// Create tables
db.serialize(() => {
  db.run(`CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    role TEXT NOT NULL CHECK (role IN ('owner', 'customer')),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS products (
    id TEXT PRIMARY KEY,
    owner_id TEXT,
    name TEXT NOT NULL,
    description TEXT,
    price REAL NOT NULL,
    stock INTEGER DEFAULT 0,
    category TEXT,
    sku TEXT,
    brand TEXT,
    image_url TEXT,
    status TEXT DEFAULT 'published',
    is_deleted INTEGER DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS orders (
    id TEXT PRIMARY KEY,
    order_number TEXT UNIQUE,
    user_id TEXT,
    total_price REAL NOT NULL,
    status TEXT DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS carts (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  console.log('✅ SQLite database initialized');
});

app.use(cors({ origin: '*' }));
app.use(express.json());

// ==================== AUTH ROUTES ====================

// Register
app.post('/api/auth/register', async (req, res) => {
  console.log('📝 Register request:', req.body);
  
  const { fullName, email, phoneNumber, password, role } = req.body;
  
  // Check if user exists
  db.get('SELECT id FROM users WHERE email = ?', [email], async (err, row) => {
    if (err) {
      return res.status(500).json({ success: false, error: err.message });
    }
    
    if (row) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    // Hash password
    const hashedPassword = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    const userRole = role === 'owner' ? 'owner' : 'customer';
    
    // Insert user
    db.run(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES (?, ?, ?, ?, ?, ?)`,
      [userId, email, hashedPassword, fullName, phoneNumber, userRole],
      (err) => {
        if (err) {
          console.error('DB insert error:', err);
          return res.status(500).json({ success: false, error: err.message });
        }
        
        // Generate token
        const token = jwt.sign(
          { userId, email, role: userRole },
          'secret123',
          { expiresIn: '7d' }
        );
        
        console.log('✅ User registered successfully:', email);
        
        res.status(201).json({
          success: true,
          message: 'Registration successful',
          data: {
            token,
            user: {
              id: userId,
              email,
              full_name: fullName,
              role: userRole
            }
          }
        });
      }
    );
  });
});

// Login
app.post('/api/auth/login', async (req, res) => {
  console.log('🔐 Login request:', req.body.email);
  
  const { email, password } = req.body;
  
  db.get('SELECT * FROM users WHERE email = ?', [email], async (err, user) => {
    if (err) {
      return res.status(500).json({ success: false, error: err.message });
    }
    
    if (!user) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign(
      { userId: user.id, email: user.email, role: user.role },
      'secret123',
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
          role: user.role
        }
      }
    });
  });
});

// ==================== PRODUCT ROUTES ====================

// Get all products (public)
app.get('/api/products', (req, res) => {
  db.all('SELECT * FROM products WHERE status = "published" AND stock > 0 AND is_deleted = 0 ORDER BY created_at DESC', 
    (err, rows) => {
      res.json({ success: true, data: rows || [] });
    }
  );
});

// Get owner products
app.get('/api/owner/products', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token' });
  }
  
  try {
    const decoded = jwt.verify(token, 'secret123');
    db.all('SELECT * FROM products WHERE owner_id = ? AND is_deleted = 0 ORDER BY created_at DESC', 
      [decoded.userId], (err, rows) => {
        res.json({ success: true, data: rows || [] });
      }
    );
  } catch (error) {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
});

// Add product
app.post('/api/products', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token' });
  }
  
  try {
    const decoded = jwt.verify(token, 'secret123');
    const { name, description, price, stock, category, sku, brand } = req.body;
    const productId = uuidv4();
    
    db.run(
      `INSERT INTO products (id, owner_id, name, description, price, stock, category, sku, brand) 
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [productId, decoded.userId, name, description, price, stock, category, sku, brand],
      (err) => {
        if (err) {
          return res.status(500).json({ success: false, error: err.message });
        }
        res.json({ success: true, message: 'Product added', data: { id: productId } });
      }
    );
  } catch (error) {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
});

// ==================== ORDER ROUTES ====================

// Create order
app.post('/api/orders', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token' });
  }
  
  try {
    const decoded = jwt.verify(token, 'secret123');
    const { items, total_price } = req.body;
    const orderId = uuidv4();
    const orderNumber = 'ORD-' + Date.now();
    
    db.run(
      `INSERT INTO orders (id, order_number, user_id, total_price, status) 
       VALUES (?, ?, ?, ?, 'pending')`,
      [orderId, orderNumber, decoded.userId, total_price],
      (err) => {
        if (err) {
          return res.status(500).json({ success: false, error: err.message });
        }
        res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
      }
    );
  } catch (error) {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
});

// Get user orders
app.get('/api/orders/user', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token' });
  }
  
  try {
    const decoded = jwt.verify(token, 'secret123');
    db.all('SELECT * FROM orders WHERE user_id = ? ORDER BY created_at DESC', 
      [decoded.userId], (err, rows) => {
        res.json({ success: true, data: rows || [] });
      }
    );
  } catch (error) {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
});

// ==================== HEALTH CHECK ====================
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ SariSari Shop Server Running on http://localhost:${PORT}`);
  console.log(`📌 Register: POST http://localhost:${PORT}/api/auth/register`);
  console.log(`📌 Login: POST http://localhost:${PORT}/api/auth/login`);
  console.log(`📌 Products: GET http://localhost:${PORT}/api/products`);
  console.log(`\n💾 Using SQLite database (no PostgreSQL needed)\n`);
});

module.exports = app;
