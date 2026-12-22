const Product = require('../../models/Product.model');

const PRODUCT_COUNT = 5000;
const CATEGORIES = [
  'Mobiles',
  'Electronics',
  'Fashion',
  'Shoes',
  'Home',
  'Furniture',
  'TV & Appliances',
  'Beauty',
  'Toys',
  'Grocery',
  'Wellness',
  'Travel',
  'Gift Cards',
  'Rewards',
  'Minutes',
];
const ADJECTIVES = [
  'Everyday',
  'Premium',
  'Smart',
  'Classic',
  'Comfort',
  'Essential',
  'Modern',
  'Compact',
  'Signature',
  'Durable',
];
const PRODUCT_TYPES = {
  Mobiles: ['Android Phone', 'Protective Case', 'Fast Charger', 'Screen Guard'],
  Electronics: ['Wireless Headphones', 'Bluetooth Speaker', 'Smart Watch', 'USB Hub'],
  Fashion: ['Cotton Shirt', 'Everyday Kurta', 'Casual Trousers', 'Summer Dress'],
  Shoes: ['Running Shoes', 'Walking Sneakers', 'Casual Sandals', 'Canvas Shoes'],
  Home: ['LED Desk Lamp', 'Storage Organizer', 'Cotton Bedsheet', 'Kitchen Canister'],
  Furniture: ['Study Desk', 'Accent Chair', 'Bookshelf', 'Side Table'],
  'TV & Appliances': ['Air Cooler', 'Mixer Grinder', 'LED Television', 'Electric Kettle'],
  Beauty: ['Daily Face Wash', 'Moisturizing Cream', 'Hair Care Set', 'Sunscreen Lotion'],
  Toys: ['Building Blocks', 'Soft Toy', 'Learning Puzzle', 'Remote Control Car'],
  Grocery: ['Organic Rice', 'Mixed Nuts', 'Breakfast Oats', 'Ground Coffee'],
  Wellness: ['Yoga Mat', 'Water Bottle', 'Fitness Band', 'Herbal Tea'],
  Travel: ['Travel Backpack', 'Packing Cubes', 'Neck Pillow', 'Luggage Tag Set'],
  'Gift Cards': ['Digital Gift Card', 'Celebration Gift Set', 'Greeting Card Pack'],
  Rewards: ['Reward Points Pack', 'Shopping Voucher', 'Member Benefits Pack'],
  Minutes: ['Quick Delivery Pass', 'Express Shopping Pack', 'Priority Service Pass'],
};
const CATEGORY_IMAGES = {
  Mobiles: 'photo-1511707171634-5f897ff02aa9',
  Electronics: 'photo-1505740420928-5e560c06d30e',
  Fashion: 'photo-1529139574466-a303027c1d8b',
  Shoes: 'photo-1542291026-7eec264c27ff',
  Home: 'photo-1505693416388-ac5ce068fe85',
  Furniture: 'photo-1555041469-a586c61ea9bc',
  'TV & Appliances': 'photo-1593359677879-a4bb92f829d1',
  Beauty: 'photo-1596462502278-27bfdc403348',
  Toys: 'photo-1558877385-81a1e7e5d7d9',
  Grocery: 'photo-1542838132-92c53300491e',
  Wellness: 'photo-1544367567-0f2fcb009e0b',
  Travel: 'photo-1491637639811-60e2756cc1c7',
  'Gift Cards': 'photo-1513201099705-a9746e1e201f',
  Rewards: 'photo-1511499767150-a48a237f0083',
  Minutes: 'photo-1516321318423-f06f85e504b3',
};

function buildProduct(index) {
  const category = CATEGORIES[index % CATEGORIES.length];
  const types = PRODUCT_TYPES[category];
  const adjective = ADJECTIVES[Math.floor(index / CATEGORIES.length) % ADJECTIVES.length];
  const productType = types[Math.floor(index / (CATEGORIES.length * ADJECTIVES.length)) % types.length];
  const price = 199 + ((index * 37) % 49801);
  const discountPercent = 5 + (index % 36);
  const compareAtPrice = Math.round(price / (1 - discountPercent / 100));
  const sku = `FIL-${String(index + 1).padStart(5, '0')}`;
  const imageUrl = `https://images.unsplash.com/${CATEGORY_IMAGES[category]}?auto=format&fit=crop&w=900&q=80`;
  const name = `${adjective} ${productType} ${String(index + 1).padStart(4, '0')}`;

  return {
    sku,
    name,
    description: `${name} from Filnera's synthetic sample catalog. Designed for everyday use with reliable quality and convenient delivery.`,
    price,
    compareAtPrice,
    originalPrice: compareAtPrice,
    category,
    brand: ['Filnera', 'Northstar', 'Everyday', 'Luma'][index % 4],
    imageUrl,
    images: [imageUrl],
    gallery: [imageUrl],
    features: ['Quality checked', 'Easy returns', 'Secure checkout'],
    rating: Number((3.5 + ((index * 7) % 15) / 10).toFixed(1)),
    reviewCount: (index * 13) % 2400,
    stock: 5 + ((index * 17) % 96),
    isFeatured: index % 20 === 0,
    sellerName: 'Filnera Store',
    tags: [category, productType.toLowerCase(), 'sample'],
    isActive: true,
  };
}

function generateProducts(count = PRODUCT_COUNT) {
  return Array.from({ length: count }, (_, index) => buildProduct(index));
}

async function run() {
  const products = generateProducts();
  const operations = products.map((product) => ({
    updateOne: {
      filter: { sku: product.sku },
      update: { $set: product },
      upsert: true,
    },
  }));
  const result = await Product.bulkWrite(operations, { ordered: false });

  return {
    requested: products.length,
    inserted: result.upsertedCount,
    updated: result.modifiedCount,
  };
}

module.exports = {
  run,
  buildProduct,
  generateProducts,
  PRODUCT_COUNT,
};
