const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const sqlite3 = require('sqlite3').verbose();
const { v4: uuidv4 } = require('uuid');
const path = require('path');
const fs = require('fs');
const multer = require('multer');

const app = express();
const PORT = 3000;

// SQLite database
const db = new sqlite3.Database('./sari_sari.db');

// Create tables
db.serialize(() => {
  db.run(`CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    full_name TEXT NOT NULL,
    phone_number TEXT,
    role TEXT NOT NULL,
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
    image_url TEXT,
    status TEXT DEFAULT 'draft',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS cart_items (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    product_id TEXT,
    quantity INTEGER NOT NULL,
    price_at_time REAL NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )`);
  
  console.log('✅ SQLite database initialized');
});

// Image upload
const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname);
    cb(null, `${Date.now()}-${uuidv4()}${ext}`);
  }
});

const upload = multer({ storage, limits: { fileSize: 5 * 1024 * 1024 } });
app.use('/uploads', express.static(uploadDir));

app.use(cors({ origin: '*' }));
app.use(express.json());

// Auth middleware
const auth = async (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token' });
  }
  try {
    const decoded = jwt.verify(token, 'secret123');
    db.get('SELECT id, email, role, full_name FROM users WHERE id = ?', [decoded.userId], (err, user) => {
      if (err || !user) {
        return res.status(401).json({ success: false });
      }
      req.user = user;
      next();
    });
  } catch (error) {
    res.status(401).json({ success: false });
  }
};

const ownerOnly = (req, res, next) => {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ success: false, error: 'Owner only' });
  }
  next();
};

// ==================== AUTH ROUTES ====================

