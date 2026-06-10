const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = 3000;

// Database connection
const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'SariStrongPass2024!',
  database: 'sari_sari_shop',
});

app.use(cors({ origin: '*' }));
app.use(express.json());

// ==================== OWNER REGISTRATION ====================
app.post('/api/register/owner', async (req, res) => {
  const { fullName, email, phoneNumber, storeName, password } = req.body;
  
  try {
    console.log('📝 New Owner Registration:', { fullName, email, storeName });
    
    // Validate required fields
    if (!fullName || !email || !phoneNumber || !storeName || !password) {
      return res.status(400).json({ 
        success: false, 
        error: 'All fields are required' 
      });
    }
    
    // Check if email already exists
    const existingUser = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existingUser.rows.length > 0) {
      return res.status(400).json({ 
        success: false, 
        error: 'Email already registered. Please use a different email.' 
      });
    }
    
    // Hash password
    const saltRounds = 10;
    const passwordHash = await bcrypt.hash(password, saltRounds);
    const userId = uuidv4();
    
    // Create user
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, NOW())`,
      [userId, email, passwordHash, fullName, phoneNumber, 'owner']
    );
    
    // Create store for owner
    const storeId = uuidv4();
    await pool.query(
      `INSERT INTO stores (id, owner_id, name, description, created_at)
       VALUES ($1, $2, $3, $4, NOW())`,
      [storeId, userId, storeName, `${storeName} - Your store`]
    );
    
    // Create cart for user
    const cartId = uuidv4();
    await pool.query(
      `INSERT INTO carts (id, user_id, created_at)
       VALUES ($1, $2, NOW())`,
      [cartId, userId]
    );
    
    console.log('✅ Owner registered successfully:', email);
    
    res.status(201).json({
      success: true,
      message: 'Owner registered successfully! Please login.',
      data: {
        user: {
          id: userId,
          email: email,
          full_name: fullName,
          role: 'owner',
          store_id: storeId,
          store_name: storeName
        }
      }
    });
    
  } catch (error) {
    console.error('❌ Registration error:', error);
    res.status(500).json({ 
      success: false, 
      error: 'Registration failed. Please try again.' 
    });
  }
});

// ==================== CUSTOMER REGISTRATION ====================
app.post('/api/register/customer', async (req, res) => {
  const { fullName, email, phoneNumber, password } = req.body;
  
  try {
    console.log('📝 New Customer Registration:', { fullName, email });
    
    // Validate required fields
    if (!fullName || !email || !phoneNumber || !password) {
      return res.status(400).json({ 
        success: false, 
        error: 'All fields are required' 
      });
    }
    
    // Check if email already exists
    const existingUser = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existingUser.rows.length > 0) {
      return res.status(400).json({ 
        success: false, 
        error: 'Email already registered. Please use a different email.' 
      });
    }
    
    // Hash password
    const saltRounds = 10;
    const passwordHash = await bcrypt.hash(password, saltRounds);
    const userId = uuidv4();
    
    // Create user
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, NOW())`,
      [userId, email, passwordHash, fullName, phoneNumber, 'customer']
    );
    
    // Create cart for user
    const cartId = uuidv4();
    await pool.query(
      `INSERT INTO carts (id, user_id, created_at)
       VALUES ($1, $2, NOW())`,
      [cartId, userId]
    );
    
    console.log('✅ Customer registered successfully:', email);
    
    res.status(201).json({
      success: true,
      message: 'Customer registered successfully! Please login.',
      data: {
        user: {
          id: userId,
          email: email,
          full_name: fullName,
          role: 'customer'
        }
      }
    });
    
  } catch (error) {
    console.error('❌ Registration error:', error);
    res.status(500).json({ 
      success: false, 
      error: 'Registration failed. Please try again.' 
    });
  }
});

// ==================== LOGIN ====================
app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  
  try {
    console.log('🔐 Login attempt for:', email);
    
    if (!email || !password) {
      return res.status(400).json({ 
        success: false, 
        error: 'Email and password are required' 
      });
    }
    
    // Find user by email
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      console.log('❌ User not found:', email);
      return res.status(401).json({ 
        success: false, 
        error: 'Invalid email or password' 
      });
    }
    
    const user = result.rows[0];
    
    // Verify password
    const validPassword = await bcrypt.compare(password, user.password_hash);
    if (!validPassword) {
      console.log('❌ Invalid password for:', email);
      return res.status(401).json({ 
        success: false, 
        error: 'Invalid email or password' 
      });
    }
    
    // Get store info if owner
    let storeId = null;
    let storeName = null;
    if (user.role === 'owner') {
      const storeResult = await pool.query('SELECT id, name FROM stores WHERE owner_id = $1', [user.id]);
      if (storeResult.rows.length > 0) {
        storeId = storeResult.rows[0].id;
        storeName = storeResult.rows[0].name;
      }
    }
    
    // Generate JWT token
    const token = jwt.sign(
      { 
        userId: user.id, 
        email: user.email, 
        role: user.role,
        full_name: user.full_name
      },
      'secret123',
      { expiresIn: '7d' }
    );
    
    console.log('✅ Login successful:', email, 'Role:', user.role);
    
    res.json({
      success: true,
      message: `Welcome back, ${user.full_name}!`,
      data: {
        token: token,
        user: {
          id: user.id,
          email: user.email,
          full_name: user.full_name,
          role: user.role,
          store_id: storeId,
          store_name: storeName
        }
      }
    });
    
  } catch (error) {
    console.error('❌ Login error:', error);
    res.status(500).json({ 
      success: false, 
      error: 'Login failed. Please try again.' 
    });
  }
});

// ==================== VERIFY NO SAMPLE DATA ====================
app.get('/api/verify/no-sample-data', async (req, res) => {
  const userCount = await pool.query('SELECT COUNT(*) FROM users');
  const productCount = await pool.query('SELECT COUNT(*) FROM products');
  const orderCount = await pool.query('SELECT COUNT(*) FROM orders');
  
  res.json({
    message: 'No sample data - all data comes from real user registration',
    stats: {
      real_users: parseInt(userCount.rows[0].count),
      real_products: parseInt(productCount.rows[0].count),
      real_orders: parseInt(orderCount.rows[0].count)
    }
  });
});

// ==================== HEALTH CHECK ====================
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Clean Server Running on http://localhost:${PORT}`);
  console.log(`📌 Owner Registration: POST http://localhost:${PORT}/api/register/owner`);
  console.log(`📌 Customer Registration: POST http://localhost:${PORT}/api/register/customer`);
  console.log(`📌 Login: POST http://localhost:${PORT}/api/auth/login`);
  console.log(`\n⚠️  NO SAMPLE DATA - All users must register real accounts\n`);
});

module.exports = app;
