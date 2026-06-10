const mongoose = require('mongoose');

// CORRECT CONNECTION STRING
const MONGODB_URI = 'mongodb+srv://erwyne_db_user:erwynepogidb123@cluster0.rdcdivz.mongodb.net/sari_sari_db?retryWrites=true&w=majority&appName=Cluster0';

console.log('Testing MongoDB connection...');
console.log('Connecting to cluster0...');

mongoose.connect(MONGODB_URI)
.then(() => {
  console.log('✅ MongoDB connected successfully!');
  console.log('Database:', mongoose.connection.db.databaseName);
  process.exit(0);
})
.catch(err => {
  console.error('❌ MongoDB connection failed:', err.message);
  console.error('\n💡 Tip: Make sure your IP is whitelisted in MongoDB Atlas');
  console.error('   Go to: Network Access -> Add IP Address -> 0.0.0.0/0\n');
  process.exit(1);
});
