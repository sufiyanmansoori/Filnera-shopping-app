require('dotenv').config();

const mongoose = require('mongoose');
const connectDatabase = require('../src/config/database.config');
const Order = require('../src/models/Order.model');
const User = require('../src/models/User.model');
const orderStore = require('../src/services/supabase/order-store.service');

async function migrateOrders() {
  await connectDatabase();
  const sourceOrders = await Order.find({}).sort({ createdAt: 1 }).lean();
  let migrated = 0;
  let alreadyMigrated = 0;
  let missingSupabaseAccount = 0;

  for (const source of sourceOrders) {
    const user = await User.findById(source.userId).select('supabaseId');
    if (!user || !orderStore.UUID_PATTERN.test(user.supabaseId || '')) {
      missingSupabaseAccount += 1;
      continue;
    }

    if (await orderStore.findOrderByNumber(source.orderNumber)) {
      alreadyMigrated += 1;
      continue;
    }

    const migratedOrder = await orderStore.createOrderWithItems(
      {
        user_id: user.supabaseId,
        order_number: source.orderNumber,
        subtotal: source.subtotal,
        delivery_fee: source.deliveryFee || 0,
        discount: source.discount || 0,
        total: source.total,
        payment_method: source.paymentMethod || 'cod',
        payment_status: source.paymentStatus || 'pending',
        shipping_address: source.shippingAddress,
        contact_email: source.contactEmail || user.email || '',
        sms_updates_enabled: source.smsUpdatesEnabled === true,
        estimated_delivery: source.estimatedDelivery,
        tracking_code: source.trackingCode,
        status: source.status || 'confirmed',
        status_history: source.statusHistory || [],
        notifications: source.notifications || [],
        notes: source.notes || '',
        created_at: source.createdAt,
        updated_at: source.updatedAt,
      },
      source.items.map((item) => ({
        product_id: item.productId,
        product_name: item.productName,
        product_image: item.productImage || '',
        unit_price: item.unitPrice,
        quantity: item.quantity,
        variant: item.variant || 'Default',
        seller: item.seller || 'Filnera Store',
        seller_id: item.sellerId || '',
      }))
    );
    if (!orderStore.UUID_PATTERN.test(migratedOrder?.id || '')) {
      throw new Error(`Supabase returned an invalid ID for ${source.orderNumber}.`);
    }
    migrated += 1;
  }

  console.log(
    `Order migration complete: ${migrated} migrated, ` +
      `${alreadyMigrated} already present, ` +
      `${missingSupabaseAccount} skipped (no linked Supabase account).`
  );
}

migrateOrders()
  .catch((error) => {
    console.error('Order migration failed:', error.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    await mongoose.disconnect();
  });
