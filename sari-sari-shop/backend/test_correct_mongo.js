const mongoose = require('mongoose');

// CORRECTED: Use ClusterO (letter O) not Cluster0 (zero)
const MONGODB_URI = 'mongodb+srv://erwyne_db_user:erwynepogidb123@clusterO.rdcdivz.mongodb.net/sari_sari_db?retryWrites=true&w=majority';

console.log('Testing MongoDB connection...');
console.log('Using cluster: clusterO (letter O)');

mongoose.connect(MONGODB_URI)
.then(() => {
  console.log('✅ MongoDB connected successfully!');
  console.log('Database:', mongoose.connection.db.databaseName);
  
  // List collections
  return mongoose.connection.db.listCollections().toArray();
})
.then(collections => {
  console.log('Collections:', collections.map(c => c.name));
  process.exit(0);
})
.catch(err => {
  console.error('❌ MongoDB connection failed:', err.message);
  process.exit(1);
});
