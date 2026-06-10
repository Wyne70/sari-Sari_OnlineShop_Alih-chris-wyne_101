// backend/server.js
const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { v4: uuidv4 } = require('uuid');
const mongoose = require('mongoose');
const sqlite3 = require('sqlite3').verbose();
const path = require('path');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json());

// ==================== MONGODB ATLAS CONNECTION ====================
const MONGODB_URI = 'mongodb+srv://erwyne_db_user:erwynepogidb123@cluster0.rdcdivz.mongodb.net/sari_sari_db?retryWrites=true&w=majority&appName=Cluster0';

mongoose.connect(MONGODB_URI, {
  useNewUrlParser: true,
  useUnifiedTopology: true,
  serverSelectionTimeoutMS: 5000,
})
.then(() => console.log('✅ MongoDB Atlas connected'))
.catch(err => console.error('❌ MongoDB connection error:', err.message));

// ==================== MONGODB SCHEMAS ====================
const userSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  email: { type: String, required: true, unique: true },
  password_hash: { type: String, required: true },
  full_name: { type: String, required: true },
  phone_number: String,
  role: { type: String, enum: ['customer', 'owner'], default: 'customer' },
  created_at: { type: Date, default: Date.now },
  updated_at: { type: Date, default: Date.now }
});

const productSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  name: { type: String, required: true },
  description: String,
  price: { type: Number, required: true },
  stock: { type: Number, default: 0 },
  category: String,
  image_url: String,
  status: { type: String, default: 'draft' },
  owner_id: String,
  created_at: { type: Date, default: Date.now },
  updated_at: { type: Date, default: Date.now }
});

const orderSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  order_number: { type: String, unique: true },
  user_id: String,
  total_price: Number,
  status: { type: String, default: 'pending' },
  shipping_address: String,
  payment_method: String,
  items: [{
    product_id: String,
    product_name: String,
    quantity: Number,
    price: Number
  }],
  created_at: { type: Date, default: Date.now },
  updated_at: { type: Date, default: Date.now }
});

const User = mongoose.model('User', userSchema);
const Product = mongoose.model('Product', productSchema);
const Order = mongoose.model('Order', orderSchema);

// ==================== SQLITE DATABASE (Backup/Sync) ====================
const dbPath = path.join(__dirname, 'sari_sari.db');
const db = new sqlite3.Database(dbPath);

// Initialize SQLite tables
db.serialize(() => {
  db.run(`CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT UNIQUE,
    password_hash TEXT,
    full_name TEXT,
    phone_number TEXT,
    role TEXT,
    created_at TEXT,
    is_synced INTEGER DEFAULT 0
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS products (
    id TEXT PRIMARY KEY,
    name TEXT,
    description TEXT,
    price REAL,
    stock INTEGER,
    category TEXT,
    image_url TEXT,
    status TEXT,
    owner_id TEXT,
    created_at TEXT,
    is_synced INTEGER DEFAULT 0
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS orders (
    id TEXT PRIMARY KEY,
    order_number TEXT,
    user_id TEXT,
    total_price REAL,
    status TEXT,
    shipping_address TEXT,
    payment_method TEXT,
    created_at TEXT,
    is_synced INTEGER DEFAULT 0
  )`);
  
  db.run(`CREATE TABLE IF NOT EXISTS sync_queue (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    operation TEXT,
    table_name TEXT,
    record_id TEXT,
    data TEXT,
    status TEXT DEFAULT 'pending',
    created_at TEXT
  )`);
  
  console.log('✅ SQLite database initialized');
});

// ==================== MIDDLEWARE ====================
const authenticateToken = (req, res, next) => {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1];
  
  if (!token) {
    return res.status(401).json({ success: false, error: 'Access token required' });
  }
  
  jwt.verify(token, 'sari_sari_secret_2024', (err, user) => {
    if (err) {
      return res.status(403).json({ success: false, error: 'Invalid or expired token' });
    }
    req.user = user;
    next();
  });
};

// ==================== HEALTH CHECK ====================
app.get('/health', (req, res) => {
  const mongoStatus = mongoose.connection.readyState === 1 ? 'connected' : 'disconnected';
  res.json({ 
    status: 'ok', 
    timestamp: new Date().toISOString(),
    mongodb: mongoStatus,
    sqlite: 'connected'
  });
});

// ==================== AUTHENTICATION ====================

