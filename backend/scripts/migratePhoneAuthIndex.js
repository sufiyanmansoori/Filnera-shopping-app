require('dotenv').config();
const mongoose = require('mongoose');

async function migratePhoneAuthIndex() {
  const uri = process.env.MONGO_URI;
  if (!uri) throw new Error('Set MONGO_URI before migrating the users email index.');

  await mongoose.connect(uri);
  const users = mongoose.connection.collection('users');
  const indexes = await users.indexes();
  const emailIndex = indexes.find((index) => index.key && index.key.email === 1);
  if (emailIndex && (!emailIndex.unique || !emailIndex.sparse)) {
    await users.dropIndex(emailIndex.name);
  }
  await users.createIndex({ email: 1 }, { unique: true, sparse: true, name: 'email_1' });
  console.log('Users email index now supports unique, optional emails.');
}

migratePhoneAuthIndex()
  .catch((error) => {
    console.error('Phone authentication index migration failed:', error.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    await mongoose.disconnect();
  });
