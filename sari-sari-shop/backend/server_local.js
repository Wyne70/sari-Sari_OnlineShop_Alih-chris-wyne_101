const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const sqlite3 = require('sqlite3').verbose();
const path = require('path');

const app = express();
const PORT = process.env.PORT || 3001;

app.use(cors());
app.use(express.json());

// Initialize SQLite database
const dbPath = path.join(__dirname, 'sari_sari_app.db');
const db = new sqlite3.Database(dbPath);

// Create tables
db.serialize(() => {
  db.run(`
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      email TEXT UNIQUE,
      password_hash TEXT,
      full_name TEXT,
      phone_number TEXT,
      role TEXT,
      created_at TEXT
    )
  `);
  console.log('✅ SQLite database ready');
});

// Health Check
app.get('/health', (req, res) => {
  res.json({ 
    status: 'ok', 
    timestamp: new Date().toISOString(),
    database: 'sqlite',
    message: 'SariSari API running'
  });
});

// Register
app.post('/api/register', async (req, res) => {
  console.log('📝 Register:', req.body.email);
  
  try {
    const { email, password, full_name, phone_number, role } = req.body;
    
    db.get('SELECT * FROM users WHERE email = ?', [email], async (err, existing) => {
      if (existing) {
        return res.status(409).json({ success: false, error: 'User already exists' });
      }
      
      const hashedPassword = await bcrypt.hash(password, 10);
      const id = Date.now().toString();
      
      db.run(
        `INSERT INTO users (id, email, password_hash, full_name, phone_number, role, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)`,
        [id, email, hashedPassword, full_name, phone_number || '', role || 'customer', new Date().toISOString()],
        (err) => {
          if (err) {
            return res.status(500).json({ success: false, error: err.message });
          }
          
          const token = jwt.sign(
            { id, email, role: role || 'customer' },
            'secret_key',
            { expiresIn: '7d' }
          );
          
          res.json({
            success: true,
            token,
            user: { id, email, full_name, role: role || 'customer', phone_number: phone_number || '' }
          });
        }
      );
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Login
app.post('/api/login', async (req, res) => {
  console.log('🔐 Login:', req.body.email);
  
  try {
    const { email, password } = req.body;
    
    db.get('SELECT * FROM users WHERE email = ?', [email], async (err, user) => {
      if (!user) {
        return res.status(401).json({ success: false, error: 'Invalid credentials' });
      }
      
      const valid = await bcrypt.compare(password, user.password_hash);
      if (!valid) {
        return res.status(401).json({ success: false, error: 'Invalid credentials' });
      }
      
      const token = jwt.sign(
        { id: user.id, email: user.email, role: user.role },
        'secret_key',
        { expiresIn: '7d' }
      );
      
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
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get users
app.get('/api/users', (req, res) => {
  db.all('SELECT id, email, full_name, phone_number, role, created_at FROM users', [], (err, users) => {
    res.json({ success: true, data: users || [] });
  });
});

// Sync endpoint
app.post('/api/sync', (req, res) => {
  res.json({ success: true });
});

app.listen(PORT, () => {
  console.log(`\n🚀 Server running on http://localhost:${PORT}`);
  console.log(`💾 Database: ${dbPath}\n`);
});