// Register
app.post('/api/register', async (req, res) => {
  try {
    const { email, password, full_name, phone_number, role } = req.body;
    
    console.log(`📝 Registering: ${email}`);
    
    // Check if user exists in MongoDB
    let existingUser = await User.findOne({ email });
    
    if (existingUser) {
      console.log(`❌ User already exists: ${email}`);
      return res.status(409).json({ success: false, error: 'User already exists' });
    }
    
    // Hash password
    const password_hash = await bcrypt.hash(password, 10);
    const id = Date.now().toString();
    
    // Save to MongoDB
    const newUser = new User({
      id,
      email,
      password_hash,
      full_name,
      phone_number: phone_number || '',
      role: role || 'customer',
      created_at: new Date()
    });
    
    await newUser.save();
    console.log(`✅ User saved to MongoDB: ${email}`);
    
    // Also save to SQLite for backup
    db.run(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role, created_at, is_synced) 
       VALUES (?, ?, ?, ?, ?, ?, ?, 1)`,
      [id, email, password_hash, full_name, phone_number || '', role || 'customer', new Date().toISOString()]
    );
    
    // Generate token
    const token = jwt.sign(
      { id, email, role: role || 'customer' },
      'sari_sari_secret_2024',
      { expiresIn: '7d' }
    );
    
    res.json({
      success: true,
      message: 'Registration successful',
      token,
      user: { id, email, full_name, role: role || 'customer', phone_number }
    });
    
  } catch (error) {
    console.error('Register error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Login
app.post('/api/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    
    console.log(`🔐 Login attempt: ${email}`);
    
    // Check in MongoDB first
    let user = await User.findOne({ email });
    
    // If not in MongoDB, check SQLite
    if (!user) {
      db.get(`SELECT * FROM users WHERE email = ?`, [email], async (err, sqliteUser) => {
        if (sqliteUser) {
          const valid = await bcrypt.compare(password, sqliteUser.password_hash);
          if (valid) {
            // Migrate to MongoDB
            const newUser = new User({
              id: sqliteUser.id,
              email: sqliteUser.email,
              password_hash: sqliteUser.password_hash,
              full_name: sqliteUser.full_name,
              phone_number: sqliteUser.phone_number,
              role: sqliteUser.role,
              created_at: new Date(sqliteUser.created_at)
            });
            await newUser.save();
            console.log(`✅ Migrated user to MongoDB: ${email}`);
            
            const token = jwt.sign(
              { id: sqliteUser.id, email, role: sqliteUser.role },
              'sari_sari_secret_2024',
              { expiresIn: '7d' }
            );
            
            return res.json({
              success: true,
              token,
              user: {
                id: sqliteUser.id,
                email: sqliteUser.email,
                full_name: sqliteUser.full_name,
                role: sqliteUser.role,
                phone_number: sqliteUser.phone_number
              }
            });
          }
        }
        return res.status(401).json({ success: false, error: 'Invalid credentials' });
      });
      return;
    }
    
    // Validate password
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    // Generate token
    const token = jwt.sign(
      { id: user.id, email: user.email, role: user.role },
      'sari_sari_secret_2024',
      { expiresIn: '7d' }
    );
    
    console.log(`✅ Login successful: ${email}`);
    
    res.json({
      success: true,
      token,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        role: user.role,
        phone_number: user.phone_number
      }
    });
    
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get user by email
app.get('/api/user/:email', authenticateToken, async (req, res) => {
  try {
    const user = await User.findOne({ email: req.params.email });
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }
    res.json({
      success: true,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        role: user.role,
        phone_number: user.phone_number
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== PRODUCTS ====================

// Get all published products
app.get('/api/products', async (req, res) => {
  try {
    const products = await Product.find({ status: 'live' }).sort({ created_at: -1 });
    res.json({ success: true, data: products });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get products by owner
app.get('/api/products/owner/:ownerId', authenticateToken, async (req, res) => {
  try {
    const products = await Product.find({ owner_id: req.params.ownerId }).sort({ created_at: -1 });
    res.json({ success: true, data: products });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Create product
app.post('/api/products', authenticateToken, async (req, res) => {
  try {
    const product = new Product({
      ...req.body,
      id: Date.now().toString(),
      created_at: new Date(),
      updated_at: new Date()
    });
    await product.save();
    
    // Save to SQLite
    db.run(
      `INSERT INTO products (id, name, description, price, stock, category, image_url, status, owner_id, created_at, is_synced)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)`,
      [product.id, product.name, product.description, product.price, product.stock, 
       product.category, product.image_url, product.status, product.owner_id, new Date().toISOString()]
    );
    
    res.json({ success: true, data: product });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Update product
app.put('/api/products/:productId', authenticateToken, async (req, res) => {
  try {
    const product = await Product.findOneAndUpdate(
      { id: req.params.productId },
      { ...req.body, updated_at: new Date() },
      { new: true }
    );
    res.json({ success: true, data: product });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Delete product
app.delete('/api/products/:productId', authenticateToken, async (req, res) => {
  try {
    await Product.findOneAndDelete({ id: req.params.productId });
    res.json({ success: true, message: 'Product deleted' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== ORDERS ====================

// Create order
app.post('/api/orders', authenticateToken, async (req, res) => {
  try {
    const order = new Order({
      ...req.body,
      id: Date.now().toString(),
      order_number: `ORD-${Date.now()}`,
      created_at: new Date(),
      updated_at: new Date()
    });
    await order.save();
    res.json({ success: true, data: order });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get user orders
app.get('/api/orders/user/:userId', authenticateToken, async (req, res) => {
  try {
    const orders = await Order.find({ user_id: req.params.userId }).sort({ created_at: -1 });
    res.json({ success: true, data: orders });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get all orders (owner)
app.get('/api/orders', authenticateToken, async (req, res) => {
  try {
    const orders = await Order.find().sort({ created_at: -1 });
    res.json({ success: true, data: orders });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Update order status
app.patch('/api/orders/:orderId/status', authenticateToken, async (req, res) => {
  try {
    const order = await Order.findOneAndUpdate(
      { id: req.params.orderId },
      { status: req.body.status, updated_at: new Date() },
      { new: true }
    );
    res.json({ success: true, data: order });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== SYNC ENDPOINT ====================
app.post('/api/sync', authenticateToken, async (req, res) => {
  try {
    const { operation, table_name, record_id, data } = req.body;
    
    console.log(`🔄 Syncing: ${operation} on ${table_name}`);
    
    switch (table_name) {
      case 'users':
        if (operation === 'INSERT') {
          const existing = await User.findOne({ id: record_id });
          if (!existing) {
            await new User(data).save();
          }
        } else if (operation === 'UPDATE') {
          await User.findOneAndUpdate({ id: record_id }, data, { upsert: true });
        }
        break;
      case 'products':
        if (operation === 'INSERT') {
          const existing = await Product.findOne({ id: record_id });
          if (!existing) {
            await new Product(data).save();
          }
        } else if (operation === 'UPDATE') {
          await Product.findOneAndUpdate({ id: record_id }, data, { upsert: true });
        }
        break;
      case 'orders':
        if (operation === 'INSERT') {
          const existing = await Order.findOne({ id: record_id });
          if (!existing) {
            await new Order(data).save();
          }
        } else if (operation === 'UPDATE') {
          await Order.findOneAndUpdate({ id: record_id }, data, { upsert: true });
        }
        break;
    }
    
    res.json({ success: true, message: 'Sync completed' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== STATS ====================
app.get('/api/stats', authenticateToken, async (req, res) => {
  try {
    const totalProducts = await Product.countDocuments();
    const totalOrders = await Order.countDocuments();
    const totalUsers = await User.countDocuments();
    const pendingOrders = await Order.countDocuments({ status: 'pending' });
    
    const revenueResult = await Order.aggregate([
      { $match: { status: { $in: ['delivered', 'completed'] } } },
      { $group: { _id: null, total: { $sum: '$total_price' } } }
    ]);
    const totalRevenue = revenueResult[0]?.total || 0;
    
    res.json({
      success: true,
      data: { totalProducts, totalOrders, totalUsers, totalRevenue, pendingOrders }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== START SERVER ====================
app.listen(PORT, () => {
  console.log(`\n🚀 SariSari Backend Running`);
  console.log(`📍 http://localhost:${PORT}`);
  console.log(`📡 MongoDB: ${mongoose.connection.readyState === 1 ? 'Connected' : 'Disconnected'}`);
  console.log(`💾 SQLite: ${dbPath}`);
  console.log(`\n📝 Test endpoints:`);
  console.log(`   GET  /health`);
  console.log(`   POST /api/register`);
  console.log(`   POST /api/login`);
  console.log(`   GET  /api/products`);
  console.log(`\n`);
});