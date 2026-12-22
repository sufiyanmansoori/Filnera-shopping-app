require('dotenv').config();

const connectDatabase = require('../src/config/database.config');
const { run: seedProducts } = require('../src/database/seeds/products.seed');

async function main() {
  await connectDatabase();
  const result = await seedProducts();
  console.log(`Product seed complete: ${result.requested} records requested, ${result.inserted} inserted, ${result.updated} updated.`);
}

main()
  .catch((error) => {
    console.error('Product seed failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    const mongoose = require('mongoose');
    await mongoose.disconnect();
  });
