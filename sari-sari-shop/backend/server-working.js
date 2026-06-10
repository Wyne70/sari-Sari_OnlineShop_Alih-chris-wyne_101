const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = 3000;

// PostgreSQL connection with correct credentials
const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'sari2024',
  database: 'sari_sari_shop',
});

app.use(cors());
app.use(express.json());

// Test connection
pool.query('SELECT NOW()', (err, res) => {
  if (err) {
    console.error('❌ DB Error:', err.message);
  } else {
    console.log('✅ PostgreSQL connected');
  }
});

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// Register
app.post('/api/v1/auth/register', async (req, res) => {
  console.log('📝 Registering:', req.body.email);
  
  try {
    const { email, password, first_name, last_name, role } = req.body;
    
    // Check if exists
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already exists' });
    }
    
    // Hash password
    const hash = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    const userRole = role || 'buyer';
    
    // Insert user
    await pool.query(
      'INSERT INTO users (id, email, password_hash, first_name, last_name, role) VALUES ($1, $2, $3, $4, $5, $6)',
      [userId, email, hash, first_name, last_name, userRole]
    );
    
    // Generate token
    const token = jwt.sign({ userId, email, role: userRole }, 'secret123', { expiresIn: '7d' });
    
    console.log('✅ Registered:', email);
    
    res.json({
      success: true,
      data: {
        user: { id: userId, email, first_name, last_name, role: userRole },
        token
      },
      message: 'Registration successful'
    });
    
  } catch (error) {
    console.error('Register error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Login
app.post('/api/v1/auth/login', async (req, res) => {
  console.log('🔐 Login:', req.body.email);
  
  try {
    const { email, password } = req.body;
    
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const user = result.rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
    
    res.json({
      success: true,
      data: {
        user: { id: user.id, email: user.email, first_name: user.first_name, last_name: user.last_name, role: user.role },
        token
      }
    });
    
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get products (mock for now)
app.get('/api/v1/products', (req, res) => {
  res.json({ success: true, data: [] });
});

// Get stores (mock for now)
app.get('/api/v1/stores', (req, res) => {
  res.json({ success: true, data: [] });
});

app.listen(PORT, () => {
  console.log(`\n✅ Server running on http://localhost:${PORT}`);
  console.log(`❤️  Health: http://localhost:${PORT}/health\n`);
});