// Register
app.post('/api/auth/register', async (req, res) => {
  const { fullName, email, phoneNumber, password, role } = req.body;
  
  db.get('SELECT id FROM users WHERE email = ?', [email], async (err, existing) => {
    if (existing) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    const hashedPassword = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    
    db.run(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES (?, ?, ?, ?, ?, ?)`,
      [userId, email, hashedPassword, fullName, phoneNumber, role],
      (err) => {
        if (err) {
          return res.status(500).json({ success: false, error: err.message });
        }
        
        const token = jwt.sign({ userId, email, role }, 'secret123', { expiresIn: '7d' });
        
        res.json({
          success: true,
          data: {
            token,
            user: { id: userId, email, full_name: fullName, role }
          }
        });
      }
    );
  });
});

// Login
app.post('/api/auth/login', (req, res) => {
  const { email, password } = req.body;
  
  db.get('SELECT * FROM users WHERE email = ?', [email], async (err, user) => {
    if (err || !user) {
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

// Get published products (customers)
app.get('/api/products', (req, res) => {
  db.all('SELECT * FROM products WHERE status = "published" ORDER BY created_at DESC', (err, rows) => {
    res.json({ success: true, data: rows || [] });
  });
});

// Get owner products
app.get('/api/owner/products', auth, ownerOnly, (req, res) => {
  db.all('SELECT * FROM products WHERE owner_id = ? ORDER BY created_at DESC', [req.user.id], (err, rows) => {
    res.json({ success: true, data: rows || [] });
  });
});

// Add product
app.post('/api/owner/products', auth, ownerOnly, upload.single('image'), (req, res) => {
  const { name, description, price, stock, category, status } = req.body;
  const productId = uuidv4();
  const imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
  
  db.run(
    `INSERT INTO products (id, owner_id, name, description, price, stock, category, image_url, status)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [productId, req.user.id, name, description, price, stock, category, imageUrl, status || 'published'],
    (err) => {
      if (err) {
        return res.status(500).json({ success: false, error: err.message });
      }
      
      res.json({ success: true, message: 'Product added', data: { id: productId } });
    }
  );
});

// Delete product
app.delete('/api/owner/products/:id', auth, ownerOnly, (req, res) => {
  db.run('DELETE FROM products WHERE id = ? AND owner_id = ?', [req.params.id, req.user.id], (err) => {
    res.json({ success: true, message: 'Product deleted' });
  });
});

// ==================== CART ROUTES ====================

app.get('/api/cart', auth, (req, res) => {
  db.all(
    `SELECT ci.*, p.name, p.price, p.image_url 
     FROM cart_items ci 
     JOIN products p ON ci.product_id = p.id 
     WHERE ci.user_id = ?`,
    [req.user.id],
    (err, rows) => {
      res.json({ success: true, data: rows || [] });
    }
  );
});

app.post('/api/cart', auth, (req, res) => {
  const { product_id, quantity } = req.body;
  
  db.get('SELECT price FROM products WHERE id = ?', [product_id], (err, product) => {
    if (!product) {
      return res.status(404).json({ success: false, error: 'Product not found' });
    }
    
    const itemId = uuidv4();
    db.run(
      `INSERT INTO cart_items (id, user_id, product_id, quantity, price_at_time)
       VALUES (?, ?, ?, ?, ?)`,
      [itemId, req.user.id, product_id, quantity, product.price],
      (err) => {
        res.json({ success: true, message: 'Added to cart' });
      }
    );
  });
});

app.delete('/api/cart/:id', auth, (req, res) => {
  db.run('DELETE FROM cart_items WHERE id = ? AND user_id = ?', [req.params.id, req.user.id], (err) => {
    res.json({ success: true });
  });
});

// ==================== ORDERS ====================

app.post('/api/orders', auth, (req, res) => {
  const { items, total_price, shipping_address, payment_method } = req.body;
  const orderId = uuidv4();
  const orderNumber = 'ORD-' + Date.now();
  
  db.run(
    `INSERT INTO orders (id, order_number, customer_id, total_price, shipping_address, payment_method, status)
     VALUES (?, ?, ?, ?, ?, ?, 'pending')`,
    [orderId, orderNumber, req.user.id, total_price, shipping_address, payment_method],
    (err) => {
      if (err) {
        return res.status(500).json({ success: false });
      }
      
      for (const item of items) {
        const orderItemId = uuidv4();
        db.run(
          `INSERT INTO order_items (id, order_id, product_id, quantity, price)
           VALUES (?, ?, ?, ?, ?)`,
          [orderItemId, orderId, item['product_id'], item['quantity'], item['price']]
        );
        
        db.run('UPDATE products SET stock = stock - ? WHERE id = ?', [item['quantity'], item['product_id']]);
      }
      
      db.run('DELETE FROM cart_items WHERE user_id = ?', [req.user.id]);
      
      res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
    }
  );
});

app.get('/api/orders/me', auth, (req, res) => {
  db.all('SELECT * FROM orders WHERE customer_id = ? ORDER BY created_at DESC', [req.user.id], (err, rows) => {
    res.json({ success: true, data: rows || [] });
  });
});

// ==================== OWNER STATS ====================

app.get('/api/owner/stats', auth, ownerOnly, (req, res) => {
  db.get('SELECT COUNT(*) as count FROM products WHERE owner_id = ?', [req.user.id], (err, products) => {
    db.get('SELECT COUNT(*) as count FROM orders', (err, orders) => {
      db.get('SELECT COALESCE(SUM(total_price), 0) as total FROM orders WHERE status = "delivered"', (err, revenue) => {
        db.get('SELECT COUNT(*) as count FROM users WHERE role = "customer"', (err, customers) => {
          res.json({
            success: true,
            data: {
              totalProducts: products?.count || 0,
              totalOrders: orders?.count || 0,
              totalRevenue: revenue?.total || 0,
              totalCustomers: customers?.count || 0,
              lowStockCount: 0
            }
          });
        });
      });
    });
  });
});

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// Create orders table if not exists
db.run(`CREATE TABLE IF NOT EXISTS orders (
  id TEXT PRIMARY KEY,
  order_number TEXT UNIQUE,
  customer_id TEXT,
  total_price REAL NOT NULL,
  status TEXT DEFAULT 'pending',
  shipping_address TEXT,
  payment_method TEXT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
)`);

db.run(`CREATE TABLE IF NOT EXISTS order_items (
  id TEXT PRIMARY KEY,
  order_id TEXT,
  product_id TEXT,
  quantity INTEGER NOT NULL,
  price REAL NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
)`);

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ SQLite Server running on http://localhost:${PORT}`);
  console.log(`📌 Register: POST http://localhost:${PORT}/api/auth/register`);
  console.log(`📌 Login: POST http://localhost:${PORT}/api/auth/login`);
  console.log(`📌 Health: GET http://localhost:${PORT}/health\n`);
});
